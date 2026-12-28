@tool
class_name CollapsingDeck
extends StaticBody3D


enum State { READY, SHAKING, FALLING, GONE, RISING, SUNK, SPRINGING }

const FRAME_MATERIAL: Material = preload("res://materials/rust_steel.tres")
const CREAKS: Array[String] = ["cable_creak_01", "cable_creak_02", "struct_screech_03"]

@export var deck_size: Vector3 = Vector3(10.0, 1.2, 8.0):
	set(v):
		deck_size = v
		if is_inside_tree():
			_rebuild()
@export var deck_material: Material:
	set(v):
		deck_material = v
		if is_inside_tree():
			_rebuild()
@export var wedge_inner_radius: float = 0.0
@export var wedge_outer_radius: float = 0.0
@export var wedge_angle_deg: float = 0.0
@export var collapses: bool = true
@export var hold_sec: float = 0.75
@export var return_after_sec: float = 0.0
@export var ground_below: float = 0.0
@export var sink_depth: float = 0.0
@export var sunk_sec: float = 3.2
@export var throw_speed: float = 26.0

var _state: State = State.READY
var _t: float = 0.0
var _fall_vel: float = 0.0
var _tilt := Vector3.ZERO
var _visual: Node3D
var _col: CollisionShape3D
var _player: PlayerController


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rebuild()
	if not Engine.is_editor_hint():
		add_to_group(&"collapsing_decks")
		add_to_group(&"resettable_set_pieces")


func is_standing() -> bool:
	return _state == State.READY or _state == State.SHAKING


func _is_wedge() -> bool:
	return wedge_outer_radius > wedge_inner_radius and wedge_angle_deg > 0.0


func _rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)
	_col = CollisionShape3D.new()
	_col.name = "Collider"
	var top := MeshInstance3D.new()
	var frame := MeshInstance3D.new()
	if _is_wedge():
		top.mesh = _make_wedge_mesh(0.14, 0.0, deck_size.y)
		frame.mesh = _make_wedge_mesh(0.0, -0.16, deck_size.y * 0.55)
		var shape := ConvexPolygonShape3D.new()
		shape.points = _get_wedge_points(0.0, 0.0, deck_size.y)
		_col.shape = shape
	else:
		var top_box := BoxMesh.new()
		top_box.size = Vector3(deck_size.x - 0.3, deck_size.y, deck_size.z - 0.3)
		top.mesh = top_box
		var frame_box := BoxMesh.new()
		frame_box.size = Vector3(deck_size.x, deck_size.y * 0.55, deck_size.z)
		frame.mesh = frame_box
		frame.position.y = -deck_size.y * 0.16
		var box := BoxShape3D.new()
		box.size = deck_size
		_col.shape = box
	top.material_override = deck_material
	frame.material_override = FRAME_MATERIAL
	_visual.add_child(top)
	_visual.add_child(frame)
	add_child(_col)


func _get_wedge_points(inset: float, y_off: float, height: float) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var half := deg_to_rad(wedge_angle_deg) * 0.5
	for r_idx in 2:
		var r := wedge_inner_radius + inset if r_idx == 0 else wedge_outer_radius - inset
		var a_in := half - inset / maxf(r, 1.0)
		for i in 4:
			var a := lerpf(-a_in, a_in, float(i) / 3.0)
			for sy: float in [0.5, -0.5]:
				pts.append(Vector3(sin(a) * r, y_off + sy * height, cos(a) * r) - _get_wedge_center())
	return pts


func _get_wedge_center() -> Vector3:
	return Vector3(0.0, 0.0, (wedge_inner_radius + wedge_outer_radius) * 0.5)


func _make_wedge_mesh(inset: float, y_off: float, height: float) -> ArrayMesh:
	var p := _get_wedge_points(inset, y_off, height)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in 3:
		var it := i * 2
		var ot := 8 + i * 2
		_add_quad(st, p[it], p[it + 2], p[ot + 2], p[ot])
		_add_quad(st, p[ot + 1], p[ot + 3], p[it + 3], p[it + 1])
		_add_quad(st, p[ot], p[ot + 2], p[ot + 3], p[ot + 1])
		_add_quad(st, p[it + 2], p[it], p[it + 1], p[it + 3])
	_add_quad(st, p[0], p[8], p[9], p[1])
	_add_quad(st, p[14], p[6], p[7], p[15])
	st.generate_normals()
	return st.commit()


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v: Vector3 in [a, b, c, a, c, d]:
		st.add_vertex(v)


func collapse() -> void:
	if _state != State.READY or not collapses:
		return
	_state = State.SHAKING
	_t = 0.0
	KineticAudio.play_world_3d(CREAKS[randi() % CREAKS.size()], global_position, -5.0, randf_range(1.15, 1.4), 0.05, 16.0, 110.0, KineticAudio.BUS_WORLD)


func reset_set_piece() -> void:
	_state = State.READY
	_t = 0.0
	_visual.visible = true
	_visual.position = Vector3.ZERO
	_visual.rotation = Vector3.ZERO
	_col.position = Vector3.ZERO
	_col.disabled = false


func _is_player_on_top() -> bool:
	if not _player.is_on_floor():
		return false
	var p := to_local(_player.global_position)
	if absf(p.y - _col.position.y - deck_size.y * 0.5) > 0.9:
		return false
	if _is_wedge():
		var q := p + _get_wedge_center()
		var r := Vector2(q.x, q.z).length()
		return r > wedge_inner_radius - 0.1 and r < wedge_outer_radius + 0.1 and absf(atan2(q.x, q.z)) < deg_to_rad(wedge_angle_deg) * 0.5
	return absf(p.x) < deck_size.x * 0.5 + 0.2 and absf(p.z) < deck_size.z * 0.5 + 0.2


func _throw_player() -> void:
	KineticAudio.play_world_3d("pad_spring_01", to_global(_col.position), 0.0, 0.8, 0.05, 22.0, 140.0, KineticAudio.BUS_WORLD)
	if not _is_player_on_top():
		return
	_player.apply_bounce_pad(Vector3.UP, throw_speed, 1.0, _player.global_position)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	_t += delta
	match _state:
		State.READY:
			if _is_player_on_top():
				collapse()
		State.SHAKING:
			var k := clampf(_t / maxf(hold_sec, 0.05), 0.0, 1.0)
			_visual.position = Vector3(sin(_t * 71.0), -k * 1.6, cos(_t * 57.0)) * 0.09 * k
			_visual.rotation.z = sin(_t * 49.0) * 0.012 * k
			if _t >= hold_sec:
				_state = State.FALLING
				_t = 0.0
				_fall_vel = 2.0
				_visual.rotation = Vector3.ZERO
				_tilt = Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5)) if sink_depth <= 0.0 else Vector3.ZERO
				_col.disabled = sink_depth <= 0.0
				_player._spawn_dust_burst(global_position + Vector3(0.0, deck_size.y * 0.5, 0.0), Vector3.UP, 6, 1.2)
				KineticAudio.play_world_3d("concrete_chip_01", global_position, -3.0, 0.72, 0.08, 18.0, 120.0, KineticAudio.BUS_WORLD)
		State.FALLING:
			_fall_vel += 26.0 * delta
			_visual.position.y -= _fall_vel * delta
			_visual.rotation += _tilt * delta
			if sink_depth > 0.0:
				_visual.position = Vector3(0.0, maxf(_visual.position.y, -sink_depth), 0.0)
				_col.position = _visual.position
				if _visual.position.y <= -sink_depth:
					_state = State.SUNK
					_t = 0.0
					KineticAudio.play_world_3d("slam_concrete_01", to_global(_col.position), -4.0, 1.1, 0.08, 18.0, 120.0, KineticAudio.BUS_WORLD)
				return
			var hit_ground := ground_below > 0.0 and _visual.position.y <= -ground_below
			if hit_ground:
				_player._spawn_dust_burst(global_position + Vector3(0.0, -ground_below, 0.0), Vector3.UP, 8, 1.5)
			if _t >= 2.6 or hit_ground:
				_state = State.GONE
				_t = 0.0
				_visual.visible = false
		State.SUNK:
			_visual.position.x = sin(_t * 64.0) * 0.07 * smoothstep(sunk_sec - 0.8, sunk_sec, _t)
			if _t >= sunk_sec:
				_state = State.SPRINGING
				_t = 0.0
				_throw_player()
		State.SPRINGING:
			var up := clampf(_t / 0.9, 0.0, 1.0)
			_visual.position = Vector3(0.0, -sink_depth * (1.0 - up * up), 0.0)
			_col.position = _visual.position
			if up >= 1.0:
				reset_set_piece()
		State.GONE:
			if return_after_sec > 0.0 and _t >= return_after_sec:
				_state = State.RISING
				_t = 0.0
				_visual.visible = true
				_visual.rotation = Vector3.ZERO
		State.RISING:
			var rise := clampf(_t / 1.6, 0.0, 1.0)
			_visual.position = Vector3(0.0, -34.0 * pow(1.0 - rise, 3.0), 0.0)
			if rise >= 1.0:
				reset_set_piece()
