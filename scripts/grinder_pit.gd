@tool
class_name GrinderPit
extends BunkerRig


const STEEL: Material = preload("res://materials/bunker_steel.tres")
const LABEL := "THE CRUSHER"

@export var size: Vector2 = Vector2(6.0, 4.0)
@export var spin: float = 3.4

var _drums: Array[Node3D] = []
var _loop: AudioStreamPlayer3D


func _build() -> void:
	_drums.clear()
	var radius := size.y * 0.25 - 0.1
	for s: float in [-1.0, 1.0]:
		var drum := Node3D.new()
		drum.position = Vector3(0.0, -1.5, s * size.y * 0.25)
		add_child(drum)
		var core := CylinderMesh.new()
		core.top_radius = radius * 0.72
		core.bottom_radius = radius * 0.72
		core.height = size.x
		core.radial_segments = 12
		_add_mesh(core, MovingPaint.of(STEEL), Vector3.ZERO, drum).rotation.z = PI * 0.5
		var teeth := MultiMesh.new()
		teeth.transform_format = MultiMesh.TRANSFORM_3D
		var tooth := PrismMesh.new()
		tooth.size = Vector3(0.34, 0.44, 0.24)
		teeth.mesh = tooth
		var rows := maxi(3, int(size.x / 0.7))
		teeth.instance_count = rows * 6
		for i in rows:
			for k in 6:
				var turn := Basis(Vector3.RIGHT, TAU * (float(k) + 0.5 * float(i % 2)) / 6.0)
				var x := (float(i) + 0.5) / float(rows) * size.x - size.x * 0.5
				teeth.set_instance_transform(i * 6 + k, Transform3D(turn, Vector3(x, 0.0, 0.0) + turn * Vector3(0.0, radius * 0.72 + 0.18, 0.0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = teeth
		mi.material_override = MovingPaint.of(STEEL)
		drum.add_child(mi)
		_drums.append(drum)
	_add_lamp(Vector3(size.x * 0.5 - 0.4, -0.5, 0.0), Color(1.0, 0.30, 0.14), 9.0, 2.0)
	if Engine.is_editor_hint():
		return
	_loop = AudioStreamPlayer3D.new()
	_loop.stream = KineticAudio.get_loop("res://assets/audio/bunker/fan_loop.wav")
	_loop.bus = KineticAudio.BUS_WORLD
	_loop.unit_size = 7.0
	_loop.max_distance = 46.0
	_loop.volume_db = -5.0
	_loop.pitch_scale = 0.45
	add_child(_loop)
	_loop.play(randf() * 2.0)


func _run(delta: float) -> void:
	if _player.global_position.distance_to(global_position) > 90.0:
		return
	_drums[0].rotation.x += spin * delta
	_drums[1].rotation.x -= spin * delta
	if _player.is_dead:
		return
	var at := to_local(_player.global_position)
	if absf(at.x) > size.x * 0.5 or absf(at.z) > size.y * 0.5 - 0.1 or at.y > -0.45 or at.y < -5.0:
		return
	_player._shake_trauma = 1.0
	KineticAudio.play_world_3d("press_slam", _player.global_position, 2.0, 1.1, 0.0, 14.0, 80.0, KineticAudio.BUS_WORLD)
	_player.take_damage(400.0, global_position, 0.0, LABEL)
