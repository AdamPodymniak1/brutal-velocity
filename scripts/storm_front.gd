class_name StormFront
extends Node3D


const LOOK: Shader = preload("res://shaders/storm_front.gdshader")
const SIZE := Vector2(1500.0, 430.0)
const BEND := 420.0
const FAR := 780.0
const RISE := Vector2(0.0, 0.52)

var _mat: ShaderMaterial
var _clock: float = 0.0


func _ready() -> void:
	top_level = true
	_mat = ShaderMaterial.new()
	_mat.shader = LOOK
	_mat.set_shader_parameter(&"span", SIZE)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wide := 60
	var high := 18
	for j in high + 1:
		for i in wide + 1:
			var u := float(i) / wide
			var v := float(j) / high
			var side := (u - 0.5) * 2.0
			st.set_uv(Vector2(u, v))
			st.add_vertex(Vector3(side * SIZE.x * 0.5, v * SIZE.y - 190.0, side * side * BEND - v * v * 90.0))
	for j in high:
		for i in wide:
			var a := j * (wide + 1) + i
			for k: int in [a, a + 1, a + wide + 2, a, a + wide + 2, a + wide + 1]:
				st.add_index(k)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-900.0, -300.0, -300.0), Vector3(1800.0, 900.0, 1000.0))
	add_child(mi)
	visible = false


func place(at: Vector3, left: float, grown: float) -> void:
	visible = true
	_mat.set_shader_parameter(&"swell", smoothstep(RISE.x, RISE.y, grown))
	global_position = Vector3(at.x, at.y, at.z - FAR * left)


func _process(delta: float) -> void:
	if visible and not get_tree().paused:
		_clock += delta
		_mat.set_shader_parameter(&"roll", _clock)
