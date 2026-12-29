class_name FleshWall
extends BreakableWall


const RINGS := 7
const SPOKES := 26

static var _whole: ArrayMesh
static var _torn: ArrayMesh
static var _meat: ShaderMaterial

@export var thin: bool = false

var awake: bool = true
var _rag: MeshInstance3D
var _sheet: MeshInstance3D


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	if _whole == null:
		_whole = _weave(0.0)
		_torn = _weave(0.55)
		_meat = GoreFx.make_flesh(Vector2(5.0, 2.0), 0.35)
	_mesh = Node3D.new()
	add_child(_mesh)
	_sheet = _hang(_whole)
	_mesh.add_child(_sheet)
	_rag = _hang(_torn)
	_rag.visible = false
	add_child(_rag)
	_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = wall_size
	_col.shape = box
	add_child(_col)


func _hang(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _meat if not thin else _make_thin()
	mi.scale = Vector3(wall_size.x * 0.5, wall_size.y * 0.5, 1.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_thin() -> ShaderMaterial:
	var mat := GoreFx.make_flesh(Vector2(5.0, 2.0), 1.15)
	mat.set_shader_parameter(&"deep", Color(0.20, 0.012, 0.010))
	mat.set_shader_parameter(&"wet", Color(0.72, 0.13, 0.075))
	mat.set_shader_parameter(&"fat", Color(0.86, 0.42, 0.22))
	return mat


func _weave(hole: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rows := []
	for i in RINGS + 1:
		var row := []
		for j in SPOKES + 1:
			var a := TAU * float(j) / float(SPOKES)
			var rag := hole + 0.17 * sin(float(j % SPOKES) * 2.7) * signf(hole) + 0.09 * sin(float(j % SPOKES) * 5.1) * signf(hole)
			var r := lerpf(1.12, maxf(rag, 0.0), float(i) / float(RINGS))
			var fold := 0.30 * sin(a * 7.0) * (1.0 - r) * r * 4.0
			var bulge := 0.9 * (1.0 - r * r) - (1.9 * float(i) / float(RINGS) if hole > 0.0 else 0.0)
			row.append([Vector3(cos(a) * r, sin(a) * r, bulge + fold), Vector2(float(j) / float(SPOKES), r)])
		rows.append(row)
	for i in RINGS:
		for j in SPOKES:
			for v: Array in [rows[i][j], rows[i + 1][j + 1], rows[i + 1][j], rows[i][j], rows[i][j + 1], rows[i + 1][j + 1]]:
				st.set_uv(v[1])
				st.set_color(Color(clampf(1.0 - v[1].y * 1.6, 0.0, 1.0), 0.0, 0.0))
				st.add_vertex(v[0])
	st.index()
	st.generate_normals()
	return st.commit()


func take_hit(_amount: float, at: Vector3, dir: Vector3) -> bool:
	if not fragile or not _solid:
		return false
	shatter(at, dir)
	return true


func shatter(from: Vector3, dir: Vector3, _spd: float = 24.0) -> Vector3:
	_solid = false
	_mesh.visible = false
	_rag.visible = true
	_col.disabled = true
	var hit := to_global(to_local(from + dir * 1.5).clamp(-wall_size * 0.5, wall_size * 0.5))
	GoreFx.of(self).burst(global_position.lerp(hit, 0.4) + dir * 1.5, dir, 1.0)
	return hit


func get_smash_sound() -> String:
	return "flesh"


func reset_set_piece() -> void:
	_solid = awake
	_mesh.visible = true
	_rag.visible = false
	_col.set_deferred(&"disabled", not awake)


func _process(_delta: float) -> void:
	if _solid and _sheet != null:
		var beat := pow(maxf(sin(Time.get_ticks_msec() * 0.0052 + position.z), 0.0), 3.0)
		_sheet.scale.z = 1.0 + 0.5 * beat
