class_name RocketSmoke
extends MultiMeshInstance3D


enum Kind { TRAIL, BLAST, PLAIN }

const MANY := 420
const LIFE := 1.15
const BLAST_LIFE := 0.36
const BEAT := 1.0 / 12.0
const PUFF := preload("res://shaders/fx_puff.gdshader")
const LUMPS := preload("res://assets/sprites/fx/smoke.png")
const BLAST := preload("res://assets/sprites/fx/rocket_blast.png")

static var _here: RocketSmoke

var _next: int = 0
var _beat: float = 0.0
var _at: PackedVector3Array = PackedVector3Array()
var _age: PackedFloat32Array = PackedFloat32Array()
var _big: PackedFloat32Array = PackedFloat32Array()
var _shade: PackedFloat32Array = PackedFloat32Array()
var _kind: PackedByteArray = PackedByteArray()
var _cell: PackedByteArray = PackedByteArray()


static func of(near: Node) -> RocketSmoke:
	if _here != null and is_instance_valid(_here) and _here.is_inside_tree():
		return _here
	_here = RocketSmoke.new()
	near.get_tree().current_scene.add_child(_here)
	return _here


func _ready() -> void:
	top_level = true
	var mat := ShaderMaterial.new()
	mat.shader = PUFF
	mat.set_shader_parameter(&"lumps", LUMPS)
	mat.set_shader_parameter(&"blast", BLAST)
	var card := QuadMesh.new()
	card.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = card
	multimesh.instance_count = MANY
	multimesh.custom_aabb = AABB(Vector3.ONE * -2000.0, Vector3.ONE * 4000.0)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_at.resize(MANY)
	_age.resize(MANY)
	_big.resize(MANY)
	_shade.resize(MANY)
	_kind.resize(MANY)
	_cell.resize(MANY)
	_age.fill(LIFE)
	for i in MANY:
		_hide(i)


func puff(at: Vector3, big: float, kind: Kind = Kind.TRAIL) -> void:
	var i := _next
	_next = (_next + 1) % MANY
	_at[i] = at
	_age[i] = 0.0
	_big[i] = big * randf_range(0.85, 1.2)
	_shade[i] = randf_range(0.82, 1.18)
	_kind[i] = kind
	_cell[i] = randi() % 8
	_show(i)


func _hide(i: int) -> void:
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -900.0, 0.0)))


func _show(i: int) -> void:
	var life := BLAST_LIFE if _kind[i] == Kind.BLAST else LIFE
	var f := _age[i] / life
	if f >= 1.0:
		_age[i] = LIFE
		_hide(i)
		return
	var size := _big[i] * (1.0 if _kind[i] == Kind.BLAST else 1.15 + 0.85 * f)
	multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size), _at[i]))
	multimesh.set_instance_custom_data(i, Color(f, float(_cell[i]), float(_kind[i]), _shade[i]))


func _process(delta: float) -> void:
	_beat += delta
	if _beat < BEAT:
		return
	var step := _beat
	_beat = 0.0
	for i in MANY:
		if _age[i] >= LIFE:
			continue
		_age[i] += step
		_at[i].y += step * 0.55
		_show(i)
