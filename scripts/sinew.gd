class_name Sinew
extends KineticEnemy


enum Form { SPIDER, MAN, RIVER, WHEEL, HAND, COIL }
enum Act { RISE, STALK, POUNCE, SWEEPS, RUSH, SPOKES, GARDEN, HARPOONS, CRUSH, TORN, FALL }

const J := SinewBody.JOINTS
const KICK := 45.0
const LIFE := 9400.0
const LEGS := 12
const GAP_TOP := 4.0
const WEB_THICK := 0.62
const NAME := "SINEW"
const ART := "res://assets/sprites/sinew/%s.png"
const BREAKS: Array[float] = [0.68, 0.34, 0.0]
const PACES: Array[float] = [1.0, 1.13, 1.27]
const PLANS := [
	[Act.STALK, Act.POUNCE, Act.GARDEN, Act.SWEEPS, Act.HARPOONS, Act.RUSH],
	[Act.CRUSH, Act.SPOKES, Act.POUNCE, Act.HARPOONS, Act.SWEEPS, Act.GARDEN, Act.RUSH, Act.STALK],
	[Act.RUSH, Act.CRUSH, Act.SPOKES, Act.POUNCE, Act.GARDEN, Act.HARPOONS, Act.SWEEPS, Act.STALK],
]
const BEDS := [
	["half", "half", "chase", "wedge", "wedge"],
	["wedge", "wedge", "rings", "floor", "chase"],
	["spiral", "half", "floor", "rings", "wedge", "chase"],
]
const SHARES := {
	Form.SPIDER: [16, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4, 4],
	Form.MAN: [16, 6, 11, 11, 10, 10],
	Form.RIVER: [16, 16, 16, 16],
	Form.WHEEL: [14, 9, 9, 8, 8, 8, 8],
	Form.HAND: [24, 8, 8, 8, 8, 8],
	Form.COIL: [20, 20, 8, 8, 8],
}

@export var hall: float = 26.0
@export var tier: float = 21.0
@export var well: float = 5.0
@export var tier_y: float = 3.0
@export var roof: float = 17.0
@export var gaps: Array[Rect2] = []

static var _arts: Dictionary = {}

var _act: Act = Act.RISE
var _form: Form = Form.COIL
var _phase: int = 0
var _turn: int = 0
var _beat: int = 0
var _beat_t: float = 0.0
var _act_t: float = 0.0
var _morph_t: float = 9.0
var _pace: float = 1.0
var _clock: float = 0.0

var _pos: Vector3 = Vector3.ZERO
var _vel: Vector3 = Vector3.ZERO
var _yaw: float = 0.0
var _core: Vector3 = Vector3.ZERO
var _high: float = 0.0
var _high_goal: float = 3.2
var _air: float = 0.0

var _foot: PackedVector3Array = PackedVector3Array()
var _lift_from: PackedVector3Array = PackedVector3Array()
var _lift_to: PackedVector3Array = PackedVector3Array()
var _step: PackedFloat32Array = PackedFloat32Array()
var _stabs: Array[Dictionary] = []
var _trail: PackedVector3Array = PackedVector3Array()

var _left: int = 0
var _whip: int = -1
var _whip_a: float = 0.0
var _whip_h: float = 0.5
var _whip_out: float = 0.0
var _slam: float = 0.0
var _spin: float = 0.0
var _spin_rate: float = 0.0
var _spread: float = 0.0
var _swap: float = 0.0
var _palm: Vector3 = Vector3.ZERO
var _claw: float = 1.0
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _bed: int = 0
var _bed_t: float = 0.0
var _odd: bool = false
var _chase_t: float = 0.0
var _touch_cd: float = 0.0
var _hurt: float = 0.0
var _hit_frame: int = -1
var _hit_sum: Dictionary = {}
var _hit_done: float = 0.0
var _noise_cd: float = 0.0
var _hidden: bool = false

var _body: SinewBody
var _floor: SinewFloor
var _web: SinewWeb
var _web_open: float = 0.0
var _feelers: SinewFeelers
var _knots: Array[SinewKnot] = []
var _roots: Array[SinewRoot] = []
var _mask: MeshInstance3D
var _mask_mat: ShaderMaterial
var _clots: Array[MeshInstance3D] = []
var _lamp: OmniLight3D
var _hum: AudioStreamPlayer3D
var _song: AudioStreamPlayer
var _lines: Array[PackedVector3Array] = []
var _wides: Array[PackedFloat32Array] = []


static func get_art(key: String) -> Texture2D:
	if not _arts.has(key):
		_arts[key] = load(ART % key)
	return _arts[key]


static func make_sprite(key: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GLOOM_SHADER
	mat.set_shader_parameter(&"tex", get_art(key))
	mat.set_shader_parameter(&"base_light", 0.09)
	return mat


func _apply_archetype_stats() -> void:
	max_hp = LIFE
	hp = LIFE
	_move_speed = 9.0
	_base_color = Color(0.86, 0.20, 0.14)


func _rebuild_visuals() -> void:
	if Engine.is_editor_hint() or _visual_root != null:
		return
	_visual_root = Node3D.new()
	_visual_root.name = "Visuals"
	add_child(_visual_root)
	_prepare.call_deferred()


func _prepare() -> void:
	if is_inside_tree() and _body == null:
		_build()
		_clear_fight()


func _reset_internal_state() -> void:
	super()
	_clear_fight()


func _clear_fight() -> void:
	_drop_roots()
	_stabs.clear()
	_phase = 0
	_turn = 0
	_pace = 1.0
	_hurt = 0.0
	_whip = -1
	_slam = 0.0
	_spread = 0.0
	_spin_rate = 0.0
	_vel = Vector3.ZERO
	_act = Act.RISE
	_beat = 0
	_hidden = true
	for k in _knots:
		k.is_spawned = false
	if _floor != null:
		_floor.clear()
		_floor.visible = false
	if _body != null:
		_body.visible = false
		_body.limp = 0.0
		_web_open = 0.0
		_web.visible = false
		_feelers.forget(_start_pos)
		_body.fray = 0.0
	if _mask != null:
		_mask.visible = false
		_lamp.visible = false
		for c in _clots:
			c.visible = false
	if _hum != null:
		_hum.stop()
	if _song != null:
		_song.stop()


func _build() -> void:
	if _body != null:
		return
	_floor = SinewFloor.new()
	_floor.hall = hall
	_floor.tier = tier
	_floor.well = well
	_floor.tier_y = tier_y
	_floor.gaps = gaps
	add_child(_floor)
	_floor.build()
	_floor.global_transform = Transform3D(Basis.IDENTITY, _start_pos)
	_body = SinewBody.new()
	add_child(_body)
	_body.setup(64, 10)
	_web = SinewWeb.new()
	add_child(_web)
	_web.build(GAP_TOP, roof - 5.4, roof - 0.7)
	_feelers = SinewFeelers.new()
	add_child(_feelers)
	_feelers.build(_start_pos)
	_mask = _make_quad("mask_a", 2.9)
	_mask_mat = _mask.material_override as ShaderMaterial
	_mask_mat.set_shader_parameter(&"base_light", 0.24)
	for i in 6:
		_clots.append(_make_quad("clot_%s" % ["a", "b", "c"][i % 3], 1.5))
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.24, 0.14)
	_lamp.omni_range = 15.0
	_lamp.shadow_enabled = false
	_lamp.top_level = true
	add_child(_lamp)
	for i in 5:
		var k := SinewKnot.new()
		k.boss = self
		k.share = 1.0 if i == 0 else 0.7
		add_child(k)
		_knots.append(k)
	_foot.resize(LEGS)
	_lift_from.resize(LEGS)
	_lift_to.resize(LEGS)
	_step.resize(LEGS)
	_trail.resize(28)
	_song = AudioStreamPlayer.new()
	_song.stream = KineticAudio.get_loop("res://assets/audio/bunker/sinew_song.wav")
	_song.bus = KineticAudio.BUS_AMBIENCE
	add_child(_song)


func _make_quad(key: String, size: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	var art := get_art(key)
	quad.size = Vector2(size * float(art.get_width()) / float(art.get_height()), size)
	mi.mesh = quad
	mi.material_override = make_sprite(key)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	return mi


func trigger_spawn_effect(_delay_sec: float = 0.0) -> void:
	_build()
	_clear_fight()
	is_alive = true
	is_spawned = true
	hp = max_hp
	collision_layer = 0
	_pos = _start_pos
	_core = _start_pos - Vector3(0.0, 9.0, 0.0)
	_palm = _core
	_trail.fill(_core)
	_foot.fill(_core)
	_step.fill(1.0)
	_yaw = PI if _player == null else _bear(_player.global_position)
	_body.gather(_core)
	_body.floor_y = _start_pos.y - 14.0
	_body.visible = true
	_floor.visible = true
	_mask.visible = true
	_lamp.visible = true
	_hidden = false
	_form = Form.COIL
	_share_out()
	if _hum == null:
		_hum = KineticAudio.attach_loop_3d(self, "sinew_loop", -12.0, 12.0, 90.0)
	else:
		_hum.play()
	if _song.stream != null:
		_song.volume_db = -14.0
		_song.pitch_scale = 1.0
		_song.play()
	_begin(Act.RISE)


func is_minor_enemy() -> bool:
	return false


func wants_marker() -> bool:
	return false


func get_aim_target_pos() -> Vector3:
	return _core


func get_bulk() -> float:
	return 5.0


func can_be_towed() -> bool:
	return false


func holds_ground() -> bool:
	return true


func is_walker() -> bool:
	return false


func is_shielded() -> bool:
	return false


func set_shielded_by(_pylon: KineticEnemy) -> void:
	pass


func stow() -> void:
	pass


func unstow(_delay_sec: float = 0.0) -> void:
	pass


func relocate(_spot: Vector3, _delay_sec: float) -> void:
	pass


func drown() -> void:
	pass


func drag_by(_way_step: Vector3) -> void:
	pass


func shove(_push: Vector3, _top: float = 34.0, _moves_shielded: bool = false) -> void:
	pass


func kick_away(throw: Vector3, _force: float) -> void:
	take_part(0, KICK, _core, throw * 0.4)


func take_damage(amount: float, hit_pos: Vector3, knockback: Vector3 = Vector3.ZERO, _heft: float = 1.0) -> bool:
	return take_part(0, amount, hit_pos, knockback)


func take_part(id: int, amount: float, hit_pos: Vector3, knockback: Vector3) -> bool:
	if not is_alive or not is_spawned or _act == Act.RISE or _act == Act.TORN or _hidden:
		return false
	var frame := Engine.get_physics_frames()
	var dealt := amount
	if amount >= 26.0:
		if frame - _hit_frame > 14:
			_hit_frame = frame
			_hit_sum.clear()
			_hit_done = 0.0
		_hit_sum[id] = float(_hit_sum.get(id, 0.0)) + amount
		var top := 0.0
		for v: float in _hit_sum.values():
			top = maxf(top, v)
		dealt = top - _hit_done
		_hit_done = top
	if dealt <= 0.0:
		return false
	hp -= dealt
	_hurt = clampf(_hurt + 0.25 + dealt / 160.0, 0.0, 1.0)
	_body.jolt(hit_pos, knockback.limit_length(26.0) * 0.55, 2.6)
	if amount >= 26.0 or randf() < 0.3:
		GoreFx.of(self).burst(hit_pos, knockback if knockback.length_squared() > 0.1 else Vector3.UP, clampf(0.25 + dealt / 260.0, 0.25, 0.9))
	if _noise_cd <= 0.0:
		_noise_cd = 0.11
		KineticAudio.play_world_3d("sinew_hit_0%d" % (randi() % 3 + 1), hit_pos, -6.0 + minf(dealt * 0.02, 4.0), 1.0, 0.12, 22.0, 140.0, KineticAudio.BUS_WORLD)
	var line := max_hp * BREAKS[_phase]
	if hp > line:
		return false
	if _phase < 2:
		hp = line
		_phase += 1
		_turn = 0
		_begin(Act.TORN)
		return false
	hp = 0.0
	_die(hit_pos, knockback)
	return true


func _die(_hit_pos: Vector3, _knockback: Vector3) -> void:
	if not is_alive:
		return
	is_alive = false
	_state = AIState.DEAD
	_begin(Act.FALL)
	for k in _knots:
		k.is_spawned = false
	if not arena_id.is_empty():
		get_tree().call_group(&"arena_barriers", &"check_arena_cleared", arena_id)


func _drop_roots() -> void:
	for r in _roots:
		if is_instance_valid(r):
			r.queue_free()
	_roots.clear()


func _bear(at: Vector3) -> float:
	return atan2(at.x - _pos.x, at.z - _pos.z)


static func _way_of(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, _start_pos.y, p.z)


func _keep(p: Vector3, inner: float, outer: float) -> Vector3:
	var off := p - _start_pos
	off.y = 0.0
	var r := SinewFloor.oct(off)
	if r < 0.01:
		off = Vector3(0.0, 0.0, maxf(inner, 0.01))
	elif r < inner:
		off *= inner / r
	elif r > outer:
		off *= outer / r
	return _start_pos + off


func _hero(ahead: float = 0.0) -> Vector3:
	var v := _player.velocity
	return _player.global_position + Vector3(v.x, 0.0, v.z).limit_length(24.0) * ahead


func _gap_to(p: Vector3) -> float:
	return Vector2(p.x - _pos.x, p.z - _pos.z).length()


func _feet() -> Vector3:
	return _player.global_position + Vector3(0.0, 0.12, 0.0)


func _head() -> Vector3:
	return _player.global_position + Vector3(0.0, 0.80 if _player._is_sliding else 1.68, 0.0)


func _hit(amount: float, from: Vector3, push: float) -> void:
	_player.take_damage(amount, from, push, NAME)


func _is_near(line: PackedVector3Array, from: int, radius: float) -> bool:
	var a := _feet()
	var b := _head()
	for k in range(from, line.size() - 1):
		var pair := Geometry3D.get_closest_points_between_segments(a, b, line[k], line[k + 1])
		if pair[0].distance_to(pair[1]) < radius:
			return true
	return false


func _shake(at: Vector3, amount: float) -> void:
	var far := _player.global_position.distance_to(at)
	_player._shake_trauma = clampf(_player._shake_trauma + amount * clampf(1.0 - far / 34.0, 0.0, 1.0), 0.0, 1.0)


func _say(key: String, at: Vector3, vol: float, pitch: float = 1.0, jitter: float = 0.05) -> void:
	KineticAudio.play_world_3d(key, at, vol, pitch, jitter, 30.0, 190.0, KineticAudio.BUS_WORLD)


func _begin(which: Act) -> void:
	_act = which
	_beat = 0
	_beat_t = 0.0
	_act_t = 0.0
	_whip = -1
	_slam = 0.0
	_air = 0.0
	_stabs.clear()
	if which == Act.TORN or which == Act.FALL:
		_floor.wither()
		for r in _roots:
			r.snap(false)


func _next_act() -> void:
	var plan: Array = PLANS[_phase]
	var which: Act = plan[_turn % plan.size()]
	_turn += 1
	_begin(which)


func _go(beat: int) -> void:
	_beat = beat
	_beat_t = 0.0


func _morph(to: Form) -> void:
	if _form == to:
		return
	_form = to
	_morph_t = 0.0
	if to == Form.SPIDER:
		for i in LEGS:
			_foot[i] = _plant(_leg_home(i))
			_step[i] = 1.0
	elif to == Form.MAN:
		for i in 2:
			_foot[i] = _plant(_man_home(i))
			_step[i] = 1.0
	elif to == Form.RIVER:
		_trail.fill(_core)
	_share_out()
	_say("sinew_morph_0%d" % (randi() % 3 + 1), _core, -5.0, 1.0, 0.08)


func _share_out() -> void:
	_pose()
	_body.set_limbs(_lines, _wides, PackedInt32Array(SHARES[_form]))


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _body == null:
		return
	if not is_spawned or (_hidden and not is_alive):
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_clock += delta
	_act_t += delta
	_beat_t += delta
	_morph_t += delta
	_touch_cd = maxf(0.0, _touch_cd - delta)
	_noise_cd = maxf(0.0, _noise_cd - delta)
	_pace = PACES[_phase]
	_floor.advance(delta)
	for i in range(_roots.size() - 1, -1, -1):
		_roots[i].tick(delta, _player)
		if _roots[i].is_done():
			_roots[i].queue_free()
			_roots.remove_at(i)
	if not _player.is_dead or not is_alive or _act == Act.RISE:
		match _act:
			Act.RISE:
				_do_rise(delta)
			Act.STALK:
				_do_stalk(delta)
			Act.POUNCE:
				_do_pounce(delta)
			Act.SWEEPS:
				_do_sweeps(delta)
			Act.RUSH:
				_do_rush(delta)
			Act.SPOKES:
				_do_spokes(delta)
			Act.GARDEN:
				_do_garden(delta)
			Act.HARPOONS:
				_do_harpoons(delta)
			Act.CRUSH:
				_do_crush(delta)
			Act.TORN:
				_do_torn(delta)
			Act.FALL:
				_do_fall(delta)
	_settle(delta)
	if is_alive and not _player.is_dead:
		_harm()


func _settle(delta: float) -> void:
	_high += (_high_goal - _high) * minf(1.0, delta * 7.0)
	match _form:
		Form.SPIDER:
			_core = _pos + Vector3(0.0, _high + _air + 0.18 * sin(_clock * 3.4), 0.0)
			_stride(LEGS, delta, 1.9, 0.17 / _pace, 1.5, 5)
		Form.MAN:
			_core = _pos + Vector3(0.0, _high + 2.2, 0.0) + _way_of(_yaw) * 0.5
			_stride(2, delta, 1.5, 0.30 / _pace, 0.8, 1)
		Form.RIVER:
			_core = _pos + Vector3(0.0, 0.75 + _air + 0.25 * sin(_clock * 7.0), 0.0)
			_run_trail()
		Form.WHEEL:
			_core = _start_pos + Vector3(0.0, 5.2 * smoothstep(0.0, 0.7, _spread) - 3.0 * (1.0 - _spread), 0.0)
		Form.HAND:
			_core = _palm + Vector3(0.0, 0.5, 0.0)
		Form.COIL:
			_core = _start_pos + Vector3(sin(_clock * 0.9) * 0.9, -8.0 + (7.6 + 8.0) * _spread, cos(_clock * 0.7) * 0.9)
	_place_knots()


func _place_knots() -> void:
	var list: Array[Vector3] = [_core]
	if _lines.size() > 1:
		match _form:
			Form.SPIDER:
				for i: int in [0, 3, 6, 9]:
					list.append(_lines[i + 1][3])
			Form.MAN:
				list.append_array([_lines[1][7], _pos + Vector3(0.0, _high, 0.0), _lines[2][5], _lines[3][5]])
			Form.RIVER:
				list.append_array([_trail[6], _trail[12], _trail[18]])
			Form.WHEEL:
				list.append(_start_pos + Vector3(0.0, 2.4 * _spread, 0.0))
			Form.HAND:
				list.append_array([_lines[0][5], _lines[0][4]])
			Form.COIL:
				list.append_array([_lines[0][5], _lines[0][4]])
	global_position = _core
	for i in _knots.size():
		var on := is_alive and not _hidden and i < list.size() and _act != Act.TORN and _act != Act.RISE
		on = on and list[i].y > _start_pos.y - 0.4
		_knots[i].is_spawned = on
		if on:
			_knots[i].global_position = list[i]


func _run_trail() -> void:
	var head := _pos + Vector3(0.0, _air, 0.0)
	var last := _trail[0]
	var gap := head.distance_to(last)
	if gap > 6.0:
		_trail.fill(last)
	var guard := 0
	while gap > 0.5 and guard < 14:
		guard += 1
		last = last + (head - last) / gap * 0.5
		for i in range(_trail.size() - 1, 0, -1):
			_trail[i] = _trail[i - 1]
		_trail[0] = last
		gap = head.distance_to(last)


func _plant(p: Vector3) -> Vector3:
	var off := p - _start_pos
	var r := SinewFloor.oct(off)
	if r < well + 0.5:
		var out := _keep(p, well + 0.5, hall)
		return out
	if r > tier + 0.3:
		var up := _keep(p, well, hall - 0.8)
		up.y = _start_pos.y + tier_y
		return up
	if r > tier - 0.6:
		return _keep(p, well, tier - 0.6)
	return _flat(p)


func _leg_way(i: int) -> Vector3:
	return _way_of(_yaw + (float(i) + 0.5) * TAU / float(LEGS))


func _leg_home(i: int) -> Vector3:
	return _pos + _leg_way(i) * (4.6 + 0.7 * float(i % 2)) + _vel * 0.16


func _man_home(i: int) -> Vector3:
	var side := 1.0 if i == 0 else -1.0
	return _pos + Vector3(cos(_yaw), 0.0, -sin(_yaw)) * side * 1.15 + _vel * 0.18


func _stride(count: int, delta: float, far: float, sec: float, lift: float, most: int) -> void:
	var moving := 0
	for i in count:
		if _step[i] < 1.0:
			moving += 1
	for i in count:
		if _stabs.any(func(s: Dictionary) -> bool: return int(s["leg"]) == i):
			continue
		if _air > 0.25 and _form == Form.SPIDER:
			_foot[i] = _core + _leg_way(i) * 2.6 + Vector3(0.0, -1.6 + 0.5 * sin(_clock * 20.0 + float(i) * 2.0), 0.0)
			_step[i] = 1.0
			continue
		if _step[i] < 1.0:
			_step[i] = minf(1.0, _step[i] + delta / sec)
			var k := smoothstep(0.0, 1.0, _step[i])
			_foot[i] = _lift_from[i].lerp(_lift_to[i], k) + Vector3(0.0, sin(PI * k) * lift, 0.0)
			if _step[i] >= 1.0 and _noise_cd <= 0.0:
				_noise_cd = 0.07
				KineticAudio.play_world_3d("sinew_step_0%d" % (randi() % 3 + 1), _foot[i], -14.0 if count > 2 else -7.0, 1.0 if count > 2 else 0.8, 0.12, 18.0, 90.0, KineticAudio.BUS_WORLD)
			continue
		var home := _plant(_leg_home(i) if count > 2 else _man_home(i))
		var near := _step[(i + 1) % count] < 1.0 or _step[(i + count - 1) % count] < 1.0
		if moving < most and not near and _foot[i].distance_to(home) > far:
			_lift_from[i] = _foot[i]
			_lift_to[i] = home
			_step[i] = 0.0
			moving += 1


func _flow_to(goal: Vector3, delta: float, fast: float = 27.0) -> bool:
	_morph(Form.RIVER)
	var off := _flat(goal) - _pos
	var gap := off.length()
	if gap < 0.9:
		_vel = Vector3.ZERO
		return true
	var side := Vector3(-off.z, 0.0, off.x) / gap * sin(_clock * 6.5) * minf(gap * 0.12, 0.8)
	_vel = (off / gap + side * 0.35) * minf(fast * _pace, maxf(gap * 6.0, 9.0))
	_pos += _vel * delta
	return false


func _shock(at: Vector3, far: float, speed: float) -> void:
	var from := at - _start_pos
	_floor.sow(func(p: Vector3) -> float:
		var d := Vector2(p.x - from.x, p.z - from.z).length()
		return d / speed if d < far and p.y < 0.5 else -1.0, 0.13, 0.20, false)


func _crack(from: Vector3, way: Vector3, far: float, warn: float, hold: float) -> void:
	var a := from - _start_pos
	_floor.sow(func(p: Vector3) -> float:
		var off := Vector3(p.x - a.x, 0.0, p.z - a.z)
		var along := off.dot(way)
		if p.y > 0.5 or along < 0.0 or along > far or (off - way * along).length() > 1.25:
			return -1.0
		return along / 30.0, warn, hold)


func _throw_root(spot: Vector3, late: float) -> void:
	var r := SinewRoot.new()
	r.boss = self
	add_child(r)
	_roots.append(r)
	r.aim_sec = (0.85 + late) / _pace
	r.damage = 12.0
	r.throw_at(_core, spot, Vector3.UP)


func _root_spot(i: int) -> Vector3:
	var out := _hero(0.2) - _start_pos
	out.y = 0.0
	var way := out.normalized() if out.length() > 1.0 else Vector3.BACK
	var turn: float = [0.75, -0.75, 0.0, 2.4][i % 4]
	var spot := _hero(0.2) + way.rotated(Vector3.UP, turn) * (-7.0 if i % 4 == 2 else 7.0)
	return _flat(_keep(spot, well + 2.2, tier - 2.0))


func _do_rise(delta: float) -> void:
	match _beat:
		0:
			_spread = 0.0
			_body.stiff = 0.7
			if _act_t > 0.4:
				_floor.sow(func(p: Vector3) -> float:
					var d := SinewFloor.oct(p)
					return (d - well) / 7.0 if d < 15.0 and p.y < 0.5 else -1.0, 1.7, 0.0)
				_say("sinew_wake", _start_pos, -2.0, 1.0, 0.0)
				_go(1)
		1:
			if _beat_t > 1.3:
				_palm = _start_pos + Vector3(0.0, -3.0, 0.0)
				_morph(Form.HAND)
				_go(2)
		2:
			var side := _way_of(_yaw)
			var k := smoothstep(0.0, 0.9, _beat_t)
			var down := smoothstep(1.05, 1.22, _beat_t)
			_palm = _start_pos + side * lerpf(1.0, 7.6, k) + Vector3(0.0, lerpf(-3.0, 6.5, k) - down * 6.1, 0.0)
			_claw = 1.0 - down
			if down >= 1.0 and _beat_t - delta < 1.23:
				_say("sinew_slam", _palm, -2.0)
				_shake(_palm, 0.5)
			if _beat_t > 1.75:
				_pos = _start_pos + side * 5.0
				_high = 0.4
				_high_goal = 3.4
				_morph(Form.SPIDER)
				_go(3)
		3:
			_pos = _pos.move_toward(_start_pos + _way_of(_yaw) * 8.5, delta * 4.0)
			_mask_mat.set_shader_parameter(&"tex", get_art("mask_b" if _beat_t > 0.55 else "mask_a"))
			if _beat_t > 0.55 and _beat_t - delta <= 0.55:
				_say("sinew_scream", _core, 0.0, 1.0, 0.0)
				_shake(_core, 0.7)
			if _beat_t > 1.9:
				_mask_mat.set_shader_parameter(&"tex", get_art("mask_a"))
				_next_act()


func _creep(delta: float, want: float, fast: float) -> void:
	var goal := _keep(_hero(), 0.0, 17.5)
	var off := _flat(goal) - _pos
	var gap := off.length()
	var dir := off / maxf(gap, 0.01)
	var push := clampf((gap - want) * 1.6, -1.0, 1.0)
	_vel = _vel.move_toward(dir * push * fast, delta * 36.0)
	_pos = _keep(_pos + _vel * delta, 0.0, 17.5)
	_yaw = rotate_toward(_yaw, _bear(_player.global_position), delta * 2.6)


func _stab(delta: float, wind: float) -> void:
	for i in range(_stabs.size() - 1, -1, -1):
		var s := _stabs[i]
		var leg := int(s["leg"])
		s["t"] = float(s["t"]) + delta
		var t := float(s["t"])
		if t < wind:
			var cut: bool = s.get("cut", false)
			if t < wind - (0.34 if cut else 0.14):
				var aim := _hero(0.46 if cut else 0.04)
				var to := aim - _core
				to.y = 0.0
				s["at"] = _plant(_flat(_core + to.limit_length(9.0)))
				if aim.y - _start_pos.y > tier_y - 0.6 and SinewFloor.oct(aim - _start_pos) > tier - 2.0:
					s["at"] = Vector3(aim.x, _start_pos.y + tier_y, aim.z) if to.length() < 10.0 else s["at"]
			var k := smoothstep(0.0, 1.0, t / wind)
			var high: Vector3 = (s["at"] as Vector3).lerp(_core, 0.35) + Vector3(0.0, 4.6, 0.0)
			_foot[leg] = (s["from"] as Vector3).lerp(high, k)
			s["high"] = _foot[leg]
		elif t < wind + 0.09:
			_foot[leg] = (s["high"] as Vector3).lerp(s["at"], (t - wind) / 0.09)
		else:
			if not s.has("done"):
				s["done"] = true
				_foot[leg] = s["at"]
				var at: Vector3 = s["at"]
				var me := _player.global_position
				if Vector2(me.x - at.x, me.z - at.z).length() < 1.25 and absf(me.y - at.y) < 2.2:
					_hit(20.0, at + Vector3(0.0, 2.0, 0.0), 8.0)
				_say("sinew_stab_0%d" % (randi() % 3 + 1), at, -4.0)
				_shake(at, 0.32)
				GoreFx.of(self).burst(at + Vector3(0.0, 0.3, 0.0), Vector3.UP, 0.3)
				_player._spawn_dust_burst(at, Vector3.UP, 8, 0.9)
			if t > wind + 0.32:
				_step[leg] = 1.0
				_stabs.remove_at(i)


func _pick_leg(skip: int) -> int:
	var best := 0
	var score := INF
	for i in LEGS:
		if i == skip or _stabs.any(func(s: Dictionary) -> bool: return int(s["leg"]) == i):
			continue
		var d := _foot[i].distance_to(_player.global_position)
		if d < score:
			score = d
			best = i
	return best


func _do_stalk(delta: float) -> void:
	var wind := 0.42 / _pace
	match _beat:
		0:
			var side := (_pos - _flat(_hero())).normalized() if _gap_to(_hero()) > 1.0 else Vector3.BACK
			var spot := _keep(_hero() + side * 8.0, well + 2.0, 17.0)
			if _form == Form.SPIDER and _gap_to(_hero()) < 15.0:
				_go(1)
			elif _flow_to(spot, delta):
				_yaw = _bear(_hero())
				_high = 0.6
				_high_goal = 3.3
				_morph(Form.SPIDER)
				_go(1)
			_left = [6, 8, 11][_phase]
		1:
			_creep(delta, 5.2, 8.6 * _pace)
			_stab(delta, wind)
			if _beat_t > 0.62 / _pace and _morph_t > 0.5:
				_beat_t = 0.0
				if _left > 0:
					var leg := _pick_leg(-1)
					_stabs.append({"leg": leg, "t": 0.0, "from": _foot[leg], "at": _hero()})
					if _phase > 0 and _left % 3 == 0:
						var other := _pick_leg(leg)
						_stabs.append({"leg": other, "t": -0.22, "from": _foot[other], "at": _hero(), "cut": true})
					_left -= 1
				elif _stabs.is_empty():
					_next_act()


func _do_pounce(delta: float) -> void:
	match _beat:
		0:
			if _form != Form.SPIDER:
				if _flow_to(_keep(_hero() + (_pos - _flat(_hero())).normalized() * 9.0, well + 2.0, 17.0), delta):
					_yaw = _bear(_hero())
					_high = 0.6
					_morph(Form.SPIDER)
				return
			_left = [2, 3, 4][_phase]
			_go(1)
		1:
			_high_goal = 1.35
			_vel = Vector3.ZERO
			_yaw = rotate_toward(_yaw, _bear(_hero()), delta * 6.0)
			if _beat_t < 0.05:
				_say("sinew_draw", _core, -4.0, 1.25)
			if _beat_t > 0.62 / _pace:
				_from = _pos
				_to = _keep(_hero(0.5), 0.0, 17.0)
				if SinewFloor.oct(_to - _start_pos) < well + 1.5:
					_to = _keep(_to, well + 1.5, 17.0)
				var spot := _to - _start_pos
				_floor.sow(func(p: Vector3) -> float: return 0.0 if Vector2(p.x - spot.x, p.z - spot.z).length() < 3.2 and p.y < 0.5 else -1.0, 0.66, 0.16, false)
				_say("sinew_leap", _core, -2.0)
				_go(2)
		2:
			var k := clampf(_beat_t / 0.68, 0.0, 1.0)
			_pos = _from.lerp(_to, k)
			_air = maxf(sin(k * PI) * 7.5, 0.001)
			_high_goal = 2.0
			if k >= 1.0:
				_air = 0.0
				_high = 1.1
				_high_goal = 2.4
				for i in LEGS:
					_foot[i] = _plant(_leg_home(i))
				_say("sinew_slam", _pos, 0.0)
				_shake(_pos, 0.8)
				_player._spawn_dust_burst(_pos, Vector3.UP, 16, 1.6)
				_body.jolt(_core, Vector3.UP * 9.0, 5.0)
				if _player.global_position.distance_to(_pos) < 3.4:
					_hit(31.0, _core, 15.0)
				_shock(_pos, 30.0, 15.0)
				_left -= 1
				_go(3)
		3:
			if _beat_t > (0.85 if _left > 0 else 1.1) / _pace:
				_high_goal = 3.3
				if _left > 0:
					_go(1)
				else:
					_next_act()


func _whip_line() -> PackedVector3Array:
	var chest := _pos + Vector3(0.0, _high + 2.6, 0.0)
	var a := _yaw + _whip_a
	var d := _way_of(a)
	var far := lerpf(4.0, 10.5, _whip_out)
	var y := _start_pos.y + _whip_h
	var pts := PackedVector3Array([chest + d * 0.9, _pos * Vector3(1, 0, 1) + d * 2.4 + Vector3(0.0, y + 1.5, 0.0), _pos * Vector3(1, 0, 1) + d * 4.0 + Vector3(0.0, y + 0.1, 0.0)])
	for k in 5:
		pts.append(_pos * Vector3(1, 0, 1) + d * lerpf(5.0, maxf(far, 5.5), float(k) / 4.0) + Vector3(0.0, y, 0.0))
	return pts


func _do_sweeps(delta: float) -> void:
	match _beat:
		0:
			var in_way := (_start_pos - _flat(_hero())).normalized()
			if _flow_to(_keep(_hero() + in_way * 7.0, well + 2.0, 16.5), delta):
				_yaw = _bear(_hero())
				_high = 0.3
				_high_goal = 3.5
				_morph(Form.MAN)
				_left = [3, 4, 6][_phase]
				_odd = false
				_go(1)
		1:
			_creep(delta, 6.0, 5.5 * _pace)
			if _beat_t > 0.75 / _pace:
				_whip = 0 if _left % 2 == 0 else 1
				_whip_h = 0.45 if not _odd else 1.62
				if _phase == 2 and _left == 2:
					_whip_h = 0.45
				_say("sinew_draw", _core, -3.0, 1.0 if not _odd else 1.45)
				_go(2)
		2:
			_creep(delta, 6.0, 5.5 * _pace)
			var k := clampf(_beat_t / (0.56 / _pace), 0.0, 1.0)
			_whip_a = (2.25 if _whip == 0 else -2.25) * smoothstep(0.0, 0.6, k)
			_whip_out = 0.35 + 0.65 * k
			if k >= 1.0:
				_say("sinew_whip", _core, -1.0, 1.0 if not _odd else 1.2)
				_go(3)
		3:
			var sec := [0.60, 0.52, 0.44][_phase] as float
			var k := clampf(_beat_t / sec, 0.0, 1.0)
			_whip_a = lerpf(2.25, -2.25, k * k * (3.0 - 2.0 * k)) * (1.0 if _whip == 0 else -1.0)
			_whip_out = 1.0
			if _is_near(_whip_line(), 2, 0.46):
				_hit(23.0, _core, 9.0)
			if k >= 1.0:
				_whip = -1
				_odd = not _odd
				_left -= 1
				_go(4 if _left <= 0 else 5)
		4:
			_vel = Vector3.ZERO
			_yaw = rotate_toward(_yaw, _bear(_hero()), delta * 3.0)
			var up := 0.72 / _pace
			if _beat_t < up:
				_slam = -smoothstep(0.0, up * 0.8, _beat_t)
				if _beat_t < delta * 1.5:
					_say("sinew_draw", _core, -2.0, 0.85)
			else:
				_slam = clampf((_beat_t - up) / 0.12, 0.0, 1.0) * 2.0 - 1.0
				if _slam >= 1.0:
					var at := _pos + _way_of(_yaw) * 5.6
					_say("sinew_slam", at, 0.0)
					_shake(at, 0.8)
					if Vector2(_player.global_position.x - at.x, _player.global_position.z - at.z).length() < 2.6 and _player.global_position.y - _start_pos.y < 3.4:
						_hit(33.0, _core, 14.0)
					for i: int in [[0], [-1, 0, 1], [-2, -1, 0, 1, 2]][_phase]:
						_crack(at, _way_of(_yaw + float(i) * 0.42), 32.0, 0.30, 0.9)
					_go(6)
		5:
			_creep(delta, 6.0, 5.5 * _pace)
			if _beat_t > 0.14:
				_whip = 0 if _left % 2 == 0 else 1
				_whip_h = 0.45 if not _odd else 1.62
				_say("sinew_draw", _core, -3.0, 1.0 if not _odd else 1.45)
				_go(2)
		6:
			if _beat_t > 0.95 / _pace:
				_slam = 0.0
				_next_act()


func _do_rush(delta: float) -> void:
	match _beat:
		0:
			var out := _pos - _start_pos
			out.y = 0.0
			var way := out.normalized() if out.length() > 0.5 else Vector3.BACK
			if _flow_to(_start_pos + way * 17.5, delta):
				_left = [3, 4, 6][_phase]
				_go(1)
		1:
			_morph(Form.RIVER)
			var dir := (_flat(_hero(0.45)) - _pos)
			dir = dir.normalized() if dir.length() > 0.5 else -(_pos - _start_pos).normalized()
			_from = _pos
			_to = _pos
			for i in 90:
				var p := _pos + dir * float(i) * 0.5
				if i > 8 and SinewFloor.oct(p - _start_pos) > 18.5:
					break
				_to = p
			var a := _from - _start_pos
			var b := _to - _start_pos
			var warn := 0.72 / _pace
			_floor.sow(func(p: Vector3) -> float:
				if p.y > 0.5:
					return -1.0
				var q := Geometry3D.get_closest_point_to_segment(Vector3(p.x, 0.0, p.z), Vector3(a.x, 0.0, a.z), Vector3(b.x, 0.0, b.z))
				if Vector2(p.x - q.x, p.z - q.z).length() > 1.5:
					return -1.0
				return Vector2(q.x - a.x, q.z - a.z).length() / 38.0, warn + 0.10, 1.9)
			_say("sinew_draw", _pos, -3.0, 1.1)
			_go(2)
		2:
			_vel = Vector3.ZERO
			if _beat_t > 0.72 / _pace:
				_say("sinew_rush", _pos, -1.0)
				_go(3)
		3:
			_vel = (_to - _from).normalized() * 38.0
			_pos = _pos.move_toward(_to, 38.0 * delta)
			_air = 0.35 + 0.35 * sin(_clock * 11.0)
			if _pos.distance_to(_to) < 0.05:
				_air = 0.0
				_vel = Vector3.ZERO
				_left -= 1
				_go(4)
		4:
			if _beat_t > 0.16:
				if _left > 0:
					_go(1)
				else:
					_next_act()


func _spoke_line(i: int) -> PackedVector3Array:
	var a := _spin + TAU * float(i) / 6.0
	var low := i % 2 == 0
	var h := lerpf(0.42 if low else 1.62, 1.62 if low else 0.42, _swap)
	if _phase == 0:
		h = 0.42
	var pts := PackedVector3Array()
	var far := lerpf(2.0, 20.2, smoothstep(0.35, 1.0, _spread))
	for k in J:
		var f := float(k) / float(J - 1)
		var r := lerpf(1.0, far, f)
		var bow := _spin_rate * 0.10 * f * f
		var rise := lerpf(2.4 * _spread, h, smoothstep(0.0, 0.26, f))
		pts.append(_start_pos + _way_of(a - bow) * r + Vector3(0.0, rise, 0.0))
	return pts


func _web_low(i: int) -> float:
	if _phase == 0:
		return GAP_TOP
	var low := i % 2 == 0
	return lerpf(GAP_TOP if low else 1.62, 1.62 if low else GAP_TOP, _swap)


func _is_in_web(i: int) -> bool:
	var off := _player.global_position - _start_pos
	var r := Vector2(off.x, off.z).length()
	if r < 1.2 or r > SinewWeb.REACH + 0.4 or off.y + (0.88 if _player._is_sliding else 1.80) < _web_low(i):
		return false
	var f := clampf((r - 1.0) / 19.2, 0.0, 1.3)
	var a := _spin + TAU * float(i) / 6.0 - _spin_rate * 0.10 * f * f
	return absf(wrapf(atan2(off.x, off.z) - a, -PI, PI)) * r < WEB_THICK


func _do_spokes(delta: float) -> void:
	var long := [7.5, 8.5, 10.0][_phase] as float
	var top := [0.62, 0.74, 0.86][_phase] as float
	match _beat:
		0:
			if _flow_to(_start_pos, delta):
				_spread = 0.0
				_swap = 0.0
				_spin_rate = 0.0
				_spin = _bear(_hero()) + PI / 6.0
				_morph(Form.WHEEL)
				var from := _spin
				_floor.sow(func(p: Vector3) -> float:
					if p.y > 0.5:
						return 0.0
					var a := fposmod(atan2(p.x, p.z) - from + PI / 6.0, PI / 3.0) - PI / 6.0
					return 0.0 if absf(sin(a)) * Vector2(p.x, p.z).length() < 1.1 else -1.0, 1.35, 0.05)
				_floor.sow(func(p: Vector3) -> float: return 0.15 if p.y > 0.5 else -1.0, 1.3, long + 0.6, false)
				_say("sinew_wake", _start_pos, -5.0, 1.3)
				_go(1)
		1:
			_spread = clampf(_beat_t / 1.25, 0.0, 1.0)
			if _spread >= 1.0:
				_odd = not _odd
				_go(2)
		2:
			var way := 1.0 if _odd else -1.0
			var want := top * way
			if _beat_t > long * 0.5 - 0.45:
				want = 0.0 if _beat_t < long * 0.5 + 0.1 else -top * way
			_spin_rate = move_toward(_spin_rate, want, delta * 1.5)
			_spin += _spin_rate * delta
			if _phase == 2:
				_swap = smoothstep(long * 0.5 - 0.5, long * 0.5 + 0.5, _beat_t)
			for i in 6:
				if _is_near(_spoke_line(i), 1, 0.44) or _is_in_web(i):
					_hit(22.0, _core, 9.0)
					break
			if _beat_t > long:
				_go(3)
		3:
			_spin_rate = move_toward(_spin_rate, 0.0, delta * 3.0)
			_spin += _spin_rate * delta
			_spread = clampf(1.0 - _beat_t / 0.7, 0.0, 1.0)
			if _spread <= 0.0:
				_pos = _start_pos
				_next_act()


func _enter_coil(delta: float) -> bool:
	if _form != Form.COIL:
		if _flow_to(_start_pos, delta):
			_spread = 0.35
			_morph(Form.COIL)
		return false
	_spread = move_toward(_spread, 1.0, delta * 1.1)
	_yaw = rotate_toward(_yaw, _bear(_player.global_position), delta * 2.0)
	return _spread >= 1.0


func _do_garden(delta: float) -> void:
	match _beat:
		0:
			if _enter_coil(delta):
				_bed = 0
				_bed_t = 0.0
				_go(1)
		1:
			_enter_coil(delta)
			_bed_t -= delta
			_run_chase(delta)
			if _bed_t <= 0.0:
				var list: Array = BEDS[_phase]
				if _bed >= list.size():
					_next_act()
					return
				_bed_t = _lay_bed(list[_bed])
				_bed += 1


func _run_chase(delta: float) -> void:
	if _chase_t <= 0.0:
		return
	var before := int(_chase_t / 0.30)
	_chase_t -= delta
	if int(maxf(_chase_t, 0.0) / 0.30) == before:
		return
	var spot := _hero(0.18) - _start_pos
	_floor.sow(func(p: Vector3) -> float: return 0.0 if Vector2(p.x - spot.x, p.z - spot.z).length() < 2.4 and absf(p.y - spot.y) < 2.2 else -1.0, 0.58 / _pace, 0.75)


func _lay_bed(kind: String) -> float:
	var warn := 1.05 / _pace
	var me := _hero() - _start_pos
	me.y = 0.0
	match kind:
		"half":
			var way := me.normalized() if me.length() > 0.5 else Vector3.BACK
			_floor.sow(func(p: Vector3) -> float: return 0.0 if Vector3(p.x, 0.0, p.z).dot(way) > -1.0 else -1.0, warn, 1.15)
			return warn + 0.95
		"wedge":
			_odd = not _odd
			var turn := 0.0 if _odd else PI / 4.0
			_floor.sow(func(p: Vector3) -> float: return 0.0 if fposmod(atan2(p.x, p.z) + turn, PI / 2.0) < PI / 4.0 else -1.0, warn, 0.95)
			return warn + 0.55
		"rings":
			for k in 3:
				_floor.sow(func(p: Vector3) -> float:
					var d := SinewFloor.oct(p)
					return float(k) * 1.15 + (d - well) / 10.0 if p.y < 0.5 else -1.0, 0.55, 0.24, k == 0)
			return 4.4
		"spiral":
			var from := atan2(me.x, me.z) + 0.7
			_floor.sow(func(p: Vector3) -> float:
				var a := fposmod(atan2(p.x, p.z) - from, PI) / PI
				return a * 2.9, 0.62, 0.42)
			return 4.2
		"floor":
			_floor.sow(func(p: Vector3) -> float: return 0.0 if p.y < 0.5 else -1.0, 1.75 / _pace, 2.1)
			_floor.sow(func(p: Vector3) -> float: return 1.95 / _pace + 0.6 if p.y > 0.5 else -1.0, 1.55, 1.3, false)
			return 1.95 / _pace + 0.6 + 1.55 + 1.1
		"chase":
			_chase_t = 3.6
			return 4.2
	return 1.0


func _do_harpoons(delta: float) -> void:
	var many := [2, 3, 4][_phase] as int
	match _beat:
		0:
			if _enter_coil(delta):
				_left = many
				_go(1)
		1:
			_enter_coil(delta)
			if _beat_t > 0.42 / _pace:
				_throw_root(_root_spot(many - _left), 0.22 * float(many - _left))
				_left -= 1
				_go(1 if _left > 0 else 2)
				_bed_t = 0.8
		2:
			_enter_coil(delta)
			var held: SinewRoot = null
			var busy := false
			for r in _roots:
				if r.is_holding():
					held = r
				elif r.step < SinewRoot.Step.SHOT:
					busy = true
			if held == null:
				if not busy and _beat_t > 1.2:
					_next_act()
				return
			_bed_t -= delta
			if _bed_t <= 0.0:
				_bed_t = 1.75 / _pace
				var at := held.global_position - _start_pos
				var way := _hero(0.1) - held.global_position
				way.y = 0.0
				way = way.normalized() if way.length() > 0.1 else Vector3.BACK
				_floor.sow(func(p: Vector3) -> float:
					var off := Vector3(p.x - at.x, 0.0, p.z - at.z)
					return 0.0 if off.length() < 11.0 and off.normalized().dot(way) > 0.1 and p.y < 0.5 else -1.0, 0.82 / _pace, 0.55)


func _do_crush(delta: float) -> void:
	match _beat:
		0:
			if _flow_to(_start_pos, delta):
				_palm = _start_pos + Vector3(0.0, 0.6, 0.0)
				_claw = 0.6
				_morph(Form.HAND)
				_left = [3, 4, 5][_phase]
				_go(1)
		1:
			var goal := _keep(_hero(0.08), 3.0, hall - 3.5)
			var base := _hero().y if _hero().y - _start_pos.y > tier_y - 0.6 else _start_pos.y
			goal.y = maxf(base, _start_pos.y) + 7.2
			var lock := 1.34 / _pace
			if _beat_t < lock - 0.46:
				var fast := 30.0 if _beat_t < 0.5 else 21.0
				_palm = _palm.move_toward(goal, fast * _pace * delta)
				_yaw = _bear_from_well(_palm)
				_claw = move_toward(_claw, 0.55 + 0.25 * sin(_beat_t * 9.0), delta * 4.0)
			elif _beat_t - delta < lock - 0.46:
				_from = _palm
				_to = Vector3(_palm.x, base + 0.35, _palm.z)
				var spot := _to - _start_pos
				_floor.sow(func(p: Vector3) -> float: return 0.0 if Vector2(p.x - spot.x, p.z - spot.z).length() < 3.0 and absf(p.y - spot.y) < 1.5 else -1.0, 0.59, 0.14, false)
				_say("sinew_leap", _palm, -3.0, 1.2)
			else:
				_claw = move_toward(_claw, 0.0, delta * 6.0)
				_palm = _from + Vector3(0.0, sin(clampf((_beat_t - lock + 0.46) / 0.46, 0.0, 1.0) * PI * 0.5) * 1.2, 0.0)
			if _beat_t >= lock:
				_from = _palm
				_go(2)
		2:
			_palm = _from.lerp(_to, minf(1.0, _beat_t / 0.13))
			_claw = 0.0
			if _beat_t >= 0.13:
				var me := _player.global_position
				if Vector2(me.x - _to.x, me.z - _to.z).length() < 2.6 and me.y - _to.y < 2.6 and me.y - _to.y > -1.6:
					_hit(31.0, _to + Vector3(0.0, 3.0, 0.0), 16.0)
				_say("sinew_slam", _to, 1.0)
				_shake(_to, 0.9)
				_player._spawn_dust_burst(_to, Vector3.UP, 18, 1.8)
				_body.jolt(_to, Vector3.UP * 7.0, 5.0)
				if _phase > 0:
					_shock(_to, 13.0, 14.0)
				_left -= 1
				_go(3)
		3:
			if _beat_t > 0.62 / _pace:
				if _left > 0:
					_go(1)
				elif _phase > 0:
					_from = _palm - _start_pos
					_say("sinew_draw", _palm, -2.0, 0.9)
					_go(4)
				else:
					_next_act()
		4:
			var r := clampf(SinewFloor.oct(_from), 9.0, 16.5)
			var a0 := atan2(_from.x, _from.z)
			var wind := 0.55 / _pace
			var a := a0
			if _beat_t < wind:
				a = a0 - 0.35 * smoothstep(0.0, wind, _beat_t)
			else:
				if _beat_t - delta < wind:
					_say("sinew_rush", _palm, -2.0, 0.9)
				a = a0 - 0.35 + (_beat_t - wind) * 2.5 * _pace
				if _is_near(PackedVector3Array([_start_pos + _way_of(a) * 5.0 + Vector3(0.0, 0.4, 0.0), _start_pos + _way_of(a) * (r + 3.0) + Vector3(0.0, 0.35, 0.0)]), 0, 0.62):
					_hit(24.0, _palm, 11.0)
			_palm = _start_pos + _way_of(a) * r + Vector3(0.0, 0.42, 0.0)
			_yaw = a
			if a - a0 > TAU * 1.05:
				_pos = _flat(_palm)
				_next_act()


func _bear_from_well(p: Vector3) -> float:
	return atan2(p.x - _start_pos.x, p.z - _start_pos.z)


func _do_torn(delta: float) -> void:
	match _beat:
		0:
			_body.floor_y = _start_pos.y
			_body.limp = 1.0
			_mask_mat.set_shader_parameter(&"tex", get_art("mask_b"))
			_say("sinew_scream", _core, 0.0, 1.0 + 0.08 * float(_phase), 0.0)
			_shake(_core, 0.8)
			for i in 4:
				GoreFx.of(self).burst(_core + Vector3(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0), randf_range(-1.5, 1.5)), Vector3.UP, 0.6)
			_vel = Vector3.ZERO
			_go(1)
		1:
			if _beat_t > 1.0:
				_body.limp = 0.0
				_body.floor_y = _start_pos.y - 14.0
				_mask_mat.set_shader_parameter(&"tex", get_art("mask_a"))
				_go(2)
		2:
			if _flow_to(_start_pos, delta, 20.0):
				_go(3)
		3:
			_pos.y = _start_pos.y - 9.0 * smoothstep(0.0, 0.5, _beat_t)
			if _beat_t > 0.5 and _beat_t - delta <= 0.5:
				_floor.sow(func(p: Vector3) -> float:
					var d := SinewFloor.oct(p)
					return (d - well) / 16.0 if p.y < 0.5 else -1.0, 1.0, 0.0)
				_say("sinew_wake", _start_pos, -2.0, 1.12)
			if _beat_t > 1.7:
				_pos.y = _start_pos.y
				_next_act()


func _do_fall(delta: float) -> void:
	match _beat:
		0:
			_body.floor_y = _start_pos.y
			_body.limp = 1.0
			_mask_mat.set_shader_parameter(&"tex", get_art("mask_b"))
			_say("sinew_die", _core, 1.0, 1.0, 0.0)
			for i in 7:
				GoreFx.of(self).burst(_core + Vector3(randf_range(-2.0, 2.0), randf_range(-1.5, 1.5), randf_range(-2.0, 2.0)), Vector3.UP, 0.7)
			_go(1)
		1:
			if _beat_t > 1.7:
				_body.limp = 0.0
				_body.floor_y = _start_pos.y - 16.0
				_mask_mat.set_shader_parameter(&"tex", get_art("mask_a"))
				_go(2)
		2:
			if _flow_to(_start_pos, delta, 13.0):
				_go(3)
		3:
			_pos.y = _start_pos.y - 14.0 * smoothstep(0.0, 1.4, _beat_t)
			if _beat_t > 2.0:
				_hidden = true
				_body.visible = false
				_mask.visible = false
				_lamp.visible = false
				for c in _clots:
					c.visible = false
				if _hum != null:
					_hum.stop()
				_song.stop()


func _harm() -> void:
	var feet := _player.global_position
	if _floor.is_harmful(feet):
		_hit(15.0, feet - Vector3(0.0, 0.5, 0.0), 0.0)
	if _touch_cd > 0.0 or _hidden or _act == Act.TORN or _act == Act.RISE:
		return
	var close := false
	match _form:
		Form.SPIDER:
			close = _core.distance_to(feet + Vector3(0.0, 1.0, 0.0)) < 1.7
		Form.MAN:
			close = Vector2(feet.x - _pos.x, feet.z - _pos.z).length() < 1.5 and feet.y - _start_pos.y < _high + 3.5
		Form.RIVER:
			close = (_core - Vector3(0.0, 0.3, 0.0)).distance_to(feet + Vector3(0.0, 0.5, 0.0)) < 1.7
		Form.WHEEL, Form.COIL:
			close = Vector2(feet.x - _start_pos.x, feet.z - _start_pos.z).length() < 1.8
	if close:
		_touch_cd = 0.8
		_hit(19.0 if _form == Form.RIVER else 13.0, _core, 13.0)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _body == null or not _body.visible:
		return
	if _player != null and is_instance_valid(_player) and _player.console_open:
		return
	_hurt = maxf(0.0, _hurt - delta * 5.0)
	_pose()
	_body.set_limbs(_lines, _wides, PackedInt32Array())
	_body.stiff = lerpf(0.42, 1.25, smoothstep(0.0, 0.6, _morph_t))
	_body.flow = 1.0 + 0.5 * float(_phase) + clampf(_vel.length() / 14.0, 0.0, 1.6)
	_body.hurt = _hurt
	_body.fray = 0.42 * (1.0 - hp / max_hp) if _form != Form.RIVER else 0.0
	_body.elastic = move_toward(_body.elastic, 1.0 if _form == Form.SPIDER else 0.0, delta * 3.0)
	_body.slim = lerpf(1.0, 0.62, _body.elastic)
	_body.update(delta)
	_floor.draw()
	_dress_web(delta)
	_feelers.tense = move_toward(_feelers.tense, 1.0 if _act == Act.POUNCE and (_beat == 1 or _beat == 2) else 0.0, delta * 5.0)
	_feelers.update(delta, _core, _vel, _form == Form.SPIDER and is_alive and _act != Act.TORN and _core.y > _start_pos.y + 1.0)
	for r in _roots:
		r.draw(delta)
	_dress(delta)


func _dress_web(delta: float) -> void:
	var want := _spread if _act == Act.SPOKES and _form == Form.WHEEL else 0.0
	_web_open = want if want > 0.0 and absf(want - _web_open) < 0.2 else move_toward(_web_open, want, delta * 2.6)
	var lows := PackedFloat32Array()
	for i in SinewWeb.ARMS:
		lows.append(_web_low(i))
	_web.lay(_start_pos, _spin, _spin_rate * 0.10, _web_open, lows)


func _dress(delta: float) -> void:
	var cam := _player.camera.global_position if _player != null and _player.camera != null else _core + Vector3.BACK
	var face := _core
	var size := 1.0
	match _form:
		Form.SPIDER:
			face = _core + _way_of(_yaw) * 1.3 - Vector3(0.0, 0.25, 0.0)
			size = 1.12
		Form.MAN:
			face = _body.mean[J + J - 1] if _body.mean.size() > J * 2 else _core
			size = 1.02
		Form.RIVER:
			face = _pos + Vector3(0.0, 0.8 + _air, 0.0)
			size = 0.62 + 0.06 * sin(_clock * 9.0)
		Form.WHEEL:
			size = 1.05 * clampf(_spread * 1.4, 0.1, 1.0)
		Form.HAND:
			face = _palm + Vector3(0.0, 0.55, 0.0)
			size = 0.7
		Form.COIL:
			size = 1.1
	if _body.limp > 0.5:
		face = _mask.global_position - cam.direction_to(_mask.global_position) * -0.7 + Vector3(0.0, -7.0 * delta, 0.0)
		face.y = maxf(face.y, _start_pos.y + 0.5)
	var out := face.direction_to(cam) * (1.25 if _form == Form.SPIDER else 0.8)
	var want := face + out
	_mask.global_position = want if _mask.global_position.distance_to(want) > 30.0 else _mask.global_position.lerp(want, minf(1.0, delta * 26.0))
	var pop := (1.0 + _hurt * 0.12) * smoothstep(1.2, 3.0, want.distance_to(cam))
	_mask.scale = Vector3.ONE * maxf(0.01, size * pop)
	_mask_mat.set_shader_parameter(&"tone", Vector4(1.0 + _hurt * 0.5, 1.0 - _hurt * 0.2, 1.0 - _hurt * 0.2, 1.0))
	_mask.visible = _core.y > _start_pos.y - 3.0 or _body.limp > 0.5
	var count := _body.limbs.size()
	for i in _clots.size():
		var c := _clots[i]
		var l := (i + 1) % count
		var k: int = [2, 4, 6, 2, 4, 5][i]
		var at := _body.mean[l * J + k]
		c.visible = at.y > _start_pos.y - 1.0
		c.global_position = at + at.direction_to(cam) * 0.25
		c.scale = Vector3.ONE * maxf(0.01, (0.45 + 0.20 * float(i % 3) + 0.05 * sin(_clock * 5.0 + float(i))) * smoothstep(1.4, 3.4, at.distance_to(cam)))
	_lamp.global_position = _core + Vector3(0.0, 0.6, 0.0) + _core.direction_to(cam) * 1.4
	_lamp.light_energy = (1.5 + 0.35 * sin(_clock * 5.3) + _hurt * 1.4) * (0.0 if _core.y < _start_pos.y - 5.0 else 1.0)
	if _hum != null:
		_hum.volume_db = lerpf(-17.0, -8.0, clampf(_vel.length() / 26.0, 0.0, 1.0))
	if _song.playing:
		_song.volume_db = move_toward(_song.volume_db, (-16.0 + 2.0 * float(_phase)) if is_alive else -60.0, delta * (3.0 if is_alive else 14.0))
		_song.pitch_scale = move_toward(_song.pitch_scale, 1.0 + 0.045 * float(_phase), delta * 0.05)


func _put(points: PackedVector3Array, wide: PackedFloat32Array) -> void:
	_lines.append(points if points.size() == J else SinewBody.spread(points))
	_wides.append(SinewBody.swell(wide))


func _pose() -> void:
	_lines = []
	_wides = []
	var up := Vector3.UP
	match _form:
		Form.SPIDER:
			var ball := PackedVector3Array()
			for k in J:
				var a := TAU * float(k) / float(J) + _clock * 0.8
				ball.append(_core + Vector3(cos(a) * 0.95, 0.35 * sin(a * 2.0 + _clock), sin(a) * 0.95))
			_put(ball, PackedFloat32Array([0.75, 0.85, 0.75]))
			for i in LEGS:
				var way := _leg_way(i)
				var hip := _core + way * 0.8
				var thin := clampf(6.6 / maxf(hip.distance_to(_foot[i]), 0.5), 0.72, 1.25)
				_put(_tendril(i, hip, _foot[i], way), PackedFloat32Array([0.24 * thin, 0.12 * thin, 0.085 * thin, 0.06 * thin, 0.03]))
		Form.MAN:
			_pose_man()
		Form.RIVER:
			for b in 4:
				var pts := PackedVector3Array()
				for k in J:
					var i := mini(k * 3, _trail.size() - 1)
					var p := _trail[i]
					var way := (_trail[maxi(i - 1, 0)] - _trail[mini(i + 1, _trail.size() - 1)])
					way = way.normalized() if way.length_squared() > 0.001 else _way_of(_yaw)
					var side := Vector3(way.z, 0.0, -way.x)
					var wave := sin(_clock * 6.0 - float(k) * 0.9 + float(b) * 1.7)
					pts.append(p + side * ((float(b) - 1.5) * 0.72 * (1.0 - 0.07 * float(k)) + wave * 0.35) + up * (0.42 + 0.30 * sin(_clock * 8.0 - float(k) * 1.2 + float(b) * 2.3)))
				_put(pts, PackedFloat32Array([0.62, 0.58, 0.46, 0.30, 0.10]))
		Form.WHEEL:
			var stalk := PackedVector3Array()
			for k in J:
				var f := float(k) / float(J - 1)
				stalk.append(_start_pos + Vector3(sin(_clock * 2.0 + f * 5.0) * 0.35, lerpf(-9.0, 5.0 * _spread - 1.5 * (1.0 - _spread), f), cos(_clock * 2.0 + f * 5.0) * 0.35))
			_put(stalk, PackedFloat32Array([1.7, 1.2, 0.8, 0.75, 1.0, 0.7]))
			for i in 6:
				_put(_spoke_line(i), PackedFloat32Array([0.55, 0.34, 0.27, 0.24, 0.16]))
		Form.HAND:
			_pose_hand()
		Form.COIL:
			var top := _core
			for b in 2:
				var pts := PackedVector3Array()
				for k in J:
					var f := float(k) / float(J - 1)
					var a := f * 6.5 + _clock * 1.1 + float(b) * PI
					var r := lerpf(1.5, 0.55, f)
					pts.append(Vector3(lerpf(_start_pos.x, top.x, f), lerpf(_start_pos.y - 9.0, top.y, f), lerpf(_start_pos.z, top.z, f)) + Vector3(cos(a), 0.0, sin(a)) * r)
				_put(pts, PackedFloat32Array([1.1, 0.8, 0.6, 0.75, 0.85]))
			for b in 3:
				var a := _yaw + TAU * float(b) / 3.0 + 0.5 * sin(_clock * 0.8 + float(b))
				var d := _way_of(a)
				var sway := sin(_clock * 1.7 + float(b) * 2.0)
				_put(PackedVector3Array([top, top + d * 2.0 + up * 1.4, top + d * 4.2 + up * (0.9 + sway * 0.6), top + d * (5.6 + sway * 0.5) + up * (-1.4 + sway)]), PackedFloat32Array([0.5, 0.3, 0.2, 0.06]))


func _tendril(i: int, hip: Vector3, foot: Vector3, way: Vector3) -> PackedVector3Array:
	var span := hip.distance_to(foot)
	var slack := clampf(1.0 - span / 9.4, 0.0, 1.0)
	var out := (Vector3.UP + way * 0.8).normalized()
	var side := Vector3(way.z, 0.0, -way.x)
	var taut := 1.0 if _stabs.any(func(s: Dictionary) -> bool: return int(s["leg"]) == i and float(s["t"]) > 0.0) else 0.0
	var pts := PackedVector3Array()
	for k in J:
		var f := float(k) / float(J - 1)
		var belly := sin(PI * pow(f, 0.82))
		var curl := sin(f * 6.6 - _clock * (4.6 + 0.4 * float(i % 3)) + float(i) * 1.7) * (0.34 - 0.24 * taut)
		pts.append(hip.lerp(foot, f) + out * belly * (0.55 + 3.9 * slack * (1.0 - 0.45 * taut)) + side * belly * curl + Vector3.UP * belly * curl * 0.5)
	return pts


func _pose_man() -> void:
	var up := Vector3.UP
	var f := _way_of(_yaw)
	var r := Vector3(cos(_yaw), 0.0, -sin(_yaw))
	var sway := sin(_clock * 2.2) * 0.18
	var hips := _pos + up * _high + r * sway
	var lean := 0.55 + (1.5 * clampf(_slam, 0.0, 1.0) - 0.7 * clampf(-_slam, 0.0, 1.0))
	var chest := hips + up * (2.5 - 0.5 * clampf(_slam, 0.0, 1.0)) + f * lean - r * sway
	var head := chest + up * 1.45 + f * 0.75 + r * sin(_clock * 1.3) * 0.15
	_put(PackedVector3Array([hips - up * 0.4, hips + up * 0.9 - f * 0.1, chest, chest + up * 0.5]), PackedFloat32Array([0.62, 0.42, 0.95, 0.55]))
	_put(PackedVector3Array([chest + up * 0.3, chest.lerp(head, 0.55), head]), PackedFloat32Array([0.42, 0.22, 0.46]))
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var sh := chest + r * side * 1.35 + up * 0.35
		if _whip == i:
			var line := _whip_line()
			line[0] = chest + r * side * 0.35 + up * 0.15
			_put(line, PackedFloat32Array([0.44, 0.30, 0.26, 0.24, 0.26, 0.14]))
			continue
		var hand := _pos + r * side * (2.7 + 0.2 * sin(_clock * 1.9 + float(i))) + f * (1.2 + 0.5 * sin(_clock * 2.4 + float(i) * PI)) + up * 1.5
		if _slam < 0.0:
			hand = hand.lerp(chest + up * 4.6 + r * side * 0.8 - f * 0.6, -_slam)
		elif _slam > 0.0:
			hand = (_pos + f * 5.6 + r * side * 0.9 + up * 0.35).lerp(chest + up * 4.6 + r * side * 0.8, clampf(0.5 - _slam * 0.5, 0.0, 1.0))
		if _slam > -1.0 and _slam <= 1.0 and _beat == 4 and _act == Act.SWEEPS and _beat_t > 0.72 / _pace:
			hand = (chest + up * 4.6 + r * side * 0.8 - f * 0.6).lerp(_pos + f * 5.6 + r * side * 0.9 + up * 0.35, (_slam + 1.0) * 0.5)
		var arm := SinewBody.bend(sh, hand, r * side * 1.0 - f * 0.7 - up * 0.3, 7.4)
		_put(PackedVector3Array([chest + r * side * 0.25 + up * 0.10, arm[0], arm[1], arm[1].lerp(arm[2], 0.6), arm[2]]), PackedFloat32Array([0.30, 0.50, 0.26, 0.24, 0.46]))
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var hip := hips + r * side * 0.55
		var leg := SinewBody.bend(hip, _foot[i] + up * 0.2, f + r * side * 0.3, 4.4)
		_put(PackedVector3Array([leg[0], leg[1], leg[2], leg[2] + f * 0.8 - up * 0.1]), PackedFloat32Array([0.50, 0.30, 0.24, 0.30]))


func _pose_hand() -> void:
	var up := Vector3.UP
	var f := _way_of(_yaw)
	var off := _palm - _start_pos
	off.y = 0.0
	if off.length() > 1.5:
		f = off.normalized()
	var r := Vector3(f.z, 0.0, -f.x)
	var high := maxf(_palm.y - _start_pos.y, 0.4)
	var low := smoothstep(2.5, 0.6, high)
	var mid := _start_pos + f * off.length() * 0.5 + up * lerpf(high * 0.9 + 2.0, lerpf(3.6, 0.7, 1.0 if _beat == 4 and _act == Act.CRUSH else 0.0), low)
	_put(PackedVector3Array([_start_pos - up * 9.0, _start_pos + up * lerpf(3.0, 1.2, low), mid, _palm - f * 1.7 + up * 0.45, _palm + up * 0.10, _palm + f * 1.7]), PackedFloat32Array([1.6, 1.1, 0.75, 0.68, 1.20, 1.25, 0.60]))
	var spread := lerpf(1.15, 0.85, _claw)
	var thumb := _palm + r * 0.6 - f * 0.8
	_put(PackedVector3Array([thumb, thumb + r * 1.3 + f * 0.5 - up * 0.2 * _claw, thumb + r * lerpf(2.0, 1.1, _claw) + f * 1.5 - up * 1.3 * _claw]), PackedFloat32Array([0.48, 0.32, 0.12]))
	for i in 4:
		var s := (float(i) - 1.5)
		var base := _palm + f * 0.45 + r * -s * 0.75 * spread
		var long: float = [3.0, 3.6, 3.4, 2.5][i]
		var curl := _claw * (1.0 + 0.12 * sin(_clock * 8.0 + float(i)))
		var a := base + (f + r * -s * 0.18 * spread).normalized() * long * 0.52 + up * 0.55 * (0.4 + curl * 0.4)
		var b := a + (f * (1.0 - curl * 0.75) - up * curl * 0.95).normalized() * long * 0.34 - up * 0.25
		var tip := b + (f * (1.0 - curl) - f * 0.35 * curl - up * curl).normalized() * long * 0.30 - up * 0.12
		_put(PackedVector3Array([base, a, b, tip]), PackedFloat32Array([0.46, 0.34, 0.27, 0.10]))
