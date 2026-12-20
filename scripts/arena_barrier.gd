@tool
class_name ArenaBarrier
extends StaticBody3D


@export var arena_id: String = "c3_arena_1"
@export var barrier_size: Vector3 = Vector3(16.0, 12.0, 1.2):
	set(v):
		barrier_size = v
		if is_inside_tree():
			_rebuild_visuals()
@export var barrier_label: String = "ARENA LOCKED"

var _is_open: bool = false
var _field_mesh: MeshInstance3D
var _field_mat: StandardMaterial3D
var _label_3d: Label3D
var _col: CollisionShape3D
var _exit_area: Area3D
var _check_accum: float = 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rebuild_visuals()
	if not Engine.is_editor_hint():
		add_to_group(&"arena_barriers")
		_refresh_status(false)


func _rebuild_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	_field_mat = StandardMaterial3D.new()
	_field_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_field_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_field_mat.albedo_color = Color(1.0, 0.18, 0.22, 0.42)
	_field_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_field_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = barrier_size
	_field_mesh.mesh = bm
	_field_mesh.material_override = _field_mat
	_field_mesh.position = Vector3(0.0, barrier_size.y * 0.5, 0.0)
	add_child(_field_mesh)

	_label_3d = Label3D.new()
	_label_3d.text = barrier_label
	_label_3d.position = Vector3(0.0, barrier_size.y * 0.55, barrier_size.z * 0.65)
	_label_3d.font_size = 34
	_label_3d.pixel_size = 0.012
	_label_3d.modulate = Color(1.0, 0.32, 0.28)
	_label_3d.outline_modulate = Color(0.05, 0.06, 0.08, 0.95)
	_label_3d.outline_size = 12
	_label_3d.double_sided = true
	add_child(_label_3d)

	_col = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = barrier_size
	_col.shape = bs
	_col.position = Vector3(0.0, barrier_size.y * 0.5, 0.0)
	add_child(_col)

	if not Engine.is_editor_hint():
		_exit_area = Area3D.new()
		_exit_area.name = "ArenaExitClearArea"
		_exit_area.collision_layer = 0
		_exit_area.collision_mask = 2
		_exit_area.body_entered.connect(_on_exit_body_entered)
		add_child(_exit_area)

		var ex_col := CollisionShape3D.new()
		var ex_box := BoxShape3D.new()
		ex_box.size = Vector3(barrier_size.x + 16.0, barrier_size.y + 18.0, 10.0)
		ex_col.shape = ex_box
		ex_col.position = Vector3(0.0, barrier_size.y * 0.5 + 4.0, -4.5)
		_exit_area.add_child(ex_col)


func _on_exit_body_entered(body: Node3D) -> void:
	if not _is_open:
		return
	if body is PlayerController:
		var p := body as PlayerController
		if not p.perks.is_empty():
			p.clear_perks()
			p.kinetic_event.emit("LEFT ARENA - PERKS CLEARED", 0.0, 0.35, p.global_position)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _is_open:
		return
	_check_accum += delta
	if _check_accum >= 0.25:
		_check_accum = 0.0
		_refresh_status(true)


func check_arena_cleared(changed_arena_id: String) -> void:
	if changed_arena_id == arena_id:
		_refresh_status(true)


func reset_barrier() -> void:
	_is_open = false
	collision_layer = 1
	if _field_mesh != null:
		_field_mesh.visible = true
	if _field_mat != null:
		_field_mat.albedo_color = Color(1.0, 0.18, 0.22, 0.42)
	if _label_3d != null:
		_label_3d.modulate = Color(1.0, 0.32, 0.28)
	_refresh_status(false)


func _refresh_status(allow_open_feedback: bool) -> void:
	var remaining := 0
	var spawned_count := 0
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e.arena_id == arena_id and e.is_alive:
			remaining += 1
			if e.is_spawned:
				spawned_count += 1

	if remaining <= 0 and not _is_open:
		_is_open = true
		collision_layer = 0
		if _field_mesh != null:
			_field_mesh.visible = false
		if _label_3d != null:
			_label_3d.text = "ARENA CLEARED - PROCEED"
			_label_3d.modulate = Color(0.24, 1.0, 0.65)
		if allow_open_feedback:
			var p := get_tree().root.find_child("Player", true, false) as PlayerController
			if p != null:
				p.on_arena_cleared()
				p.kinetic_event.emit("ARENA CLEARED!  FULL INTEGRITY", 0.0, 0.95, global_position)
	elif not _is_open and _label_3d != null:
		if spawned_count <= 0:
			_label_3d.text = "%s\nENTER ARENA TO ENGAGE (%d HOSTILES)" % [barrier_label, remaining]
		else:
			_label_3d.text = "%s\nHOSTILES REMAINING: %d" % [barrier_label, remaining]
