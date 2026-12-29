class_name SkyDrift
extends Node3D


const WISP_SHADER: Shader = preload("res://shaders/sky_wisp.gdshader")
const WISPS := 150
const CRUISE := 52.0
const REPEATS := 5

@export var chunks: Array[Mesh] = []
@export var chunk_len: float = 420.0
@export var deck_y: float = -120.0

var amount: float = 0.0
var goal: float = 0.0
var pace: float = 1.0
var roll: float = 0.0
var dive: float = 0.0
var slide: float = 0.0
var wisp_only: float = 0.0

var _town: Node3D
var _wisps: MultiMeshInstance3D
var _wisp_mat: ShaderMaterial
var _t: float = 0.0
var _player: PlayerController


func _ready() -> void:
	_player = get_tree().root.find_child("Player", true, false) as PlayerController
	_town = Node3D.new()
	add_child(_town)
	for i in REPEATS:
		if chunks.is_empty():
			break
		var mi := MeshInstance3D.new()
		mi.mesh = chunks[i % chunks.size()]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.z = (float(i) - float(REPEATS / 2)) * chunk_len
		_town.add_child(mi)
	_town.visible = false
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = WISPS
	for i in WISPS:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	_wisp_mat = ShaderMaterial.new()
	_wisp_mat.shader = WISP_SHADER
	_wisp_mat.render_priority = 18
	_wisps = MultiMeshInstance3D.new()
	_wisps.multimesh = mm
	_wisps.material_override = _wisp_mat
	_wisps.custom_aabb = AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0)
	_wisps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_wisps)


func tint(col: Color) -> void:
	_wisp_mat.set_shader_parameter(&"tint", col.lightened(0.25))


func get_speed() -> float:
	return CRUISE * amount * pace


func _process(delta: float) -> void:
	_t += delta
	amount = move_toward(amount, goal, delta * 0.35)
	slide += get_speed() * delta
	var show := maxf(amount, wisp_only)
	_wisps.visible = show > 0.01
	_town.visible = amount > 0.02
	if _player == null or not is_instance_valid(_player):
		return
	var here := _player.global_position
	_wisp_mat.set_shader_parameter(&"amount", show)
	_wisp_mat.set_shader_parameter(&"slide", slide * 1.5)
	_wisp_mat.set_shader_parameter(&"centre", here)
	if not _town.visible:
		return
	var step := chunk_len * float(maxi(chunks.size(), 1))
	var lean := Basis(Vector3.BACK, roll + 0.055 * sin(_t * 0.23)) * Basis(Vector3.UP, 0.060 * sin(_t * 0.17)) * Basis(Vector3.RIGHT, dive + 0.022 * sin(_t * 0.29))
	var base := Vector3(0.0, deck_y + 7.0 * sin(_t * 0.31) - 150.0 * (1.0 - smoothstep(0.0, 1.0, amount)), roundf(here.z / step) * step + fposmod(slide, step) - step * 0.5)
	_town.global_transform = Transform3D(lean, here + lean * (base - here))
