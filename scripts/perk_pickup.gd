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
@export var grab_width: float = 0.0:
	set(v):
		grab_width = maxf(0.0, v)
		if is_inside_tree():
			_rebuild_visuals()
@export var replace_existing_perks: bool = false
@export var draw_on_pickup: bool = false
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
var _granted_perk: Dictionary = {}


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


func reset_pickup(force: bool = true) -> void:
	_locked_out = false
	if not force and _is_granted_perk_held():
		return
	_granted_perk = {}
	_available = true
	_respawn_timer = 0.0
	if _visual_root != null:
		_visual_root.visible = true
	set_deferred(&"monitoring", true)


func _is_granted_perk_held() -> bool:
	if _granted_perk.is_empty():
		return false
	var player := _player_ref as PlayerController if is_instance_valid(_player_ref) else null
	if player != null and player.holds_perk(_granted_perk):
		return true
	_granted_perk = {}
	return false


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
	_gun_holder.position = Vector3(0.0, 1.28 * pickup_scale, 0.0)
	_visual_root.add_child(_gun_holder)

	var w_tex_map := Sprite25DAtlas.get_weapon_textures(perk_type)
	var pick_tex := w_tex_map.get("pickup", null) as Texture2D
	if pick_tex != null:
		var sp := Sprite3D.new()
		sp.name = "WeaponPickupSprite25D"
		sp.texture = pick_tex
		sp.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sp.alpha_scissor_threshold = 0.5
		sp.shaded = true
		sp.double_sided = true
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.visibility_range_end = 245.0
		var max_dim := maxf(float(pick_tex.get_width()), float(pick_tex.get_height()))
		sp.pixel_size = (1.65 * pickup_scale) / maxf(max_dim, 16.0)
		_gun_holder.add_child(sp)
	else:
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

	if grab_width > 0.1:
		var strip_mat := StandardMaterial3D.new()
		strip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		strip_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		strip_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		strip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		strip_mat.albedo_color = Color(col.r, col.g, col.b, 0.36)
		var strip := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(grab_width * 0.86, 0.10, 0.46)
		strip.mesh = sbm
		strip.material_override = strip_mat
		strip.position = Vector3(0.0, 0.06, 0.0)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(strip)

		var curtain_mat := StandardMaterial3D.new()
		curtain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		curtain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		curtain_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		curtain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		curtain_mat.albedo_color = Color(col.r, col.g, col.b, 0.08)
		var curtain := MeshInstance3D.new()
		var cqm := QuadMesh.new()
		cqm.size = Vector2(grab_width * 0.86, 26.0)
		curtain.mesh = cqm
		curtain.material_override = curtain_mat
		curtain.position = Vector3(0.0, 13.0, 0.0)
		curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_visual_root.add_child(curtain)

		var half_gw := grab_width * 0.43
		for sx: float in [-half_gw, half_gw]:
			var post := MeshInstance3D.new()
			var pbm := BoxMesh.new()
			pbm.size = Vector3(0.24, 26.0, 0.24)
			post.mesh = pbm
			post.material_override = strip_mat
			post.position = Vector3(sx, 13.0, 0.0)
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_visual_root.add_child(post)

	_col_shape = CollisionShape3D.new()
	if grab_width > 0.1:
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(grab_width + 4.0, 46.0, 7.0)
		_col_shape.shape = bshape
		_col_shape.position = Vector3(0.0, 20.0, 0.0)
	else:
		var sph := SphereShape3D.new()
		sph.radius = 1.95 * pickup_scale
		_col_shape.shape = sph
		_col_shape.position = Vector3(0.0, 1.35 * pickup_scale, 0.0)
	add_child(_col_shape)

	_visual_root.visible = _available


func _process(delta: float) -> void:
	_spin_t += delta
	if _gun_holder != null:
		_gun_holder.position.y = (1.28 + sin(_spin_t * 2.6) * 0.14) * pickup_scale
	if _ring_mesh != null:
		_ring_mesh.rotation.y = -_spin_t * 1.15

	if Engine.is_editor_hint():
		return

	if not _available and not _locked_out and respawn_time > 0.0 and not _is_granted_perk_held():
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
	if replace_existing_perks and not player.perks.is_empty():
		player.clear_perks()
	if draw_on_pickup:
		player.drop_empty_guns()
	player.collect_perk(perk_type)
	_granted_perk = player.perks.back()
	if draw_on_pickup:
		player.draw_collected_weapon()
	if respawn_time <= 0.0:
		queue_free()
		return
	_available = false
	_respawn_timer = respawn_time
	if _visual_root != null:
		_visual_root.visible = false
	set_deferred(&"monitoring", false)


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
