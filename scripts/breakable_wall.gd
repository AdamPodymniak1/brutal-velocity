@tool
class_name BreakableWall
extends StaticBody3D


enum Look { AUTO, DOOR, WINDOW, GLAZING, BOARDS, FLOOR, ICE }

const STEEL: Material = preload("res://materials/rust_steel.tres")
const PLANK_TEX: Texture2D = preload("res://assets/textures/interior/old_planks.png")
const PAINT_TEX: Texture2D = preload("res://assets/textures/interior/peeling_paint.png")
const GLASS_TEX: Texture2D = preload("res://assets/textures/interior/dirty_glass.png")
const PAINTS: Array[Color] = [Color(0.40, 0.22, 0.15), Color(0.27, 0.36, 0.30), Color(0.30, 0.38, 0.44), Color(0.52, 0.47, 0.36)]
const CHUNK_LIFE := 4.0
const STUB_REACH := 1.05
const SLAT_HP := 110.0
const SLAT_FALL := 24.0
const SLAT_LIFE := 6.0
const ICE_PATH := "res://materials/ice_wall.tres"

@export var wall_size: Vector3 = Vector3(12.0, 9.0, 1.2):
	set(v):
		wall_size = v
		if is_inside_tree():
			_rebuild()
@export var rebuild_after_sec: float = 0.0
@export var look: Look = Look.AUTO:
	set(v):
		look = v
		if is_inside_tree():
			_rebuild()
@export var fragile: bool = false
@export var pane: bool = false
@export var loose: bool = false:
	set(v):
		loose = v
		if is_inside_tree():
			_rebuild()

static var _hole_mat: StandardMaterial3D
static var _crack_mat: StandardMaterial3D
static var _dust_mat: StandardMaterial3D
static var _dust_ramp: Gradient
static var _dust_grow: Curve

var _solid: bool = true
var _health: float = 1.0
var _gone: Dictionary = {}
var _marks: Array[Vector3] = []
var _tilt := Transform3D.IDENTITY
var _look_node: MeshInstance3D
var _jolt: float = 0.0
var _jolt_dir := Vector3.ZERO
var _hit_sound_ms: int = 0
var _mesh: Node3D
var _col: CollisionShape3D
var _glass: StandardMaterial3D
var _wood: StandardMaterial3D
var _paint: StandardMaterial3D
var _parts: Dictionary = {}
var _chunks: Array[MultiMeshInstance3D] = []
var _chunk_xf: Array[Transform3D] = []
var _chunk_vel: Array[Vector3] = []
var _chunk_spin: Array[Vector3] = []
var _chunk_rest: PackedByteArray = PackedByteArray()
var _chunk_floor: PackedFloat32Array = PackedFloat32Array()
var _chunk_t: float = 0.0
var _flash: OmniLight3D
var _rebuild_t: float = 0.0
var _armed: float = 0.0
var _slats: Array[CollisionShape3D] = []
var _slat_hp: PackedFloat32Array = PackedFloat32Array()
var _bits: Array[Dictionary] = []
var _player: PlayerController


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	add_to_group(&"no_wallrun")
	_rebuild()
	if not Engine.is_editor_hint():
		add_to_group(&"breakable_walls")
		add_to_group(&"resettable_set_pieces")


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_mesh = Node3D.new()
	_mesh.name = "Look"
	add_child(_mesh)
	_look_node = null
	_health = _get_toughness()
	_make_materials()
	_build_look()
	_col = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = wall_size
	_col.shape = bs
	add_child(_col)
	_nail_slats()


func _get_rows() -> int:
	return maxi(2, roundi(wall_size.y / 0.62))


func _nail_slats() -> void:
	for s in _slats:
		if is_instance_valid(s):
			s.queue_free()
	_slats.clear()
	_slat_hp.clear()
	if not loose:
		return
	_col.disabled = true
	var rows := _get_rows()
	var high := wall_size.y / rows
	for j in rows:
		var one := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(wall_size.x, high, wall_size.z)
		one.shape = box
		one.position.y = -wall_size.y * 0.5 + (j + 0.5) * high
		add_child(one)
		_slats.append(one)
		_slat_hp.append(SLAT_HP)
	_build_look()


func _get_slat_box(row: int) -> AABB:
	var high := wall_size.y / _slat_hp.size()
	return AABB(Vector3(-wall_size.x * 0.5, -wall_size.y * 0.5 + row * high, -wall_size.z * 0.5), Vector3(wall_size.x, high, wall_size.z))


func _pick_row(y: float) -> int:
	var best := -1
	var near := INF
	for j in _slat_hp.size():
		if _slat_hp[j] <= 0.0:
			continue
		var gap := absf(_get_slat_box(j).get_center().y - y)
		if gap < near - 0.01:
			near = gap
			best = j
	return best


func get_kick_point(eye: Vector3, fwd: Vector3) -> Vector3:
	if not loose:
		return get_nearest_point(eye + fwd * 2.0)
	var from := to_local(eye)
	var way := global_basis.inverse() * fwd
	var along := way.z if _runs_along_x() else way.x
	var gap := from.z if _runs_along_x() else from.x
	var far := clampf(-gap / along, 0.0, 4.0) if absf(along) > 0.05 else 2.0
	var at := from + way * far - Vector3(0.0, 0.55, 0.0)
	return to_global(at.clamp(-wall_size * 0.5, wall_size * 0.5))


func get_low_gap() -> float:
	if not _solid:
		return wall_size.y
	if not loose:
		return 0.0
	for j in _slat_hp.size():
		if _slat_hp[j] > 0.0:
			return wall_size.y / _slat_hp.size() * j
	return wall_size.y


func _hit_slats(amount: float, at: Vector3, dir: Vector3) -> bool:
	var local := to_local(at).clamp(-wall_size * 0.5, wall_size * 0.5)
	var broke := false
	var left := amount
	var row := _pick_row(local.y)
	while row >= 0 and left > 0.0:
		var had := _slat_hp[row]
		_slat_hp[row] = maxf(0.0, had - left)
		left -= had
		if _slat_hp[row] > 0.0:
			_gone[row] = int(_gone.get(row, 0)) + 1
			if not broke:
				_marks.append(_to_look(local))
			break
		broke = true
		_snap_slat(row, local, dir)
		row = _pick_row(_get_slat_box(row).position.y - 0.3)
	_jolt = 1.0
	_jolt_dir = (global_basis.inverse() * dir).normalized()
	_spawn_chips(local, _jolt_dir)
	KineticAudio.play_any_3d("wood_break" if broke else "wood_hit", 4 if broke else 3, at, 5.0 if broke else 0.0, 0.9 if broke else 1.15)
	if broke:
		KineticAudio.play_any_3d("wood_fall", 2, at + Vector3.DOWN, -1.0, 1.1, 0.34)
	if _pick_row(0.0) < 0:
		_solid = false
		_rebuild_t = rebuild_after_sec
	_build_look()
	return broke


func _snap_slat(row: int, local: Vector3, dir: Vector3) -> void:
	_slats[row].disabled = true
	_marks = _marks.filter(func(m: Vector3) -> bool: return not _get_slat_box(row).grow(0.01).has_point(Vector3(0.0, m.y, 0.0)))
	var along_x := _runs_along_x()
	var wide := (wall_size.x if along_x else wall_size.z) - 0.5
	var high := wall_size.y / _slat_hp.size()
	var turn := Basis.IDENTITY if along_x else Basis(Vector3.UP, PI * 0.5)
	var cut := clampf(_to_look(local).x, -wide * 0.3, wide * 0.3)
	var floor_y := _find_floor(Vector3(0.0, _get_slat_box(row).get_center().y, 0.0) + (global_basis.inverse() * dir).normalized() * 1.6)
	for s: float in [-1.0, 1.0]:
		var a := minf(cut, s * wide * 0.5)
		var b := maxf(cut, s * wide * 0.5)
		var bm := BoxMesh.new()
		bm.size = Vector3(b - a - 0.04, high * 0.86, 0.12)
		var mi := MeshInstance3D.new()
		mi.mesh = bm
		mi.material_override = _wood
		mi.top_level = true
		add_child(mi)
		mi.global_transform = Transform3D(global_basis * turn, to_global(turn * Vector3((a + b) * 0.5, _get_slat_box(row).get_center().y, 0.0)))
		_bits.append({
			"node": mi,
			"vel": dir * randf_range(4.0, 8.5) + Vector3(0.0, randf_range(0.5, 3.0), 0.0) + global_basis * turn * Vector3(s * 1.4, 0.0, 0.0),
			"spin": Vector3(randf_range(-5.0, 5.0), randf_range(-3.0, 3.0), randf_range(-6.0, 6.0)),
			"floor": floor_y + 0.08,
			"t": 0.0,
		})


func _drop_bits(delta: float) -> void:
	var i := _bits.size() - 1
	while i >= 0:
		var q := _bits[i]
		var node := q["node"] as MeshInstance3D
		q["t"] = float(q["t"]) + delta
		var t: float = q["t"]
		if t >= SLAT_LIFE:
			node.queue_free()
			_bits.remove_at(i)
			i -= 1
			continue
		var vel: Vector3 = q["vel"]
		var low: float = q["floor"]
		if node.global_position.y > low or vel.y > 0.0:
			vel.y -= SLAT_FALL * delta
			node.global_position += vel * delta
			node.global_basis = Basis.from_euler((q["spin"] as Vector3) * delta) * node.global_basis
			if node.global_position.y <= low:
				node.global_position.y = low
				if vel.y < -4.0:
					vel = Vector3(vel.x * 0.45, -vel.y * 0.22, vel.z * 0.45)
				else:
					vel = Vector3.ZERO
			q["vel"] = vel
		else:
			var thin := node.global_basis.z.normalized()
			var flat := Vector3.UP if thin.y >= 0.0 else Vector3.DOWN
			if thin.dot(flat) < 0.999 and thin.cross(flat).length_squared() > 0.0001:
				node.global_basis = Basis(thin.cross(flat).normalized(), thin.angle_to(flat) * clampf(delta * 14.0, 0.0, 1.0)) * node.global_basis
		if t > SLAT_LIFE - 0.6:
			node.scale = Vector3.ONE * maxf(0.01, (SLAT_LIFE - t) / 0.6)
		i -= 1


func _clear_bits() -> void:
	for q in _bits:
		if is_instance_valid(q["node"]):
			(q["node"] as Node).queue_free()
	_bits.clear()


func rehearse() -> void:
	var hit := Vector3(0.0, 0.0, 0.1)
	_spawn_chunks(hit, Vector3.FORWARD, 20.0)
	_spawn_dust(hit, Vector3.FORWARD)
	_spawn_flash(hit)
	_flash.light_energy = 0.01
	_spawn_chips(hit, Vector3.FORWARD)
	if loose:
		_snap_slat(0, hit, Vector3.FORWARD)
	_marks.append(Vector3(0.1, 0.1, 0.0))
	_build_look()


func _is_wooden() -> bool:
	return _get_look() in [Look.DOOR, Look.BOARDS, Look.FLOOR]


func _get_look() -> Look:
	if look != Look.AUTO:
		return look
	if wall_size.y < minf(wall_size.x, wall_size.z):
		return Look.FLOOR
	return Look.GLAZING if wall_size.y > 6.5 else Look.WINDOW


func _get_glow() -> float:
	return 0.10 + 0.22 * _armed


func _make_materials() -> void:
	var pick := absi(int(global_position.x * 3.0 + global_position.y * 5.0 + global_position.z * 7.0))
	_wood = StandardMaterial3D.new()
	_wood.albedo_texture = PLANK_TEX
	_wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_wood.uv1_triplanar = true
	_wood.uv1_scale = Vector3.ONE * 0.42
	_wood.roughness = 0.94
	_paint = StandardMaterial3D.new()
	_paint.albedo_texture = PAINT_TEX
	_paint.albedo_color = PAINTS[pick % PAINTS.size()]
	_paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_paint.uv1_triplanar = true
	_paint.uv1_scale = Vector3.ONE * 0.5
	_paint.roughness = 0.72
	_glass = StandardMaterial3D.new()
	_glass.albedo_texture = GLASS_TEX
	_glass.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass.uv1_scale = Vector3(3.0, 2.0, 1.0)
	_glass.roughness = 0.28
	_glass.emission_enabled = true
	_glass.emission = Color(0.92, 0.80, 0.58)
	_glass.emission_energy_multiplier = 0.0 if KineticEnemy.gloom else _get_glow()


func _put(at: Vector3, size: Vector3, mat: Material) -> void:
	if not _parts.has(mat):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_material(mat)
		_parts[mat] = st
	var bm := BoxMesh.new()
	bm.size = size
	(_parts[mat] as SurfaceTool).append_from(bm, 0, _tilt * Transform3D(Basis.IDENTITY, at))


func _build_look() -> void:
	_parts.clear()
	var along_x := wall_size.x >= wall_size.z
	var w := wall_size.x if along_x else wall_size.z
	var h := wall_size.y
	match _get_look():
		Look.DOOR:
			_build_door(w, h)
		Look.WINDOW:
			_build_window(w, h, 1.5, _paint, 0.16)
		Look.GLAZING:
			_build_window(w, h, 2.1, STEEL, 0.22)
		Look.BOARDS:
			_build_boards(w, h)
		Look.FLOOR:
			_build_floor()
			along_x = true
		Look.ICE:
			_put(Vector3.ZERO, Vector3(w, h, wall_size.z if along_x else wall_size.x), _get_ice())
	_tilt = Transform3D.IDENTITY
	_put_marks(along_x)
	var am: ArrayMesh = null
	for mat: Material in _parts:
		am = (_parts[mat] as SurfaceTool).commit(am)
	_parts.clear()
	if _look_node == null:
		_look_node = MeshInstance3D.new()
		_mesh.add_child(_look_node)
	_look_node.mesh = am
	_look_node.rotation.y = 0.0 if along_x else PI * 0.5


func _get_ice() -> Material:
	return load(ICE_PATH) as Material


func _runs_along_x() -> bool:
	return wall_size.x >= wall_size.z or _get_look() == Look.FLOOR


func _to_look(p: Vector3) -> Vector3:
	return p if _runs_along_x() else p.rotated(Vector3.UP, -PI * 0.5)


func _get_toughness() -> float:
	var base := 200.0
	match _get_look():
		Look.ICE:
			base = 90.0
		Look.WINDOW:
			base = 130.0
		Look.DOOR:
			base = 260.0
		Look.GLAZING, Look.FLOOR:
			base = 260.0
	return base if fragile else base * 2.5


func _get_wear() -> float:
	return clampf(1.0 - _health / _get_toughness(), 0.0, 1.0)


static func _make_mark_material(cracked: bool) -> StandardMaterial3D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	var arms := 9 if cracked else 7
	for x in 32:
		for y in 32:
			var d := Vector2(float(x) - 15.5, float(y) - 15.5)
			var r := d.length()
			var a := fposmod(d.angle() / TAU * arms + 0.18 * sin(r * 0.7), 1.0)
			var spike := absf(a - 0.5) * 2.0
			var reach := 15.0 - 7.0 * absf(sin(floorf(d.angle() / TAU * arms) * 2.3))
			if cracked:
				var line := spike > 1.0 - 1.5 / maxf(r, 1.5) and r < reach
				var web := absf(r - 6.5 - 1.5 * sin(d.angle() * 4.0)) < 0.55
				if r < 2.2:
					img.set_pixel(x, y, Color(0.05, 0.05, 0.05, 1.0))
				elif line or web:
					img.set_pixel(x, y, Color(0.90, 0.92, 0.90, 1.0))
			elif r < 3.6 + 1.3 * sin(d.angle() * 5.0):
				img.set_pixel(x, y, Color(0.03, 0.025, 0.02, 1.0))
			elif r < reach * 0.62 and spike > 0.45:
				img.set_pixel(x, y, Color(0.62, 0.50, 0.34, 1.0))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	return mat


func _put_marks(along_x: bool) -> void:
	if _marks.is_empty():
		return
	var glass := not _is_wooden()
	if _hole_mat == null:
		_hole_mat = _make_mark_material(false)
		_crack_mat = _make_mark_material(true)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * (1.15 if glass else 0.42)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := _crack_mat if glass else _hole_mat
	st.set_material(mat)
	var half_thick := (wall_size.z if along_x else wall_size.x) * 0.5
	for i in _marks.size():
		var m := _marks[i]
		if _get_look() == Look.FLOOR:
			for s: float in [-1.0, 1.0]:
				st.append_from(quad, 0, Transform3D(Basis(Vector3.RIGHT, -s * PI * 0.5), Vector3(m.x, s * (wall_size.y * 0.5 + 0.02), m.z)))
			continue
		var depth := minf(half_thick, 0.05 if glass else 0.17)
		for s: float in [-1.0, 1.0]:
			st.append_from(quad, 0, Transform3D(Basis(Vector3.UP, 0.0 if s > 0.0 else PI) * Basis(Vector3.BACK, float(i) * 1.9), Vector3(m.x, m.y, s * depth)))
	_parts[mat] = st


func is_crossed(from: Vector3, to: Vector3) -> bool:
	var box := AABB(-wall_size * 0.5, wall_size).grow(0.12)
	var a := to_local(from)
	var b := to_local(to)
	if loose:
		for j in _slat_hp.size():
			var one := _get_slat_box(j).grow(0.05)
			if _slat_hp[j] > 0.0 and (one.has_point(b) or one.intersects_segment(a, b) != null):
				return true
		return false
	return box.has_point(b) or box.intersects_segment(a, b) != null


func take_hit(amount: float, at: Vector3, dir: Vector3) -> bool:
	if not _solid or amount <= 0.0:
		return false
	if loose:
		return _hit_slats(amount, at, dir)
	_health -= amount
	if _health <= 0.0:
		shatter(at - dir * 1.5, dir, clampf(14.0 + amount * 0.10, 16.0, 34.0))
		return true
	var local := to_local(at).clamp(-wall_size * 0.5, wall_size * 0.5)
	_wear_at(_to_look(local))
	_jolt = 1.0
	_jolt_dir = (global_basis.inverse() * dir).normalized()
	_spawn_chips(local, _jolt_dir)
	var now := Time.get_ticks_msec()
	if now - _hit_sound_ms > 45:
		_hit_sound_ms = now
		if _is_wooden():
			KineticAudio.play_any_3d("wood_hit", 3, at, 0.0, 1.15)
			if _get_wear() > 0.4:
				KineticAudio.play_any_3d("wood_break", 4, at, -2.0, 1.2)
		else:
			KineticAudio.play_any_3d("glass_break" if _get_wear() > 0.25 else "glass_hit", 6 if _get_wear() > 0.25 else 2, at, 0.0, 1.2)
	return false


func pound(at: Vector3, dir: Vector3) -> void:
	if not _solid:
		return
	KineticAudio.play_any_3d("door_pound", 2, at, 4.0, 0.95)
	if loose:
		_hit_slats(SLAT_HP * 2.0, at, dir)
		return
	var local := to_local(at).clamp(-wall_size * 0.5, wall_size * 0.5)
	_wear_at(_to_look(local))
	_jolt = 1.6
	_jolt_dir = (global_basis.inverse() * dir).normalized()
	_spawn_chips(local, _jolt_dir)


func _wear_at(p: Vector3) -> void:
	var w := wall_size.x if _runs_along_x() else wall_size.z
	var h := wall_size.y
	match _get_look():
		Look.WINDOW, Look.GLAZING:
			var grid := _get_panes(w, h, 1.5 if _get_look() == Look.WINDOW else 2.1)
			var cell := Vector2i(clampi(int((p.x / w + 0.5) * grid.x), 0, grid.x - 1), clampi(int((p.y / h + 0.5) * grid.y), 0, grid.y - 1))
			if _gone.has(cell):
				return
			var near := Vector3(-w * 0.5 + (cell.x + 0.5) * w / grid.x, -h * 0.5 + (cell.y + 0.5) * h / grid.y, 0.0)
			for m in _marks:
				if m.distance_to(near) < maxf(w / grid.x, h / grid.y) * 0.5:
					_gone[cell] = true
					_marks.erase(m)
					_build_look()
					return
			_marks.append(Vector3(clampf(p.x, near.x - 0.3, near.x + 0.3), clampf(p.y, near.y - 0.4, near.y + 0.4), 0.0))
		Look.BOARDS:
			var row := clampi(int((p.y / h + 0.5) * maxi(2, roundi(h / 0.62))), 0, maxi(2, roundi(h / 0.62)) - 1)
			_gone[row] = int(_gone.get(row, 0)) + 1
			_marks.append(p)
		Look.FLOOR:
			var n := maxi(2, roundi(wall_size.x / 0.9))
			var plank := clampi(int((p.x / wall_size.x + 0.5) * n), 0, n - 1)
			_gone[plank] = int(_gone.get(plank, 0)) + 1
			_marks.append(p)
		_:
			_marks.append(p)
	if _marks.size() > 18:
		_marks.pop_front()
	_build_look()


func _spawn_chips(at: Vector3, dir: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3(0.26, 0.07, 0.05) if _is_wooden() else Vector3(0.17, 0.15, 0.02)
	bm.material = _wood if _is_wooden() else _glass
	var chips := CPUParticles3D.new()
	if _get_look() == Look.ICE:
		bm.size = Vector3(0.17, 0.15, 0.12)
		bm.material = _get_ice()
	chips.mesh = bm
	chips.amount = 9
	chips.lifetime = 0.8
	chips.one_shot = true
	chips.explosiveness = 1.0
	chips.direction = -dir
	chips.spread = 55.0
	chips.initial_velocity_min = 2.5
	chips.initial_velocity_max = 8.0
	chips.angle_max = 360.0
	chips.particle_flag_rotate_y = true
	chips.gravity = global_basis.inverse() * Vector3(0.0, -18.0, 0.0)
	chips.scale_amount_min = 0.5
	chips.scale_amount_max = 1.4
	chips.position = at
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chips)
	chips.emitting = true
	chips.finished.connect(chips.queue_free)


func _build_door(w: float, h: float) -> void:
	var leaves := 2 if w > 2.6 else 1
	var lw := w / leaves
	_put(Vector3(0.0, h * 0.5 - 0.1, 0.0), Vector3(w, 0.2, 0.44), _wood)
	for s: float in [-1.0, 1.0]:
		_put(Vector3(s * (w * 0.5 - 0.1), 0.0, 0.0), Vector3(0.2, h, 0.44), _wood)
	for i in leaves:
		var cx := (float(i) + 0.5 - leaves * 0.5) * lw
		var side := 1.0 if i == 0 else -1.0
		var hinge := Vector3(cx - side * lw * 0.5, 0.0, 0.0)
		var wear := _get_wear()
		_tilt = Transform3D.IDENTITY
		if wear > 0.45:
			_tilt = Transform3D(Basis(Vector3.UP, side * 0.16 * wear) * Basis(Vector3.BACK, -side * 0.07 * wear), hinge) * Transform3D(Basis.IDENTITY, -hinge)
		_put(Vector3(cx, -h * 0.20, 0.0), Vector3(lw - 0.16, h * 0.56, 0.16), _paint)
		for s: float in [-1.0, 1.0]:
			_put(Vector3(cx + s * (lw * 0.5 - 0.24), h * 0.26, 0.0), Vector3(0.34, h * 0.38, 0.16), _paint)
			_put(Vector3(cx, -h * 0.20, s * 0.11), Vector3(lw - 0.86, h * 0.36, 0.07), _paint)
			_put(Vector3(cx, -h * 0.5 + 0.22, s * 0.10), Vector3(lw - 0.24, 0.36, 0.05), STEEL)
			_put(Vector3(cx + side * (lw * 0.5 - 0.30), -h * 0.06, s * 0.20), Vector3(0.10, 0.62, 0.12), STEEL)
		_put(Vector3(cx, h * 0.42, 0.0), Vector3(lw - 0.16, h * 0.08, 0.16), _paint)
		if wear < 0.25:
			_put(Vector3(cx, h * 0.23, 0.0), Vector3(lw - 0.80, h * 0.32, 0.05), _glass)
		_put(Vector3(cx, h * 0.23, 0.0), Vector3(0.08, h * 0.32, 0.12), _paint)


func _get_panes(w: float, h: float, step: float) -> Vector2i:
	return Vector2i(maxi(1, roundi(w / step)), maxi(2, roundi(h / (step * 1.35))))


func _build_window(w: float, h: float, step: float, bar: Material, thick: float) -> void:
	var grid := _get_panes(w, h, step)
	var cols := grid.x
	var rows := grid.y
	var cw := w / cols
	var rh := h / rows
	for i in cols + 1:
		var edge := i == 0 or i == cols
		_put(Vector3(-w * 0.5 + i * cw, 0.0, 0.0), Vector3(thick * (1.5 if edge else 0.8), h, thick * (1.7 if edge else 1.0)), bar)
	for j in rows + 1:
		var edge := j == 0 or j == rows
		_put(Vector3(0.0, -h * 0.5 + j * rh, 0.0), Vector3(w, thick * (1.5 if edge else 0.8), thick * (1.7 if edge else 1.0)), bar)
	for i in cols:
		for j in rows:
			var at := Vector3(-w * 0.5 + (i + 0.5) * cw, -h * 0.5 + (j + 0.5) * rh, 0.0)
			if _gone.has(Vector2i(i, j)):
				for q in 4:
					var corner := Vector3((-0.5 if q % 2 == 0 else 0.5) * cw * 0.78, (-0.5 if q < 2 else 0.5) * rh * 0.82, 0.0)
					_put(at + corner, Vector3(cw * (0.10 + 0.07 * ((i + j * 3 + q) % 3)), rh * (0.10 + 0.08 * ((i * 2 + j + q) % 3)), 0.03), _glass)
				continue
			var roll := (i * 7 + j * 11 + int(w * 3.0)) % 13
			if roll == 4 and rows > 2:
				_put(at, Vector3(cw * 0.92, rh * 0.92, 0.09), _wood)
			else:
				_put(at, Vector3(cw * 0.95, rh * 0.95, 0.04), _glass)


func _build_loose(w: float, h: float) -> void:
	var rows := _slat_hp.size()
	var rh := h / rows
	for s: float in [-1.0, 1.0]:
		_put(Vector3(s * (w * 0.5 - 0.13), 0.0, -0.14), Vector3(0.26, h, 0.20), _wood)
	for j in rows:
		var y := -h * 0.5 + (j + 0.5) * rh
		if _slat_hp[j] <= 0.0:
			for s: float in [-1.0, 1.0]:
				var stub := 0.26 + 0.09 * float((j * 3 + int(s) + 1) % 3)
				_put(Vector3(s * (w * 0.5 - stub * 0.5), y, 0.02), Vector3(stub, rh * 0.80, 0.12), _wood)
			continue
		var hits := int(_gone.get(j, 0))
		var pivot := Vector3(-w * 0.45, y, 0.0)
		_tilt = Transform3D(Basis(Vector3.BACK, 0.012 * float((j * 5) % 3 - 1) - 0.03 * float(mini(hits, 3))), pivot) * Transform3D(Basis.IDENTITY, -pivot)
		_put(Vector3(0.0, y, 0.02 + 0.03 * float(j % 2)), Vector3(w - 0.04, rh * 0.92, 0.13), _wood)
		for s: float in [-1.0, 1.0]:
			_put(Vector3(s * (w * 0.5 - 0.13), y, 0.12), Vector3(0.09, 0.09, 0.05), STEEL)
		_tilt = Transform3D.IDENTITY


func _build_boards(w: float, h: float) -> void:
	if loose:
		if not _slat_hp.is_empty():
			_build_loose(w, h)
		return
	var posts := maxi(2, roundi(w / 2.6) + 1)
	for i in posts:
		_put(Vector3(-w * 0.5 + 0.16 + i * (w - 0.32) / (posts - 1), 0.0, -0.14), Vector3(0.28, h, 0.22), _wood)
	var rows := maxi(2, roundi(h / 0.62))
	var rh := h / rows
	for j in rows:
		var roll := (j * 5 + int(w + h)) % 7
		var hits := int(_gone.get(j, 0))
		if roll == 3 or hits > 2:
			continue
		var pivot := Vector3(-w * 0.45, -h * 0.5 + (j + 0.5) * rh, 0.0)
		_tilt = Transform3D(Basis(Vector3.BACK, -0.045 * hits), pivot) * Transform3D(Basis.IDENTITY, -pivot)
		var cut := 0.0 if roll != 5 else w * 0.18
		_put(Vector3(-cut * 0.5 if j % 2 == 0 else cut * 0.5, -h * 0.5 + (j + 0.5) * rh, 0.06), Vector3(w - cut, rh * 0.86, 0.12), _wood)


func _build_floor() -> void:
	var n := maxi(2, roundi(wall_size.x / 0.9))
	var pw := wall_size.x / n
	for i in n:
		if int(_gone.get(i, 0)) > 3:
			continue
		var short := 0.0 if (i * 5) % 7 != 2 else wall_size.z * 0.06
		_put(Vector3(-wall_size.x * 0.5 + (i + 0.5) * pw, wall_size.y * 0.5 - 0.10, short * 0.5), Vector3(pw * 0.93, 0.20, wall_size.z - short), _wood)
	var joists := maxi(2, roundi(wall_size.z / 3.2))
	for j in joists:
		_put(Vector3(0.0, -0.05, -wall_size.z * 0.5 + (j + 0.5) * wall_size.z / joists), Vector3(wall_size.x, wall_size.y * 0.7, 0.34), _wood)


func get_smash_sound() -> String:
	if not fragile:
		return "wall"
	return "door" if _is_wooden() else "window"


func is_solid() -> bool:
	return _solid


func get_nearest_point(at: Vector3) -> Vector3:
	if loose and _solid:
		var local := to_local(at)
		var box := _get_slat_box(maxi(_pick_row(local.y), 0))
		return to_global(local.clamp(box.position, box.end))
	return to_global(to_local(at).clamp(-wall_size * 0.5, wall_size * 0.5))


func is_swept(from: Vector3, to: Vector3) -> bool:
	var box := AABB(-wall_size * 0.5, wall_size).grow(0.75)
	var a := to_local(from)
	var b := to_local(to)
	return box.has_point(a) or box.has_point(b) or box.intersects_segment(a, b) != null


func shatter(from: Vector3, dir: Vector3, spd: float = 24.0) -> Vector3:
	_solid = false
	_mesh.visible = loose
	_col.disabled = true
	_rebuild_t = rebuild_after_sec
	var hit := to_local(from + dir * 1.5).clamp(-wall_size * 0.5, wall_size * 0.5)
	var local_dir := (global_basis.inverse() * dir).normalized()
	if loose:
		for j in _slat_hp.size():
			if _slat_hp[j] > 0.0:
				_slat_hp[j] = 0.0
				_snap_slat(j, hit, dir)
		_build_look()
	else:
		_spawn_chunks(hit, local_dir, spd)
	_spawn_dust(hit, local_dir)
	_spawn_flash(hit)
	var at := to_global(hit)
	var big := wall_size.x * wall_size.y * wall_size.z / maxf(minf(wall_size.x, minf(wall_size.y, wall_size.z)), 0.01) > 30.0
	if _is_wooden():
		KineticAudio.play_break_wood(at, big, _get_look() == Look.DOOR)
	else:
		KineticAudio.play_break_glass(at, big)
	if not fragile and not loose:
		KineticAudio.play_break_stone(at)
	return at


func _spawn_flash(hit: Vector3) -> void:
	_flash = OmniLight3D.new()
	_flash.light_color = Color(0.92, 0.90, 0.82)
	_flash.light_energy = 2.4
	_flash.omni_range = 17.0
	_flash.position = hit
	add_child(_flash)
	var tw := create_tween()
	tw.tween_property(_flash, ^"light_energy", 0.0, 0.24)
	tw.tween_callback(_flash.queue_free)


func _spawn_dust(hit: Vector3, dir: Vector3) -> void:
	var lit := KineticEnemy.gloom
	if _dust_mat == null or (_dust_mat.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL) != lit:
		_make_dust(lit)
	var quad := QuadMesh.new()
	quad.size = Vector2(3.4, 3.4)
	quad.material = _dust_mat
	var puff := CPUParticles3D.new()
	puff.mesh = quad
	puff.amount = 30
	puff.lifetime = 2.1
	puff.one_shot = true
	puff.explosiveness = 0.96
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	puff.emission_box_extents = Vector3(wall_size.x * 0.36, wall_size.y * 0.36, wall_size.z * 0.4)
	puff.direction = dir
	puff.spread = 38.0
	puff.initial_velocity_min = 3.0
	puff.initial_velocity_max = 15.0
	puff.damping_min = 7.0
	puff.damping_max = 11.0
	puff.gravity = global_basis.inverse() * Vector3(0.0, -0.8, 0.0)
	puff.scale_amount_min = 0.7
	puff.scale_amount_max = 1.7
	puff.scale_amount_curve = _dust_grow
	puff.color_ramp = _dust_ramp
	puff.position = hit * 0.25
	add_child(puff)
	puff.emitting = true
	puff.finished.connect(puff.queue_free)


static func _make_dust(lit: bool) -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	grad.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 32
	tex.height = 32
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.albedo_color = Color(0.74, 0.72, 0.67, 0.34)
	mat.proximity_fade_enabled = true
	mat.proximity_fade_distance = 1.2
	mat.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	mat.distance_fade_min_distance = 1.0
	mat.distance_fade_max_distance = 5.0
	_dust_mat = mat
	_dust_ramp = Gradient.new()
	_dust_ramp.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	_dust_ramp.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	_dust_grow = Curve.new()
	_dust_grow.add_point(Vector2(0.0, 0.35))
	_dust_grow.add_point(Vector2(1.0, 1.0))


func reset_set_piece() -> void:
	_solid = true
	_health = _get_toughness()
	_jolt = 0.0
	_mesh.position = Vector3.ZERO
	if not _gone.is_empty() or not _marks.is_empty():
		_gone.clear()
		_marks.clear()
		if not loose:
			_build_look()
	_mesh.visible = true
	_col.disabled = loose
	if loose:
		_clear_bits()
		_nail_slats()
	_rebuild_t = 0.0
	_drop_chunks()


func _drop_chunks() -> void:
	for c in _chunks:
		c.queue_free()
	_chunks.clear()


func _find_floor(local_p: Vector3) -> float:
	var top := to_global(local_p)
	var q := PhysicsRayQueryParameters3D.create(top + Vector3(0.0, 0.5, 0.0), top + Vector3(0.0, -40.0, 0.0), 1)
	q.exclude = [get_rid()]
	var res := get_world_3d().direct_space_state.intersect_ray(q)
	return (res["position"] as Vector3).y if not res.is_empty() else -INF


func _spawn_chunks(hit: Vector3, dir: Vector3, spd: float) -> void:
	_drop_chunks()
	_chunk_xf.clear()
	_chunk_vel.clear()
	_chunk_spin.clear()
	_chunk_rest.clear()
	_chunk_floor.clear()
	_chunk_t = 0.0
	var half := wall_size * 0.5
	var flat_wall := absf((global_basis * Vector3.UP).y) < 0.5 or wall_size.y < minf(wall_size.x, wall_size.z)
	var cols := clampi(int(wall_size.x / 1.15), 3, 12)
	var rows := clampi(int(wall_size.y / 1.15), 1, 10)
	var deep := clampi(int(wall_size.z / 1.15), 1, 12)
	var cell := Vector3(wall_size.x / cols, wall_size.y / rows, wall_size.z / deep)
	var ahead := _find_floor(hit + dir * 5.0)
	var under := _find_floor(hit + dir * 1.5)
	var push := clampf(spd * 1.15, 22.0, 58.0)
	for x in cols:
		for y in rows:
			for z in deep:
				var shift := 0.5 * cell.x if y % 2 == 1 and x < cols - 1 else 0.0
				var p := Vector3((x + 0.5) * cell.x + shift, (y + 0.5) * cell.y, (z + 0.5) * cell.z) - half
				var rim := minf(half.x - absf(p.x), half.z - absf(p.z)) if flat_wall else minf(half.x - absf(p.x), half.y - p.y)
				var stub := rim < STUB_REACH and p.distance_to(hit) > 2.6 and randf() < 0.72
				var near := clampf(1.0 - p.distance_to(hit) / 6.0, 0.0, 1.0)
				var away := (p - hit).normalized() if p.distance_to(hit) > 0.1 else Vector3.UP
				var pieces := 1 if stub or randf() < 0.55 else 3
				for k in pieces:
					var sz := randf_range(0.80, 1.04) if pieces == 1 else randf_range(0.30, 0.58)
					var off := Vector3.ZERO if pieces == 1 else Vector3(randf_range(-0.3, 0.3) * cell.x, randf_range(-0.3, 0.3) * cell.y, 0.0)
					var turn := Basis.from_euler(Vector3(0.0, 0.0, randf_range(-0.16, 0.16)))
					_chunk_xf.append(Transform3D(turn * Basis.from_scale(Vector3(sz, sz * randf_range(0.8, 1.0), sz)), p + off))
					_chunk_rest.append(2 if stub else 0)
					_chunk_floor.append(ahead if near > 0.35 else under)
					_chunk_vel.append(dir * lerpf(3.0, push, near * near) * randf_range(0.7, 1.15) + away * randf_range(3.0, 11.0) * (0.4 + near))
					_chunk_spin.append(Vector3(randf_range(-13.0, 13.0), randf_range(-13.0, 13.0), randf_range(-13.0, 13.0)) * (0.35 + near))
	var across := wall_size.x >= wall_size.z
	for kind in 2:
		var mesh := BoxMesh.new()
		mesh.size = cell * 0.62 if kind == 0 else Vector3(cell.x * 0.96, minf(cell.y * 0.24, 0.3), cell.z * 0.96)
		if not flat_wall:
			if across:
				mesh.size.z = 0.05 if kind == 0 else 0.14
			else:
				mesh.size.x = 0.05 if kind == 0 else 0.14
		mesh.material = _wood if kind == 1 or _is_wooden() else _glass
		if _get_look() == Look.ICE:
			mesh.size = cell * (0.66 if kind == 0 else 0.86)
			mesh.material = _get_ice()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = (_chunk_xf.size() + 1 - kind) / 2
		var inst := MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inst.custom_aabb = AABB(-Vector3.ONE * 60.0, Vector3.ONE * 120.0)
		add_child(inst)
		_chunks.append(inst)
	for i in _chunk_xf.size():
		_chunks[i % 2].multimesh.set_instance_transform(i / 2, _chunk_xf[i])


func _advance_chunks(delta: float) -> void:
	if _chunk_t >= CHUNK_LIFE:
		return
	_chunk_t += delta
	var to_local_dir := global_basis.inverse()
	var fall := to_local_dir * Vector3(0.0, -27.0, 0.0)
	var up := to_local_dir * Vector3.UP
	var fade := 1.0 - smoothstep(CHUNK_LIFE * 0.72, CHUNK_LIFE, _chunk_t)
	for i in _chunk_xf.size():
		if _chunk_rest[i] == 2:
			continue
		var xf := _chunk_xf[i]
		if _chunk_rest[i] == 0:
			_chunk_vel[i] += fall * delta
			xf.origin += _chunk_vel[i] * delta
			xf.basis = Basis.from_euler(_chunk_spin[i] * delta) * xf.basis
			var above := to_global(xf.origin).y - _chunk_floor[i] - 0.22
			if above < 0.0 and above > -3.0 and _chunk_vel[i].dot(up) < 0.0:
				xf.origin -= up * above
				var down := _chunk_vel[i].dot(up)
				_chunk_vel[i] = (_chunk_vel[i] - up * down) * 0.62 - up * down * 0.34
				_chunk_spin[i] *= 0.55
				if _chunk_vel[i].length() < 1.6:
					_chunk_rest[i] = 1
			_chunk_xf[i] = xf
		elif fade >= 1.0:
			continue
		_chunks[i % 2].multimesh.set_instance_transform(i / 2, Transform3D(xf.basis.scaled(Vector3.ONE * maxf(fade, 0.001)), xf.origin))


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if not _chunks.is_empty():
		_advance_chunks(delta)
	if not _bits.is_empty():
		_drop_bits(delta)
	if _jolt > 0.0:
		_jolt = maxf(0.0, _jolt - 5.0 * delta)
		_mesh.position = _jolt_dir * sin(_jolt * 19.0) * _jolt * 0.10
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _solid:
		var want := 1.0 if _player.wrecking_timer > 0.0 or _player.is_towing() else 0.0
		if not is_equal_approx(want, _armed):
			_armed = move_toward(_armed, want, 6.0 * delta)
			_glass.emission_energy_multiplier = 0.0 if KineticEnemy.gloom else _get_glow()
	elif rebuild_after_sec > 0.0:
		_rebuild_t -= delta
		var clear := _player.global_position.distance_to(global_position) > maxf(wall_size.x, wall_size.y) * 0.5 + 5.0
		if _rebuild_t <= 0.0 and clear:
			reset_set_piece()
