@tool
class_name PerkPickup
extends Area3D


@export_enum("Pull Grapple", "Side Dash", "Great Stomp", "Acceleration", "Repulsion Blast", "Velocity Converter", "Spatial Echo", "Kinetic Ricochet", "Concrete Conjure") var perk_type: int = 0:
	set(v):
		perk_type = clampi(v, 0, 8)
		if is_inside_tree():
			_rebuild_visuals()

@export var respawn_time: float = 4.0
@export var min_respawn_distance: float = 0.0
@export var pickup_scale: float = 1.0:
	set(v):
		pickup_scale = maxf(0.4, v)
		if is_inside_tree():
			_rebuild_visuals()

var _visual_root: Node3D
var _gun_holder: Node3D
var _ring_mesh: MeshInstance3D
var _label_3d: Label3D
var _col_shape: CollisionShape3D
var _available: bool = true
var _locked_out: bool = false
var _respawn_timer: float = 0.0
var _spin_t: float = 0.0
var _player_ref: Node3D

static var _gun_scene_cache: Dictionary = {}


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	add_to_group(&"perk_pickups")
	if min_respawn_distance <= 0.0 and global_position.x >= 650.0 and global_position.x <= 910.0:
		min_respawn_distance = 24.0
	_rebuild_visuals()
	if not Engine.is_editor_hint():
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)


func reset_pickup() -> void:
	_locked_out = false
	_available = true
	_respawn_timer = 0.0
	if _visual_root != null:
		_visual_root.visible = true
	set_deferred(&"monitoring", true)


func set_arena_locked_out(locked: bool) -> void:
	_locked_out = locked
	if locked:
		_available = false
		_respawn_timer = 0.0
		if _visual_root != null:
			_visual_root.visible = false
		set_deferred(&"monitoring", false)
	else:
		reset_pickup()


func _apply_matte_gun_grade(node: Node, accent: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var m := mi.mesh
		if m != null:
			for s_idx in range(m.get_surface_count()):
				var src := mi.get_active_material(s_idx)
				var mat := StandardMaterial3D.new()
				var src_col := Color(0.30, 0.31, 0.33)
				if src is StandardMaterial3D:
					src_col = (src as StandardMaterial3D).albedo_color
				var luma := src_col.r * 0.299 + src_col.g * 0.587 + src_col.b * 0.114
				var sat := maxf(src_col.r, maxf(src_col.g, src_col.b)) - minf(src_col.r, minf(src_col.g, src_col.b))
				if sat > 0.22:
					mat.albedo_color = accent.lerp(Color(0.28, 0.29, 0.30), 0.18)
					mat.roughness = 0.78
					mat.metallic = 0.16
				else:
					var steel := clampf(luma * 0.44 + 0.14, 0.14, 0.44)
					mat.albedo_color = Color(steel, steel, steel * 1.02)
					mat.roughness = 0.84
					mat.metallic = 0.20
				mi.set_surface_override_material(s_idx, mat)
	for child in node.get_children():
		_apply_matte_gun_grade(child, accent)


func _rebuild_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var col := _get_perk_color(perk_type)
	var gun_title := _get_gun_name(perk_type)
	var perk_title := _get_perk_name(perk_type)

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.24, 0.25, 0.27)
	base_mat.roughness = 0.88
	base_mat.metallic = 0.16

	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = col
	band_mat.emission_enabled = true
	band_mat.emission = col
	band_mat.emission_energy_multiplier = 0.55
	band_mat.roughness = 0.74
	band_mat.metallic = 0.14

	var pedestal := MeshInstance3D.new()
	var ped_mesh := BoxMesh.new()
	ped_mesh.size = Vector3(1.55, 0.24, 1.55) * pickup_scale
	pedestal.mesh = ped_mesh
	pedestal.material_override = base_mat
	pedestal.position = Vector3(0.0, 0.12 * pickup_scale, 0.0)
	_visual_root.add_child(pedestal)

	var color_collar := MeshInstance3D.new()
	var col_mesh := BoxMesh.new()
	col_mesh.size = Vector3(1.62, 0.09, 1.62) * pickup_scale
	color_collar.mesh = col_mesh
	color_collar.material_override = band_mat
	color_collar.position = Vector3(0.0, 0.24 * pickup_scale, 0.0)
	_visual_root.add_child(color_collar)

	_gun_holder = Node3D.new()
	_gun_holder.position = Vector3(0.0, 1.32 * pickup_scale, 0.0)
	_visual_root.add_child(_gun_holder)

	var gun_path := _get_gun_model_path(perk_type)
	var gun_loaded := false
	if not gun_path.is_empty() and ResourceLoader.exists(gun_path):
		var packed: PackedScene = _gun_scene_cache.get(gun_path, null) as PackedScene
		if packed == null:
			packed = ResourceLoader.load(gun_path) as PackedScene
			if packed != null:
				_gun_scene_cache[gun_path] = packed
		if packed != null:
			var gun_inst := packed.instantiate() as Node3D
			if gun_inst != null:
				var g_sc := _get_gun_model_scale(perk_type) * pickup_scale
				gun_inst.scale = Vector3.ONE * g_sc
				gun_inst.rotation_degrees = Vector3(0.0, 90.0, -14.0)
				_apply_matte_gun_grade(gun_inst, col)
				_gun_holder.add_child(gun_inst)
				gun_loaded = true

	if not gun_loaded:
		var fallback := MeshInstance3D.new()
		var prism := BoxMesh.new()
		prism.size = Vector3(0.32, 0.32, 1.10) * pickup_scale
		fallback.mesh = prism
		fallback.material_override = band_mat
		_gun_holder.add_child(fallback)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = col
	ring_mat.emission_enabled = true
	ring_mat.emission = col
	ring_mat.emission_energy_multiplier = 0.65
	ring_mat.roughness = 0.68

	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86 * pickup_scale
	torus.outer_radius = 0.94 * pickup_scale
	torus.rings = 24
	torus.ring_segments = 8
	_ring_mesh.mesh = torus
	_ring_mesh.material_override = ring_mat
	_ring_mesh.position = Vector3(0.0, 0.36 * pickup_scale, 0.0)
	_visual_root.add_child(_ring_mesh)

	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(col.r, col.g, col.b, 0.12)
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var beam := MeshInstance3D.new()
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.08 * pickup_scale
	beam_cyl.bottom_radius = 0.32 * pickup_scale
	beam_cyl.height = 5.2 * pickup_scale
	beam_cyl.radial_segments = 10
	beam.mesh = beam_cyl
	beam.material_override = beam_mat
	beam.position = Vector3(0.0, 2.6 * pickup_scale, 0.0)
	_visual_root.add_child(beam)

	_label_3d = Label3D.new()
	_label_3d.text = gun_title + "\n[SHIFT] " + perk_title
	_label_3d.position = Vector3(0.0, 2.72 * pickup_scale, 0.0)
	_label_3d.font_size = 28
	_label_3d.pixel_size = 0.011
	_label_3d.modulate = col.lerp(Color(0.95, 0.96, 0.96), 0.25)
	_label_3d.outline_modulate = Color(0.05, 0.06, 0.07, 0.96)
	_label_3d.outline_size = 12
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_visual_root.add_child(_label_3d)

	_col_shape = CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 1.95 * pickup_scale
	_col_shape.shape = sph
	_col_shape.position = Vector3(0.0, 1.35 * pickup_scale, 0.0)
	add_child(_col_shape)

	_visual_root.visible = _available


func _process(delta: float) -> void:
	_spin_t += delta
	if _gun_holder != null:
		_gun_holder.rotation.y = _spin_t * 1.45
		_gun_holder.position.y = (1.32 + sin(_spin_t * 2.4) * 0.14) * pickup_scale
	if _ring_mesh != null:
		_ring_mesh.rotation.y = -_spin_t * 1.15

	if Engine.is_editor_hint():
		return

	if not _available and not _locked_out and respawn_time > 0.0:
		if _respawn_timer > 0.0:
			_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			var can_respawn := true
			if min_respawn_distance > 0.0:
				if _player_ref == null or not is_instance_valid(_player_ref):
					_player_ref = get_tree().root.find_child("Player", true, false) as Node3D
				if _player_ref != null and is_instance_valid(_player_ref):
					if global_position.distance_to(_player_ref.global_position) < min_respawn_distance:
						can_respawn = false
			if can_respawn:
				_available = true
				if _visual_root != null:
					_visual_root.visible = true
				set_deferred(&"monitoring", true)


func _on_body_entered(body: Node3D) -> void:
	if not _available or _locked_out:
		return
	var player := body as PlayerController
	if player == null:
		return
	_player_ref = player
	player.collect_perk(perk_type)
	if respawn_time <= 0.0:
		queue_free()
		return
	_available = false
	_respawn_timer = respawn_time
	if _visual_root != null:
		_visual_root.visible = false
	set_deferred(&"monitoring", false)


static func _get_gun_model_path(t: int) -> String:
	match t:
		0:
			return "res://assets/models/guns/blaster-c.glb"
		1:
			return "res://assets/models/guns/blaster-e.glb"
		2:
			return "res://assets/models/guns/blaster-l.glb"
		3:
			return "res://assets/models/guns/blaster-o.glb"
		4:
			return "res://assets/models/guns/blaster-g.glb"
		5:
			return "res://assets/models/guns/blaster-a.glb"
		6:
			return "res://assets/models/guns/blaster-h.glb"
		7:
			return "res://assets/models/guns/blaster-f.glb"
		8:
			return "res://assets/models/guns/blaster-d.glb"
		_:
			return ""


static func _get_gun_model_scale(t: int) -> float:
	match t:
		0:
			return 2.05
		1:
			return 1.38
		2:
			return 2.05
		3:
			return 2.15
		4:
			return 1.85
		5:
			return 1.78
		6:
			return 1.92
		7:
			return 1.50
		8:
			return 1.72
		_:
			return 1.75


static func _get_gun_name(t: int) -> String:
	match t:
		0:
			return "VORTEX SMG"
		1:
			return "BOLT SNIPER"
		2:
			return "KINETIC SHOTGUN"
		3:
			return "GRAPPLE ROCKET"
		4:
			return "BREACH DOUBLE-BARREL"
		5:
			return "GRAV-ORB LAUNCHER"
		6:
			return "RICOCHET NEEDLER"
		7:
			return "ORBITAL CANNON"
		8:
			return "RAILGUN SNIPER"
		_:
			return "WEAPON"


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
			return Color(0.24, 0.68, 0.72)
		1:
			return Color(0.62, 0.40, 0.74)
		2:
			return Color(0.86, 0.44, 0.22)
		3:
			return Color(0.80, 0.78, 0.28)
		4:
			return Color(0.82, 0.24, 0.26)
		5:
			return Color(0.86, 0.68, 0.28)
		6:
			return Color(0.28, 0.74, 0.50)
		7:
			return Color(0.80, 0.34, 0.56)
		8:
			return Color(0.32, 0.62, 0.84)
		_:
			return Color(0.76, 0.78, 0.78)
