class_name SinewWeb
extends Node3D


const ARMS := 6
const JOINTS := 8
const REACH := 25.4
const COLS := 26
const ROWS := 9

static var _veil: ArrayMesh

var _arms: Array[Node3D] = []
var _mats: Array[ShaderMaterial] = []


static func get_veil() -> ArrayMesh:
	if _veil != null:
		return _veil
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in COLS + 1:
		for j in ROWS + 1:
			st.set_uv(Vector2(float(i) / float(COLS), float(j) / float(ROWS)))
			st.set_normal(Vector3.RIGHT)
			st.add_vertex(Vector3(0.0, float(j), float(i)))
			if i > 0 and j > 0:
				var n := i * (ROWS + 1) + j
				for q: int in [n - ROWS - 2, n - 1, n, n - ROWS - 2, n, n - ROWS - 1]:
					st.add_index(q)
	_veil = st.commit()
	return _veil


func build(low: float, lid: float, peak: float) -> void:
	top_level = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 19
	var lines := _weave(rng)
	var data := PackedFloat32Array()
	for line in lines:
		for k in JOINTS:
			var f := float(k) / float(JOINTS - 1)
			var p: Vector2 = (line[0] as Vector2).lerp(line[1], f)
			data.append_array([p.x, p.y, rng.randf_range(-0.10, 0.10), line[2]])
	var image := Image.create_from_data(JOINTS, lines.size(), false, Image.FORMAT_RGBAF, data.to_byte_array())
	var tex := ImageTexture.create_from_image(image)
	var box := AABB(Vector3(-8.0, 0.0, -2.0), Vector3(16.0, peak + 1.0, REACH + 4.0))
	for i in ARMS:
		var arm := Node3D.new()
		add_child(arm)
		var ropes := ShaderMaterial.new()
		ropes.shader = load("res://shaders/sinew_web.gdshader") as Shader
		ropes.set_shader_parameter(&"skin_tex", load(SinewBody.SKIN))
		ropes.set_shader_parameter(&"joints", tex)
		ropes.set_shader_parameter(&"glow", 0.12)
		ropes.set_shader_parameter(&"clear_near", 0.9)
		var batch := SinewBody.make_batch(lines.size(), lines.size() - 3, 1.0)
		batch.custom_aabb = box
		var many := MultiMeshInstance3D.new()
		many.multimesh = batch
		many.material_override = ropes
		many.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(many)
		var skin := ShaderMaterial.new()
		skin.shader = load("res://shaders/sinew_veil.gdshader") as Shader
		skin.set_shader_parameter(&"skin_tex", load(SinewBody.SKIN))
		var veil := MeshInstance3D.new()
		veil.mesh = get_veil()
		veil.material_override = skin
		veil.custom_aabb = box
		veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(veil)
		for mat: ShaderMaterial in [ropes, skin]:
			mat.set_shader_parameter(&"low", low)
			mat.set_shader_parameter(&"lid", lid)
			mat.set_shader_parameter(&"peak", peak)
			mat.set_shader_parameter(&"reach", REACH)
			_mats.append(mat)
		_arms.append(arm)
	visible = false


func _weave(rng: RandomNumberGenerator) -> Array:
	var out := [[Vector2(0.02, 0.0), Vector2(1.0, 0.0), 0.24]]
	for v: float in [0.24, 0.55, 1.0]:
		out.append([Vector2(0.03, v), Vector2(1.0, v + rng.randf_range(-0.05, 0.0)), 0.13])
	for i in 9:
		var x := 0.06 + 0.115 * float(i)
		out.append([Vector2(x, 0.0), Vector2(x + rng.randf_range(-0.03, 0.03), 1.0), rng.randf_range(0.09, 0.15)])
	for i in 8:
		var x := 0.06 + 0.115 * float(i)
		var flip := i % 2 == 0
		out.append([Vector2(x, 0.0 if flip else 0.55), Vector2(x + 0.115, 0.55 if flip else 0.0), rng.randf_range(0.06, 0.10)])
	for i in 3:
		out.append([Vector2(0.1 + 0.3 * float(i), 1.0), Vector2(0.34 + 0.3 * float(i), 0.1), 0.07])
	return out


func lay(at: Vector3, spin: float, bow: float, open: float, lows: PackedFloat32Array) -> void:
	visible = open > 0.02
	if not visible:
		return
	global_transform = Transform3D(Basis.IDENTITY, at)
	for i in ARMS:
		_arms[i].rotation.y = spin + TAU * float(i) / float(ARMS)
		for mat: ShaderMaterial in [_mats[i * 2], _mats[i * 2 + 1]]:
			mat.set_shader_parameter(&"open", open)
			mat.set_shader_parameter(&"bow", bow)
			mat.set_shader_parameter(&"low", lows[i])
