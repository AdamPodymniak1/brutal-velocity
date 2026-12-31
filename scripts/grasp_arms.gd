class_name GraspArms
extends Node3D


const JOINTS := 8
const SHEET: Texture2D = preload("res://assets/sprites/grasp/hands.png")
const SKIN: Texture2D = preload("res://assets/sprites/grasp/skin.png")
const HAND: Shader = preload("res://shaders/grasp_hand.gdshader")
const ARM: Shader = preload("res://shaders/grasp_arm.gdshader")
const SPLIT: Array[float] = [0.30, 0.36, 0.34]
const KNOB: Array[float] = [1.30, 0.92, 1.12, 1.06, 0.78, 0.98, 0.96, 1.02]

var arms: int = 0
var spare: int = 0
var root: PackedVector3Array = PackedVector3Array()
var tip: PackedVector3Array = PackedVector3Array()
var pole: PackedVector3Array = PackedVector3Array()
var lay: PackedVector3Array = PackedVector3Array()
var girth: PackedFloat32Array = PackedFloat32Array()
var palm: PackedFloat32Array = PackedFloat32Array()
var length: PackedFloat32Array = PackedFloat32Array()
var pose: PackedInt32Array = PackedInt32Array()
var tint: PackedFloat32Array = PackedFloat32Array()
var clear_near: float = 1.6

var _data: PackedFloat32Array = PackedFloat32Array()
var _image: Image
var _tex: ImageTexture
var _tubes: MultiMeshInstance3D
var _hands: MultiMesh
var _hand_mat: ShaderMaterial
var _arm_mat: ShaderMaterial
var _anchor: Vector3 = Vector3.ZERO

static var _tube: ArrayMesh


static func get_tube() -> ArrayMesh:
	if _tube != null:
		return _tube
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SIDES := 7
	const RINGS := 28
	for r in RINGS:
		for s in SIDES:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]:
				var a := TAU * float(s + q.x) / float(SIDES)
				tool.set_uv(Vector2(float(s + q.x) / float(SIDES), 0.0))
				tool.set_normal(Vector3(cos(a), 0.0, sin(a)))
				tool.add_vertex(Vector3(cos(a), float(r + q.y) / float(RINGS), sin(a)))
	_tube = tool.commit()
	return _tube


func setup(arm_count: int, loose_hands: int) -> void:
	arms = arm_count
	spare = loose_hands
	top_level = true
	for list: Variant in [root, tip, pole, lay, girth, palm, length, pose, tint]:
		list.resize(arms + spare)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + arms
	for i in arms + spare:
		tint[i] = rng.randf()
		palm[i] = 0.0
		pose[i] = rng.randi() % 8
	_data.resize(arms * JOINTS * 4)
	_image = Image.create_empty(JOINTS, maxi(arms, 1), false, Image.FORMAT_RGBAF)
	_tex = ImageTexture.create_from_image(_image)
	_arm_mat = ShaderMaterial.new()
	_arm_mat.shader = ARM
	_arm_mat.set_shader_parameter(&"joints", _tex)
	_arm_mat.set_shader_parameter(&"skin", SKIN)
	_arm_mat.set_shader_parameter(&"joint_count", JOINTS)
	_hand_mat = ShaderMaterial.new()
	_hand_mat.shader = HAND
	_hand_mat.set_shader_parameter(&"sheet", SHEET)
	_tubes = MultiMeshInstance3D.new()
	_tubes.multimesh = _make_batch(get_tube(), arms)
	_tubes.material_override = _arm_mat
	_tubes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tubes)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_hands = _make_batch(quad, arms + spare)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _hands
	mi.material_override = _hand_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	set_clear(clear_near)


func _make_batch(mesh: Mesh, count: int) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = count
	batch.custom_aabb = AABB(Vector3.ONE * -70.0, Vector3.ONE * 140.0)
	for i in count:
		batch.set_instance_transform(i, Transform3D.IDENTITY)
		batch.set_instance_custom_data(i, Color(fposmod(float(i) * 0.61803, 1.0), 0.0, 1.0, 0.0))
	return batch


func set_clear(near: float) -> void:
	clear_near = near
	_hand_mat.set_shader_parameter(&"clear_near", near)
	_arm_mat.set_shader_parameter(&"clear_near", near)


func set_glow(amount: float) -> void:
	_hand_mat.set_shader_parameter(&"glow", amount)
	_arm_mat.set_shader_parameter(&"glow", amount)


func hide_arm(i: int) -> void:
	palm[i] = 0.0
	girth[i] = 0.0


func _solve(i: int, joint: Array[Vector3]) -> void:
	var a := root[i]
	var d := tip[i]
	var gap := a.distance_to(d)
	var whole := maxf(length[i], gap * 1.015)
	var way := (d - a) / maxf(gap, 0.001)
	var bend := pole[i] - way * pole[i].dot(way)
	bend = bend.normalized() if bend.length_squared() > 0.0001 else way.cross(Vector3(0.3, 0.2, 0.9)).normalized()
	var slack := sqrt(maxf(whole * whole - gap * gap, 0.0)) * 0.5
	joint[0] = a
	joint[1] = a + way * gap * SPLIT[0] + bend * slack
	joint[2] = a + way * gap * (SPLIT[0] + SPLIT[1]) - bend * slack * 0.45 + Vector3.UP * slack * 0.35
	joint[3] = d
	for n in 4:
		joint[2] = d + (joint[2] - d).normalized() * whole * SPLIT[2]
		joint[1] = joint[2] + (joint[1] - joint[2]).normalized() * whole * SPLIT[1]
		joint[1] = a + (joint[1] - a).normalized() * whole * SPLIT[0]
		joint[2] = joint[1] + (joint[2] - joint[1]).normalized() * whole * SPLIT[1]


func refresh(anchor: Vector3) -> void:
	_anchor = anchor
	global_transform = Transform3D(Basis.IDENTITY, anchor)
	var joint: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	for i in arms:
		var thick := girth[i]
		if thick <= 0.0:
			for k in JOINTS:
				_data[(i * JOINTS + k) * 4 + 3] = 0.0
			_place_hand(i, Vector3.ZERO, Vector3.UP, 0.0)
			continue
		_solve(i, joint)
		for k in JOINTS:
			var at: Vector3
			match k:
				0: at = joint[0]
				1: at = joint[0].lerp(joint[1], 0.5)
				2: at = joint[1].lerp(joint[0], 0.10)
				3: at = joint[1].lerp(joint[2], 0.10)
				4: at = joint[1].lerp(joint[2], 0.5)
				5: at = joint[2].lerp(joint[1], 0.10)
				6: at = joint[2].lerp(joint[3], 0.12)
				_: at = joint[3]
			var n := (i * JOINTS + k) * 4
			_data[n] = at.x - anchor.x
			_data[n + 1] = at.y - anchor.y
			_data[n + 2] = at.z - anchor.z
			_data[n + 3] = thick * KNOB[k]
		var way := (joint[3] - joint[2]).normalized()
		if lay[i] != Vector3.ZERO:
			way = (way * 0.45 + lay[i]).normalized()
		_place_hand(i, joint[3], way, -palm[i])
	if arms > 0:
		_image.set_data(JOINTS, arms, false, Image.FORMAT_RGBAF, _data.to_byte_array())
		_tex.update(_image)


func _place_hand(i: int, at: Vector3, way: Vector3, size: float) -> void:
	var side := way.cross(Vector3(0.21, 0.09, 0.97)).normalized()
	_hands.set_instance_transform(i, Transform3D(Basis(side, way, side.cross(way)), at - _anchor))
	_hands.set_instance_custom_data(i, Color(float(pose[i]), size, 1.0 if i % 2 == 0 else -1.0, tint[i]))


func place_loose(k: int, at: Vector3, way: Vector3, size: float) -> void:
	_place_hand(arms + k, at, way, size)
