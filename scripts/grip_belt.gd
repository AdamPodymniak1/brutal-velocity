@tool
class_name GripBelt
extends Node3D


const STEEL: Material = preload("res://materials/rust_steel.tres")
const LINK := 2.1
const FILL := 0.47
const NEAR := 130.0

@export var high: float = 16.0
@export var wheel: float = 2.6
@export var wide: float = 5.0
@export var pace: float = 4.0

var _clock: float = 0.0
var _plates: Array[GripPlate] = []
var _drums: Array[Node3D] = []
var _step: float = LINK
var _hum: AudioStreamPlayer3D
var _player: PlayerController


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_plates.clear()
	_drums.clear()
	var count := maxi(4, int(round(get_loop() / LINK)))
	_step = get_loop() / float(count)
	for i in count:
		var plate := GripPlate.new()
		plate.left = PackedVector3Array([Vector3(-wide * 0.5, 0.0, _step * FILL), Vector3(-wide * 0.5, 0.0, -_step * FILL)])
		plate.right = PackedVector3Array([Vector3(wide * 0.5, 0.0, _step * FILL), Vector3(wide * 0.5, 0.0, -_step * FILL)])
		plate.guarded = false
		plate.turning = true
		add_child(plate)
		_plates.append(plate)
	for y: float in [high * 0.5, -high * 0.5]:
		_add_drum(y)
	_place()
	if Engine.is_editor_hint():
		return
	add_to_group(&"resettable_set_pieces")
	_hum = KineticAudio.attach_loop_3d(self, "drum_turn", -14.0, 12.0, 60.0)


func get_loop() -> float:
	return 2.0 * high + TAU * wheel


func _add_drum(y: float) -> void:
	var hub := Node3D.new()
	hub.position.y = y
	add_child(hub)
	_drums.append(hub)
	var paint := MovingPaint.of(STEEL)
	for x: float in [-wide * 0.5 + 0.35, 0.0, wide * 0.5 - 0.35]:
		for k in 4:
			var spoke := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.22, (wheel - 0.24) * 2.0, 0.34)
			spoke.mesh = box
			spoke.material_override = paint
			spoke.transform = Transform3D(Basis(Vector3.RIGHT, PI * float(k) / 4.0), Vector3(x, 0.0, 0.0))
			hub.add_child(spoke)
	var axle := MeshInstance3D.new()
	var rod := CylinderMesh.new()
	rod.top_radius = 0.34
	rod.bottom_radius = 0.34
	rod.height = wide + 1.6
	rod.radial_segments = 10
	axle.mesh = rod
	axle.material_override = paint
	axle.rotation.z = PI * 0.5
	hub.add_child(axle)


func get_seat(far: float) -> Transform3D:
	var s := fposmod(far, get_loop())
	var turn := PI * wheel
	var at := Vector3.ZERO
	var out := Vector3.BACK
	var along := Vector3.UP
	if s < high:
		at = Vector3(0.0, s - high * 0.5, wheel)
	elif s < high + turn:
		var b := (s - high) / wheel
		out = Vector3(0.0, sin(b), cos(b))
		along = Vector3(0.0, cos(b), -sin(b))
		at = Vector3(0.0, high * 0.5, 0.0) + out * wheel
	elif s < high * 2.0 + turn:
		out = Vector3.FORWARD
		along = Vector3.DOWN
		at = Vector3(0.0, high * 0.5 - (s - high - turn), -wheel)
	else:
		var b := (s - high * 2.0 - turn) / wheel
		out = Vector3(0.0, -sin(b), -cos(b))
		along = Vector3(0.0, -cos(b), sin(b))
		at = Vector3(0.0, -high * 0.5, 0.0) + out * wheel
	return Transform3D(Basis(out.cross(-along), out, -along), at)


func _place() -> void:
	for i in _plates.size():
		_plates[i].transform = get_seat(float(i) * _step + _clock * pace)
	for hub in _drums:
		hub.rotation.x = -_clock * pace / wheel


func reset_set_piece() -> void:
	_clock = 0.0
	_place()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open or _player.global_position.distance_to(global_position) > NEAR:
		return
	_clock += delta
	_place()
