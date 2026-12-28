@tool
class_name TriggerHatch
extends StaticBody3D


const HATCH_MATERIAL: Material = preload("res://materials/rust_steel.tres")
const TRIM_MATERIAL: Material = preload("res://materials/slide_hazard.tres")

@export var hatch_size: Vector3 = Vector3(10.0, 1.0, 8.0):
	set(v):
		hatch_size = v
		if is_inside_tree():
			_rebuild()
@export var open_offset: Vector3 = Vector3(12.0, 0.0, 0.0)
@export var open_sec: float = 0.7
@export var close_after_sec: float = 0.0
@export var trigger_center: Vector3 = Vector3(0.0, 0.0, -60.0):
	set(v):
		trigger_center = v
		if is_inside_tree():
			_rebuild()
@export var trigger_size: Vector3 = Vector3(14.0, 8.0, 6.0):
	set(v):
		trigger_size = v
		if is_inside_tree():
			_rebuild()
@export var show_sensor: bool = true
@export var open_message: String = "HATCH OPEN"

var _is_open: bool = false
var _slide: float = 0.0
var _open_t: float = 0.0
var _visual: Node3D
var _col: CollisionShape3D
var _sensor_mat: StandardMaterial3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"no_wallrun")
	_rebuild()
	if not Engine.is_editor_hint():
		add_to_group(&"resettable_set_pieces")


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_visual = Node3D.new()
	add_child(_visual)
	_visual.add_child(_make_box(hatch_size, HATCH_MATERIAL, Vector3.ZERO))
	var thin := hatch_size.min_axis_index()
	for i in 3:
		var bar := hatch_size
		bar[thin] = hatch_size[thin] + 0.12
		var along := Vector3.AXIS_X if thin != Vector3.AXIS_X else Vector3.AXIS_Z
		bar[along] = 0.55
		var pos := Vector3.ZERO
		pos[along] = (float(i) - 1.0) * hatch_size[along] * 0.33
		_visual.add_child(_make_box(bar, TRIM_MATERIAL, pos))
	_col = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = hatch_size
	_col.shape = shape
	add_child(_col)
	if show_sensor:
		_build_sensor()
	if Engine.is_editor_hint():
		return
	var area := Area3D.new()
	area.collision_layer = 0
	area.collision_mask = 2
	area.position = trigger_center
	var acol := CollisionShape3D.new()
	var abox := BoxShape3D.new()
	abox.size = trigger_size
	acol.shape = abox
	area.add_child(acol)
	area.body_entered.connect(_on_body_entered)
	add_child(area)


func _make_box(size: Vector3, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	return mi


func _build_sensor() -> void:
	_sensor_mat = StandardMaterial3D.new()
	_sensor_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sensor_mat.albedo_color = Color(1.0, 0.74, 0.34)
	var flat_sensor := trigger_size.y <= trigger_size.z
	var a := trigger_size.x
	var b := trigger_size.z if flat_sensor else trigger_size.y
	for s: float in [-1.0, 1.0]:
		var off_b := Vector3(0.0, 0.0, s * b * 0.5) if flat_sensor else Vector3(0.0, s * b * 0.5, 0.0)
		var size_b := Vector3(a + 0.4, 0.4, 0.4)
		add_child(_make_box(size_b, _sensor_mat, trigger_center + off_b))
		var size_a := Vector3(0.4, 0.4, b) if flat_sensor else Vector3(0.4, b, 0.4)
		add_child(_make_box(size_a, _sensor_mat, trigger_center + Vector3(s * a * 0.5, 0.0, 0.0)))


func reset_set_piece() -> void:
	_is_open = false
	_slide = 0.0
	_apply_slide()


func _on_body_entered(body: Node3D) -> void:
	var player := body as PlayerController
	if player == null:
		return
	_open_t = 0.0
	if _is_open:
		return
	_is_open = true
	KineticAudio.play_world_3d("blast_door_unlatch", player.global_position, 1.0, 0.92, 0.04, 40.0, 260.0, KineticAudio.BUS_WORLD)
	player.kinetic_event.emit(open_message, 0.0, 0.7, player.global_position)


func _apply_slide() -> void:
	_visual.position = open_offset * smoothstep(0.0, 1.0, _slide)
	_col.disabled = _slide > 0.35
	if _sensor_mat != null:
		_sensor_mat.albedo_color = Color(1.0, 0.74, 0.34).lerp(Color(0.62, 0.92, 0.72), _slide)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _is_open and close_after_sec > 0.0:
		_open_t += delta
		if _open_t >= close_after_sec:
			_is_open = false
	var goal := 1.0 if _is_open else 0.0
	if not is_equal_approx(goal, _slide):
		_slide = move_toward(_slide, goal, delta / maxf(open_sec, 0.05))
		_apply_slide()
