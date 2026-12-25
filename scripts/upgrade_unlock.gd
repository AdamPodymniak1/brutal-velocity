@tool
class_name UpgradeUnlock
extends Area3D


@export_enum("double_jump", "grapple") var upgrade_id: String = "double_jump":
	set(v):
		upgrade_id = v
		if is_inside_tree():
			_rebuild_visuals()

const COLORS := {
	"double_jump": Color(0.24, 0.94, 1.0),
	"grapple": Color(0.24, 1.0, 0.65),
}
const TITLES := {
	"double_jump": "DOUBLE JUMP",
	"grapple": "GRAPPLING HOOK",
}

var _core: Node3D
var _spin_t: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	_rebuild_visuals()
	if Engine.is_editor_hint():
		return
	add_to_group(&"upgrade_unlocks")
	if GameSettings.owns_upgrade(upgrade_id):
		queue_free()
		return
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_spin_t += delta
	if _core != null:
		_core.rotation.y = _spin_t * 1.6
		_core.position.y = 1.7 + sin(_spin_t * 2.2) * 0.16


func _on_body_entered(body: Node3D) -> void:
	var player := body as PlayerController
	if player == null:
		return
	set_deferred(&"monitoring", false)
	player.set_ability_unlocked(upgrade_id, true)
	player._spawn_fx_ring(global_position + Vector3(0.0, 1.7, 0.0), Vector3.UP, COLORS[upgrade_id], 0.6, 9.0)
	KineticAudio.play_world_3d("gear_equip_01", global_position, 2.0, 0.82, 0.0, 22.0, 130.0, KineticAudio.BUS_WORLD)
	KineticAudio.play_world_3d("pneumatic_boost", global_position, 0.0, 0.72, 0.0, 22.0, 130.0, KineticAudio.BUS_WORLD)
	if KineticHUD.instance != null and is_instance_valid(KineticHUD.instance):
		KineticHUD.instance.show_location_banner(TITLES[upgrade_id], "PERMANENT UPGRADE", global_position)
	queue_free()


func _rebuild_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var col: Color = COLORS[upgrade_id]

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.20, 0.21, 0.23)
	base_mat.roughness = 0.88
	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = col
	glow_mat.emission_enabled = true
	glow_mat.emission = col
	glow_mat.emission_energy_multiplier = 1.2

	_add_box(self, Vector3(2.6, 0.5, 2.6), Vector3(0.0, 0.25, 0.0), base_mat)
	_add_box(self, Vector3(2.2, 0.1, 2.2), Vector3(0.0, 0.55, 0.0), glow_mat)

	_core = Node3D.new()
	_core.position.y = 1.7
	add_child(_core)
	_add_box(_core, Vector3(0.75, 0.75, 0.75), Vector3.ZERO, glow_mat).rotation_degrees = Vector3(45.0, 0.0, 35.0)
	for sx: float in [-0.95, 0.95]:
		_add_box(_core, Vector3(0.14, 1.5, 0.5), Vector3(sx, 0.0, 0.0), base_mat)

	var label := Label3D.new()
	label.text = TITLES[upgrade_id] + "\nPERMANENT UPGRADE"
	label.position = Vector3(0.0, 3.4, 0.0)
	label.font_size = 34
	label.pixel_size = 0.011
	label.modulate = col.lerp(Color.WHITE, 0.3)
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(label)

	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.6, 4.2, 4.6)
	shape.shape = box
	shape.position = Vector3(0.0, 2.1, 0.0)
	add_child(shape)


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
