class_name OldHeart
extends Node3D


signal thumped

const PERIOD := 1.35
const TOSS := 25.0

@export var girth: float = 9.0
@export var loud: float = 4.0
@export var bouncy: bool = false

var pace: float = 1.0

var _mesh: MeshInstance3D
var _glow: OmniLight3D
var _t: float = 0.0
var _hit: int = 0


func _ready() -> void:
	_mesh = MeshInstance3D.new()
	_mesh.mesh = load(OldCaterpillar.DIR + "heart.res") as Mesh
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/old_brain.gdshader")
	mat.set_shader_parameter(&"skin_tex", load(OldCaterpillar.YOUNG_DIR + "skin.res"))
	mat.set_shader_parameter(&"grey", Color(0.46, 0.085, 0.070))
	mat.set_shader_parameter(&"cleft", Color(0.62, 0.46, 0.26))
	mat.set_shader_parameter(&"nerves", 0.0)
	mat.set_shader_parameter(&"swell", 0.012)
	_mesh.material_override = mat
	add_child(_mesh)
	if bouncy:
		_add_body()
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.26, 0.16)
	_glow.omni_range = girth * 4.4
	_glow.light_energy = 1.4
	add_child(_glow)


func _toss() -> void:
	if not bouncy:
		return
	var player := get_tree().get_first_node_in_group(&"player") as PlayerController
	if player == null or player.is_dead:
		return
	var way := player.global_position - global_position
	if way.y < girth * 0.55 or Vector2(way.x, way.z).length() > girth * 1.05 or way.y > girth * 1.05 + 3.0:
		return
	player.leap_up(TOSS, 0.0)
	player._shake_trauma = maxf(player._shake_trauma, 0.35)


func _process(delta: float) -> void:
	_t += delta * pace / PERIOD
	var k := fposmod(_t, 1.0)
	var push := exp(-k * 9.0) + 0.65 * exp(-maxf(k - 0.22, 0.0) * 9.0) * float(k >= 0.22)
	_mesh.scale = Vector3(1.0 + 0.10 * push, 1.0 - 0.05 * push, 1.0 + 0.10 * push) * girth
	_glow.light_energy = 1.0 + 2.2 * push
	var beat := int(floor(_t))
	if beat != _hit:
		_hit = beat
		thumped.emit()
		_toss()
		KineticAudio.play_world_3d("old_heart_01", global_position, loud, 1.0, 0.02, 30.0, 170.0, KineticAudio.BUS_WORLD)


func _add_body() -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	add_child(body)
	var col := CollisionShape3D.new()
	var shape := _mesh.mesh.create_convex_shape(true, true) as ConvexPolygonShape3D
	var points := shape.points
	for i in points.size():
		points[i] *= girth
	shape.points = points
	col.shape = shape
	body.add_child(col)
