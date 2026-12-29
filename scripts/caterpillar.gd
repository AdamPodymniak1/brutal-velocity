class_name Caterpillar
extends Node3D


const DIR := "res://assets/models/caterpillar/"
const BODY_SHADER: Shader = preload("res://shaders/caterpillar_body.gdshader")
const LEG_SHADER: Shader = preload("res://shaders/caterpillar_leg.gdshader")
const FLESH_SHADER: Shader = preload("res://shaders/caterpillar_flesh.gdshader")
const HEAD_SHADER: Shader = preload("res://shaders/caterpillar_head.gdshader")
const EYE_SHADER: Shader = preload("res://shaders/caterpillar_eye.gdshader")
const SEG_LEN := 7.0
const STRIDE := 8.0
const PLANT_STEP := 2.0
const PATH_WIDE := 1024
const NECK_POINTS := 12
const NECK_STEP := 4.0
const NECK_ROUNDS := 5
const IDLE_PACE := 8.0
const IDLE_ROOM := 70.0
const FLOW_WRAP := 28672.0
const RUNS_MAX := 8
const HUGE_BOX := AABB(Vector3(-9000.0, -9000.0, -9000.0), Vector3(18000.0, 18000.0, 18000.0))
const EYES: Array[Vector4] = [
	Vector4(3.6, 3.7, -6.7, 0.95),
	Vector4(5.3, 2.2, -5.9, 0.62),
	Vector4(5.2, 4.2, -4.9, 0.52),
	Vector4(6.2, 0.5, -5.1, 0.44),
	Vector4(2.1, 5.3, -6.2, 0.42),
	Vector4(6.4, 3.0, -4.0, 0.36),
]

@export var path: CaterpillarPath
@export var body_length: float = 700.0
@export var top_speed: float = 95.0
@export var haste: float = 130.0
@export var runs: PackedVector2Array = PackedVector2Array()

var head_s: float = 0.0
var speed: float = 0.0
var driven: bool = false
var flow: float = 0.0
var pace: float = 0.0
var jaw: float = 0.0
var jaw_goal: float = 0.0
var writhe: float = 0.0
var curl: float = 0.0
var dead: float = 0.0
var look_at_player: float = 0.0
var fall: CaterpillarFall = null

var _player: PlayerController
var _whole_path: CaterpillarPath
var _path_img: Image
var _path_tex: ImageTexture
var _far_z: float = INF
var _was_dead: bool = false
var _body_mat: ShaderMaterial
var _leg_mat: ShaderMaterial
var _eye_mat: ShaderMaterial
var _body: MultiMeshInstance3D
var _legs: MultiMeshInstance3D
var _head: Node3D
var _throat: ShaderMaterial
var _petals: Array[Node3D] = []
var _plants: Image
var _plant_tex: ImageTexture
var _plant_next: int = 0
var _plant_count: int = 0
var _neck: PackedVector3Array = PackedVector3Array()
var _neck_on: float = 0.0
var _gait: float = 0.0
var _rumble: AudioStreamPlayer3D
var _voice: AudioStreamPlayer3D
var _near_cd: float = 0.0
var _near_d: float = 0.0
var _step_mark: int = 0
var _voice_cd: float = 6.0


func _ready() -> void:
	add_to_group(&"caterpillar")
	if path == null or path.size() < 8:
		set_process(false)
		set_physics_process(false)
		return
	_build_materials()
	_build_body()
	_build_head()
	_build_sound()
	_plant_count = int(float(path.size()) / PLANT_STEP) * 2
	var rows := ceili(float(_plant_count) / float(PATH_WIDE)) * 2
	_plants = Image.create(PATH_WIDE, rows, false, Image.FORMAT_RGBAF)
	_plant_tex = ImageTexture.create_from_image(_plants)
	_leg_mat.set_shader_parameter(&"plant_tex", _plant_tex)
	_leg_mat.set_shader_parameter(&"plant_count", _plant_count)
	_player = get_tree().root.find_child("Player", true, false) as PlayerController
	snap_to(path.get_lead(get_progress(_player.global_position) if _player != null else INF))


func _build_materials() -> void:
	var count := path.size()
	var rows := ceili(float(count) / float(PATH_WIDE)) * 2
	_path_img = Image.create(PATH_WIDE, rows, false, Image.FORMAT_RGBAF)
	_draw_path(0, count - 1)
	_path_tex = ImageTexture.create_from_image(_path_img)
	var skin := load(DIR + "skin.res") as Texture2D
	_body_mat = ShaderMaterial.new()
	_body_mat.shader = BODY_SHADER
	_leg_mat = ShaderMaterial.new()
	_leg_mat.shader = LEG_SHADER
	for mat: ShaderMaterial in [_body_mat, _leg_mat]:
		mat.set_shader_parameter(&"path_tex", _path_tex)
		mat.set_shader_parameter(&"path_count", count)
		mat.set_shader_parameter(&"body_len", body_length)
		mat.set_shader_parameter(&"skin_tex", skin)
	var marks := PackedVector2Array()
	for i in RUNS_MAX:
		marks.append(runs[i] if i < runs.size() else Vector2(-9000.0, -9000.0))
	_body_mat.set_shader_parameter(&"runs", marks)
	_eye_mat = ShaderMaterial.new()
	_eye_mat.shader = EYE_SHADER


func _draw_path(from: int, to: int) -> void:
	for i in range(from, to + 1):
		var at := path.points[i]
		var up := path.ups[i]
		_path_img.set_pixel(i % PATH_WIDE, (i / PATH_WIDE) * 2, Color(at.x, at.y, at.z, 1.0))
		_path_img.set_pixel(i % PATH_WIDE, (i / PATH_WIDE) * 2 + 1, Color(up.x, up.y, up.z, 1.0))


func collapse(mouth: Vector3) -> void:
	if fall != null:
		return
	speed = 0.0
	_whole_path = path
	path = path.duplicate() as CaterpillarPath
	fall = CaterpillarFall.new(path, head_s, mouth)


func _stand_up() -> void:
	if fall == null:
		return
	var span := fall.get_range()
	fall = null
	path = _whole_path
	_draw_path(span.x, span.y)
	_path_tex.update(_path_img)


func _build_body() -> void:
	var segs := int(ceil(body_length / SEG_LEN)) + 1
	_body = _add_swarm("Body", load(DIR + "segment.res") as Mesh, segs, _body_mat)
	_legs = _add_swarm("Legs", load(DIR + "leg.res") as Mesh, segs * 2, _leg_mat)


func _add_swarm(label: String, mesh: Mesh, count: int, mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	mm.custom_aabb = HUGE_BOX
	var mi := MultiMeshInstance3D.new()
	mi.name = label
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = HUGE_BOX
	mi.top_level = true
	add_child(mi)
	mi.global_transform = Transform3D.IDENTITY
	return mi


func _add_part(parent: Node3D, res: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = load(DIR + res + ".res") as Mesh
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _build_head() -> void:
	var skin := load(DIR + "skin.res") as Texture2D
	var hide := ShaderMaterial.new()
	hide.shader = HEAD_SHADER
	hide.set_shader_parameter(&"skin_tex", skin)
	var meat := ShaderMaterial.new()
	meat.shader = FLESH_SHADER
	meat.set_shader_parameter(&"skin_tex", skin)
	meat.set_shader_parameter(&"tile", Vector2(1.0, 1.0))
	var ivory := StandardMaterial3D.new()
	ivory.albedo_color = Color(0.50, 0.42, 0.27)
	ivory.roughness = 0.35
	_head = Node3D.new()
	_head.name = "Head"
	_head.top_level = true
	add_child(_head)
	_add_part(_head, "head_shell", hide)
	var throat := meat.duplicate() as ShaderMaterial
	throat.set_shader_parameter(&"tile", Vector2(1.0, 1.4))
	throat.set_shader_parameter(&"murk", 1.0)
	_add_part(_head, "head_maw", throat)
	_throat = throat
	_add_part(_head, "throat_teeth", ivory)
	for i in 4:
		var turn := Node3D.new()
		turn.rotation.z = PI * 0.25 + PI * 0.5 * float(i)
		_head.add_child(turn)
		var hinge := Node3D.new()
		hinge.position = Vector3(4.05, 0.0, -8.75)
		turn.add_child(hinge)
		_petals.append(hinge)
		_add_part(hinge, "petal_skin", hide)
		_add_part(hinge, "petal_meat", meat)
		_add_part(hinge, "petal_teeth", ivory)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 8
	for q in EYES:
		for side: float in [-1.0, 1.0]:
			var eye := MeshInstance3D.new()
			eye.mesh = ball
			eye.material_override = _eye_mat
			eye.position = Vector3(q.x * side, q.y, q.z)
			eye.scale = Vector3.ONE * q.w
			_head.add_child(eye)


func _build_sound() -> void:
	_rumble = AudioStreamPlayer3D.new()
	_rumble.bus = KineticAudio.OUT_WORLD
	_rumble.unit_size = 16.0
	_rumble.max_distance = 190.0
	_rumble.volume_db = -60.0
	_rumble.top_level = true
	var crawl := load("res://assets/audio/world/slide_concrete_loop.ogg").duplicate() as AudioStreamOggVorbis
	crawl.loop = true
	_rumble.stream = crawl
	add_child(_rumble)
	_voice = AudioStreamPlayer3D.new()
	_voice.bus = KineticAudio.OUT_WORLD
	_voice.unit_size = 42.0
	_voice.max_distance = 600.0
	_voice.top_level = true
	add_child(_voice)
	if _rumble.stream != null:
		_rumble.play()


func snap_to(s: float) -> void:
	_stand_up()
	head_s = s
	speed = 0.0
	_gait = s + flow
	_push_pose()


func get_progress(at: Vector3) -> float:
	return at.z + at.y


func forget_progress() -> void:
	_far_z = INF


func get_head() -> Node3D:
	return _head


func get_body_frame(behind: float) -> Transform3D:
	return path.get_frame(head_s - behind)


func set_body_length(length: float) -> void:
	body_length = length
	_body_mat.set_shader_parameter(&"body_len", length)
	_leg_mat.set_shader_parameter(&"body_len", length)


func set_body_shown(shown: bool, swallowing: bool = false) -> void:
	_body.visible = shown
	_legs.visible = shown
	_head.visible = shown or swallowing
	_throat.set_shader_parameter(&"murk", 0.0 if swallowing else 1.0)
	_throat.set_shader_parameter(&"glow", 0.16 if swallowing else 0.0)


func cry(voice: AudioStream, vol_db: float, pitch: float) -> void:
	if voice == null:
		return
	_voice.stream = voice
	_voice.global_position = _head.global_position
	_voice.volume_db = vol_db
	_voice.pitch_scale = pitch
	_voice.play()


func _physics_process(delta: float) -> void:
	_plant_feet(420)
	if _player == null or not is_instance_valid(_player):
		return
	if not driven:
		_follow_player(delta)


func _follow_player(delta: float) -> void:
	var z := get_progress(_player.global_position)
	var gone := _player.is_dead
	if _was_dead and not gone or z > _far_z + 60.0:
		_far_z = z
	_was_dead = gone
	if not gone:
		_far_z = minf(_far_z, z)
	var goal := path.get_lead(_far_z)
	var gap := goal - head_s
	if gap > 420.0 or gap < -IDLE_ROOM - 40.0:
		snap_to(goal)
		return
	var roam := IDLE_PACE * clampf((gap + IDLE_ROOM) / 30.0, 0.0, 1.0)
	var want := clampf(gap * 3.2, 0.0, top_speed) if not gone else 0.0
	speed = move_toward(speed, maxf(want, roam), haste * delta)
	head_s += minf(speed * delta, maxf(gap, 0.0) + roam * delta)


func _process(delta: float) -> void:
	pace = maxf(speed, IDLE_PACE * (1.0 - dead))
	flow = fmod(flow + (pace - speed) * delta, FLOW_WRAP)
	_gait = head_s + flow
	jaw = lerpf(jaw, jaw_goal, 1.0 - exp(-delta * 7.0))
	if fall != null and fall.step(delta):
		var span := fall.get_range()
		_draw_path(span.x, span.y)
		_path_tex.update(_path_img)
	_solve_neck(delta)
	_push_pose()
	_update_sound(delta)


func _solve_neck(delta: float) -> void:
	var want := look_at_player if _player != null else 0.0
	_neck_on = move_toward(_neck_on, want, delta * 1.6)
	if _neck_on <= 0.001:
		_neck.clear()
		return
	var rest := PackedVector3Array()
	rest.resize(NECK_POINTS)
	for i in NECK_POINTS:
		rest[i] = path.get_frame(head_s - float(i) * NECK_STEP).origin
	if _neck.size() != NECK_POINTS:
		_neck = rest.duplicate()
	var tip := path.get_frame(head_s)
	var to := _player.global_position + Vector3(0.0, 1.2, 0.0) - tip.origin
	var ahead := -tip.basis.z
	var along := maxf(to.dot(ahead), 0.0)
	var off := (to - ahead * to.dot(ahead)).limit_length(13.0) * clampf(1.0 - along / 260.0, 0.25, 1.0)
	var goal := tip.origin + off - ahead * off.length() * 0.35
	goal = _neck[0].lerp(goal, 1.0 - exp(-delta * 3.4))
	for i in NECK_POINTS:
		_neck[i] = _neck[i].lerp(rest[i], 0.12)
	var last := NECK_POINTS - 1
	for round_ in NECK_ROUNDS:
		_neck[0] = goal
		for i in range(1, NECK_POINTS):
			_neck[i] = _neck[i - 1] + (_neck[i] - _neck[i - 1]).normalized() * NECK_STEP
		_neck[last] = rest[last]
		_neck[last - 1] = rest[last - 1]
		for i in range(last - 2, -1, -1):
			_neck[i] = _neck[i + 1] + (_neck[i] - _neck[i + 1]).normalized() * NECK_STEP
	for i in range(1, last - 1):
		_neck[i] = _neck[i].lerp((_neck[i - 1] + _neck[i + 1]) * 0.5, 0.35)


func _get_head_pose() -> Transform3D:
	var pose := path.get_frame(head_s)
	if _neck.size() == NECK_POINTS and _neck_on > 0.001:
		var ahead := (_neck[0] - _neck[2]).normalized()
		if _player != null:
			var to := (_player.global_position + Vector3(0.0, 1.0, 0.0) - _neck[0]).normalized()
			if to.dot(ahead) > 0.0:
				ahead = ahead.lerp(to, 0.55).normalized()
		var side := ahead.cross(pose.basis.y).normalized()
		var bent := Transform3D(Basis(side, side.cross(ahead), -ahead), _neck[0])
		pose = pose.interpolate_with(bent, _neck_on)
	return pose


func _push_pose() -> void:
	for mat: ShaderMaterial in [_body_mat, _leg_mat]:
		mat.set_shader_parameter(&"head_s", head_s)
		mat.set_shader_parameter(&"gait", _gait)
		mat.set_shader_parameter(&"flow", flow)
		mat.set_shader_parameter(&"neck_on", _neck_on if _neck.size() == NECK_POINTS else 0.0)
		mat.set_shader_parameter(&"writhe", writhe)
		if _neck.size() == NECK_POINTS:
			mat.set_shader_parameter(&"neck", _neck)
	_leg_mat.set_shader_parameter(&"curl", curl)
	_body_mat.set_shader_parameter(&"dead", dead)
	_eye_mat.set_shader_parameter(&"dead", dead)
	var pose := _get_head_pose()
	pose.basis = pose.basis.scaled_local(Vector3.ONE * (1.0 + 0.012 * sin(Time.get_ticks_msec() * 0.0013)))
	_head.global_transform = pose
	for i in _petals.size():
		var shiver := sin(Time.get_ticks_msec() * 0.011 + float(i) * 1.9) * 0.03 * (1.0 - dead)
		_petals[i].rotation.y = -(jaw * 1.62 + shiver)


func _plant_feet(budget: int) -> void:
	if _plant_next >= _plant_count:
		return
	var space := get_world_3d().direct_space_state
	var done := 0
	while _plant_next < _plant_count and done < budget:
		var i := _plant_next
		var side := -1.0 if i % 2 == 0 else 1.0
		var f := path.get_frame(float(i / 2) * PLANT_STEP)
		var out := f.basis.x * side
		var up := f.basis.y
		var low := f.origin - up * 3.4
		var hit := _feel(space, low + out * 2.0, low + out * 13.6)
		if hit.is_empty() or absf((hit["normal"] as Vector3).dot(up)) > 0.6:
			hit = _feel(space, f.origin + out * 11.6 + up * 4.0, f.origin + out * 11.6 - up * 15.0)
		if hit.is_empty():
			hit = _feel(space, f.origin + out * 6.6 - up * 2.0, f.origin + out * 6.6 - up * 15.0)
		var x := i % PATH_WIDE
		var y := (i / PATH_WIDE) * 2
		if not hit.is_empty():
			var at: Vector3 = hit["position"]
			var n: Vector3 = hit["normal"]
			_plants.set_pixel(x, y, Color(at.x, at.y, at.z, 1.0))
			_plants.set_pixel(x, y + 1, Color(n.x, n.y, n.z, 1.0))
		else:
			_plants.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			_plants.set_pixel(x, y + 1, Color(up.x, up.y, up.z, 0.0))
		_plant_next += 1
		done += 1
	_plant_tex.update(_plants)


func _feel(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.hit_from_inside = false
	query.hit_back_faces = false
	return space.intersect_ray(query)


func get_nearest_behind(at: Vector3, step: float = 9.0) -> float:
	var best := 0.0
	var best_gap := INF
	var d := 0.0
	while d < body_length:
		var gap := path.points[clampi(int(head_s - d), 0, path.size() - 1)].distance_squared_to(at)
		if gap < best_gap:
			best_gap = gap
			best = d
		d += step
	return best


func _update_sound(delta: float) -> void:
	if _player == null or not is_instance_valid(_player) or _rumble == null:
		return
	_near_cd -= delta
	if _near_cd <= 0.0:
		_near_cd = 0.12
		_near_d = get_nearest_behind(_player.global_position)
	var at := path.points[clampi(int(head_s - _near_d), 0, path.size() - 1)]
	_rumble.global_position = at
	var push := clampf(pace / 34.0, 0.0, 1.0) * (1.0 - dead)
	if fall != null:
		push = clampf(fall.pace / 40.0, 0.0, 1.0) * clampf(1.0 - fall.head_drop / 70.0, 0.0, 1.0)
	_rumble.volume_db = lerpf(_rumble.volume_db, lerpf(-46.0, -3.0, sqrt(push)), 1.0 - exp(-delta * 6.0))
	_rumble.pitch_scale = lerpf(0.34, 0.52, push)
	var gap := at.distance_to(_player.global_position)
	if push > 0.15 and gap < 46.0:
		_player._shake_trauma = maxf(_player._shake_trauma, 0.20 * push * (1.0 - gap / 46.0))
	var mark := int(floor(_gait / 4.0))
	if mark != _step_mark:
		_step_mark = mark
		if push > 0.05 and gap < 90.0:
			var foot := at + Vector3(randf_range(-9.0, 9.0), -5.0, randf_range(-9.0, 9.0))
			KineticAudio.play_world_3d("land_heavy_%02d" % (randi() % 2 + 1), foot, -9.0, randf_range(0.42, 0.60), 0.06, 14.0, 100.0, KineticAudio.BUS_WORLD)
			if randf() < 0.3:
				KineticAudio.play_world_3d("concrete_chip_%02d" % (randi() % 2 + 1), foot, -12.0, randf_range(0.55, 0.8), 0.06, 12.0, 80.0, KineticAudio.BUS_WORLD)
