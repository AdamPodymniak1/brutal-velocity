@tool
class_name PerkPickup
extends Area3D


@export_enum("Pull Grapple", "Glide", "Great Stomp", "Jump Mine", "Wrecking Ball", "Blink Orb", "Rewind", "Encore", "Concrete Conjure") var perk_type: int = 0:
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
@export var grab_height: float = 0.0:
	set(v):
		grab_height = maxf(0.0, v)
		if is_inside_tree():
			_rebuild_visuals()
@export var catch_size: Vector3 = Vector3.ZERO:
	set(v):
		catch_size = v
		if is_inside_tree():
			_rebuild_visuals()
@export var follows_previous: bool = false
@export var replace_existing_perks: bool = false
@export var draw_on_pickup: bool = false
@export var fits_ceiling: bool = false
@export var sign_limit: float = 0.0
@export_range(-1, 1) var pair_side: int = 0
@export var rides_rocket: bool = false
@export_range(0, 3) var mine_count: int = 0:
	set(v):
		mine_count = v
		if is_inside_tree():
			_rebuild_visuals()
@export var only_if_missing: bool = false
@export var opens_with_arena: String = ""
@export var pickup_scale: float = 1.0:
	set(v):
		pickup_scale = maxf(0.4, v)
		if is_inside_tree():
			_rebuild_visuals()

const PAIR_GAP := 2.4

var _visual_root: Node3D
var _gun_holder: Node3D
var _ring_mesh: MeshInstance3D
var _label_3d: Label3D
var _board: MeshInstance3D
var silent: bool = false:
	set(v):
		silent = v
		if _label_3d != null:
			_label_3d.transparency = 1.0 if v else 0.0
var _col_shape: CollisionShape3D
var _available: bool = true
var _locked_out: bool = false
var _respawn_timer: float = 0.0
var _spin_t: float = 0.0
var _player_ref: Node3D
var _granted_perk: Dictionary = {}
var _stock_nodes: Array[Node3D] = []
var _cross: Sprite3D
var _band: MeshInstance3D
var _band_mat: Material
var _dead_mat: Material
var _shut_arena: WaveArena
var _headroom: float = 0.0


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
		if grab_width > 0.1:
			_hang_gate()
			if fits_ceiling:
				_fit_gate()


func reset_pickup(force: bool = true) -> void:
	_locked_out = false
	if not force and _is_granted_perk_held():
		return
	_granted_perk = {}
	_available = true
	_respawn_timer = 0.0
	_show_stock(1.0)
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
		_show_stock(0.0)
		set_deferred(&"monitoring", false)
	else:
		reset_pickup()


func _rebuild_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var sign_id := PerkSign.RIDE if rides_rocket else perk_type
	var col := PerkSign.get_color(sign_id)
	var gun_title := _get_gun_name(perk_type)
	var perk_title := ("ROCKET LAUNCHER" if silent else "PULL TO ROCKET") if rides_rocket else _get_perk_name(perk_type)
	if perk_type == PlayerController.PerkType.REPULSION_BLAST and mine_count > 0:
		perk_title += " x%d" % mine_count

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	var base_mat := _crate_material()
	var band_mat := _paint_material(col)
	_band_mat = band_mat
	_dead_mat = _paint_material(Color(0.17, 0.16, 0.15))

	var pedestal := MeshInstance3D.new()
	pedestal.name = "CrateBox"
	var ped_mesh := BoxMesh.new()
	ped_mesh.size = Vector3(1.50, 0.34, 1.50) * pickup_scale
	pedestal.mesh = ped_mesh
	pedestal.material_override = base_mat
	pedestal.position = Vector3(0.0, 0.17 * pickup_scale, 0.0)
	_visual_root.add_child(pedestal)

	var color_collar := MeshInstance3D.new()
	color_collar.name = "CrateBand"
	var col_mesh := BoxMesh.new()
	col_mesh.size = Vector3(1.56, 0.10, 1.56) * pickup_scale
	color_collar.mesh = col_mesh
	color_collar.material_override = band_mat
	color_collar.position = Vector3(0.0, 0.17 * pickup_scale, 0.0)
	_visual_root.add_child(color_collar)
	_band = color_collar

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
		sp.pixel_size = ((1.65 if draw_on_pickup else 0.95) * pickup_scale) / maxf(max_dim, 16.0)
		if not draw_on_pickup:
			sp.position.y = -0.52 * pickup_scale
		_gun_holder.add_child(sp)
	else:
		var fallback := MeshInstance3D.new()
		var prism := BoxMesh.new()
		prism.size = Vector3(0.32, 0.32, 1.10) * pickup_scale
		fallback.mesh = prism
		fallback.material_override = band_mat
		_gun_holder.add_child(fallback)

	_board = PerkSign.make_board(sign_id, (0.70 if draw_on_pickup else 1.45) * pickup_scale, true)
	_board.position = Vector3(0.0, (2.42 if draw_on_pickup else 1.95) * pickup_scale, 0.0)
	_visual_root.add_child(_board)

	_cross = Sprite3D.new()
	_cross.texture = Sprite25DAtlas.load_tex("res://assets/sprites/pickups/empty_cross.png")
	_cross.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_cross.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_cross.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_cross.shaded = true
	_cross.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cross.visibility_range_end = 245.0
	_cross.pixel_size = 1.35 * pickup_scale / 76.0
	_cross.position = Vector3(0.0, 1.06 * pickup_scale, 0.0)
	_cross.visible = false
	_visual_root.add_child(_cross)

	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.58 * pickup_scale
	torus.outer_radius = 0.66 * pickup_scale
	torus.rings = 24
	torus.ring_segments = 8
	_ring_mesh.mesh = torus
	_ring_mesh.material_override = band_mat
	_ring_mesh.position = Vector3(0.0, 0.36 * pickup_scale, 0.0)
	_visual_root.add_child(_ring_mesh)

	_label_3d = Label3D.new()
	_label_3d.text = gun_title if draw_on_pickup else perk_title
	_label_3d.position = Vector3(0.0, (3.02 if draw_on_pickup else 2.98) * pickup_scale, 0.0)
	_label_3d.font = WallSign.FONT
	_label_3d.font_size = 40
	_label_3d.pixel_size = 0.0078
	_label_3d.modulate = col.lerp(Color(0.95, 0.96, 0.96), 0.25)
	_label_3d.outline_modulate = Color(0.05, 0.06, 0.07, 0.96)
	_label_3d.outline_size = 14
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_visual_root.add_child(_label_3d)

	_stock_nodes.clear()
	if grab_width > 0.1:
		for n: Node3D in _visual_root.get_children():
			n.visible = false
		_build_gate(col, sign_id, perk_title)
	else:
		_stock_nodes.append_array([_gun_holder, _label_3d, _board])

	_col_shape = CollisionShape3D.new()
	if grab_width > 0.1:
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(grab_width + 4.0 if grab_height <= 0.1 else grab_width, 46.0 if grab_height <= 0.1 else grab_height + 3.0, 7.0 if grab_height <= 0.1 else 4.0)
		_col_shape.shape = bshape
		_col_shape.position = Vector3(0.0, 20.0 if grab_height <= 0.1 else grab_height * 0.5 - 0.5, 0.0)
	elif catch_size.x > 0.1:
		var wide := BoxShape3D.new()
		wide.size = catch_size
		_col_shape.shape = wide
		_col_shape.position = Vector3(0.0, catch_size.y * 0.5 - 0.4, 0.0)
	else:
		var sph := SphereShape3D.new()
		sph.radius = 1.95 * pickup_scale
		_col_shape.shape = sph
		_col_shape.position = Vector3(0.0, 1.35 * pickup_scale, 0.0)
	add_child(_col_shape)

	_show_stock(1.0)


static func _paint_material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.albedo_texture = load("res://assets/textures/interior/peeling_paint.png") as Texture2D
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.4
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.86
	m.metallic = 0.08
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.03
	return m


static func _crate_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/textures/interior/old_planks.png") as Texture2D
	m.uv1_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.6
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.roughness = 0.94
	return m


func _build_gate(col: Color, sign_id: int, perk_title: String) -> void:
	var steel := load("res://materials/rust_steel.tres") as Material
	var half := grab_width * 0.43
	var board_w := clampf(half * 1.3, 3.2, 9.0) if pair_side == 0 else half * 0.97
	var board_h := clampf(board_w * 0.22, 0.9, 1.6)
	var gate_h := grab_height if grab_height > 0.1 else 9.0
	if _headroom > 0.0:
		gate_h = minf(gate_h, maxf(_headroom - board_h - 0.3, 1.6))
	var panel := clampf(grab_width * 0.19, 1.1, 1.9)
	for sx: float in [-half, half]:
		for sz: float in [-0.32, 0.32]:
			_add_part(Vector3(0.14, gate_h, 0.14), Vector3(sx, gate_h * 0.5, sz), steel)
		var rungs := maxi(2, int(gate_h / 1.6))
		for i in range(rungs):
			_add_part(Vector3(0.09, 0.09, 0.70), Vector3(sx, (float(i) + 0.5) * gate_h / float(rungs), 0.0), steel)
		for i in range(maxi(1, int(gate_h / 5.0))):
			_add_board(sign_id, panel, Vector3(sx - signf(sx) * 0.22, minf(2.4, gate_h - panel * 0.5 - 0.1) + float(i) * 5.0, 0.44))
	_add_part(Vector3(half * 2.0 + 0.5, 0.16, 0.16), Vector3(0.0, gate_h, -0.32), steel)
	_add_part(Vector3(half * 2.0 + 0.5, 0.16, 0.16), Vector3(0.0, gate_h, 0.32), steel)
	var tone := Color(0.13, 0.12, 0.12) if sign_id == PerkSign.RIDE else col.darkened(0.30)
	var ink := Color(0.09, 0.08, 0.07) if sign_id == 4 or sign_id == 7 else WallSign.CREAM
	if sign_id == 4 or sign_id == 7:
		tone = col.darkened(0.06)
	var plate := WallSign.make_plate(Vector2(board_w, board_h), tone, ink, global_position.z)
	plate.position = Vector3(half * 0.5 * float(pair_side), gate_h + board_h * 0.5 + 0.08, 0.32 if pair_side < 1 else 0.32 + PAIR_GAP)
	_visual_root.add_child(plate)
	_add_board(sign_id, board_h, plate.position + Vector3((board_h - board_w) * 0.5, 0.0, 0.10))
	_visual_root.add_child(WallSign.make_text(perk_title, Vector2(board_w - board_h - 0.5, board_h - 0.44), plate.position + Vector3(board_h * 0.5, 0.0, 0.07), ink))


func _add_board(sign_id: int, side: float, pos: Vector3) -> void:
	var board := PerkSign.make_board(sign_id, side)
	board.position = pos
	_visual_root.add_child(board)
	_stock_nodes.append(board)


func _fit_gate() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var least := INF
	for x: float in [-0.4, 0.0, 0.4]:
		var from := global_transform * Vector3(grab_width * x, 0.6, 0.32)
		var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0.0, 11.0, 0.0), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			least = minf(least, (hit["position"] as Vector3).y - global_position.y)
	var tall := minf(least - 1.4, grab_height if grab_height > 0.1 else 9.0)
	if sign_limit > 0.1:
		tall = minf(tall, sign_limit)
	var seen := tall
	while seen > 1.8 and not (_can_read(seen, 7.0) and _can_read(seen, 4.0)):
		seen -= 0.6
	if seen > 1.8:
		tall = seen
	_headroom = tall + 1.4
	_rebuild_visuals()


func _can_read(high: float, back: float) -> bool:
	var eye := global_transform * Vector3(0.0, 0.3, back)
	var q := PhysicsRayQueryParameters3D.create(eye, global_transform * Vector3(0.0, high + 0.6, 0.6), 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _hang_gate() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree() or _visual_root == null:
		return
	var from := global_position + Vector3(0.0, 1.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0.0, -4.5, 0.0), 1)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	var cable := StandardMaterial3D.new()
	cable.albedo_color = Color(0.13, 0.12, 0.12)
	cable.roughness = 0.9
	var gate_h := grab_height if grab_height > 0.1 else 9.0
	var half := grab_width * 0.43
	for sx: float in [-half, half]:
		_add_part(Vector3(0.09, 46.0, 0.09), Vector3(sx, gate_h + 23.0, 0.0), cable)


func _add_part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 300.0
	_visual_root.add_child(mi)


func _process(delta: float) -> void:
	_spin_t += delta
	if _gun_holder != null:
		_gun_holder.position.y = (1.28 + sin(_spin_t * 2.6) * 0.14) * pickup_scale
	if _board != null and not draw_on_pickup:
		_board.position.y = (1.95 + sin(_spin_t * 2.6) * 0.10) * pickup_scale
	if _ring_mesh != null:
		_ring_mesh.rotation.y = -_spin_t * 1.15

	if Engine.is_editor_hint():
		return

	if opens_with_arena != "" and _is_shut():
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
				_show_stock(1.0)
				set_deferred(&"monitoring", true)
		elif not draw_on_pickup:
			_show_stock(1.0 - _respawn_timer / respawn_time)


func _is_shut() -> bool:
	if _shut_arena == null:
		for n in get_tree().get_nodes_in_group(&"wave_arenas"):
			if n is WaveArena and n.arena_id == opens_with_arena:
				_shut_arena = n
	var shut := is_instance_valid(_shut_arena) and not _shut_arena.is_completed()
	if visible == shut:
		visible = not shut
		set_deferred(&"monitoring", not shut and _available)
	return shut


func _on_body_entered(body: Node3D) -> void:
	if not _available or _locked_out or opens_with_arena != "" and _is_shut():
		return
	var player := body as PlayerController
	if player == null or player.is_dead:
		return
	if only_if_missing and player.perks.any(func(held: Dictionary) -> bool: return int(held["type"]) == perk_type):
		return
	_player_ref = player
	var extra := {}
	if rides_rocket:
		extra["rides_rocket"] = true
	if mine_count > 0:
		extra["uses"] = mine_count
	if draw_on_pickup:
		_granted_perk = player.collect_arena_weapon(perk_type)
	elif not follows_previous and (replace_existing_perks or grab_width > 0.1):
		_granted_perk = player.collect_perk(perk_type, PlayerController.PickupPlace.SECTION_START, extra)
	else:
		_granted_perk = player.collect_perk(perk_type, PlayerController.PickupPlace.SECTION_NEXT, extra)
	if respawn_time <= 0.0:
		queue_free()
		return
	_available = false
	_respawn_timer = respawn_time
	_show_stock(0.0)
	set_deferred(&"monitoring", false)


func _show_stock(progress: float) -> void:
	if _visual_root == null:
		return
	_visual_root.visible = true
	for n: Node3D in _stock_nodes:
		n.visible = _available
	_cross.visible = not _available and grab_width <= 0.1
	_band.material_override = _band_mat if _available else _dead_mat
	if _ring_mesh != null:
		_ring_mesh.material_override = _band_mat if _available else _dead_mat
	if _ring_mesh != null:
		_ring_mesh.scale = Vector3.ONE * (1.0 if _available else lerpf(0.25, 1.0, clampf(progress, 0.0, 1.0)))


func show_restock(progress: float) -> void:
	if not _available and not _locked_out:
		_show_stock(progress)


static func _get_gun_name(t: int) -> String:
	match t:
		0:
			return "VORTEX SMG"
		1:
			return "REDLINE REVOLVER"
		2:
			return "KINETIC SHOTGUN"
		3:
			return "RETURN SAW"
		4:
			return "HARPOON"
		5:
			return "GRAV-ORB LAUNCHER"
		6:
			return "NAIL GUN"
		7:
			return "ROCKET LAUNCHER"
		8:
			return "RAILGUN SNIPER"
		_:
			return "WEAPON"


static func _get_perk_name(t: int) -> String:
	match t:
		0:
			return "PULL GRAPPLE"
		1:
			return "GLIDE"
		2:
			return "GREAT STOMP"
		3:
			return "JUMP MINE"
		4:
			return "WRECKING BALL"
		5:
			return "BLINK ORB"
		6:
			return "REWIND"
		7:
			return "ENCORE"
		8:
			return "CONCRETE CONJURE"
		_:
			return "PERK"
