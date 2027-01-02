class_name AuroraBoss
extends KineticEnemy


enum Form { CROWN, KNOT, WHEEL, LOOM, BELL, SPIRE, SHELL, RINGS, BLOOM }
enum Act { RISE, ROLL, WHEEL, RAIN, BELL, TIDE, COIL, GATES, SPIRE, SECTORS, BREAK, PASS }

const KICK := 45.0
const LIFE := 8600.0
const NAME := "AURORA"
const HEART_SHADER: Shader = preload("res://shaders/aurora_heart.gdshader")
const BREAKS: Array[float] = [0.68, 0.35, 0.0]
const PACES: Array[float] = [1.0, 1.13, 1.27]
const PLANS := [
	[Act.ROLL, Act.RAIN, Act.WHEEL, Act.TIDE],
	[Act.BELL, Act.ROLL, Act.COIL, Act.TIDE, Act.RAIN, Act.WHEEL],
	[Act.GATES, Act.SECTORS, Act.TIDE, Act.SPIRE, Act.COIL, Act.ROLL, Act.BELL, Act.RAIN],
]
const OPENERS: Array[Act] = [Act.ROLL, Act.BELL, Act.GATES]
const SHARE := 0.45
const PARTS: Array[int] = [1, 4, 7, 10]
const SKY_TALL := 150.0
const GONE_AT := 15.0

@export var floor_r: float = 22.0
@export var rim_r: float = 31.0
@export var rim_y: float = 8.0

var _act: Act = Act.RISE
var _form: Form = Form.CROWN
var _phase: int = 0
var _round: int = 0
var _beat: int = 0
var _beat_t: float = 0.0
var _act_t: float = 0.0
var _count: int = 0
var _pace: float = 1.0
var _clock: float = 0.0
var _morph_t: float = 9.0

var _pos: Vector3 = Vector3.ZERO
var _goal: Vector3 = Vector3.ZERO
var _fast: float = 9.0
var _size: float = 0.8
var _size_goal: float = 0.8
var _turning: float = 0.0
var _open: float = 0.0
var _lean: float = 0.0
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _angle: float = 0.0
var _way_sign: float = 1.0

var _hurt: float = 0.0
var _hit_frame: int = -1
var _hit_sum: Dictionary = {}
var _hit_done: float = 0.0
var _noise_cd: float = 0.0
var _touch_cd: float = 0.0
var _passing: float = -1.0
var _shown: bool = false
var _rng := RandomNumberGenerator.new()

var _body: AuroraBody
var _forms: AuroraForms
var _strikes: AuroraStrikes
var _knots: Array[AuroraHeart] = []
var _core: Vector3 = Vector3.ZERO
var _star: MeshInstance3D
var _star_mat: ShaderMaterial
var _song: AudioStreamPlayer


func _apply_archetype_stats() -> void:
	max_hp = LIFE
	hp = LIFE
	_move_speed = 9.0
	_base_color = Color(0.40, 1.0, 0.70)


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
	_phase = 0
	_round = 0
	_pace = 1.0
	_hurt = 0.0
	if _passing < 0.0 or not _is_won():
		_passing = -1.0
	_shown = false
	_act = Act.RISE
	_beat = 0
	for k in _knots:
		k.is_spawned = false
	if _body != null:
		_body.clear()
		_strikes.clear()
		_star.visible = false
		_song.stop()


func _is_won() -> bool:
	for arena: WaveArena in get_tree().get_nodes_in_group(&"wave_arenas"):
		if arena.arena_id == arena_id:
			return arena.is_completed()
	return false


func _build() -> void:
	if _body != null:
		return
	_body = AuroraBody.new()
	_body.stir = 0.16
	add_child(_body)
	_body.setup(AuroraForms.RIBBONS)
	for i in AuroraForms.RIBBONS:
		_body.set_param(i, &"pleat", 0.42)
		_body.set_param(i, &"pleat_rate", 0.7)
	_forms = AuroraForms.new(_body)
	_strikes = AuroraStrikes.new()
	_strikes.harm = 17.0
	_strikes.slope_from = floor_r
	_strikes.slope = rim_y / maxf(rim_r - floor_r, 0.1)
	add_child(_strikes)
	_star = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	_star.mesh = quad
	_star_mat = ShaderMaterial.new()
	_star_mat.shader = HEART_SHADER
	_star_mat.render_priority = AuroraBody.PRIORITY + 2
	_star.material_override = _star_mat
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_star.top_level = true
	_star.custom_aabb = AABB(Vector3.ONE * -4.0, Vector3.ONE * 8.0)
	_star.visible = false
	add_child(_star)
	for i in PARTS.size() + 1:
		var k := AuroraHeart.new()
		k.boss = self
		k.share = 1.0 if i == 0 else SHARE
		add_child(k)
		_knots.append(k)
	_song = AudioStreamPlayer.new()
	_song.stream = KineticAudio.get_loop("res://assets/audio/aurora/aurora_song.wav")
	_song.bus = KineticAudio.BUS_AMBIENCE
	add_child(_song)


func trigger_spawn_effect(_delay_sec: float = 0.0) -> void:
	_build()
	_clear_fight()
	is_alive = true
	is_spawned = true
	hp = max_hp
	collision_layer = 0
	_rng.seed = 41
	_strikes.centre = _start_pos
	_pos = _start_pos + Vector3(0.0, 34.0, 0.0)
	_goal = _pos
	_core = _pos
	_shown = true
	_star.visible = true
	_song.volume_db = -11.0
	_song.pitch_scale = 1.0
	_song.play()
	_body.gather(_pos)
	var chase := AuroraChase.of(self)
	if chase != null:
		chase.leave()
	_begin(Act.RISE)


func is_fighting() -> bool:
	return is_spawned and is_alive and _shown


func is_shown() -> bool:
	return _shown


func get_passing() -> float:
	return _passing


func get_light_at() -> Vector3:
	return _core


func get_heat() -> float:
	return clampf(_hurt * 0.6 + (0.35 if _strikes != null and not _strikes.is_idle() else 0.0), 0.0, 1.0) if is_alive else 0.0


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
	if not is_alive or not is_spawned or _act == Act.RISE or _act == Act.BREAK or not _shown:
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
	_body.stir = minf(_body.stir + 0.08 + dealt / 700.0, 0.9)
	if _noise_cd <= 0.0:
		_noise_cd = 0.10
		KineticAudio.play_world_3d("aurora_hit_0%d" % (randi() % 3 + 1), hit_pos, -9.0 + minf(dealt * 0.02, 4.0), 1.0, 0.10, 22.0, 140.0, KineticAudio.BUS_WORLD)
	var line := max_hp * BREAKS[_phase]
	if hp > line:
		return false
	if _phase < 2:
		hp = line
		_phase += 1
		_round = 0
		_begin(Act.BREAK)
		return false
	hp = 0.0
	_die(hit_pos, knockback)
	return true


func _die(_hit_pos: Vector3, _knockback: Vector3) -> void:
	if not is_alive:
		return
	is_alive = false
	_state = AIState.DEAD
	_passing = 0.0
	_begin(Act.PASS)
	for k in _knots:
		k.is_spawned = false
	if not arena_id.is_empty():
		get_tree().call_group(&"arena_barriers", &"check_arena_cleared", arena_id)


func _flat(p: Vector3) -> Vector3:
	return Vector3(p.x, _start_pos.y, p.z)


func _off() -> Vector3:
	return _flat(_player.global_position) - _start_pos


func _spot(p: Vector3, most: float = -1.0) -> Vector3:
	var off := _flat(p) - _start_pos
	off = off.limit_length(most if most > 0.0 else rim_r - 1.0)
	return _start_pos + off + Vector3(0.0, _strikes.get_ground(off.length()), 0.0)


func _hero(ahead: float) -> Vector3:
	var v := _player.velocity
	return _player.global_position + Vector3(v.x, 0.0, v.z).limit_length(20.0) * ahead


func _shake(amount: float) -> void:
	_player._shake_trauma = clampf(_player._shake_trauma + amount, 0.0, 1.0)


func _say(key: String, at: Vector3, vol: float, pitch: float = 1.0) -> void:
	KineticAudio.play_world_3d(key, at, vol, pitch, 0.04, 34.0, 220.0, KineticAudio.BUS_WORLD)


func _begin(which: Act) -> void:
	_act = which
	_beat = 0
	_beat_t = 0.0
	_act_t = 0.0
	_count = 0
	_lean = 0.0
	if which == Act.BREAK or which == Act.PASS:
		_strikes.clear()


func _next_act() -> void:
	var plan: Array = PLANS[_phase]
	var which: Act = OPENERS[_phase] if _round == 0 else plan[_round % plan.size()]
	_round += 1
	_begin(which)


func _go(beat: int) -> void:
	_beat = beat
	_beat_t = 0.0


func _morph(to: Form, size: float) -> void:
	_size_goal = size
	if _form == to:
		return
	_form = to
	_morph_t = 0.0
	_say("aurora_lash_0%d" % (randi() % 3 + 1), _core, -5.0, 0.62)


func _float_to(at: Vector3, fast: float) -> void:
	_goal = at
	_fast = fast


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _body == null:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	if _passing >= 0.0:
		_passing += delta
	if not is_spawned or not _shown:
		return
	_clock += delta
	_act_t += delta
	_beat_t += delta
	_morph_t += delta
	_touch_cd = maxf(0.0, _touch_cd - delta)
	_noise_cd = maxf(0.0, _noise_cd - delta)
	_hurt = maxf(0.0, _hurt - delta * 4.0)
	_body.stir = move_toward(_body.stir, 0.16, delta * 0.8)
	_pace = PACES[_phase]
	if not _player.is_dead or not is_alive or _act == Act.RISE:
		match _act:
			Act.RISE:
				_do_rise()
			Act.ROLL:
				_do_roll()
			Act.WHEEL:
				_do_wheel(delta)
			Act.RAIN:
				_do_rain()
			Act.BELL:
				_do_bell()
			Act.TIDE:
				_do_tide()
			Act.COIL:
				_do_coil()
			Act.GATES:
				_do_gates()
			Act.SPIRE:
				_do_spire()
			Act.SECTORS:
				_do_sectors()
			Act.BREAK:
				_do_break()
			Act.PASS:
				_do_pass(delta)
	_pos = _pos.move_toward(_goal, _fast * delta)
	_size = lerpf(_size, _size_goal, minf(1.0, delta * 3.0))
	_turning += delta * (1.0 + 0.25 * float(_phase))
	_strikes.advance(delta, _player if is_alive else null)
	if _act != Act.PASS:
		_shape()
	_body.advance(delta)
	_place_knots()
	if is_alive and not _player.is_dead:
		_harm()


func _shape() -> void:
	_forms.clock = _clock
	_forms.pull = lerpf(2.6, 13.0, smoothstep(0.0, 0.9, _morph_t))
	_forms.glow = lerpf(1.25, 0.95, smoothstep(0.0, 0.8, _morph_t))
	_forms.heat = clampf(_hurt * 0.55, 0.0, 0.5)
	var at := Transform3D(Basis.IDENTITY, _pos)
	match _form:
		Form.CROWN:
			_forms.begin(at, 1.0)
			_forms.crown(lerpf(46.0, 9.0, _open), lerpf(SKY_TALL, 12.0, _open), _turning * 0.5, 9, 0.06)
		Form.KNOT:
			_forms.begin(Transform3D(Basis(Vector3.RIGHT, _lean) * Basis(Vector3.UP, _turning * 0.5), _pos), _size)
			_forms.knot(_turning * 1.7)
		Form.WHEEL:
			_forms.begin(at, _size)
			_forms.wheel(_angle, 6, 0.0, 9.0)
		Form.LOOM:
			_forms.begin(Transform3D(Basis(Vector3.UP, _turning * 0.12), _pos), _size)
			_forms.loom(38.0, 30.0, _turning * 1.4, 10)
		Form.BELL:
			_forms.begin(at, _size)
			_forms.bell(_open * TAU, Vector3(_goal.x - _pos.x, 0.0, _goal.z - _pos.z).limit_length(4.0) * 0.25)
		Form.SPIRE:
			_forms.begin(at, _size)
			_forms.spire(_turning * 1.4, 26.0, 0.14 + 0.16 * sin(_clock * 0.9))
		Form.SHELL:
			_forms.begin(Transform3D(Basis(Vector3.UP, _turning * 0.4) * Basis(Vector3.RIGHT, _lean), _pos), _size)
			_forms.shell(1.0, _turning * 1.5)
		Form.RINGS:
			_forms.begin(at, _size)
			_forms.rings(_turning * 1.3, lerpf(0.75, 1.1, _open))
		Form.BLOOM:
			_forms.begin(at, _size)
			_forms.bloom(_open, 10, _angle)
	_forms.finish()
	if not _forms.hearts.is_empty():
		_core = _core.lerp(_forms.hearts[0], 0.25)


func _place_knots() -> void:
	var ready_now := is_alive and is_spawned and _act != Act.RISE and _act != Act.BREAK
	_star.global_position = _core
	_star.scale = Vector3.ONE * (2.1 + 0.25 * sin(_clock * 5.0) + 0.7 * _hurt) * (1.0 if _act != Act.BREAK else 1.8)
	_star_mat.set_shader_parameter(&"hurt", _hurt)
	_star_mat.set_shader_parameter(&"turn", _clock * 0.4)
	_star_mat.set_shader_parameter(&"power", 1.0)
	for i in _knots.size():
		var k := _knots[i]
		k.is_alive = is_alive
		k.is_spawned = ready_now
		k.global_position = _core if i == 0 else _body.get_point(PARTS[i - 1], 12)


func _harm() -> void:
	if _touch_cd > 0.0 or _act == Act.BREAK or _act == Act.RISE:
		return
	var at := _player.global_position + Vector3(0.0, 0.9, 0.0)
	if _core.distance_to(at) < 2.0:
		_touch_cd = 0.8
		_player.take_damage(13.0, _core, 11.0, NAME)


func _do_rise() -> void:
	match _beat:
		0:
			_form = Form.CROWN
			_open = 0.0
			_float_to(_start_pos + Vector3(0.0, 1.0, 0.0), 400.0)
			_morph_t = 0.0
			_say("aurora_cry_02", _start_pos + Vector3(0.0, 20.0, 0.0), 0.0, 0.8)
			_go(1)
		1:
			_open = smoothstep(0.3, 3.1, _beat_t)
			_morph_t = 0.35
			if _beat_t > 3.0:
				_morph(Form.KNOT, 1.15)
				_float_to(_start_pos + Vector3(0.0, 9.0, 0.0), 14.0)
				_say("aurora_burst", _start_pos + Vector3(0.0, 9.0, 0.0), 1.0, 1.0)
				_shake(0.5)
				_go(2)
		2:
			if _beat_t > 1.5:
				_next_act()


func _do_roll() -> void:
	var high := 4.6
	match _beat:
		0:
			_morph(Form.KNOT, 0.78)
			var off := _off()
			if off.length() < 2.0:
				off = Vector3(0.0, 0.0, 1.0)
			_from = _start_pos - off.normalized() * (floor_r - 3.0) + Vector3(0.0, high, 0.0)
			_float_to(_from, 34.0 * _pace)
			if _pos.distance_to(_from) < 1.0 or _beat_t > 1.5:
				_go(1)
		1:
			if _count == 0 and _beat_t < 0.25:
				return
			var aim := _flat(_hero(0.28)) - _flat(_pos)
			aim = aim.normalized() if aim.length() > 0.5 else Vector3.FORWARD
			var end := _flat(_pos) + aim * 48.0
			var off := end - _start_pos
			if off.length() > floor_r - 1.0:
				var p := _flat(_pos) - _start_pos
				var b := p.dot(aim)
				end = _flat(_pos) + aim * (-b + sqrt(maxf(0.0, b * b - p.length_squared() + pow(floor_r - 1.5, 2.0))))
			_to = end + Vector3(0.0, high, 0.0)
			var side := aim.cross(Vector3.UP)
			for k: float in [-1.0, 0.0, 1.0]:
				var q := _strikes.wall(_flat(_pos) + side * k * 1.9, end + side * k * 1.9, 0.0, 3.4, 0.78 / _pace, 0.42)
				if k != 0.0:
					q["quiet"] = true
			_say("aurora_warn", _pos, -6.0, 1.0)
			_go(2)
		2:
			_lean = -0.5 * smoothstep(0.0, 0.6, _beat_t)
			if _beat_t > 0.78 / _pace:
				_float_to(_to, 105.0)
				_say("aurora_cry_0%d" % (randi() % 3 + 1), _pos, -3.0, 1.5)
				_go(3)
		3:
			if _pos.distance_to(_to) < 0.8 or _beat_t > 0.8:
				_shake(0.25)
				if _phase > 0:
					_strikes.ring(_flat(_pos), 1.0, 30.0, 1.7, 1.0, 0.05)
				_count += 1
				_go(4)
		4:
			_lean = move_toward(_lean, 0.0, 0.02)
			if _beat_t > (1.15 if _count < 3 + _phase else 1.7) / _pace:
				if _count < 3 + _phase:
					_go(1)
				else:
					_next_act()


func _spokes(arms: int, rate: float, hold: float, warn: float) -> void:
	for i in arms:
		var a := _angle + TAU * float(i) / float(arms)
		var is_low := i % 2 == 0
		var q := _strikes.spoke(_start_pos, a, 2.6, floor_r + 0.4, 0.0 if is_low else 1.12, 1.15 if is_low else 5.0, warn, hold, rate)
		if i > 0:
			q["quiet"] = true


func _do_wheel(delta: float) -> void:
	match _beat:
		0:
			_morph(Form.WHEEL, 2.15)
			_float_to(_start_pos + Vector3(0.0, 1.3, 0.0), 22.0 * _pace)
			_angle += delta * 0.8
			if _beat_t > 1.1 / _pace:
				_way_sign = -1.0 if _rng.randf() < 0.5 else 1.0
				var arms := 4 if _phase < 2 else 6
				_spokes(arms, 0.78 * _pace * _way_sign, 6.2, 1.1 / _pace)
				_say("aurora_warn", _start_pos + Vector3.UP * 2.0, -5.0, 0.8)
				_go(1)
		1:
			if _beat_t > 1.1 / _pace:
				_angle += delta * 0.78 * _pace * _way_sign
			if _beat_t > 1.6 + 1.25 * float(_count) and _off().length() > floor_r - 0.5:
				_count += 1
				_strikes.ray(_spot(_hero(0.25)), 1.9, 0.6, 0.5)
			if _beat_t > 7.4:
				_go(2)
		2:
			_angle += delta * 0.6 * _way_sign
			if _beat_t > 1.2 / _pace:
				_next_act()


func _do_rain() -> void:
	match _beat:
		0:
			_morph(Form.LOOM, 1.0)
			_float_to(_start_pos + Vector3(0.0, 13.0, 0.0), 26.0)
			if _beat_t > 1.1 / _pace:
				_say("aurora_cry_03", _pos, -3.0, 1.1)
				_go(1)
		1:
			var step := 0.40 / _pace
			if _beat_t > step * float(_count):
				var warn := 0.66 / _pace
				_strikes.ray(_spot(_hero(0.55)), 1.9, warn, 0.42)
				if _count % 4 == 3:
					var a := _rng.randf() * TAU
					for k in 2 + _phase:
						var w := a + TAU * float(k) / float(2 + _phase)
						_strikes.ray(_spot(_hero(0.2) + Vector3(sin(w), 0.0, cos(w)) * 5.6), 1.7, warn + 0.12, 0.4)["quiet"] = true
				_count += 1
			if _count >= 13 + 2 * _phase:
				_go(2)
		2:
			_float_to(_start_pos + Vector3(0.0, 7.0, 0.0), 12.0)
			if _beat_t > 1.9 / _pace:
				_next_act()


func _do_bell() -> void:
	var step := 1.45 / _pace
	match _beat:
		0:
			_morph(Form.BELL, 0.95)
			_open = 0.25
			_float_to(_start_pos + _off().limit_length(floor_r - 7.0) * 0.4 + Vector3(0.0, 10.6, 0.0), 26.0)
			if _beat_t > 1.3 / _pace:
				_go(1)
		1:
			var at := _start_pos + _off().limit_length(floor_r - 6.0) + Vector3(0.0, 10.2, 0.0)
			_float_to(at, 5.4 * _pace)
			_open = 0.25 + _beat_t / step
			if _beat_t > step * float(_count + 1):
				_count += 1
				_strikes.ring(_flat(_pos), 2.0, 34.0, 1.95 / _pace, 1.0, 0.16)
				if _phase == 2:
					_strikes.ring(_flat(_pos), 0.5, 32.0, 1.95 / _pace, 1.0, 0.72)["quiet"] = true
				_say("aurora_lash_0%d" % (randi() % 3 + 1), _flat(_pos), -2.0, 0.55)
			if _count >= 5:
				_go(2)
		2:
			_open = 0.25 + 0.05 * sin(_beat_t * 4.0)
			_float_to(Vector3(_pos.x, _start_pos.y + 8.0, _pos.z), 6.0)
			if _beat_t > 1.9 / _pace:
				_next_act()


func _do_tide() -> void:
	var hold := 2.3
	var warn := (2.3 if _phase == 0 else 1.85) / _pace
	match _beat:
		0:
			_morph(Form.SPIRE, 0.85)
			_float_to(_start_pos, 30.0)
			if _beat_t > 0.9 / _pace:
				_go(1)
		1:
			if _beat_t > (warn + hold + 0.15) * float(_count):
				if _count % 2 == 0:
					_strikes.tide(0.0, floor_r + 0.4, 1.3, warn, hold)
				else:
					_strikes.tide(floor_r - 0.6, rim_r + 1.5, 2.2, warn, hold)
				_say("aurora_warn", _player.global_position, -3.0, 0.72 if _count % 2 == 0 else 1.25)
				_count += 1
				if _count >= (2 if _phase == 0 else 3):
					_go(2)
		2:
			if _beat_t > warn + hold + 1.3 / _pace:
				_next_act()


func _do_coil() -> void:
	match _beat:
		0:
			_morph(Form.SHELL, 1.5)
			_lean = 0.25
			_float_to(_start_pos + Vector3(0.0, 10.5, 0.0), 24.0)
			if _beat_t > 1.2 / _pace:
				_go(1)
		1:
			var step := 2.75 / _pace
			if _beat_t > step * float(_count):
				var at := _start_pos + _off().limit_length(floor_r - 9.0)
				var gap_at := _rng.randf() * TAU
				var turning := (0.55 if _rng.randf() < 0.5 else -0.55) * _pace
				_strikes.ring(at, 12.5, 1.0, 2.5 / _pace, 3.6, 0.55 / _pace, gap_at, 1.15 - 0.12 * float(_phase), turning)
				_say("aurora_warn", at, -3.0, 0.95)
				_count += 1
				if _count >= 3 + (1 if _phase == 2 else 0):
					_go(2)
		2:
			if _beat_t > 3.0 / _pace + 1.4:
				_next_act()


func _do_gates() -> void:
	match _beat:
		0:
			_morph(Form.RINGS, 1.05)
			_open = 0.5 + 0.5 * sin(_clock * 2.0)
			_angle = roundf(_rng.randf() * 4.0) * PI * 0.5 + PI * 0.25
			_float_to(_start_pos - _way_of(_angle) * (rim_r - 7.0) + Vector3(0.0, 12.0, 0.0), 40.0)
			_go(1)
		1:
			_open = 0.5 + 0.5 * sin(_clock * 2.0)
			if _beat_t > 1.4 / _pace:
				_go(2)
		2:
			_open = 0.5 + 0.5 * sin(_clock * 2.0)
			var step := 1.55 / _pace
			if _beat_t > step * float(_count):
				var way := _way_of(_angle)
				var side := way.cross(Vector3.UP)
				var half := rim_r + 2.0
				var at := _start_pos - way * (rim_r - 2.0)
				var door := lerpf(-11.0, 11.0, _rng.randf())
				var wide := 2.9
				var hold := (2.0 * rim_r - 2.0) / (15.0 * _pace)
				_strikes.wall(at - side * half, at + side * (door - wide), 0.0, 11.5, 0.9 / _pace, hold, way * 15.0 * _pace)
				_strikes.wall(at + side * (door + wide), at + side * half, 0.0, 11.5, 0.9 / _pace, hold, way * 15.0 * _pace)["quiet"] = true
				_count += 1
				if _count >= 5:
					_go(3)
		3:
			_open = 0.5 + 0.5 * sin(_clock * 2.0)
			_float_to(_start_pos + Vector3(0.0, 8.0, 0.0), 10.0)
			if _beat_t > 4.4 / _pace:
				_next_act()


static func _way_of(yaw: float) -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func _do_spire() -> void:
	match _beat:
		0:
			_morph(Form.SPIRE, 1.0)
			_float_to(_start_pos, 34.0)
			if _beat_t > 1.0 / _pace:
				_angle = _rng.randf() * TAU
				_way_sign = -_way_sign
				_spokes(4, 1.02 * _pace * _way_sign, 6.0, 1.1 / _pace)
				_say("aurora_warn", _start_pos + Vector3.UP * 3.0, -3.0, 1.0)
				_go(1)
		1:
			if _beat_t > 1.8 + 1.05 * float(_count) and _beat_t < 6.6:
				_count += 1
				_strikes.ray(_spot(_hero(0.5)), 1.8, 0.66 / _pace, 0.4)
			if _beat_t > 8.2:
				_next_act()


func _do_sectors() -> void:
	match _beat:
		0:
			_morph(Form.BLOOM, 2.1)
			_open = smoothstep(0.0, 1.2, _beat_t)
			_float_to(_start_pos + Vector3(0.0, 0.4, 0.0), 30.0)
			if _beat_t > 1.4 / _pace:
				_angle = _rng.randf() * TAU
				_go(1)
		1:
			_open = 1.0 - 0.18 * maxf(0.0, sin(_beat_t * 5.0))
			var step := 1.28 / _pace
			if _beat_t > step * float(_count):
				var wide := TAU / 8.0
				for k in 4:
					var a := _angle + wide * (float(k) * 2.0 + float(_count % 2))
					var q := _strikes.sector(a, wide * 0.94, rim_r, 1.9, 0.86 / _pace, 0.40)
					if k > 0 and not q.is_empty():
						q["quiet"] = true
				_say("aurora_warn", _start_pos, -6.0, 1.0 if _count % 2 == 0 else 1.2)
				_count += 1
				if _count >= 6:
					_go(2)
		2:
			_open = move_toward(_open, 0.35, 0.008)
			if _beat_t > 2.8 / _pace:
				_next_act()


func _do_break() -> void:
	match _beat:
		0:
			_say("aurora_burst", _core, 3.0, 0.9 - 0.08 * float(_phase))
			_say("aurora_cry_0%d" % (_phase + 1), _core, 1.0, 0.9)
			_shake(0.7)
			_morph(Form.BLOOM, 2.6)
			_open = 0.0
			_float_to(_start_pos + Vector3(0.0, 4.0, 0.0), 26.0)
			_song.pitch_scale = 1.0 + 0.045 * float(_phase)
			_song.volume_db = -11.0 + 1.5 * float(_phase)
			_go(1)
		1:
			_open = smoothstep(0.2, 1.5, _beat_t)
			_angle += 0.02
			_body.stir = 0.7
			if _beat_t > 1.9:
				_morph(Form.RINGS, 1.5)
				_go(2)
		2:
			_open = 0.3
			if _beat_t > 1.1:
				_next_act()


func _do_pass(delta: float) -> void:
	var t := _act_t
	match _beat:
		0:
			_say("aurora_fade", _start_pos + Vector3(0.0, 10.0, 0.0), 3.0, 1.0)
			_say("aurora_burst", _core, 1.0, 1.1)
			_shake(0.6)
			_float_to(_start_pos + Vector3(0.0, 0.5, 0.0), 20.0)
			_go(1)
	_song.volume_linear = move_toward(_song.volume_linear, 0.0, delta * 0.05)
	_forms.clock = _clock
	_forms.heat = 0.0
	_forms.pull = lerpf(2.4, 5.0, smoothstep(0.0, 1.5, t))
	_forms.glow = 1.25
	var rise := smoothstep(1.4, 9.0, t)
	var size := lerpf(1.0, 5.6, smoothstep(0.6, 4.0, t))
	_forms.begin(Transform3D(Basis.IDENTITY, _start_pos + Vector3(0.0, 190.0 * rise * rise, 0.0)), 1.0)
	_forms.spire(_turning * (1.4 + 2.0 * smoothstep(0.0, 3.0, t)), 26.0 * size, 0.1 + 0.7 * smoothstep(0.5, 5.0, t))
	_forms.finish()
	for i in AuroraForms.RIBBONS:
		var late := 2.6 + 0.62 * float((i * 5) % AuroraForms.RIBBONS)
		if t > late:
			_body._glow_goal[i] *= 1.0 - smoothstep(late, late + 2.4, t)
	_core = _core.lerp(_forms.hearts[0], minf(1.0, delta * 1.6))
	if t > GONE_AT:
		_shown = false
		_star.visible = false
		_body.clear()
		_song.stop()
