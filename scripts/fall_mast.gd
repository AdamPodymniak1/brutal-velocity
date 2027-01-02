@tool
class_name FallMast
extends AnimatableBody3D


const BOUNCE := 0.55
const SPENT := 90.0

@export var long: float = 26.0
@export var wide: float = 3.0
@export var deep: float = 1.6
@export var stump: float = 60.0
@export var rest: float = 90.0
@export var due: float = 30.0
@export var fall_sec: float = 1.15
@export var steel: Material
@export var plate: Material

var _home: Transform3D
var _col: CollisionShape3D
var _t: float = -1.0
var _player: PlayerController


func _ready() -> void:
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(wide, long, deep)
	_col.shape = box
	_col.position = Vector3(0.0, long * 0.5, 0.0)
	_col.disabled = true
	add_child(_col)
	_build()
	_home = transform
	if not Engine.is_editor_hint():
		add_to_group(&"resettable_set_pieces")


func _build() -> void:
	var metal := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cube := BoxMesh.new()
	var bar := func(from: Vector3, to: Vector3, thick: float) -> void:
		var way := to - from
		var size := way.length()
		way /= size
		metal.append_from(cube, 0, Transform3D(Basis.looking_at(way, Vector3.RIGHT if absf(way.y) > 0.98 else Vector3.UP).scaled_local(Vector3(thick, thick, size)), (from + to) * 0.5))
	var x := wide * 0.5 - 0.14
	var z := deep * 0.5 - 0.14
	for a: float in [-1.0, 1.0]:
		for b: float in [-1.0, 1.0]:
			bar.call(Vector3(a * x, 0.0, b * z), Vector3(a * x, long, b * z), 0.26)
	var n := int(long / 2.4)
	for i in n:
		var y := long * float(i) / float(n)
		var up := long * float(i + 1) / float(n)
		var s := 1.0 if i % 2 == 0 else -1.0
		for a: float in [-1.0, 1.0]:
			bar.call(Vector3(a * x, y, -s * z), Vector3(a * x, up, s * z), 0.13)
		bar.call(Vector3(-s * x, y, -z), Vector3(s * x, up, -z), 0.13)
		bar.call(Vector3(-x, up - 0.1, -z), Vector3(x, up - 0.1, -z), 0.16)
	_show(metal, steel)
	var flat := SurfaceTool.new()
	flat.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in int(long / 1.3):
		flat.append_from(cube, 0, Transform3D(Basis.from_scale(Vector3(wide - 0.05, 1.18, 0.14)), Vector3(0.0, 0.65 + 1.3 * float(i), deep * 0.5 - 0.07)))
	_show(flat, plate)
	if stump <= 0.0:
		return
	var foot := MeshInstance3D.new()
	var post := BoxMesh.new()
	post.size = Vector3(wide + 1.4, stump, deep + 1.6)
	foot.mesh = post
	foot.top_level = true
	foot.material_override = preload("res://materials/dark_concrete.tres")
	add_child(foot)
	foot.global_transform = Transform3D(global_basis, global_position - Vector3(0.0, stump * 0.5 + deep * 0.5 + 0.1, 0.0)) if is_inside_tree() else Transform3D.IDENTITY


func _show(st: SurfaceTool, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	if mat != null:
		mi.material_override = MovingPaint.of(mat)
	add_child(mi)


func reset_set_piece() -> void:
	_t = -1.0
	_col.disabled = true
	transform = _home


func is_down() -> bool:
	return _t >= fall_sec


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	if _t < 0.0:
		var far := _player.global_position.z - global_position.z
		if far < due and far > due - SPENT and absf(_player.global_position.x - global_position.x) < 40.0 and not _player.is_dead:
			_t = 0.0
			KineticAudio.play_world_3d("deck_lift_02", to_global(Vector3(0.0, long * 0.3, 0.0)), 2.0, 0.66, 0.0, 26.0, 130.0, KineticAudio.BUS_WORLD)
			var chase := AuroraChase.of(self)
			if chase != null and chase.is_hunting():
				chase.hold_up(self)
		return
	if _t > fall_sec + BOUNCE:
		return
	var before := _t
	_t += delta
	var turn := rest * pow(clampf(_t / fall_sec, 0.0, 1.0), 2.5)
	if _t > fall_sec:
		var f := (_t - fall_sec) / BOUNCE
		turn = rest - 2.2 * maxf(0.0, sin(f * PI)) * (1.0 - f)
	transform = Transform3D(_home.basis * Basis(Vector3.RIGHT, -deg_to_rad(turn)), _home.origin)
	if before < fall_sec and _t >= fall_sec:
		_col.disabled = false
		var tip := to_global(Vector3(0.0, long, 0.0))
		KineticAudio.play_world_3d("gate_slam_shut", tip, 2.0, 0.72, 0.0, 26.0, 130.0, KineticAudio.BUS_WORLD)
		var near := tip.distance_to(_player.global_position)
		_player._shake_trauma = clampf(_player._shake_trauma + 0.6 * smoothstep(60.0, 10.0, near), 0.0, 1.0)
