@tool
class_name MeatLine
extends Node3D


const SKIN: Texture2D = preload("res://assets/textures/ice/carcass.png")
const STEEL: Material = preload("res://materials/bunker_steel.tres")
const SHOVE := 7.0
const HURT := 9.0
const BODY := Vector2(0.62, 2.5)

static var _meat: ArrayMesh
static var _meat_mat: StandardMaterial3D

@export var span: Vector3 = Vector3(16.0, 0.0, 0.0)
@export var gap: float = 5.0
@export var pace: float = 5.0
@export var hang: float = 2.6
@export var offset: float = 0.0
@export var hurts: bool = true
@export var beam: bool = true

var _clock: float = 0.0
var _bodies: Array[AnimatableBody3D] = []
var _prior: PackedFloat32Array = PackedFloat32Array()
var _hit_cd: float = 0.0
var _player: PlayerController


static func get_meat() -> ArrayMesh:
	if _meat != null:
		return _meat
	_meat_mat = StandardMaterial3D.new()
	_meat_mat.albedo_texture = SKIN
	_meat_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_meat_mat.roughness = 0.5
	_meat_mat.metallic_specular = 0.4
	var rows := [[0.0, 0.10, 0.06, 0.0], [0.07, 0.20, 0.14, 0.02], [0.18, 0.34, 0.26, 0.05], [0.30, 0.50, 0.36, 0.04], [0.45, 0.60, 0.44, 0.0], [0.60, 0.62, 0.46, -0.04], [0.74, 0.56, 0.40, -0.03], [0.85, 0.44, 0.34, 0.05], [0.93, 0.28, 0.25, 0.10], [1.0, 0.10, 0.12, 0.12]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 12
	for i in rows.size():
		var r: Array = rows[i]
		for j in sides + 1:
			var a := PI * 2.0 * float(j) / float(sides)
			var cut := j <= sides / 2
			var x := cos(a) * float(r[1])
			var z := sin(a) * float(r[2]) * (0.22 if cut else -1.0) * (1.0 if cut else -1.0)
			st.set_uv(Vector2(float(j) / float(sides), float(r[0])))
			st.add_vertex(Vector3(x + float(r[3]), -float(r[0]) * BODY.y, z))
	for i in rows.size() - 1:
		for j in sides:
			var k := i * (sides + 1) + j
			for n: int in [k, k + sides + 1, k + 1, k + 1, k + sides + 1, k + sides + 2]:
				st.add_index(n)
	st.generate_normals()
	var leg := BoxMesh.new()
	leg.size = Vector3(0.05, 0.5, 0.05)
	_meat = st.commit()
	_meat.surface_set_material(0, _meat_mat)
	return _meat


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_bodies.clear()
	_prior.clear()
	var count := maxi(1, int(span.length() / gap))
	var iron := MovingPaint.of(STEEL)
	for i in count:
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.collision_layer = 1
		body.collision_mask = 0
		body.add_to_group(&"no_wallrun")
		var col := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = BODY.x * 0.78
		shape.height = BODY.y
		col.shape = shape
		col.position.y = -hang - BODY.y * 0.5
		body.add_child(col)
		var meat := MeshInstance3D.new()
		meat.mesh = get_meat()
		meat.position.y = -hang
		meat.rotation.y = float(i) * 1.9
		body.add_child(meat)
		for part: Array in [[Vector3(0.05, hang, 0.05), Vector3(0.0, -hang * 0.5, 0.0)], [Vector3(0.34, 0.22, 0.22), Vector3(0.0, 0.0, 0.0)], [Vector3(0.06, 0.06, 0.34), Vector3(0.0, -hang - 0.04, 0.0)]]:
			var mi := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = part[0]
			mi.mesh = box
			mi.position = part[1]
			mi.material_override = iron
			body.add_child(mi)
		add_child(body)
		_bodies.append(body)
		_prior.append(0.0)
	if beam:
		for off: float in [-0.26, 0.26]:
			var rail := MeshInstance3D.new()
			var box := BoxMesh.new()
			box.size = Vector3(0.14, 0.26, span.length() + 1.0)
			rail.mesh = box
			rail.material_override = STEEL
			rail.transform = Transform3D(Basis.looking_at(span.normalized(), Vector3.UP if absf(span.normalized().y) < 0.95 else Vector3.RIGHT), span * 0.5) * Transform3D(Basis.IDENTITY, Vector3(off, 0.10, 0.0))
			add_child(rail)
	_place()
	if not Engine.is_editor_hint():
		add_to_group(&"resettable_set_pieces")


func reset_set_piece() -> void:
	_clock = 0.0
	_hit_cd = 0.0
	_place()


func _place() -> void:
	var long := span.length()
	var count := _bodies.size()
	for i in count:
		var along := fposmod(offset + _clock * pace + long * float(i) / float(count), long)
		var swing := 0.06 * sin(_clock * 2.3 + float(i) * 1.7)
		_bodies[i].transform = Transform3D(Basis.from_euler(Vector3(swing, 0.0, -signf(pace) * 0.05 + swing * 0.6)), span * along / long)
		var jumped := absf(along - _prior[i]) > long * 0.5
		_prior[i] = along
		if jumped:
			_bodies[i].reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	_clock += delta
	_hit_cd = maxf(0.0, _hit_cd - delta)
	_place()
	if not hurts or _hit_cd > 0.0 or _player.is_dead:
		return
	var feet := _player.global_position
	for body in _bodies:
		var mid := body.to_global(Vector3(0.0, -hang - BODY.y * 0.5, 0.0))
		var off := feet + Vector3(0.0, 0.5 if _player._is_sliding else 0.95, 0.0) - mid
		if absf(off.y) < BODY.y * 0.5 + 0.35 and Vector2(off.x, off.z).length() < BODY.x + 0.48:
			_hit_cd = 0.9
			var push := global_basis * span.normalized() * signf(pace) * SHOVE
			_player.velocity = _player.velocity * Vector3(0.45, 0.6, 0.45) + push + Vector3(0.0, 2.0, 0.0)
			_player.take_damage(HURT, mid, 0.0, "MEAT LINE")
			KineticAudio.play_any_3d("organ_pop", 4, mid, -3.0, 0.8)
			return
