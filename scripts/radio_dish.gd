@tool
class_name RadioDish
extends Node3D


const SHELL := 0.28
const RINGS := 7
const SEGS := 30
const RED := Color(1.0, 0.16, 0.06)

@export var wide: float = 12.0
@export var curve: float = 15.0
@export var solid: bool = false
@export var feed: bool = true
@export var leg: float = 60.0
@export var leg_wide: float = 2.4
@export var skin: Material
@export var steel: Material
@export var stone: Material

var _bars: Array[Transform3D] = []


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_bars.clear()
	_raise_bowl()
	_raise_back()
	if feed:
		_raise_feed()
	if leg > 0.0:
		_raise_leg()
	_flush()


func get_depth(r: float) -> float:
	return curve - sqrt(maxf(0.0, curve * curve - r * r))


func _spot(r: float, a: float, lift: float = 0.0) -> Vector3:
	return Vector3(cos(a) * r, get_depth(r) + lift, sin(a) * r)


func _raise_bowl() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in RINGS:
		var r0 := wide * float(k) / float(RINGS)
		var r1 := wide * float(k + 1) / float(RINGS)
		for i in SEGS:
			var a := TAU * float(i) / float(SEGS)
			var b := TAU * float(i + 1) / float(SEGS)
			for side in 2:
				var lift := 0.0 if side == 0 else -SHELL
				var p := [_spot(r0, a, lift), _spot(r1, a, lift), _spot(r1, b, lift), _spot(r0, b, lift)]
				var order := [0, 1, 2, 0, 2, 3] if side == 0 else [0, 2, 1, 0, 3, 2]
				for n: int in order:
					var v: Vector3 = p[n]
					var up := Vector3(-v.x, curve - get_depth(Vector2(v.x, v.z).length()), -v.z).normalized()
					st.set_normal(up if side == 0 else -up)
					st.set_uv(Vector2(v.x, v.z) * 0.1)
					st.add_vertex(v)
	for i in SEGS:
		var a := TAU * float(i) / float(SEGS)
		var b := TAU * float(i + 1) / float(SEGS)
		_bar(_spot(wide, a, -0.1), _spot(wide, b, -0.1), 0.42)
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = skin
	add_child(mi)
	if not solid or Engine.is_editor_hint():
		return
	var body := StaticBody3D.new()
	body.add_to_group(&"no_wallrun")
	body.add_to_group(&"hollow")
	var col := CollisionShape3D.new()
	col.shape = mi.mesh.create_trimesh_shape()
	(col.shape as ConcavePolygonShape3D).backface_collision = true
	body.add_child(col)
	add_child(body)


func _raise_back() -> void:
	var hub := Vector3(0.0, -wide * 0.24 - 0.6, 0.0)
	for i in 10:
		var a := TAU * float(i) / 10.0
		var last := _spot(wide * 0.16, a, -0.5)
		for k in range(1, 5):
			var next := _spot(wide * lerpf(0.16, 0.94, float(k) / 4.0), a, -0.5)
			_bar(last, next, 0.26)
			last = next
		_bar(hub, _spot(wide * 0.62, a, -0.5), 0.24)
	for f: float in [0.4, 0.75]:
		for i in 20:
			_bar(_spot(wide * f, TAU * float(i) / 20.0, -0.5), _spot(wide * f, TAU * float(i + 1) / 20.0, -0.5), 0.2)


func _raise_feed() -> void:
	var tip := Vector3(0.0, curve * 0.52, 0.0)
	for i in 3:
		_bar(_spot(wide * 0.74, TAU * float(i) / 3.0 + 0.5, 0.0), tip, 0.2)
	_bar(tip - Vector3(0.0, 0.5, 0.0), tip + Vector3(0.0, 0.8, 0.0), 1.1)
	_bar(tip - Vector3(0.0, 1.0, 0.0), tip - Vector3(0.0, 0.5, 0.0), 0.6)
	var lamp := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.4, 0.4, 0.4)
	lamp.mesh = box
	var glow := StandardMaterial3D.new()
	glow.albedo_color = RED
	glow.emission_enabled = true
	glow.emission = RED
	glow.emission_energy_multiplier = 2.6
	lamp.material_override = glow
	lamp.position = tip + Vector3(0.0, 1.0, 0.0)
	add_child(lamp)


func _raise_leg() -> void:
	var down := (basis.inverse() * Vector3.DOWN).normalized()
	var hub := Vector3(0.0, -wide * 0.24 - 0.6, 0.0)
	var mi := MeshInstance3D.new()
	var post := BoxMesh.new()
	post.size = Vector3(leg_wide, leg, leg_wide)
	mi.mesh = post
	mi.material_override = stone
	mi.transform = Transform3D(basis.inverse().orthonormalized(), hub + down * (leg * 0.5 + 0.6))
	add_child(mi)
	_bar(hub + down * 1.4, hub - down * 0.9, leg_wide * 0.8)
	var side := (basis.inverse() * Vector3.RIGHT).normalized()
	for s: float in [-1.0, 1.0]:
		_bar(hub + down * 2.2 + side * s * leg_wide * 0.62, hub + Vector3(0.0, wide * 0.1, 0.0) + side * s * leg_wide * 0.62, 0.5)


func _bar(from: Vector3, to: Vector3, thick: float) -> void:
	var way := to - from
	var long := way.length()
	if long < 0.01:
		return
	way /= long
	_bars.append(Transform3D(Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.98 else Vector3.UP).scaled_local(Vector3(thick, thick, long)), (from + to) * 0.5))


func _flush() -> void:
	var cube := BoxMesh.new()
	cube.material = steel
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = cube
	many.instance_count = _bars.size()
	for i in _bars.size():
		many.set_instance_transform(i, _bars[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = many
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
