class_name OldCaterpillar
extends Node3D


signal wing_beat(strength: float)

const DIR := "res://assets/models/old_caterpillar/"
const YOUNG_DIR := "res://assets/models/caterpillar/"
const BODY_SHADER: Shader = preload("res://shaders/old_body.gdshader")
const LEG_SHADER: Shader = preload("res://shaders/old_leg.gdshader")
const WING_SHADER: Shader = preload("res://shaders/old_wing.gdshader")
const EYE_SHADER: Shader = preload("res://shaders/old_eye.gdshader")
const HEAD_SHADER: Shader = preload("res://shaders/caterpillar_head.gdshader")
const FLESH_SHADER: Shader = preload("res://shaders/caterpillar_flesh.gdshader")
const GIRTH := 5.5
const SEG_LEN := 38.5
const PATH_WIDE := 1024
const CHUNK := 6
const SEE_RANGE := 560.0
const HOLES_MAX := 4
const HUGE_BOX := AABB(Vector3(-9000.0, -9000.0, -9000.0), Vector3(18000.0, 18000.0, 18000.0))
const HEAD_SCALE := 5.73
const IDLE_PACE := 17.0
const FLOW_WRAP := 2850.0 * 154.0
const WING_LOOP := 2850.0
const WING_GROW := 210.0
const EYE_AT := Vector3(4.3, 2.5, -4.6)
const EYE_SIZE := Vector3(3.9, 4.3, 4.6)
const SMALL_EYES: Array[Vector4] = [
	Vector4(0.0, 6.0, -6.4, 0.62),
	Vector4(1.5, 5.6, -7.0, 0.42),
	Vector4(5.2, -1.9, -7.2, 0.40),
	Vector4(6.0, -1.2, -5.6, 0.30),
]
const WING_ROOT := Vector2(5.4, 4.6)

@export var path: CaterpillarPath
@export var body_length: float = 2600.0
@export var wings: PackedVector3Array = PackedVector3Array()
@export var bare: PackedVector2Array = PackedVector2Array()
@export var holes: PackedVector4Array = PackedVector4Array()
@export var top_speed: float = 90.0
@export var settle_s: float = 99999.0
@export var wing_end: float = 2600.0

var head_s: float = 0.0
var speed: float = 0.0
var flow: float = 0.0
var calm: float = 0.0
var driven: bool = false
var swim: float = 1.0
var swim_t: float = 0.0
var beat: float = 0.0
var beat_rate: float = 3.3
var bend: Vector2 = Vector2.ZERO
var writhe: float = 0.0
var curl: float = 0.0
var dead: float = 0.0
var limp: float = 0.0
var jaw: float = 0.0
var jaw_goal: float = 0.0

var _player: PlayerController
var _body_mat: ShaderMaterial
var _leg_mat: ShaderMaterial
var _wing_mat: ShaderMaterial
var _eye_mat: ShaderMaterial
var _chunks: Array[MultiMeshInstance3D] = []
var _leg_chunks: Array[MultiMeshInstance3D] = []
var _wing_nodes: Array[MeshInstance3D] = []
var _head: Node3D
var _petals: Array[Node3D] = []
var _voice: AudioStreamPlayer3D
var _thrum: AudioStreamPlayer3D
var _beat_mark: int = 0
var _was_dead: bool = false
var _far_z: float = INF


func _ready() -> void:
	add_to_group(&"old_caterpillar")
	if path == null or path.size() < 16:
		set_process(false)
		set_physics_process(false)
		return
	_build_materials()
	_build_body()
	_build_wings()
	_build_head()
	_build_sound()
	_player = get_tree().root.find_child("Player", true, false) as PlayerController
	snap_to(path.get_lead(_player.global_position.z if _player != null else INF))


func _build_materials() -> void:
	var count := path.size()
	var img := Image.create(PATH_WIDE, ceili(float(count) / float(PATH_WIDE)) * 2, false, Image.FORMAT_RGBAF)
	for i in count:
		var at := path.points[i]
		var up := path.ups[i]
		img.set_pixel(i % PATH_WIDE, (i / PATH_WIDE) * 2, Color(at.x, at.y, at.z, 1.0))
		img.set_pixel(i % PATH_WIDE, (i / PATH_WIDE) * 2 + 1, Color(up.x, up.y, up.z, 1.0))
	var tex := ImageTexture.create_from_image(img)
	var skin := load(YOUNG_DIR + "skin.res") as Texture2D
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = BODY_SHADER
	_leg_mat = ShaderMaterial.new()
	_leg_mat.shader = LEG_SHADER
	for mat: ShaderMaterial in [_body_mat, _leg_mat]:
		mat.set_shader_parameter(&"path_tex", tex)
		mat.set_shader_parameter(&"path_count", count)
		mat.set_shader_parameter(&"body_len", body_length)
		mat.set_shader_parameter(&"skin_tex", skin)
	var gaps := PackedVector2Array()
	var cuts := PackedVector4Array()
	for i in HOLES_MAX:
		gaps.append(bare[i] if i < bare.size() else Vector2(-1.0, -1.0))
		cuts.append(holes[i] if i < holes.size() else Vector4(-9000.0, 0.0, 1.0, 1.0))
	_leg_mat.set_shader_parameter(&"bare", gaps)
	_body_mat.set_shader_parameter(&"holes", cuts)
	_body_mat.set_shader_parameter(&"hole_count", mini(holes.size(), HOLES_MAX))
	_wing_mat = ShaderMaterial.new()
	_wing_mat.shader = WING_SHADER
	_wing_mat.set_shader_parameter(&"vein_tex", load(DIR + "veins.res"))
	_wing_mat.set_shader_parameter(&"skin_tex", skin)
	_eye_mat = ShaderMaterial.new()
	_eye_mat.shader = EYE_SHADER


func _build_body() -> void:
	var segs := int(ceil(body_length / SEG_LEN)) + 2
	var segment := load(DIR + "segment.res") as Mesh
	var leg := load(DIR + "leg.res") as Mesh
	var first := 0
	while first < segs:
		var count := mini(CHUNK, segs - first)
		_chunks.append(_add_swarm(segment, count, _body_mat, first))
		_leg_chunks.append(_add_swarm(leg, count * 2, _leg_mat, first * 2))
		first += CHUNK


func _add_swarm(mesh: Mesh, count: int, mat: Material, first: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	mm.custom_aabb = HUGE_BOX
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = HUGE_BOX
	mi.top_level = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.set_instance_shader_parameter(&"first", first)
	mi.global_transform = Transform3D.IDENTITY
	return mi


func _build_wings() -> void:
	for i in wings.size() * 2:
		var spot := wings[i / 2]
		var mi := MeshInstance3D.new()
		mi.mesh = load(DIR + ("wing_hind.res" if (i / 2) % 2 == 1 else "wing_fore.res")) as Mesh
		mi.material_override = _wing_mat
		mi.custom_aabb = AABB(Vector3(-1.2, -1.2, -1.0), Vector3(2.4, 2.4, 2.0))
		mi.top_level = true
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.set_instance_shader_parameter(&"phase", spot.z)
		mi.set_instance_shader_parameter(&"age", 0.4 + 0.6 * fposmod(float(i) * 0.377, 1.0))
		_wing_nodes.append(mi)


func _add_part(parent: Node3D, res: String, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = load(YOUNG_DIR + res + ".res") as Mesh
	mi.material_override = mat
	parent.add_child(mi)


func _build_head() -> void:
	var skin := load(YOUNG_DIR + "skin.res") as Texture2D
	var hide_mat := ShaderMaterial.new()
	hide_mat.shader = HEAD_SHADER
	hide_mat.set_shader_parameter(&"skin_tex", skin)
	hide_mat.set_shader_parameter(&"skin_color", Color(0.090, 0.086, 0.084))
	hide_mat.set_shader_parameter(&"crease_color", Color(0.17, 0.065, 0.055))
	var meat := ShaderMaterial.new()
	meat.shader = FLESH_SHADER
	meat.set_shader_parameter(&"skin_tex", skin)
	meat.set_shader_parameter(&"tile", Vector2(1.0, 1.0))
	var ivory := StandardMaterial3D.new()
	ivory.albedo_color = Color(0.40, 0.36, 0.26)
	ivory.roughness = 0.5
	_head = Node3D.new()
	_head.top_level = true
	add_child(_head)
	_add_part(_head, "head_shell", hide_mat)
	var throat := meat.duplicate() as ShaderMaterial
	throat.set_shader_parameter(&"tile", Vector2(1.0, 1.4))
	throat.set_shader_parameter(&"murk", 1.0)
	_add_part(_head, "head_maw", throat)
	_add_part(_head, "throat_teeth", ivory)
	for i in 4:
		var turn := Node3D.new()
		turn.rotation.z = PI * 0.25 + PI * 0.5 * float(i)
		_head.add_child(turn)
		var hinge := Node3D.new()
		hinge.position = Vector3(4.05, 0.0, -8.75)
		turn.add_child(hinge)
		_petals.append(hinge)
		_add_part(hinge, "petal_skin", hide_mat)
		_add_part(hinge, "petal_meat", meat)
		_add_part(hinge, "petal_teeth", ivory)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 32
	ball.rings = 18
	for side: float in [-1.0, 1.0]:
		_add_eye(ball, Vector3(EYE_AT.x * side, EYE_AT.y, EYE_AT.z), EYE_SIZE)
		for q in SMALL_EYES:
			_add_eye(ball, Vector3(q.x * side, q.y, q.z), Vector3.ONE * q.w)


func _add_eye(ball: Mesh, at: Vector3, size: Vector3) -> void:
	var eye := MeshInstance3D.new()
	eye.mesh = ball
	eye.material_override = _eye_mat
	eye.position = at
	eye.scale = size
	_head.add_child(eye)


func _build_sound() -> void:
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = KineticAudio.OUT_WORLD
	_voice.unit_size = 90.0
	_voice.max_distance = 1600.0
	_voice.top_level = true
	add_child(_voice)
	_thrum = AudioStreamPlayer3D.new()
	_thrum.bus = KineticAudio.OUT_WORLD
	_thrum.unit_size = 60.0
	_thrum.max_distance = 460.0
	_thrum.volume_db = -60.0
	_thrum.top_level = true
	add_child(_thrum)


func hum(stream: AudioStream) -> void:
	_thrum.stream = stream
	_thrum.play()


func snap_to(s: float) -> void:
	head_s = s
	speed = 0.0
	if settle_s < 99990.0 and not driven:
		swim = clampf((settle_s - head_s) / 260.0, 0.0, 1.0)
	_push_pose()


func is_settled() -> bool:
	return head_s >= settle_s - 1.0


func forget_progress() -> void:
	_far_z = INF


func get_head() -> Node3D:
	return _head


func cry(voice: AudioStream, vol_db: float, pitch: float) -> void:
	if voice == null:
		return
	_voice.stream = voice
	_voice.global_position = _head.global_position
	_voice.volume_db = vol_db
	_voice.pitch_scale = pitch
	_voice.play()


func hold_breath() -> void:
	_voice.stop()


func get_wing_spot(i: int) -> Vector3:
	var spot := wings[i]
	spot.x = fposmod(spot.x - flow, WING_LOOP)
	spot.y *= smoothstep(90.0, 90.0 + WING_GROW, spot.x) * (1.0 - smoothstep(wing_end - WING_GROW, wing_end, spot.x))
	return spot


func get_body_frame(d: float) -> Transform3D:
	var f := path.get_frame(head_s - d)
	var wave := swim * smoothstep(0.0, 90.0, d)
	f.origin += f.basis.y * wave * 9.0 * sin(d * 0.016 - swim_t * 1.5) + f.basis.x * wave * 7.0 * sin(d * 0.011 - swim_t * 1.1)
	var neck := 1.0 - smoothstep(0.0, 200.0, d)
	f.origin += (f.basis.x * bend.x + f.basis.y * bend.y) * neck * neck
	f.origin += (f.basis.x * sin(d * 0.04 - swim_t * 9.0) + f.basis.y * cos(d * 0.033 + swim_t * 7.0)) * writhe * 4.0
	return f


func get_body_size(d: float) -> float:
	var front := lerpf(0.86, 1.0, smoothstep(0.0, 130.0, d))
	return front * lerpf(0.20, 1.0, smoothstep(0.0, 350.0, body_length - d)) * smoothstep(-2.0, 28.0, body_length - d)


func get_wing_swing(i: int, u: float) -> float:
	return lerpf(0.10 + 0.52 * sin(beat + wings[i].z - 0.55 * u), -1.05, limp)


func _physics_process(delta: float) -> void:
	if driven or _player == null or not is_instance_valid(_player):
		return
	_follow_player(delta)
	swim = clampf((settle_s - head_s) / 260.0, 0.0, 1.0)


func _follow_player(delta: float) -> void:
	var z := _player.global_position.z
	var gone := _player.is_dead
	if _was_dead and not gone or z > _far_z + 90.0:
		_far_z = z
	_was_dead = gone
	if not gone:
		_far_z = minf(_far_z, z)
	var goal := path.get_lead(_far_z)
	var gap := goal - head_s
	if absf(gap) > 900.0:
		snap_to(goal)
		return
	speed = move_toward(speed, clampf(gap * 1.6, -top_speed * 0.5, top_speed) if not gone else 0.0, 70.0 * delta)
	head_s += speed * delta


func _process(delta: float) -> void:
	swim_t += delta * (1.0 - dead)
	flow = fposmod(flow + maxf(IDLE_PACE - absf(speed), 0.0) * (1.0 - dead) * (1.0 - limp) * (1.0 - calm) * delta, FLOW_WRAP)
	beat += beat_rate * delta * (1.0 - limp)
	jaw = lerpf(jaw, jaw_goal, 1.0 - exp(-delta * 4.0))
	_push_pose()
	_update_sound(delta)


func _push_pose() -> void:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := cam.global_position if cam != null else Vector3.INF
	for mat: ShaderMaterial in [_body_mat, _leg_mat]:
		mat.set_shader_parameter(&"head_s", head_s)
		mat.set_shader_parameter(&"flow", flow)
		mat.set_shader_parameter(&"swim", swim)
		mat.set_shader_parameter(&"swim_t", swim_t)
		mat.set_shader_parameter(&"bend", bend)
		mat.set_shader_parameter(&"writhe", writhe)
	_leg_mat.set_shader_parameter(&"curl", curl)
	_body_mat.set_shader_parameter(&"dead", dead)
	_eye_mat.set_shader_parameter(&"dead", dead)
	_wing_mat.set_shader_parameter(&"beat", fmod(beat, TAU * 100.0))
	_wing_mat.set_shader_parameter(&"limp", limp)
	for i in _chunks.size():
		var seen := _is_near(eye, (float(i) + 0.5) * float(CHUNK) * SEG_LEN, float(CHUNK) * SEG_LEN * 0.5)
		_chunks[i].visible = seen
		_leg_chunks[i].visible = seen
	for i in _wing_nodes.size():
		var spot := get_wing_spot(i / 2)
		var seen := spot.y > 1.0 and _is_near(eye, spot.x, spot.y)
		_wing_nodes[i].visible = seen
		if not seen:
			continue
		var f := get_body_frame(spot.x)
		var size := get_body_size(spot.x)
		var side := -1.0 if i % 2 == 0 else 1.0
		var root := f.origin + (f.basis.x * WING_ROOT.x * side + f.basis.y * WING_ROOT.y) * GIRTH * size
		_wing_nodes[i].global_transform = Transform3D(Basis(f.basis.x * side, f.basis.y, f.basis.z).scaled_local(Vector3.ONE * spot.y), root)
	var pose := get_body_frame(0.0)
	var turn := Basis(pose.basis.y, -bend.x * 0.0105) * Basis(pose.basis.x, bend.y * 0.0105)
	pose.basis = (turn * pose.basis).scaled_local(Vector3.ONE * HEAD_SCALE)
	_head.global_transform = pose
	_head.visible = _is_near(eye, 0.0, 60.0)
	for i in _petals.size():
		var shiver := sin(Time.get_ticks_msec() * 0.006 + float(i) * 1.9) * 0.03 * (1.0 - dead)
		_petals[i].rotation.y = -(jaw * 1.62 + shiver)


func _is_near(eye: Vector3, d: float, reach: float) -> bool:
	if d - reach > body_length:
		return false
	return path.points[clampi(int(head_s - d), 0, path.size() - 1)].distance_to(eye) < SEE_RANGE + reach


func get_nearest_behind(at: Vector3) -> float:
	var best := 0.0
	var gap := INF
	var d := 0.0
	while d < body_length:
		var q := path.points[clampi(int(head_s - d), 0, path.size() - 1)].distance_squared_to(at)
		if q < gap:
			gap = q
			best = d
		d += 24.0
	return best


func _update_sound(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	var here := _player.global_position
	var near := get_nearest_behind(here)
	_thrum.global_position = path.points[clampi(int(head_s - near), 0, path.size() - 1)]
	_thrum.volume_db = lerpf(-60.0, -5.0, (1.0 - dead) * (1.0 - limp))
	var mark := int(floor((beat - PI * 0.35) / TAU))
	if mark == _beat_mark:
		return
	_beat_mark = mark
	if wings.is_empty() or limp > 0.02:
		return
	var close := INF
	var spot := Vector3.ZERO
	for i in wings.size():
		var w := get_wing_spot(i)
		if w.y < 40.0:
			continue
		var at := path.points[clampi(int(head_s - w.x), 0, path.size() - 1)]
		if at.distance_to(here) < close:
			close = at.distance_to(here)
			spot = at
	if close < 420.0:
		KineticAudio.play_world_3d("wing_beat_%02d" % (randi() % 3 + 1), spot, 3.0, randf_range(0.92, 1.06), 0.0, 70.0, 460.0, KineticAudio.OUT_WORLD)
		wing_beat.emit(clampf(1.0 - close / 420.0, 0.0, 1.0))
