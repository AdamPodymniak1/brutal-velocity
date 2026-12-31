class_name PerkMoves
extends RefCounted


enum Mode { NONE, REWIND, GLIDE }

const TAP_SEC := 0.16
const BOMB_FUSE := 5.5

const GLIDE_SEC := 6.0
const GLIDE_MIN := 20.0
const GLIDE_STALL := 14.0
const GLIDE_DIVE := 27.0
const GLIDE_CLIMB := 31.0
const GLIDE_SINK := 2.6
const GLIDE_FLAP := 8.5
const GLIDE_RAM := 24.0
const GLIDE_RAM_REACH := 2.7

const LET_GO_SIGNS: Array[int] = [PlayerController.PerkType.GREAT_STOMP, PlayerController.PerkType.BLINK_ORB, PlayerController.PerkType.SPATIAL_ECHO]
const ORB_SEC := 0.55
const ORB_SPEED := 46.0
const ORB_WAIT := 0.7

const MINE_USES := 3
const MINE_SPEED := 95.0
const MINE_SEE := 38.0
const MINE_TOUCH := 3.2
const MINE_LIFE := 9.0
const MINE_GAIN := 5.0
const MINE_AHEAD := 0.6
const MINE_BLAST := 9.0
const MINE_DAMAGE := 190.0

const DIVE_PERFECT := 3.4
const DIVE_READ := 13.0

const REWIND_RATE := 2.6
const REWIND_LEAST := 0.5
const REWIND_WAIT := 0.8

const ENCORE_OPEN := 0.80
const ENCORE_BEAT := 1.0
const ENCORE_CLOSE := 1.18
const ENCORE_SEC := 12.0
const ENCORE_PERFECT_SEC := 18.0

const PLACE_SEC := 3.0
const PLACE_GROUND := Vector3(6.8, 0.68, 9.8)
const PLACE_WALL := Vector3(0.6, 7.0, 15.0)
const PLACE_LIFE := 6.0
const PLACE_MAX := 3

const GUN_ENCORES: Array[String] = [
	"ROUNDS FIND ENEMIES",
	"SHOTS JUMP TO MORE ENEMIES",
	"BLASTS ALL AROUND, EATS BULLETS",
	"THREE SAWS",
	"HURLED ENEMIES EXPLODE",
	"ORB BURSTS INTO MORE ORBS",
	"NEEDLES KEEP HUNTING",
	"THREE ROCKETS",
	"BEAM BOUNCES TO ENEMIES",
]

var p: PlayerController
var mode: int = Mode.NONE

var glide_t: float = 0.0
var glide_speed: float = 0.0
var glide_lift: float = 0.0
var glide_dir: Vector3 = Vector3.FORWARD
var orb_live: bool = false
var orb_pos: Vector3 = Vector3.ZERO
var mines: Array[Dictionary] = []
var steer_hold: float = 0.0
var placing: bool = false
var place_wall: bool = false
var place_left: float = 0.0
var encore_slot: Dictionary = {}
var encore_t: float = 0.0
var dive_height: float = INF

var _hold_t: float = 0.0
var _glide_slot: Dictionary = {}
var _glide_keep: bool = false
var _glide_hits: Dictionary = {}

var _orb_vel: Vector3 = Vector3.ZERO
var _orb_t: float = 0.0
var _orb_stuck: bool = false
var _orb_trail: Array[Vector3] = []
var _orb_node: Node3D = null

var _bomb: KineticEnemy = null
var _bomb_pos: Vector3 = Vector3.ZERO
var _bomb_t: float = 0.0

var _dive_t: float = 0.0
var _dive_tapped: bool = false

var _rw_back: float = 0.0
var _rw_max: float = 0.0
var _rw_clock: float = 0.0
var _rw_layer: int = 2
var _path_mesh: MeshInstance3D = null
var _path_cd: float = 0.0

var _encore_beeped: bool = false

var _place_side: float = 1.0
var _place_root: Node3D = null
var _fire_lock: bool = false


func _init(player: PlayerController) -> void:
	p = player


func is_moving_player() -> bool:
	return mode != Mode.NONE


func is_fire_locked() -> bool:
	if _fire_lock and not Input.is_action_pressed("use_perk"):
		_fire_lock = false
	return _fire_lock or placing


func cancel() -> void:
	if mode == Mode.REWIND:
		p.collision_layer = _rw_layer
	mode = Mode.NONE
	orb_live = false
	_glide_slot = {}
	_bomb = null
	for m in mines:
		_free_mine(m)
	mines.clear()
	_clear_preview()
	_hide(_path_mesh)
	_hide(_orb_node)
	placing = false
	steer_hold = 0.0
	encore_slot = {}


func cancel_move() -> void:
	if mode != Mode.NONE:
		_leave_move()


func dispose() -> void:
	for m in mines:
		_free_mine(m)
	for n: Node3D in [_path_mesh, _place_root, _orb_node]:
		if n != null and is_instance_valid(n):
			n.queue_free()


func update(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	_update_orb(delta)
	_update_mines(delta)
	_update_encore(real_dt)
	_update_bomb(delta)
	steer_hold = 0.0 if p.is_on_floor() else maxf(0.0, steer_hold - delta)
	_update_echo_path(delta)
	if not p.great_stomp_active:
		dive_height = INF


func process_move(move_dt: float, delta: float) -> bool:
	if mode == Mode.GLIDE:
		return _process_glide(move_dt, delta)
	if mode == Mode.REWIND:
		_process_rewind(delta)
		return true
	return false


func get_hud_items() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if mode == Mode.GLIDE:
		out.append({"type": PlayerController.PerkType.GLIDE, "ratio": 1.0 - clampf(glide_t / GLIDE_SEC, 0.0, 1.0), "text": "GLIDE  -  LOOK DOWN: FASTER   LOOK UP: HIGHER"})
	if orb_live:
		out.append({"type": PlayerController.PerkType.BLINK_ORB, "ratio": 1.0 - clampf(_orb_t / ORB_SEC, 0.0, 1.0), "text": "BLINK ORB  -  LET GO TO BE THERE"})
	if p.great_stomp_active and dive_height < INF:
		out.append({"type": PlayerController.PerkType.GREAT_STOMP, "ratio": 1.0 - clampf(dive_height / DIVE_READ, 0.0, 1.0), "text": "GREAT STOMP  -  LET GO LATE TO SWOOP"})
	if mode == Mode.REWIND:
		out.append({"type": PlayerController.PerkType.SPATIAL_ECHO, "ratio": 1.0 - _rw_back / maxf(_rw_max, 0.1), "text": "REWINDING  -  LET GO TO STOP HERE"})
	if placing:
		out.append({"type": PlayerController.PerkType.CONCRETE_CONJURE, "ratio": place_left / PLACE_SEC, "text": get_place_text()})
	if p.get_gun_power() > 1.0:
		var slot: Dictionary = p.perks[clampi(p.active_perk_index, 0, p.perks.size() - 1)]
		out.append({"type": PlayerController.PerkType.ENCORE, "ratio": float(slot.get("boost_left", 0.0)) / ENCORE_SEC, "text": "ENCORE  -  " + GUN_ENCORES[int(slot["type"])]})
	return out


func get_place_text() -> String:
	var turn := GameSettings.get_action_bind_label("activate_perk")
	var fire := GameSettings.get_action_bind_label("use_perk")
	return "[%s] %s   [%s] PLACE %s" % [turn, "GROUND" if place_wall else "WALL", fire, "WALL" if place_wall else "GROUND"]


func get_beat() -> Dictionary:
	if encore_slot.is_empty():
		return {}
	return {
		"t": clampf(encore_t / ENCORE_BEAT, 0.0, 1.25),
		"hot": encore_t >= ENCORE_OPEN and encore_t <= ENCORE_CLOSE,
	}


func _hide(n: Node3D) -> void:
	if n != null and is_instance_valid(n):
		n.visible = false


func _held() -> bool:
	return Input.is_action_pressed("activate_perk")


func _aim() -> Vector3:
	return (-p.camera.global_basis.z).normalized()


func _scale() -> float:
	return clampf(p.movement_time_scale, 0.35, 1.0)


func _center() -> Vector3:
	return p.global_position + Vector3(0.0, 0.9, 0.0)


func _free_body() -> void:
	if p._active_rail != null:
		p._detach_rail()
	p._end_wallrun()
	p._release_grapple()
	p._is_sliding = false
	p._is_vaulting = false
	p._is_slamming = false
	p._was_slamming = false
	p._slam_time = 0.0
	p._peak_fall_speed = 0.0
	p.great_stomp_active = false
	p._great_stomp_stored_speed = 0.0


func _launch(vel: Vector3) -> void:
	var flat := Vector3(vel.x, 0.0, vel.z)
	if flat.length() > p.max_hard_speed:
		flat = flat.normalized() * p.max_hard_speed
	p.velocity = Vector3(flat.x, vel.y, flat.z)
	p._just_launched = true
	p.floor_snap_length = 0.0
	p._recent_horiz_vel = flat
	p._recent_horiz_timer = 0.22


func _count_chain() -> void:
	p.bounce_chain += 1
	p.max_bounce_chain = maxi(p.max_bounce_chain, p.bounce_chain)
	p.course_max_chain = maxi(p.course_max_chain, p.bounce_chain)
	p._chain_reset_timer = 0.0


func _enemies() -> Array[KineticEnemy]:
	var out: Array[KineticEnemy] = []
	for n in p.get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e.is_alive and e.is_spawned:
			out.append(e)
	return out


func hurt_around(pos: Vector3, radius: float, dmg: float, push: float) -> int:
	p.break_fragile_around(pos, radius * 0.75)
	if dmg >= 140.0:
		ImpactFx.of(p).blast(pos, radius * 0.8)
	var hits := 0
	for e in _enemies():
		var pt := e.get_aim_target_pos()
		var off := pt - pos
		var d := off.length()
		if d > radius:
			continue
		var fall := 1.0 - smoothstep(radius * 0.45, radius, d) * 0.65
		var dir := off / d if d > 0.1 else Vector3.UP
		hits += 1
		var killed := e.take_damage(dmg * fall, pt, dir * push * fall * 1.7 + Vector3(0.0, push * 0.32, 0.0))
		if not killed and push >= 20.0:
			e.shove(dir * push * fall + Vector3(0.0, push * 0.32, 0.0))
		p.notify_enemy_hit(killed, e.is_minor_enemy())
	return hits


func clear_bullets(pos: Vector3, radius: float) -> void:
	for n in p.get_tree().get_nodes_in_group(&"enemy_projectiles"):
		var b := n as Node3D
		if b != null and b.global_position.distance_to(pos) < radius:
			p._spawn_fx_spark_burst(b.global_position, Color(1.0, 0.82, 0.52), 3, 9.0, 0.08, 0.22, 0.6)
			b.queue_free()


func _ribbon_material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = col
	return m


func _make_line(col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.material_override = _ribbon_material(col)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p._get_world_parent().add_child(mi)
	return mi


func is_busy() -> bool:
	return orb_live or placing or mode != Mode.NONE


func is_gliding() -> bool:
	return mode == Mode.GLIDE


func start_glide(slot: Dictionary) -> void:
	var had := maxf(p.velocity.length(), p._recent_horiz_vel.length())
	var grounded := p.is_on_floor()
	var flat := p._surf_vel(p.velocity)
	var rise := clampf(p.velocity.y, -30.0, 12.0)
	_free_body()
	mode = Mode.GLIDE
	glide_t = 0.0
	glide_lift = GLIDE_FLAP
	glide_speed = clampf(had, GLIDE_MIN, p.max_hard_speed)
	glide_dir = flat.normalized() if flat.length() > 6.0 else p._look_surf_fwd()
	glide_dir = (glide_dir * maxf(flat.length(), 8.0) + Vector3(0.0, maxf(rise, 3.0) if grounded else rise, 0.0)).normalized()
	_glide_slot = slot
	_glide_keep = false
	_glide_hits.clear()
	p._just_launched = true
	p.floor_snap_length = 0.0
	p._recharge_air_jump()
	_count_chain()
	clear_bullets(_center(), 5.5)
	hurt_around(_center(), 5.0, 45.0, 26.0)
	p._cam_pitch_kick += 0.035
	p._spawn_dust_burst(p.global_position, Vector3.UP, 7, 0.8)
	KineticAudio.play_world_3d("pneumatic_boost", p.global_position, -3.0, 0.72, 0.04, 20.0, 110.0, KineticAudio.BUS_WORLD)
	p._trigger_kinetic_feedback("GLIDE", 0.0, 0.7)


func _process_glide(move_dt: float, delta: float) -> bool:
	if p.grapple_mode != PlayerController.GrappleMode.NONE or p._jump_buffer_timer > 0.0:
		_end_glide()
		return false
	glide_t += delta
	if not _held() and glide_t > TAP_SEC or glide_t >= GLIDE_SEC:
		_end_glide()
		return false
	var want := _aim()
	if glide_speed < GLIDE_STALL:
		want = Vector3(want.x, minf(want.y, -0.35), want.z).normalized()
	var ang := glide_dir.angle_to(want)
	if ang > 0.001:
		glide_dir = glide_dir.slerp(want, clampf(lerpf(3.4, 2.3, glide_speed / p.max_hard_speed) * move_dt / ang, 0.0, 1.0)).normalized()
	var slope := GLIDE_DIVE if glide_dir.y < 0.0 else GLIDE_CLIMB
	glide_speed -= (glide_dir.y * slope + 0.8 + glide_speed * glide_speed * 0.0012) * move_dt
	var rise := 0.0
	for n in p.get_tree().get_nodes_in_group(&"steam_lifts"):
		rise = maxf(rise, (n as SteamLift).get_rise(_center()))
	if rise > 0.0:
		glide_speed += 7.0 * move_dt
		glide_t = maxf(TAP_SEC, glide_t - delta * 3.0)
	glide_speed = clampf(glide_speed, 9.0, p.max_hard_speed)
	glide_lift = move_toward(glide_lift, rise - GLIDE_SINK, (75.0 if rise > 0.0 else 22.0) * move_dt)
	var vel := glide_dir * glide_speed + Vector3(0.0, glide_lift, 0.0)
	if rise <= 0.0:
		vel = vel.limit_length(p.max_hard_speed)
	p.velocity = vel * _scale()
	p.move_and_slide()
	p.velocity = vel
	p._recent_horiz_vel = p._surf_vel(vel)
	p._recent_horiz_timer = 0.2
	p._air_time += move_dt
	p._was_on_floor = false
	_ram_enemies()
	if p.is_on_floor() and glide_t > 0.12:
		_end_glide()
	elif p.is_on_wall() and glide_t > 0.05:
		var n := p.get_wall_normal()
		var along := vel.slide(n)
		if vel.normalized().dot(n) < -0.8:
			_end_glide()
			p.velocity = along * 0.6 + Vector3(0.0, 3.0, 0.0)
		else:
			p.velocity = along
			p._catch_wall_from_collision(vel, Vector3.ZERO)
			if p._is_wallrunning:
				_end_glide()
			else:
				glide_speed = clampf(along.length(), GLIDE_STALL, glide_speed)
				glide_dir = (along.normalized() + n * 0.12).normalized()
	return true


func _ram_enemies() -> void:
	if glide_speed < GLIDE_RAM:
		return
	var here := _center()
	for e in _enemies():
		var id := e.get_instance_id()
		if _glide_hits.has(id) or e.get_aim_target_pos().distance_to(here) > GLIDE_RAM_REACH:
			continue
		_glide_hits[id] = true
		var killed := e.take_damage(130.0, e.get_aim_target_pos(), glide_dir * 18.0)
		p.notify_enemy_hit(killed, e.is_minor_enemy())
		p._spawn_dust_burst(e.get_aim_target_pos(), -glide_dir, 8, 0.9)


func notify_kill() -> void:
	if mode == Mode.GLIDE:
		_glide_keep = true
		glide_t = maxf(TAP_SEC, glide_t - 1.5)


func _end_glide() -> void:
	mode = Mode.NONE
	p.velocity.y = clampf(p.velocity.y, -44.0, 21.0)
	p._just_launched = not p.is_on_floor()
	var slot := _glide_slot
	_glide_slot = {}
	if not _glide_keep and not slot.is_empty():
		p.drop_perk_slot(slot)


func throw_orb() -> void:
	orb_live = true
	_orb_t = 0.0
	_orb_stuck = false
	orb_pos = p.camera.global_position
	var wall := _orb_ray(orb_pos, orb_pos + _aim() * 1.05)
	if wall.is_empty():
		orb_pos += _aim() * 0.5
	else:
		orb_pos = (wall["position"] as Vector3) + (wall["normal"] as Vector3) * 0.55
		_orb_stuck = true
	_orb_vel = _aim() * (ORB_SPEED + maxf(0.0, p.velocity.dot(_aim())) * _scale() * 0.5)
	_orb_trail = [_center(), orb_pos]
	if _orb_node == null or not is_instance_valid(_orb_node):
		_orb_node = _build_ball(PlayerController.get_perk_color(PlayerController.PerkType.BLINK_ORB), 0.42, false)
	_orb_node.visible = true
	_orb_node.global_position = orb_pos
	KineticAudio.play_world_3d("cable_creak_01", orb_pos, 0.0, 1.7, 0.05, 22.0, 120.0, KineticAudio.BUS_WORLD)


func _update_orb(delta: float) -> void:
	if not orb_live:
		return
	_orb_t += delta
	if not _orb_stuck:
		var next := orb_pos + _orb_vel * delta
		var hit := _orb_ray(orb_pos, next + _orb_vel.normalized() * 0.5)
		if not hit.is_empty():
			next = (hit["position"] as Vector3) + (hit["normal"] as Vector3) * 0.55
			_orb_stuck = true
		orb_pos = next
		_orb_trail.append(orb_pos)
		if _orb_t >= ORB_SEC:
			_orb_stuck = true
	_orb_node.global_position = orb_pos
	_orb_node.rotate_y(delta * 9.0)
	if (not _held() and _orb_t > 0.05) or _orb_t >= ORB_SEC + ORB_WAIT:
		_blink()


func _orb_ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.collide_with_areas = false
	for k in 6:
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty() or not (hit["collider"] as Node).is_in_group(&"orb_pass"):
			return hit
		q.exclude = q.exclude + [hit["rid"]]
	return {}


func _fits(feet: Vector3) -> bool:
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.7
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0.0, 0.95, 0.0))
	q.collision_mask = 1
	q.exclude = [p.get_rid()]
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _blink() -> void:
	orb_live = false
	_hide(_orb_node)
	var spot := Vector3.INF
	for i in range(_orb_trail.size() - 1, 0, -1):
		for lift: float in [0.9, 0.35, 1.5]:
			var feet := _orb_trail[i] - Vector3(0.0, lift, 0.0)
			if _fits(feet):
				spot = feet
				break
		if spot != Vector3.INF:
			break
	if spot == Vector3.INF:
		p.kinetic_event.emit("NO ROOM THERE", 0.0, 0.35, p.global_position)
		p.give_back_perk(PlayerController.PerkType.BLINK_ORB)
		return
	if p._ridden_rocket != null:
		p._dismount_rocket()
	if mode != Mode.NONE:
		_leave_move()
	var had := maxf(p.velocity.length(), p._recent_horiz_vel.length())
	_free_body()
	var from := _center()
	p.global_position = spot
	var aim := _aim()
	var out := clampf(had, 15.0, p.max_hard_speed)
	var flat := Vector3(aim.x, 0.0, aim.z)
	flat = flat.normalized() if flat.length() > 0.05 else p._look_surf_fwd()
	_launch(flat * out + Vector3(0.0, clampf(aim.y * out * 0.45, 2.0, 10.0), 0.0))
	_count_chain()
	var col := PlayerController.get_perk_color(PlayerController.PerkType.BLINK_ORB)
	p._spawn_tracer(from, _center(), col, 0.34, 0.22)
	p._spawn_fx_ring(from, Vector3.UP, col, 0.3, 2.4)
	p._spawn_fx_ring(_center(), aim, col, 0.3, 2.8)
	hurt_around(_center(), 3.2, 80.0, 14.0)
	p._cam_pitch_kick += 0.04
	KineticAudio.play_world_3d("rail_attach_01", p.global_position, 1.0, 0.8, 0.05, 20.0, 120.0, KineticAudio.BUS_WORLD)
	p._trigger_kinetic_feedback("BLINK", 0.0, 0.8)


func throw_mine(slot: Dictionary) -> bool:
	var eye := p.camera.global_position
	var aim := _aim()
	var seen := _solid_between(eye, eye + aim * MINE_SEE)
	var solid := not seen.is_empty()
	var carry := maxf(0.0, p.velocity.dot(aim)) * _scale()
	var goal := _mine_meet_point(aim)
	var body: Node3D = null
	var foes: Array[Node3D] = []
	foes.append_array(_enemies())
	var prey := _nearest_to_aim(foes, eye, aim, MINE_SEE, 0.09)
	if prey != null:
		goal = prey.call(&"get_aim_target_pos")
	elif solid:
		goal = (seen["position"] as Vector3) + (seen["normal"] as Vector3) * 0.25
		body = seen["collider"] as Node3D
	var from := eye + aim * 0.6 + Vector3(0.0, -0.3, 0.0)
	var node := _build_ball(PlayerController.get_perk_color(PlayerController.PerkType.REPULSION_BLAST), 0.36, true)
	node.global_position = from
	mines.append({"node": node, "pos": from, "goal": goal, "speed": MINE_SPEED + carry, "set": false, "t": 0.0, "body": body, "off": body.to_local(goal) if body != null else goal})
	while mines.size() > MINE_USES:
		_free_mine(mines.pop_front())
	p.weapon_sfx_requested.emit("mortar_fire", -1.0, 1.35, 0.2)
	var uses := int(slot.get("uses", MINE_USES)) - 1
	slot["uses"] = uses
	p.kinetic_event.emit("MINE OUT  -  %d LEFT" % uses if uses > 0 else "LAST MINE", 0.0, 0.4, p.global_position)
	return uses > 0


func _mine_meet_point(aim: Vector3) -> Vector3:
	var t := MINE_AHEAD * _scale()
	var reach := maxf(p.velocity.dot(Vector3(aim.x, 0.0, aim.z).normalized()) * t, 9.0)
	var out := _center() + Vector3(aim.x, aim.y * 0.5, aim.z) * reach
	if not p.is_on_floor() and not p._is_wallrunning and p._active_rail == null and p._ridden_rocket == null:
		out.y += clampf(p.velocity.y * t - 0.5 * p.gravity * t * t, -20.0, 5.0)
	return out


func _nearest_to_aim(list: Array[Node3D], from: Vector3, dir: Vector3, reach: float, cone: float) -> Node3D:
	var best: Node3D = null
	var best_ang := cone
	for e in list:
		var to: Vector3 = (e.call(&"get_aim_target_pos") as Vector3) - from
		var ang := dir.angle_to(to)
		if to.length() < reach and ang < best_ang and _solid_between(from, from + to * 0.96).is_empty():
			best_ang = ang
			best = e
	return best


func _update_mines(delta: float) -> void:
	for i in range(mines.size() - 1, -1, -1):
		var m: Dictionary = mines[i]
		m["t"] = float(m["t"]) + delta
		var pos: Vector3 = m["pos"]
		var boom := false
		if not m["set"]:
			var step := float(m["speed"]) * delta
			var next := pos.move_toward(m["goal"], step)
			for e in _enemies():
				var pt := e.get_aim_target_pos()
				if Geometry3D.get_closest_point_to_segment(pt, pos, next).distance_to(pt) < 1.6:
					next = pt
					boom = true
					break
			pos = next
			if pos.distance_to(m["goal"]) < 0.05:
				m["set"] = true
				KineticAudio.play_world_3d("mech_latch_01", pos, 1.0, 1.3, 0.05, 20.0, 120.0, KineticAudio.BUS_WORLD)
		elif m["body"] != null and is_instance_valid(m["body"]):
			pos = (m["body"] as Node3D).to_global(m["off"])
		m["pos"] = pos
		var node: Node3D = m["node"]
		node.global_position = pos
		node.rotate_y(delta * 7.0)
		node.scale = Vector3.ONE * (1.0 + 0.22 * absf(sin(float(m["t"]) * 9.0)))
		var gap := Geometry3D.get_closest_point_to_segment(pos, p.global_position, p.global_position + Vector3(0.0, 1.7, 0.0)).distance_to(pos)
		var touch: bool = gap < MINE_TOUCH and (m["set"] or float(m["t"]) > 0.12)
		if m["set"] and not boom:
			for e in _enemies():
				if e.get_aim_target_pos().distance_to(pos) < 2.8:
					boom = true
					break
		if touch or boom or float(m["t"]) >= MINE_LIFE:
			mines.remove_at(i)
			_free_mine(m)
			_mine_blast(pos, gap)


func _mine_blast(pos: Vector3, gap: float) -> void:
	KineticAudio.play_world_3d("explosion_3d", pos, 0.0, 1.18, 0.05, 26.0, 200.0, KineticAudio.BUS_WEAPONS)
	p._spawn_fx_ring(pos, Vector3.UP, PlayerController.get_perk_color(PlayerController.PerkType.REPULSION_BLAST), 0.34, 8.0)
	p._spawn_dust_burst(pos, Vector3.UP, 10, 1.2)
	hurt_around(pos, MINE_BLAST, MINE_DAMAGE, 26.0)
	clear_bullets(pos, MINE_BLAST)
	if gap > 5.0:
		return
	if p._ridden_rocket != null:
		return
	if mode != Mode.NONE:
		_leave_move()
	var aim := _aim()
	var had := maxf(p._surf_vel(p.velocity).length(), p._recent_horiz_vel.length())
	_free_body()
	var perfect := gap < 1.5
	var gain := lerpf(MINE_GAIN + (2.0 if perfect else 0.0), 1.0, smoothstep(26.0, 40.0, had))
	var out := maxf(had + gain, 21.0) if had > 4.0 or aim.y > -0.6 else had + 2.0
	var flat := Vector3(aim.x, 0.0, aim.z)
	flat = flat.normalized() if flat.length() > 0.2 else p._look_surf_fwd()
	var up := 13.0 + 8.0 * maxf(aim.y, 0.0)
	if aim.y < -0.6:
		up = 21.0
	_launch(flat * minf(out, p.max_hard_speed) + Vector3(0.0, up, 0.0))
	p._recharge_air_jump()
	_count_chain()
	p._cam_pitch_kick += 0.05
	p._shake_trauma = clampf(p._shake_trauma + 0.42, 0.0, 1.0)
	p._trigger_kinetic_feedback("PERFECT MINE" if perfect else "MINE LAUNCH", out - had, 1.1 if perfect else 0.85)


func _free_mine(m: Dictionary) -> void:
	var n: Variant = m.get("node")
	if n != null and is_instance_valid(n):
		(n as Node).queue_free()


func _build_ball(col: Color, radius: float, spiked: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "PerkBall"
	var body := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = radius
	sph.height = radius * 2.0
	sph.radial_segments = 10
	sph.rings = 5
	body.mesh = sph
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.17, 0.16, 0.15)
	m.roughness = 0.62
	m.metallic = 0.45
	var band := MeshInstance3D.new()
	var band_mesh := TorusMesh.new()
	band_mesh.inner_radius = radius * 0.86
	band_mesh.outer_radius = radius * 1.10
	band_mesh.rings = 14
	band_mesh.ring_segments = 5
	band.mesh = band_mesh
	band.material_override = PerkPickup._paint_material(col)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(band)
	body.material_override = m
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(body)
	if spiked:
		for k in 3:
			var fin := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.86, 0.10, 0.10) if k == 0 else (Vector3(0.10, 0.86, 0.10) if k == 1 else Vector3(0.10, 0.10, 0.86))
			fin.mesh = bm
			fin.material_override = m
			fin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(fin)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.omni_range = 5.0
	lamp.light_energy = 0.8
	root.add_child(lamp)
	p._get_world_parent().add_child(root)
	return root


func mark_bomb(e: KineticEnemy) -> void:
	_bomb = e
	_bomb_pos = e.get_aim_target_pos()
	_bomb_t = 0.0


func _bomb_has_company(at: Vector3) -> bool:
	if _bomb_t < 0.12:
		return false
	for n in p.get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e != _bomb and e.is_alive and e.is_spawned and e.get_aim_target_pos().distance_to(at) < BOMB_FUSE:
			return true
	return false


func _update_bomb(delta: float) -> void:
	if _bomb == null:
		return
	_bomb_t += delta
	var alive := is_instance_valid(_bomb) and _bomb.is_alive
	if alive:
		var now := _bomb.get_aim_target_pos()
		if _bomb_t < 1.0 and (_bomb_t < 0.06 or now.distance_to(_bomb_pos) > 12.0 * delta) and not _bomb_has_company(now):
			_bomb_pos = now
			return
	_bomb = null
	KineticAudio.play_world_3d("explosion_3d", _bomb_pos, 1.0, 1.0, 0.05, 26.0, 200.0, KineticAudio.BUS_WEAPONS)
	p._spawn_fx_ring(_bomb_pos, Vector3.UP, PlayerController.get_perk_color(PlayerController.PerkType.ENCORE), 0.34, 10.0)
	hurt_around(_bomb_pos, 10.0, 190.0, 24.0)


func _leave_move() -> void:
	if mode == Mode.REWIND:
		p.collision_layer = _rw_layer
		_hide(_path_mesh)
	elif mode == Mode.GLIDE:
		_end_glide()
	mode = Mode.NONE


func start_dive() -> void:
	_dive_t = 0.0
	_dive_tapped = false


func process_dive(delta: float) -> bool:
	_dive_t += delta
	if not _held() and _dive_t < TAP_SEC:
		_dive_tapped = true
	var hit := _solid_between(p.global_position + Vector3(0.0, 0.2, 0.0), p.global_position + Vector3(0.0, -60.0, 0.0))
	dive_height = p.global_position.y - (hit["position"] as Vector3).y if not hit.is_empty() else 60.0
	if _held() or _dive_tapped:
		return false
	_swoop()
	return true


func _swoop() -> void:
	var stored := p._great_stomp_stored_speed
	var fall := absf(minf(p.velocity.y, 0.0))
	var near := 1.0 - smoothstep(DIVE_PERFECT, DIVE_READ, dive_height)
	var perfect := dive_height <= DIVE_PERFECT
	var turned := fall * lerpf(0.20, 0.44, near)
	var out_spd := minf(sqrt(stored * stored + turned * turned) + (2.0 if perfect else 0.0), p.max_hard_speed)
	_free_body()
	var dir := p._look_surf_fwd()
	_launch(dir * out_spd + Vector3(0.0, lerpf(6.5, 3.2, near), 0.0))
	p._recharge_air_jump()
	_count_chain()
	p._cam_pitch_kick += 0.07
	p._spawn_dust_burst(p.global_position + Vector3(0.0, -minf(dive_height, 4.0), 0.0), Vector3.UP, 10, 1.1)
	p._trigger_kinetic_feedback("PERFECT SWOOP" if perfect else "SWOOP", out_spd - stored, 1.0 if perfect else 0.7)


func stomp_shock(impact: float) -> void:
	var pos := p.global_position + Vector3(0.0, 0.6, 0.0)
	var direct := false
	for e in _enemies():
		var off := e.get_aim_target_pos() - pos
		if Vector2(off.x, off.z).length() < 3.0 and absf(off.y) < 4.0:
			direct = true
			break
	var hits := hurt_around(pos, 9.0, (55.0 + impact * 1.7), 20.0)
	p._spawn_fx_ring(pos, Vector3.UP, PlayerController.get_perk_color(PlayerController.PerkType.GREAT_STOMP), 0.36, 9.0)
	if hits > 0 and direct:
		p.give_back_perk(PlayerController.PerkType.GREAT_STOMP)
		p.kinetic_event.emit("DIRECT HIT  -  STOMP AGAIN", 0.0, 0.9, pos)


func start_rewind() -> void:
	_free_body()
	mode = Mode.REWIND
	_hold_t = 0.0
	_rw_back = 0.0
	_rw_clock = p._echo_clock
	p._echo_history.append({"t": _rw_clock, "pos": p.global_position, "hp": p.player_hp, "spd": p.velocity.length()})
	_rw_max = _rw_clock - float(p._echo_history[0]["t"])
	_rw_layer = p.collision_layer if p.collision_layer != 0 else 2
	p.collision_layer = 0
	p._spawn_fx_ring(_center(), Vector3.UP, PlayerController.get_perk_color(PlayerController.PerkType.SPATIAL_ECHO), 0.4, 3.0)
	KineticAudio.play_world_3d("cassette_play", p.global_position, 0.0, 0.7, 0.05, 20.0, 110.0, KineticAudio.BUS_WORLD)


func _history_at(t: float) -> Dictionary:
	var h := p._echo_history
	for i in range(h.size() - 1, -1, -1):
		var a: Dictionary = h[i]
		if float(a["t"]) > t:
			continue
		if i == h.size() - 1:
			return a
		var b: Dictionary = h[i + 1]
		var u := clampf((t - float(a["t"])) / maxf(float(b["t"]) - float(a["t"]), 0.001), 0.0, 1.0)
		return {"pos": (a["pos"] as Vector3).lerp(b["pos"], u), "hp": a.get("hp", 0.0), "spd": a.get("spd", 0.0)}
	return h[0]


func _process_rewind(delta: float) -> void:
	_rw_back = minf(_rw_back + delta * REWIND_RATE, _rw_max)
	var at := _history_at(_rw_clock - _rw_back)
	p.global_position = at["pos"]
	p.velocity = Vector3.ZERO
	p._damage_invuln_timer = maxf(p._damage_invuln_timer, 0.2)
	if _rw_back >= _rw_max:
		_hold_t += delta
	if _hold_t >= REWIND_WAIT or (not _held() and _rw_back >= minf(REWIND_LEAST, _rw_max)):
		_finish_rewind(at)


func _finish_rewind(at: Dictionary) -> void:
	mode = Mode.NONE
	p.collision_layer = _rw_layer
	_hide(_path_mesh)
	p.global_position += Vector3(0.0, 0.2, 0.0)
	var dir := p._look_surf_fwd()
	_launch(dir * clampf(float(at.get("spd", 0.0)), 14.0, p.max_hard_speed) + Vector3(0.0, 5.0, 0.0))
	p._recharge_air_jump()
	p._echo_history.clear()
	p.echo_ready = false
	_count_chain()
	var hp_then := float(at.get("hp", 0.0))
	if hp_then > p.player_hp + 1.0:
		p.heal_player(hp_then - p.player_hp, "WOUNDS REWOUND")
	p._damage_invuln_timer = maxf(p._damage_invuln_timer, 0.9)
	clear_bullets(_center(), 7.0)
	p._spawn_parkour_particles(p.global_position + Vector3(0.0, 0.65, 0.0), dir, 0.95)
	p._trigger_kinetic_feedback("TIME REWOUND", 0.0, 1.0)


func _update_echo_path(delta: float) -> void:
	var show := mode == Mode.REWIND
	if not show and p.echo_ready and not p.perks.is_empty():
		var t := int(p.perks[clampi(p.active_perk_index, 0, p.perks.size() - 1)]["type"])
		show = t == PlayerController.PerkType.SPATIAL_ECHO
	if not show or p._echo_history.size() < 3:
		_hide(_path_mesh)
		return
	_path_cd -= delta
	if _path_cd > 0.0 and _path_mesh != null and is_instance_valid(_path_mesh) and _path_mesh.visible:
		return
	_path_cd = 0.05
	if _path_mesh == null or not is_instance_valid(_path_mesh):
		_path_mesh = MeshInstance3D.new()
		_path_mesh.mesh = ImmediateMesh.new()
		var m := _ribbon_material(Color(1, 1, 1, 1))
		m.vertex_color_use_as_albedo = true
		_path_mesh.material_override = m
		_path_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p._get_world_parent().add_child(_path_mesh)
	_path_mesh.visible = true
	_path_mesh.global_transform = Transform3D.IDENTITY
	var im := _path_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	var col := PlayerController.get_perk_color(PlayerController.PerkType.SPATIAL_ECHO)
	var h := p._echo_history
	var drawing := false
	var last_t := float(h[h.size() - 1]["t"])
	for i in range(1, h.size()):
		if i % 2 == 0:
			continue
		var a := (h[i - 1]["pos"] as Vector3) + Vector3(0.0, 0.15, 0.0)
		var b := (h[i]["pos"] as Vector3) + Vector3(0.0, 0.15, 0.0)
		var along := b - a
		if along.length() < 0.05:
			continue
		var side := along.normalized().cross(Vector3.UP)
		side = (side.normalized() if side.length() > 0.05 else Vector3.RIGHT) * 0.16
		var age := clampf((last_t - float(h[i]["t"])) / 2.8, 0.0, 1.0)
		if not drawing:
			im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			drawing = true
		im.surface_set_color(Color(col.r, col.g, col.b, lerpf(0.12, 0.62, age)))
		for v: Vector3 in [a - side, b - side, b + side, a - side, b + side, a + side]:
			im.surface_add_vertex(v)
	if drawing:
		im.surface_end()


func press_encore(slot: Dictionary) -> bool:
	if encore_slot.is_empty() or not is_same(encore_slot, slot):
		encore_slot = slot
		encore_t = 0.0
		_encore_beeped = false
		p.kinetic_event.emit("ENCORE  -  PRESS AGAIN WHEN THE RING CLOSES", 0.0, 0.6, p.global_position)
		return false
	if encore_t < ENCORE_OPEN:
		encore_t = 0.0
		_encore_beeped = false
		p.weapon_sfx_requested.emit("cock_down", -1.5, 1.2, 0.0)
		p.kinetic_event.emit("TOO EARLY", 0.0, 0.4, p.global_position)
		return false
	var perfect := absf(encore_t - ENCORE_BEAT) < 0.07
	encore_slot = {}
	p.encore_guns(slot, ENCORE_PERFECT_SEC if perfect else ENCORE_SEC, perfect)
	return true


func _update_encore(real_dt: float) -> void:
	for slot in p.perks:
		if bool(slot.get("boost", false)):
			slot["boost_left"] = float(slot.get("boost_left", ENCORE_SEC)) - real_dt
			if float(slot["boost_left"]) <= 0.0:
				slot.erase("boost")
				slot.erase("boost_left")
	if encore_slot.is_empty():
		return
	if not p.holds_perk(encore_slot):
		encore_slot = {}
		return
	encore_t += real_dt
	if not _encore_beeped and encore_t >= ENCORE_OPEN:
		_encore_beeped = true
		p.weapon_sfx_requested.emit("cock_up", -1.0, 1.7, 0.0)
	if encore_t > ENCORE_CLOSE:
		encore_t = 0.0
		_encore_beeped = false


func start_placing() -> void:
	placing = true
	place_wall = false
	place_left = PLACE_SEC
	_build_preview()
	_move_preview()
	p.weapon_sfx_requested.emit("weapon_switch", 0.0, 0.7, 0.1)
	p.kinetic_event.emit("CONCRETE CONJURE", 0.0, 0.5, p.global_position)


func update_placing(delta: float) -> void:
	place_left -= delta
	if Input.is_action_just_pressed("use_perk"):
		_move_preview()
		_fire_lock = true
		_place()
		return
	if Input.is_action_just_pressed("activate_perk"):
		place_wall = not place_wall
		place_left = PLACE_SEC
		_build_preview()
		p.weapon_sfx_requested.emit("weapon_switch", 0.0, 1.1 if place_wall else 0.9, 0.1)
	_move_preview()
	if place_left <= 0.0:
		_place()


func _place_size() -> Vector3:
	return PLACE_WALL if place_wall else PLACE_GROUND


func _clear_preview() -> void:
	if _place_root != null and is_instance_valid(_place_root):
		_place_root.queue_free()
	_place_root = null


func _build_preview() -> void:
	_clear_preview()
	_place_root = Node3D.new()
	_place_root.name = "ConjurePreview"
	var s := _place_size()
	var col := PlayerController.get_perk_color(PlayerController.PerkType.CONCRETE_CONJURE).lightened(0.25)
	var fill := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	fill.mesh = bm
	fill.material_override = _ribbon_material(Color(col.r, col.g, col.b, 0.13))
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place_root.add_child(fill)
	var edge := _ribbon_material(Color(col.r, col.g, col.b, 0.95))
	var h := s * 0.5
	var th := 0.12
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			_add_edge(Vector3(0.0, a * h.y, b * h.z), Vector3(s.x + th, th, th), edge)
			_add_edge(Vector3(a * h.x, 0.0, b * h.z), Vector3(th, s.y + th, th), edge)
			_add_edge(Vector3(a * h.x, b * h.y, 0.0), Vector3(th, th, s.z + th), edge)
	p._get_world_parent().add_child(_place_root)


func _add_edge(at: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	_place_root.add_child(mi)


func _fall_over(reach: float, spd: float) -> float:
	if p.is_on_floor() and p.velocity.y < 1.0:
		return 0.0
	var t := reach / maxf(spd, 9.0)
	return clampf(p.velocity.y * t - 0.5 * p.gravity * t * t, -16.0, 2.4)


func _solid_between(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.collide_with_areas = false
	return p.get_world_3d().direct_space_state.intersect_ray(q)


func _place_transform() -> Transform3D:
	var flat := p._surf_vel(p.velocity)
	var spd := flat.length()
	var real := spd * _scale()
	var look := p._look_surf_fwd()
	var nod := p._pitch + 0.045
	var tilt := tan(clampf(signf(nod) * maxf(absf(nod) - 0.095, 0.0), -1.2, 0.9))
	var feet := p.global_position
	if not place_wall:
		var reach := clampf(5.0 + real * 0.22, 5.4, 15.0)
		if not p.is_on_floor() and p.velocity.y > 0.0:
			reach = clampf(spd * (p.velocity.y + 5.0) / p.gravity, reach, 24.0)
		var down := smoothstep(0.45, 1.15, -p._pitch)
		reach = lerpf(reach, 2.4, down)
		var half := _place_size().z * 0.5
		var chest := feet + Vector3(0.0, 1.0, 0.0)
		var face := _solid_between(chest, chest + look * (reach + half))
		if not face.is_empty() and absf((face["normal"] as Vector3).y) < 0.5:
			reach = maxf(1.6, chest.distance_to(face["position"]) - half + 0.4)
		var lift := clampf(tilt * reach * 0.8, -4.0, 3.2) * (1.0 - down)
		var top := feet.y + _fall_over(maxf(reach - half + 0.7, 0.6), spd) + lift - (0.12 if p.is_on_floor() else 0.18)
		if down > 0.5:
			top = minf(top, feet.y - 0.5)
		var c := feet + look * reach
		var under := _solid_between(Vector3(c.x, maxf(feet.y, top) + 2.0, c.z), Vector3(c.x, top - 0.6, c.z))
		if not under.is_empty() and (under["normal"] as Vector3).y > 0.6:
			top = (under["position"] as Vector3).y + 0.3
		return Transform3D(Basis(Vector3.UP, atan2(-look.x, -look.z)), Vector3(c.x, top - 0.34, c.z))
	var path := flat.normalized() if spd > 4.0 else look
	var right := path.cross(Vector3.UP).normalized()
	var ahead := clampf(9.0 + real * 0.30, 9.0, 20.0)
	var off := (look * ahead).dot(right)
	if absf(off) > 0.6:
		_place_side = signf(off)
	off = _place_side * clampf(absf(off), 1.15, 5.5)
	var y := feet.y + _fall_over(maxf(ahead - 6.0, 1.0), spd) * 0.7 + 1.8 + clampf(tilt * ahead * 0.5, -4.0, 5.0)
	var at := feet + path * ahead + right * off
	return Transform3D(Basis(Vector3.UP, atan2(-path.x, -path.z) + deg_to_rad(2.5) * _place_side), Vector3(at.x, y, at.z))


func _move_preview() -> void:
	if _place_root != null and is_instance_valid(_place_root):
		_place_root.global_transform = _place_transform()


func _place() -> void:
	placing = false
	var xf := _place_transform()
	var s := _place_size()
	_clear_preview()
	var body := StaticBody3D.new()
	body.name = "ConjuredWall" if place_wall else "ConjuredConcreteSlab"
	body.collision_layer = 1
	body.collision_mask = 0
	body.transform = xf
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.77, 0.73, 1.0)
	mat.albedo_texture = load("res://assets/textures/megastructure/concrete_floor_worn_001_diff.jpg") as Texture2D
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.3
	mat.roughness = 0.92
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = s
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = s
	col.shape = bs
	body.add_child(col)
	p._get_world_parent().add_child(body)
	mi.scale = Vector3(1.12, 1.12, 1.12)
	body.create_tween().tween_property(mi, ^"scale", Vector3.ONE, 0.14)
	p._conjured_slabs.append({"node": body, "mat": mat, "life": PLACE_LIFE})
	while p._conjured_slabs.size() > PLACE_MAX:
		var old: Dictionary = p._conjured_slabs.pop_front()
		if is_instance_valid(old["node"]):
			(old["node"] as Node3D).queue_free()
	_crush(xf, s)
	p._spawn_parkour_particles(xf.origin + Vector3(0.0, 0.35, 0.0), Vector3.UP, 0.80)
	KineticAudio.play_world_3d("slam_concrete_01", xf.origin, 1.0, 1.15, 0.06, 22.0, 140.0, KineticAudio.BUS_WORLD)
	p._trigger_kinetic_feedback("WALL PLACED" if place_wall else "GROUND PLACED", 0.0, 0.6)


func _crush(xf: Transform3D, size: Vector3) -> void:
	var box := AABB(-size * 0.5, size + Vector3(0.0, 1.4, 0.0)).grow(1.4)
	for e in _enemies():
		var pt := e.get_aim_target_pos()
		var at := xf.affine_inverse() * pt
		if not box.has_point(at):
			continue
		var away := pt - p.global_position
		away.y = 0.0
		var killed := e.take_damage(130.0, pt, away.normalized() * 24.0 + Vector3(0.0, 9.0, 0.0))
		p.notify_enemy_hit(killed, e.is_minor_enemy())
