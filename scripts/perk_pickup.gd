@tool
class_name PerkPickup
extends Area3D


@export_enum("Pull Grapple", "Side Dash", "Great Stomp", "Acceleration", "Repulsion Blast", "Velocity Converter", "Spatial Echo", "Kinetic Ricochet", "Concrete Conjure") var perk_type: int = 0:
	set(v):
		perk_type = clampi(v, 0, 8)
		if is_inside_tree():
			_rebuild_visuals()

@export var respawn_time: float = 4.0
@export var pickup_scale: float = 1.0:
	set(v):
		pickup_scale = maxf(0.4, v)
		if is_inside_tree():
			_rebuild_visuals()

var _visual_root: Node3D
var _core_mesh: MeshInstance3D
var _ring_mesh: MeshInstance3D
var _label_3d: Label3D
var _col_shape: CollisionShape3D
var _available: bool = true
var _respawn_timer: float = 0.0
var _spin_t: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	add_to_group(&"perk_pickups")
	_rebuild_visuals()
	if not Engine.is_editor_hint():
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)


func reset_pickup() -> void:
	_available = true
	_respawn_timer = 0.0
	if _visual_root != null:
		_visual_root.visible = true
	set_deferred(&"monitoring", true)


func _rebuild_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var col := _get_perk_color(perk_type)
	var title := _get_perk_name(perk_type)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var core_mat := StandardMaterial3D.new()
	core_mat.albedo_color = col
	core_mat.emission_enabled = true
	core_mat.emission = col
	core_mat.emission_energy_multiplier = 2.4
	core_mat.roughness = 0.22
	core_mat.metallic = 0.35

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.95, 0.97, 1.0)
	ring_mat.emission_enabled = true
	ring_mat.emission = col
	ring_mat.emission_energy_multiplier = 1.5
	ring_mat.roughness = 0.3

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.14, 0.16, 0.20)
	base_mat.emission_enabled = true
	base_mat.emission = col
	base_mat.emission_energy_multiplier = 0.55
	base_mat.roughness = 0.65

	var pedestal := MeshInstance3D.new()
	var ped_mesh := CylinderMesh.new()
	ped_mesh.top_radius = 0.85 * pickup_scale
	ped_mesh.bottom_radius = 1.05 * pickup_scale
	ped_mesh.height = 0.14 * pickup_scale
	ped_mesh.radial_segments = 16
	pedestal.mesh = ped_mesh
	pedestal.material_override = base_mat
	pedestal.position = Vector3(0.0, 0.07 * pickup_scale, 0.0)
	_visual_root.add_child(pedestal)

	_core_mesh = MeshInstance3D.new()
	var prism := BoxMesh.new()
	var c_sz := 0.56 * pickup_scale
	prism.size = Vector3(c_sz, c_sz, c_sz)
	_core_mesh.mesh = prism
	_core_mesh.material_override = core_mat
	_core_mesh.position = Vector3(0.0, 1.25 * pickup_scale, 0.0)
	_core_mesh.rotation_degrees = Vector3(45.0, 0.0, 45.0)
	_visual_root.add_child(_core_mesh)

	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62 * pickup_scale
	torus.outer_radius = 0.72 * pickup_scale
	torus.rings = 20
	torus.ring_segments = 10
	_ring_mesh.mesh = torus
	_ring_mesh.material_override = ring_mat
	_ring_mesh.position = Vector3(0.0, 1.25 * pickup_scale, 0.0)
	_ring_mesh.rotation_degrees = Vector3(68.0, 0.0, 0.0)
	_visual_root.add_child(_ring_mesh)

	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.24)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var beam := MeshInstance3D.new()
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.09 * pickup_scale
	beam_cyl.bottom_radius = 0.22 * pickup_scale
	beam_cyl.height = 5.5 * pickup_scale
	beam_cyl.radial_segments = 10
	beam.mesh = beam_cyl
	beam.material_override = beam_mat
	beam.position = Vector3(0.0, 2.75 * pickup_scale, 0.0)
	_visual_root.add_child(beam)

	_label_3d = Label3D.new()
	_label_3d.text = title
	_label_3d.position = Vector3(0.0, 2.55 * pickup_scale, 0.0)
	_label_3d.font_size = 26
	_label_3d.pixel_size = 0.010
	_label_3d.modulate = col
	_label_3d.outline_modulate = Color(0.04, 0.05, 0.07, 0.95)
	_label_3d.outline_size = 10
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_visual_root.add_child(_label_3d)

	_col_shape = CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.85 * pickup_scale
	_col_shape.shape = sph
	_col_shape.position = Vector3(0.0, 1.35 * pickup_scale, 0.0)
	add_child(_col_shape)

	_visual_root.visible = _available


func _process(delta: float) -> void:
	_spin_t += delta
	if _core_mesh != null:
		_core_mesh.rotation.y = _spin_t * 1.9
		_core_mesh.position.y = (1.25 + sin(_spin_t * 2.8) * 0.16) * pickup_scale
	if _ring_mesh != null:
		_ring_mesh.rotation.y = -_spin_t * 1.35
		_ring_mesh.position.y = (1.25 + sin(_spin_t * 2.8) * 0.16) * pickup_scale

	if Engine.is_editor_hint():
		return

	if not _available and respawn_time > 0.0:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_available = true
			if _visual_root != null:
				_visual_root.visible = true
			set_deferred(&"monitoring", true)


func _on_body_entered(body: Node3D) -> void:
	if not _available:
		return
	var player := body as PlayerController
	if player == null:
		return
	player.collect_perk(perk_type)
	if respawn_time <= 0.0:
		queue_free()
		return
	_available = false
	_respawn_timer = respawn_time
	if _visual_root != null:
		_visual_root.visible = false
	set_deferred(&"monitoring", false)


static func _get_perk_name(t: int) -> String:
	match t:
		0:
			return "PULL GRAPPLE"
		1:
			return "SIDE DASH"
		2:
			return "GREAT STOMP"
		3:
			return "ACCELERATION"
		4:
			return "REPULSION BLAST"
		5:
			return "VELOCITY CONVERTER"
		6:
			return "SPATIAL ECHO"
		7:
			return "KINETIC RICOCHET"
		8:
			return "CONCRETE CONJURE"
		_:
			return "PERK"


static func _get_perk_color(t: int) -> Color:
	match t:
		0:
			return Color(0.18, 0.94, 1.0)
		1:
			return Color(0.86, 0.30, 1.0)
		2:
			return Color(1.0, 0.38, 0.16)
		3:
			return Color(0.88, 1.0, 0.22)
		4:
			return Color(1.0, 0.22, 0.36)
		5:
			return Color(1.0, 0.80, 0.18)
		6:
			return Color(0.16, 1.0, 0.72)
		7:
			return Color(1.0, 0.28, 0.84)
		8:
			return Color(0.48, 0.84, 1.0)
		_:
			return Color(0.85, 0.90, 1.0)
