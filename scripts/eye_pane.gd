class_name EyePane
extends MeshInstance3D


@export var size: Vector3 = Vector3(12.0, 10.0, 4.0)

var clear: float = 0.0:
	set(v):
		clear = v
		if _mat != null:
			_mat.set_shader_parameter(&"clear", v)

var _mat: ShaderMaterial


func _ready() -> void:
	add_to_group(&"eye_panes")
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 20
	ball.rings = 10
	mesh = ball
	scale = size
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/eye_pane.gdshader")
	_mat.set_shader_parameter(&"skin_tex", load(OldCaterpillar.YOUNG_DIR + "skin.res"))
	_mat.set_shader_parameter(&"size", size)
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_body.call_deferred()


func _add_body() -> void:
	var points := PackedVector3Array()
	for i in 7:
		for j in 12:
			var up := lerpf(-PI * 0.5, PI * 0.5, float(i) / 6.0)
			var round_ := TAU * float(j) / 12.0
			points.append(Vector3(cos(up) * cos(round_), sin(up), cos(up) * sin(round_)) * size)
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	body.add_child(col)
	get_parent().add_child(body)
	body.global_transform = Transform3D(global_basis.orthonormalized(), global_position)
