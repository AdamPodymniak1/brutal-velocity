class_name SinewRoot
extends SinewKnot


enum Step { FLY, SWELL, AIM, SHOT, BOUND, STUCK, WITHER }

const FEET := 6
const FLIGHT := 0.62
const TIP_SPEED := 74.0
const CATCH := 0.95
const LEASH := Vector2(5.0, 7.5)
const TEAR_GAP := 6.0
const TEAR_SPEED := 27.0
const HOLD := 8.0
const REEL := 17.0
const SNARE_HURT := 9.0

var step: Step = Step.FLY
var aim_sec: float = 0.8
var damage: float = 10.0
var stay_sec: float = 3.2

var _t: float = 0.0
var _life: float = 0.0
var _begin: Vector3 = Vector3.ZERO
var _land: Vector3 = Vector3.ZERO
var _up: Vector3 = Vector3.UP
var _tip: Vector3 = Vector3.ZERO
var _course: Vector3 = Vector3.FORWARD
var _leash: float = 7.0
var _reach: float = 7.0
var _feet: PackedVector3Array = PackedVector3Array()
var _strings: SinewString
var _art: MeshInstance3D
var _art_mat: ShaderMaterial
var _light: OmniLight3D
var _loop: AudioStreamPlayer3D
var _twang: float = 0.0


func throw_at(from: Vector3, spot: Vector3, up: Vector3) -> void:
	_begin = from
	_land = spot + up * 0.55
	_up = up
	hp = 55.0
	max_hp = 55.0
	is_spawned = true
	global_position = from
	_strings = SinewString.new()
	add_child(_strings)
	_strings.setup(FEET + 3)
	_art = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.9, 1.9)
	_art.mesh = quad
	_art_mat = Sinew.make_sprite("root_a")
	_art.material_override = _art_mat
	_art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_art)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.18, 0.10)
	_light.light_energy = 0.0
	_light.omni_range = 7.0
	_light.shadow_enabled = false
	add_child(_light)
	var side := up.cross(Vector3(0.3, 0.9, 0.1)).normalized()
	for i in FEET:
		var a := TAU * float(i) / float(FEET) + randf() * 0.5
		_feet.append(_land - up * 0.5 + side.rotated(up, a) * randf_range(1.1, 1.9))
	KineticAudio.play_world_3d("sinew_spit", from, -6.0, 1.0, 0.08, 24.0, 150.0, KineticAudio.BUS_WORLD)


func wants_marker() -> bool:
	return step == Step.BOUND


func is_holding() -> bool:
	return step == Step.BOUND


func is_done() -> bool:
	return step == Step.WITHER and _t > 0.5


func get_archetype_color() -> Color:
	return Color(0.92, 0.22, 0.14)


func kick_away(throw: Vector3, _force: float) -> void:
	take_damage(999.0, global_position, throw)


func take_damage(amount: float, hit_pos: Vector3, knockback: Vector3 = Vector3.ZERO, _heft: float = 1.0) -> bool:
	if not is_spawned or not is_alive:
		return false
	hp -= amount
	_twang = 1.0
	GoreFx.of(self).burst(hit_pos, knockback if knockback.length_squared() > 0.1 else _up, 0.25)
	if hp > 0.0:
		return false
	snap(true)
	return true


func snap(torn: bool) -> void:
	if step == Step.WITHER:
		return
	var held := step == Step.BOUND
	step = Step.WITHER
	_t = 0.0
	is_alive = false
	is_spawned = false
	if _loop != null:
		_loop.stop()
	if torn or held:
		KineticAudio.play_world_3d("sinew_snap", global_position, -2.0 if held else -6.0, 1.0, 0.05, 26.0, 150.0, KineticAudio.BUS_WORLD)
	if torn:
		GoreFx.of(self).burst(global_position, _up, 0.7)


func _sight(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(q)


func _body(p: PlayerController) -> Vector3:
	return p.global_position + Vector3(0.0, 0.5 if p._is_sliding else 0.95, 0.0)


func tick(delta: float, p: PlayerController) -> void:
	_t += delta
	_life += delta
	_twang = maxf(0.0, _twang - delta * 3.0)
	match step:
		Step.FLY:
			var f := clampf(_t / FLIGHT, 0.0, 1.0)
			global_position = _begin.lerp(_land, f) + Vector3.UP * sin(f * PI) * 3.0
			if f >= 1.0:
				_go(Step.SWELL)
				GoreFx.of(self).burst(_land, _up, 0.35)
				KineticAudio.play_world_3d("sinew_land", _land, -6.0, 1.0, 0.1, 22.0, 140.0, KineticAudio.BUS_WORLD)
		Step.SWELL:
			if _t > 0.3:
				_go(Step.AIM)
				KineticAudio.play_world_3d("sinew_draw", _land, -4.0, 0.8 / aim_sec, 0.03, 26.0, 150.0, KineticAudio.BUS_WORLD)
		Step.AIM:
			var goal := _body(p) + p.velocity * minf(_body(p).distance_to(global_position) / TIP_SPEED, 0.35) * 0.7
			if _t < aim_sec - 0.2:
				_course = (goal - global_position).normalized()
			if p.is_dead:
				snap(false)
			elif _t >= aim_sec:
				_go(Step.SHOT)
				_tip = global_position
				_art_mat.set_shader_parameter(&"tex", Sinew.get_art("root_b"))
				KineticAudio.play_world_3d("sinew_harpoon", global_position, -1.0, 1.0, 0.05, 28.0, 170.0, KineticAudio.BUS_WORLD)
		Step.SHOT:
			_fly_tip(delta, p)
		Step.BOUND:
			_hold(delta, p)
		Step.STUCK:
			if not p.is_dead and _t < stay_sec:
				var feet := p.global_position + Vector3(0.0, 0.15, 0.0)
				var head := feet + Vector3(0.0, 0.65 if p._is_sliding else 1.5, 0.0)
				var pair := Geometry3D.get_closest_points_between_segments(feet, head, global_position, _tip)
				if pair[0].distance_to(pair[1]) < 0.42 and pair[1].distance_to(global_position) > 1.6:
					p.take_damage(SNARE_HURT, pair[1], 3.0, "SINEW")
					snap(false)
			else:
				snap(false)
		Step.WITHER:
			pass


func _go(to: Step) -> void:
	step = to
	_t = 0.0


func _fly_tip(delta: float, p: PlayerController) -> void:
	var next := _tip + _course * TIP_SPEED * delta
	var me := _body(p)
	var near := Geometry3D.get_closest_point_to_segment(me, _tip, next)
	if not p.is_dead and near.distance_to(me) < CATCH:
		p.take_damage(damage, _tip, 0.0, "SINEW")
		if p.is_dead:
			snap(false)
			return
		_leash = maxf(global_position.distance_to(me), LEASH.x)
		_reach = clampf(_leash, LEASH.x, LEASH.y)
		_go(Step.BOUND)
		_twang = 1.0
		p._shake_trauma = clampf(p._shake_trauma + 0.35, 0.0, 1.0)
		KineticAudio.play_world_3d("sinew_bind", me, 0.0, 1.0, 0.04, 26.0, 150.0, KineticAudio.BUS_WORLD)
		_loop = KineticAudio.attach_loop_3d(self, "sinew_taut", -13.0, 10.0, 60.0)
		return
	var hit := _sight(_tip, next)
	if not hit.is_empty():
		_tip = hit["position"]
		_go(Step.STUCK)
		_twang = 1.0
		KineticAudio.play_world_3d("sinew_stick", _tip, -5.0, 1.0, 0.08, 20.0, 130.0, KineticAudio.BUS_WORLD)
		return
	_tip = next
	if _t > 0.9:
		_go(Step.STUCK)


func _hold(delta: float, p: PlayerController) -> void:
	if p.is_dead or _t > HOLD:
		snap(false)
		return
	var me := _body(p)
	var off := me - global_position
	var gap := off.length()
	_tip = me + (-p.camera.global_basis.z * Vector3(1, 0, 1)).normalized() * 0.32 + Vector3(0.0, -0.05, 0.0)
	if gap < 0.01:
		return
	_leash = move_toward(_leash, _reach, delta * REEL)
	var out := off / gap
	var pull := p.velocity.dot(out)
	if gap > _leash + TEAR_GAP or (gap > _leash and pull > TEAR_SPEED):
		snap(true)
		p.kinetic_event.emit("TORN FREE", 0.0, 0.45, p.global_position)
		return
	if gap > _leash:
		_twang = maxf(_twang, clampf(pull / 20.0, 0.0, 1.0))
		if pull > 0.0:
			p.velocity -= out * pull
		p.velocity -= out * minf((gap - _leash) * 9.0, 14.0)


func draw(delta: float) -> void:
	var t := _life
	var at := global_position
	var size := 1.0
	match step:
		Step.FLY:
			size = 0.7
		Step.SWELL:
			size = 0.7 + _t
		Step.AIM:
			size = 1.0 + 0.10 * sin(t * 40.0) * _t / aim_sec
		Step.WITHER:
			size = maxf(0.01, 1.0 - _t * 3.0)
	_art.scale = Vector3.ONE * size
	_light.light_energy = move_toward(_light.light_energy, 2.6 if step == Step.AIM else (1.8 if step == Step.BOUND else 0.5), delta * 8.0) if step != Step.WITHER else 0.0
	for i in FEET:
		if step == Step.FLY or step == Step.WITHER:
			_strings.hide_row(i)
		else:
			var open := smoothstep(0.0, 0.3, _t) if step == Step.SWELL else 1.0
			_strings.lay(i, at, at.lerp(_feet[i], open), 0.075, -0.25 * open, 0.02 + _twang * 0.05, t + float(i))
	var end := _tip
	match step:
		Step.AIM:
			var far := _sight(at, at + _course * 46.0)
			end = far["position"] if not far.is_empty() else at + _course * 46.0
			_strings.lay(FEET, at, end, 0.016 + 0.014 * float(int(t * 24.0) % 2), 0.0, 0.0, t)
			_strings.hide_row(FEET + 1)
			_strings.hide_row(FEET + 2)
			_strings.set_glow(1.5)
		Step.SHOT, Step.BOUND, Step.STUCK:
			_strings.set_glow(0.35)
			var slack := 0.0
			if step == Step.BOUND:
				slack = maxf(0.0, _leash - at.distance_to(end)) * 0.32
			for r in 3:
				var o := Vector3(sin(float(r) * 2.1), cos(float(r) * 2.1), sin(float(r) * 4.2)) * 0.10
				_strings.lay(FEET + r, at + o, end + o * 0.4, 0.058, slack + 0.05 * float(r), 0.03 + _twang * 0.22, t)
		_:
			for r in 3:
				_strings.hide_row(FEET + r)
	_strings.push()
