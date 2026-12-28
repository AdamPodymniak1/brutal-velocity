class_name GutTunnel
extends Node3D


const RADIUS := 5.1
const RING_STEP := 2.0
const SIDES := 20
const ORGAN_GAP := 5.4
const ORGAN_ROOM := 4.6
const ORGAN_ORDER: Array[int] = [
	GutOrgan.Kind.SINEW, GutOrgan.Kind.HEART, GutOrgan.Kind.BOWEL, GutOrgan.Kind.SACS, GutOrgan.Kind.LUNGS, GutOrgan.Kind.LIVER,
	GutOrgan.Kind.BOWEL, GutOrgan.Kind.HEART, GutOrgan.Kind.SINEW, GutOrgan.Kind.SACS, GutOrgan.Kind.BOWEL, GutOrgan.Kind.LUNGS,
]
const ORGAN_SHIFT: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.9, 0.2), Vector2(0.0, 0.0), Vector2(-1.1, -0.2), Vector2(0.6, 0.3), Vector2(-0.8, 0.4)]

@export var path: CaterpillarPath
@export var mouth_s: float = 300.0
@export var bend_s: float = 100.0
@export var straight_len: float = 9.0
@export var throat: float = 7.0
@export var wall_gap: float = 24.0

var is_open: bool = false
var length: float = 0.0

var _frames: Array[Transform3D] = []
var _body: StaticBody3D
var _shape: CollisionShape3D
var _look: Node3D
var _walls: Array[FleshWall] = []
var _organs: Array[GutOrgan] = []
var _lamp: OmniLight3D
var _day: OmniLight3D


func _ready() -> void:
	if path == null:
		return
	length = mouth_s - throat - bend_s + straight_len
	var count := int(ceil(length / RING_STEP))
	var last := path.get_frame(bend_s)
	for i in count + 1:
		var s := mouth_s - throat - length * float(i) / float(count)
		var f := path.get_frame(maxf(s, bend_s))
		if s < bend_s:
			f = last
			f.origin += last.basis.z * (bend_s - s)
		_frames.append(f)
	_look = Node3D.new()
	add_child(_look)
	_build_tube()
	_build_villi()
	_build_solid()
	var d := wall_gap * 0.6
	while d < length - 14.0:
		_add_wall(d, false)
		d += wall_gap
	_add_wall(length - 0.5, true)
	_add_organs()
	_day = OmniLight3D.new()
	_day.light_color = Color(1.0, 0.66, 0.42)
	_day.light_energy = 3.2
	_day.omni_range = 26.0
	_look.add_child(_day)
	_day.global_position = get_frame_at(length - 4.0).origin
	_lamp = OmniLight3D.new()
	_lamp.light_color = Color(1.0, 0.34, 0.22)
	_lamp.light_energy = 2.4
	_lamp.omni_range = 30.0
	_look.add_child(_lamp)
	if get_tree().current_scene != null:
		GoreFx.of(self)
	close()


func get_frame_at(d: float) -> Transform3D:
	var x := clampf(d / length, 0.0, 1.0) * float(_frames.size() - 1)
	var i := mini(int(x), _frames.size() - 2)
	return _frames[i].interpolate_with(_frames[i + 1], x - float(i))


func get_depth(at: Vector3) -> float:
	var best := 0.0
	var gap := INF
	for i in _frames.size():
		var q := _frames[i].origin.distance_squared_to(at)
		if q < gap:
			gap = q
			best = float(i)
	var near := _frames[int(best)]
	return clampf(best / float(_frames.size() - 1) * length + (at - near.origin).dot(near.basis.z), 0.0, length)


func _get_radius(d: float, a: float) -> float:
	var ring := pow(absf(sin(d * PI / 7.0)), 6.0)
	return RADIUS + 0.30 * sin(a * 3.0 + d * 0.62) + 0.22 * sin(d * 1.13 + a) - 0.55 * ring


func _build_tube() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rows := []
	for i in _frames.size():
		var d := float(i) * length / float(_frames.size() - 1)
		var row := []
		for j in SIDES + 1:
			var a := TAU * float(j % SIDES) / float(SIDES)
			var r := _get_radius(d, a)
			row.append([_frames[i] * Vector3(cos(a) * r, sin(a) * r, 0.0), Vector2(float(j) / float(SIDES) * 5.0, d * 0.16)])
		rows.append(row)
	for i in rows.size() - 1:
		for j in SIDES:
			for v: Array in [rows[i][j], rows[i + 1][j], rows[i + 1][j + 1], rows[i][j], rows[i + 1][j + 1], rows[i][j + 1]]:
				st.set_uv(v[1])
				st.set_color(Color(0.0, 0.0, 0.0))
				st.add_vertex(v[0])
	st.index()
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = GoreFx.make_flesh(Vector2(1.0, 1.0), 0.30)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.add_child(mi)


func _build_villi() -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.02
	cone.bottom_radius = 0.22
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1
	cone.material = GoreFx.make_flesh(Vector2(1.0, 0.6), 0.45)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cone
	mm.instance_count = int(length * 1.5)
	for i in mm.instance_count:
		var d := rng.randf() * (length - 6.0)
		var a := rng.randf() * TAU
		var f := get_frame_at(d)
		var out := f.basis.x * cos(a) + f.basis.y * sin(a)
		var tall := rng.randf_range(0.5, 1.5) if sin(a) > -0.5 else rng.randf_range(0.15, 0.35)
		var y := (-out + f.basis.z * -0.6).normalized()
		var x := y.cross(f.basis.z).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(x, y * tall, x.cross(y)), f.origin + out * (_get_radius(d, a) + 0.05) + y * tall * 0.5))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look.add_child(mi)


func _build_solid() -> void:
	var faces := PackedVector3Array()
	var sides := 12
	for i in range(0, _frames.size() - 1):
		var a := _frames[i]
		var b := _frames[i + 1]
		for j in sides:
			var p := TAU * float(j) / float(sides)
			var q := TAU * float(j + 1) / float(sides)
			var u := Vector3(cos(p), sin(p), 0.0) * (RADIUS - 0.35)
			var w := Vector3(cos(q), sin(q), 0.0) * (RADIUS - 0.35)
			faces.append_array(PackedVector3Array([a * u, b * u, b * w, a * u, b * w, a * w]))
	var hull := ConcavePolygonShape3D.new()
	hull.backface_collision = true
	hull.set_faces(faces)
	_body = StaticBody3D.new()
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.add_to_group(&"no_wallrun")
	_shape = CollisionShape3D.new()
	_shape.shape = hull
	_body.add_child(_shape)
	add_child(_body)


func _add_wall(d: float, last: bool) -> void:
	var w := FleshWall.new()
	w.thin = last
	w.wall_size = Vector3(RADIUS * 1.9, RADIUS * 1.9, 0.8)
	add_child(w)
	w.global_transform = get_frame_at(d)
	_walls.append(w)


func _add_organs() -> void:
	var d := 6.0
	var n := 0
	while d < length - 7.0:
		var free := true
		for w in _walls:
			if absf(get_depth(w.global_position) - d) < ORGAN_ROOM:
				free = false
		if not free:
			d += 1.0
			continue
		var f := get_frame_at(d)
		var o := GutOrgan.new()
		o.kind = ORGAN_ORDER[n % ORGAN_ORDER.size()]
		o.depth = d
		_look.add_child(o)
		var shift := ORGAN_SHIFT[n % ORGAN_SHIFT.size()]
		o.global_transform = f
		o.global_position += f.basis.x * shift.x + f.basis.y * (shift.y - 1.0)
		_organs.append(o)
		n += 1
		d += ORGAN_GAP


func smash_organs(chest: Vector3, vel: Vector3) -> int:
	var hits := 0
	var here := get_depth(chest)
	for o in _organs:
		if not o.whole or here < o.depth - 3.0 or here > o.depth + 3.0:
			continue
		var off := o.to_local(chest)
		if Vector2(off.x, off.y).length() > o.reach:
			continue
		o.smash(vel)
		hits += 1
	return hits


func _set_live(live: bool) -> void:
	is_open = live
	if live:
		_body.collision_layer = 1
	_look.visible = live
	_shape.set_deferred(&"disabled", not live)
	for w in _walls:
		w.awake = live
		w.visible = live
		w.reset_set_piece()
	for o in _organs:
		o.reset()


func open() -> void:
	_set_live(true)


func let_go() -> void:
	_body.collision_layer = 0


func close() -> void:
	_set_live(false)


func light_at(at: Vector3) -> void:
	_lamp.global_position = at
	_lamp.light_energy = 2.1 + 0.7 * pow(maxf(sin(Time.get_ticks_msec() * 0.0052), 0.0), 3.0)
