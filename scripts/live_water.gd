@tool
class_name LiveWater
extends BunkerRig


const WATER: Material = preload("res://materials/bunker_water.tres")
const LABEL := "LIVE WATER"
const TRAILS := 6
const LINKS := 5
const LIVE := Color(0.72, 0.84, 1.0)
const SAFE := Color(0.50, 1.0, 0.46)
const WRECK: Texture2D = preload("res://assets/sprites/abstract_enemies/0_signal_wraith/death.png")
const WRECK_WIDE := 2.9

@export var size: Vector2 = Vector2(6.0, 10.0)
@export var cable_from: Vector3 = Vector3(2.6, 6.0, 0.0)
@export var channel: String = ""
@export var wrecks: PackedVector3Array = PackedVector3Array()

var _arcs: MultiMesh
var _glow: OmniLight3D
var _jolt_t: float = 0.0
var _loop: AudioStreamPlayer3D
var _switches: Array[BunkerSwitch] = []
var _searched: bool = false
var _was_live: bool = true
var _bodies: Array[Sprite3D] = []


func _build() -> void:
	LiveCable.make_paint()
	var top := PlaneMesh.new()
	top.size = size
	_add_mesh(top, WATER, Vector3.ZERO)
	var from := cable_from
	var to := Vector3(cable_from.x * 0.45, -0.1, cable_from.z)
	for i in 7:
		var f := float(i + 1) / 7.0
		var next := cable_from.lerp(to, f) + Vector3(sin(f * PI) * 0.5, -sin(f * PI) * 0.5, sin(f * TAU) * 0.12)
		var bit := CylinderMesh.new()
		bit.top_radius = 0.09
		bit.bottom_radius = 0.09
		bit.height = from.distance_to(next) + 0.05
		bit.radial_segments = 6
		bit.rings = 1
		var up := (next - from).normalized()
		var side := up.cross(Vector3(0.31, 0.2, 0.93)).normalized()
		_add_mesh(bit, LiveCable._rubber if i < 6 else LiveCable._copper, Vector3.ZERO).transform = Transform3D(Basis(side, up, side.cross(up)), (from + next) * 0.5)
		from = next
	_bodies.clear()
	for at in wrecks:
		var body := Sprite3D.new()
		body.texture = WRECK
		body.pixel_size = WRECK_WIDE / float(WRECK.get_width())
		body.offset = Vector2(0.0, float(WRECK.get_height()) * 0.5)
		body.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		body.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		body.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		body.shaded = true
		body.modulate = Color(0.50, 0.50, 0.46)
		body.position = at
		add_child(body)
		_bodies.append(body)
	if Engine.is_editor_hint():
		return
	_arcs = LiveCable.make_arcs(TRAILS * LINKS)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _arcs
	mi.material_override = LiveCable._arc_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_glow = OmniLight3D.new()
	_glow.light_color = LIVE
	_glow.omni_range = 11.0
	_glow.position = Vector3(to.x, 1.0, to.z)
	_glow.distance_fade_enabled = true
	_glow.distance_fade_begin = 70.0
	_glow.distance_fade_length = 20.0
	add_child(_glow)
	_loop = AudioStreamPlayer3D.new()
	_loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/laser_loop.wav")
	_loop.bus = KineticAudio.BUS_WORLD
	_loop.unit_size = 6.0
	_loop.max_distance = 40.0
	_loop.volume_db = -7.0
	add_child(_loop)
	_loop.play(randf() * 2.0)


func _get_safe_sec() -> float:
	if channel.is_empty():
		return 0.0
	if not _searched:
		_searched = true
		_switches = BunkerSwitch.find(get_tree(), channel)
	var best := 0.0
	for s in _switches:
		best = maxf(best, s.get_left_sec())
	return best


func _run(delta: float) -> void:
	var gap := _player.global_position.distance_to(global_position)
	if gap > 100.0:
		return
	var safe := _get_safe_sec()
	var live := safe <= 0.0
	if live != _was_live:
		_was_live = live
		KineticAudio.play_world_3d("lamp_fizz" if live else "blast_door_unlatch", _player.global_position, 1.0, 0.7 if live else 0.6, 0.03, 20.0, 100.0, KineticAudio.BUS_WORLD)
	_loop.stream_paused = not live
	if not live and (safe > 1.0 or randf() > 0.25):
		_arcs.visible_instance_count = 0
		_glow.light_color = SAFE
		_glow.light_energy = 0.7
		for i in _bodies.size():
			_bodies[i].position = wrecks[i]
			_bodies[i].rotation.z = 0.0
		return
	_arcs.visible_instance_count = -1
	_glow.light_color = LIVE
	_jolt_t -= delta
	if _jolt_t <= 0.0:
		_jolt_t = randf_range(0.04, 0.09)
		_glow.light_energy = randf_range(1.2, 3.2)
		for i in _bodies.size():
			_bodies[i].position = wrecks[i] + Vector3(randf_range(-0.07, 0.07), randf_range(0.0, 0.16), randf_range(-0.07, 0.07))
			_bodies[i].rotation.z = randf_range(-0.16, 0.16)
		for k in TRAILS:
			var a := Vector3(cable_from.x * 0.45, 0.04, cable_from.z) if k < 3 else Vector3(randf_range(-0.45, 0.45) * size.x, 0.04, randf_range(-0.45, 0.45) * size.y)
			if k > 3 and k - 4 < _bodies.size():
				a = Vector3(wrecks[k - 4].x, 0.04, wrecks[k - 4].z)
			var way := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0) * size.y / size.x)
			for i in LINKS:
				var b := a + way * 0.55 + Vector3(randf_range(-0.4, 0.4), 0.0, randf_range(-0.4, 0.4))
				b.x = clampf(b.x, size.x * -0.5, size.x * 0.5)
				b.z = clampf(b.z, size.y * -0.5, size.y * 0.5)
				b.y = randf_range(0.02, 0.14)
				LiveCable.put_arc(_arcs, k * LINKS + i, a, b, randf_range(0.02, 0.045))
				a = b
	if _player.is_dead or not live:
		return
	var at := to_local(_player.global_position)
	if absf(at.x) > size.x * 0.5 or absf(at.z) > size.y * 0.5 or at.y > 0.12 or at.y < -2.5:
		return
	_player._shake_trauma = 1.0
	KineticAudio.play_world_3d("laser_burn", _player.global_position, 1.0, 0.8, 0.05, 12.0, 60.0, KineticAudio.BUS_WORLD)
	_player.take_damage(400.0, global_position, 0.0, LABEL)
