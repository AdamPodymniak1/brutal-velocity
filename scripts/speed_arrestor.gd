@tool
class_name SpeedArrestor
extends Area3D


@export var field_size: Vector3 = Vector3(6.0, 18.0, 22.0):
	set(v):
		field_size = v
		if is_inside_tree():
			_rebuild_visuals()
@export var min_exit_speed: float = 20.0
@export var max_exit_speed: float = 30.0
@export var field_color: Color = Color(1.0, 0.48, 0.14):
	set(v):
		field_color = v
		if is_inside_tree():
			_rebuild_visuals()

var _cooldown: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	_rebuild_visuals()
	if not Engine.is_editor_hint():
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)


func _rebuild_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var vis := MeshInstance3D.new()
	vis.name = "FieldMesh"
	var bm := BoxMesh.new()
	bm.size = field_size
	vis.mesh = bm

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(field_color.r, field_color.g, field_color.b, 0.22)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vis.material_override = mat
	vis.position = Vector3(0.0, field_size.y * 0.5, 0.0)
	add_child(vis)

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = Color(0.14, 0.14, 0.16)
	frame_mat.emission_enabled = true
	frame_mat.emission = field_color
	frame_mat.emission_energy_multiplier = 1.6

	var half_z := field_size.z * 0.5
	for sz in [-half_z, half_z]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.55, field_size.y, 0.55)
		post.mesh = pm
		post.material_override = frame_mat
		post.position = Vector3(0.0, field_size.y * 0.5, sz)
		add_child(post)

	var top_bar := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(0.65, 0.65, field_size.z + 0.55)
	top_bar.mesh = tb
	top_bar.material_override = frame_mat
	top_bar.position = Vector3(0.0, field_size.y, 0.0)
	add_child(top_bar)

	var col := CollisionShape3D.new()
	col.name = "FieldCollider"
	var bs := BoxShape3D.new()
	bs.size = field_size
	col.shape = bs
	col.position = Vector3(0.0, field_size.y * 0.5, 0.0)
	add_child(col)


func _process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)


func _on_body_entered(body: Node3D) -> void:
	if _cooldown > 0.0:
		return
	var player := body as PlayerController
	if player == null:
		return
	_cooldown = 0.35
	player.apply_speed_arrestor(min_exit_speed, max_exit_speed)
