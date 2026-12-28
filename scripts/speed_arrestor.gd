@tool
class_name SpeedArrestor
extends Area3D


const CURTAIN: Shader = preload("res://shaders/strip_curtain.gdshader")
const STEEL: Material = preload("res://materials/rust_steel.tres")
const STRIP_STEP := 0.38
const STRIP_WIDE := 0.46
const BRAKE_SEC := 0.18
const SWING_SEC := 4.0

@export var field_size: Vector3 = Vector3(1.0, 7.0, 14.0):
	set(v):
		field_size = v
		if is_inside_tree():
			_rebuild_visuals()
@export var min_exit_speed: float = 10.0
@export var max_exit_speed: float = 12.0
@export var field_color: Color = Color(0.50, 0.13, 0.09):
	set(v):
		field_color = v
		if is_inside_tree():
			_rebuild_visuals()

var _mat: ShaderMaterial
var _runner: PlayerController
var _cooldown: float = 0.0
var _brake_t: float = -1.0
var _speed_in: float = 0.0
var _speed_out: float = 0.0
var _swing_t: float = SWING_SEC


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	_rebuild_visuals()
	if not Engine.is_editor_hint():
		if not body_entered.is_connected(_on_body_entered):
			body_entered.connect(_on_body_entered)


func _rebuild_visuals() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()

	var drop := field_size.y - 0.12
	_mat = ShaderMaterial.new()
	_mat.shader = CURTAIN
	_mat.set_shader_parameter(&"band", field_color)
	_mat.set_shader_parameter(&"drop_len", drop)
	var strip := QuadMesh.new()
	strip.size = Vector2(STRIP_WIDE, drop)
	strip.center_offset = Vector3(0.0, -drop * 0.5, 0.0)
	strip.subdivide_depth = 9
	strip.material = _mat
	var count := maxi(2, int(field_size.z / STRIP_STEP))
	var rows := MultiMesh.new()
	rows.transform_format = MultiMesh.TRANSFORM_3D
	rows.use_custom_data = true
	rows.mesh = strip
	rows.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 2137
	for i in count:
		var z := (float(i) + 0.5) / float(count) * field_size.z - field_size.z * 0.5
		rows.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.035 if i % 2 == 0 else -0.035, field_size.y - 0.06, z)))
		rows.set_instance_custom_data(i, Color(rng.randf(), 0.0, 0.0, 0.0))
	var curtain := MultiMeshInstance3D.new()
	curtain.name = "Strips"
	curtain.multimesh = rows
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	curtain.custom_aabb = AABB(Vector3(-2.6, 0.0, -field_size.z * 0.5), Vector3(5.2, field_size.y, field_size.z))
	add_child(curtain)

	var rail := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(0.22, 0.24, field_size.z)
	rail.mesh = bar
	rail.material_override = STEEL
	rail.position = Vector3(0.0, field_size.y - 0.1, 0.0)
	rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rail)

	var col := CollisionShape3D.new()
	col.name = "FieldCollider"
	var bs := BoxShape3D.new()
	bs.size = field_size
	col.shape = bs
	col.position = Vector3(0.0, field_size.y * 0.5, 0.0)
	add_child(col)


func _process(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _swing_t < SWING_SEC:
		_swing_t += delta
		_mat.set_shader_parameter(&"hit_age", _swing_t if _swing_t < SWING_SEC else 99.0)


func _physics_process(delta: float) -> void:
	if _brake_t < 0.0:
		return
	if not is_instance_valid(_runner) or _runner.is_dead or _runner.global_position.distance_to(global_position) > field_size.length() + 6.0:
		_brake_t = -1.0
		return
	_brake_t += delta
	var k := minf(_brake_t / BRAKE_SEC, 1.0)
	_runner.hold_back_to(lerpf(_speed_in, _speed_out, 1.0 - (1.0 - k) * (1.0 - k)))
	if k >= 1.0:
		_brake_t = -1.0


func _on_body_entered(body: Node3D) -> void:
	var player := body as PlayerController
	if player == null or _cooldown > 0.0:
		return
	_cooldown = 0.35
	_runner = player
	_swing_t = 0.0
	_mat.set_shader_parameter(&"hit_pos", player.global_position)
	_mat.set_shader_parameter(&"hit_dir", 1.0 if player.velocity.dot(global_basis.x) >= 0.0 else -1.0)
	_mat.set_shader_parameter(&"hit_age", 0.0)
	_speed_in = Vector2(player.velocity.x, player.velocity.z).length()
	var hard := clampf(_speed_in / 40.0, 0.0, 1.0)
	var at := player.global_position + Vector3(0.0, 1.2, 0.0)
	KineticAudio.play_world_3d("gear_equip_01", at, 1.0 + hard * 4.0, 0.72, 0.05, 20.0, 80.0, KineticAudio.BUS_WORLD)
	KineticAudio.play_world_3d("gear_equip_02", at, hard * 4.0, 0.58, 0.05, 20.0, 80.0, KineticAudio.BUS_WORLD)
	if _speed_in <= min_exit_speed:
		return
	_speed_out = lerpf(min_exit_speed, max_exit_speed, clampf((_speed_in - min_exit_speed) / 40.0, 0.0, 1.0))
	_brake_t = 0.0
	player.feel_drag(hard)
