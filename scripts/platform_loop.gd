@tool
class_name PlatformLoop
extends Node3D


enum Look { CABIN, CRATE }

const STEEL: Material = preload("res://materials/bunker_steel.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const FLOOR: Material = preload("res://materials/bunker_planks.tres")
const NEAR := 95.0
const LIP := 0.7
const LABEL := "THE LIFT"
const HEAD_ROOM := 1.78
const LOW_ROOM := 0.92
const TEETH := 5
const FADE := 1.8

@export var look: Look = Look.CABIN
@export var path: PackedVector3Array = PackedVector3Array()
@export var count: int = 6
@export var pace: float = 4.0
@export var phase: float = 0.0
@export var deck: Vector3 = Vector3(7.0, 0.5, 6.0)
@export var hang: float = 6.0
@export var skin: Material
@export var mast: float = 9.0

var _player: PlayerController
var _cars: Array[AnimatableBody3D] = []
var _looks: Array[MeshInstance3D] = []
var _spans: PackedFloat32Array = PackedFloat32Array()
var _length: float = 0.0
var _gone: float = 0.0
var _rode: bool = false
var _drift: Vector3 = Vector3.ZERO
var _ram: StaticBody3D
var _ram_rect: Rect2 = Rect2()

static var _free: Vector3 = Vector3.ZERO
static var _owner: PlatformLoop = null
static var _came: float = 0.0
var _hum: AudioStreamPlayer3D


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_cars.clear()
	_looks.clear()
	_spans.clear()
	_length = 0.0
	for i in path.size() - 1:
		_spans.append(_length)
		_length += path[i].distance_to(path[i + 1])
	for i in count:
		_cars.append(_make_car(i))
		_looks.append(_melt(_cars[i]))
	if _has_ram():
		_make_ram(Rect2(-deck.x * 0.5 - 0.5, -deck.z * 0.5 - 0.2, deck.x + 1.0, deck.z + 0.4))
	_pose()
	if Engine.is_editor_hint():
		return
	add_to_group(&"platform_loops")
	if _has_ram():
		_fit_ram()
	_hum = AudioStreamPlayer3D.new()
	_hum.stream = KineticAudio.get_loop("res://assets/audio/bunker/fan_loop.wav")
	_hum.bus = KineticAudio.BUS_WORLD
	_hum.unit_size = 5.0
	_hum.max_distance = 45.0
	_hum.volume_db = -26.0
	_hum.pitch_scale = 0.6
	add_child(_hum)


func _add_box(to: Node3D, size: Vector3, at: Vector3, mat: Material, tilt: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	mi.rotation.x = tilt
	to.add_child(mi)


func _add_shape(to: Node3D, size: Vector3, at: Vector3, tilt: float = 0.0) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = at
	col.rotation.x = tilt
	to.add_child(col)


func _has_ram() -> bool:
	return look == Look.CABIN and path.size() > 1 and path[path.size() - 1].y > path[0].y


func _fit_ram() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	if not is_inside_tree():
		return
	var skip: Array[RID] = [_ram.get_rid()]
	for car in _cars:
		skip.append(car.get_rid())
	var from := to_global(path[path.size() - 1] + Vector3(0.0, 1.2, 0.0))
	var room: Array[float] = []
	for way: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		var least := (deck.x if way.x != 0.0 else deck.z) * 0.5 + 0.2
		var q := PhysicsRayQueryParameters3D.create(from, from + global_basis * way * (least + 2.0), 1, skip)
		var hit := get_world_3d().direct_space_state.intersect_ray(q)
		room.append(maxf(least, (from.distance_to(hit["position"]) if not hit.is_empty() else least + 0.6) - 0.10))
	_ram.queue_free()
	_make_ram(Rect2(-room[1], -room[3], room[0] + room[1], room[2] + room[3]))


func _make_ram(rect: Rect2) -> void:
	_ram_rect = rect
	var body := StaticBody3D.new()
	_ram = body
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	body.position = path[path.size() - 1]
	add_child(body)
	var size := Vector3(rect.size.x, 2.2, rect.size.y)
	var mid := Vector3(rect.get_center().x, 0.0, rect.get_center().y)
	_add_shape(body, size, mid + Vector3(0.0, size.y * 0.5 + 0.12, 0.0))
	_add_box(body, size - Vector3(0.10, 0.0, 0.10), mid + Vector3(0.0, size.y * 0.5 + 0.30, 0.0), STEEL)
	_add_box(body, Vector3(size.x, 0.46, size.z), mid + Vector3(0.0, 0.54, 0.0), TRIM)
	for x in TEETH:
		for z in TEETH:
			var tooth := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.24
			cone.bottom_radius = 0.07
			cone.height = 0.30
			cone.radial_segments = 4
			cone.rings = 0
			tooth.mesh = cone
			tooth.material_override = MovingPaint.of(STEEL)
			tooth.position = mid + Vector3((float(x) / float(TEETH - 1) - 0.5) * (size.x - 0.7), 0.15, (float(z) / float(TEETH - 1) - 0.5) * (size.z - 0.7))
			body.add_child(tooth)
	for x: float in [-1.0, 1.0]:
		_add_box(body, Vector3(0.7, mast, 0.7), Vector3(x * size.x * 0.3, size.y + 0.1 + mast * 0.5, 0.0), STEEL)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.24, 0.12)
	lamp.omni_range = 9.0
	lamp.light_energy = 2.4
	lamp.position = Vector3(0.0, -0.9, 0.0)
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.distance_fade_length = 15.0
	body.add_child(lamp)


func _crush() -> void:
	var high := LOW_ROOM if _player._is_sliding else HEAD_ROOM
	var limit := path[path.size() - 1].y
	var pinned := _player.is_on_floor() and to_local(_player.global_position).y > limit - high
	for car in _cars:
		if limit - car.position.y > high and not pinned:
			continue
		var on := car.to_local(_player.global_position)
		if not _ram_rect.has_point(Vector2(on.x, on.z)) or on.y < -1.1 or on.y > (2.9 if pinned else high):
			continue
		KineticAudio.play_world_3d("press_slam", _player.global_position, 1.0, 0.9, 0.0, 12.0, 80.0, KineticAudio.BUS_WORLD)
		_player._shake_trauma = 1.0
		_player.take_damage(400.0, _player.global_position + Vector3(0.0, 2.0, 0.0), 0.0, LABEL)
		return


func _make_car(i: int) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.name = "Car%d" % i
	body.sync_to_physics = false
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	add_child(body)
	var half := deck * 0.5
	var wall := skin if skin != null else STEEL
	if look == Look.CABIN:
		_add_shape(body, deck, Vector3(0.0, -half.y, 0.0))
		_add_box(body, deck, Vector3(0.0, -half.y, 0.0), FLOOR)
		for s: float in [-1.0, 1.0]:
			_add_box(body, Vector3(deck.x + 0.06, deck.y + 0.04, 0.22), Vector3(0.0, -half.y, s * (half.z - 0.08)), TRIM)
			_add_shape(body, Vector3(deck.x, 0.3, LIP * 1.42), Vector3(0.0, -half.y - 0.16, s * (half.z + 0.26)), s * 0.79)
			_add_box(body, Vector3(deck.x, 0.3, LIP * 1.42), Vector3(0.0, -half.y - 0.16, s * (half.z + 0.26)), STEEL, s * 0.79)
			_add_box(body, Vector3(0.12, 2.5, deck.z - 0.3), Vector3(s * (half.x - 0.06), 1.25, 0.0), wall)
			_add_shape(body, Vector3(0.12, 2.5, deck.z - 0.3), Vector3(s * (half.x - 0.06), 1.25, 0.0))
			_add_box(body, Vector3(0.2, 0.2, deck.z), Vector3(s * (half.x - 0.06), 2.56, 0.0), STEEL)
			_add_box(body, Vector3(0.08, 0.08, deck.z - 0.6), Vector3(s * (half.x - 0.2), 1.0, 0.0), STEEL)
		return body
	_add_shape(body, deck, Vector3(0.0, -half.y, 0.0))
	_add_box(body, deck - Vector3(0.24, 0.24, 0.24), Vector3(0.0, -half.y, 0.0), wall)
	for x: float in [-1.0, 1.0]:
		for y: float in [-1.0, 1.0]:
			_add_box(body, Vector3(0.26, 0.26, deck.z + 0.02), Vector3(x * (half.x - 0.12), -half.y + y * (half.y - 0.12), 0.0), STEEL)
			_add_box(body, Vector3(deck.x + 0.02, 0.26, 0.26), Vector3(0.0, -half.y + y * (half.y - 0.12), x * (half.z - 0.12)), STEEL)
			_add_box(body, Vector3(0.26, deck.y, 0.26), Vector3(x * (half.x - 0.12), -half.y, y * (half.z - 0.12)), STEEL)
		_add_box(body, Vector3(deck.x - 0.5, 0.06, 0.3), Vector3(0.0, 0.0, x * (half.z - 0.2)), TRIM)
		_add_box(body, Vector3(0.09, hang + 0.2, 0.09), Vector3(x * (half.x - 0.12), hang * 0.5, 0.0), STEEL)
	_add_box(body, Vector3(deck.x, 0.2, 0.3), Vector3(0.0, hang, 0.0), STEEL)
	_add_box(body, Vector3(0.4, 0.9, 1.1), Vector3(0.0, hang + 0.5, 0.0), TRIM)
	return body


func _melt(body: Node3D) -> MeshInstance3D:
	var tools: Dictionary = {}
	for child in body.get_children():
		var mi := child as MeshInstance3D
		if mi == null:
			continue
		var mat := mi.material_override
		if not tools.has(mat):
			tools[mat] = SurfaceTool.new()
		(tools[mat] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
		body.remove_child(mi)
		mi.queue_free()
	var mesh := ArrayMesh.new()
	for mat: Material in tools:
		(tools[mat] as SurfaceTool).commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	var whole := MeshInstance3D.new()
	whole.mesh = mesh
	body.add_child(whole)
	return whole


func get_length() -> float:
	return _length


func get_spot(way: float) -> Vector3:
	var at := fposmod(way, _length)
	var i := 0
	while i < _spans.size() - 1 and _spans[i + 1] <= at:
		i += 1
	return path[i] + (path[i + 1] - path[i]).normalized() * (at - _spans[i])


func get_car_spot(i: int, ahead: float = 0.0) -> Vector3:
	return to_global(get_spot(_gone + pace * ahead + (float(i) + phase) * _length / float(count)))


func _pose() -> void:
	for i in _cars.size():
		var way := fposmod(_gone + (float(i) + phase) * _length / float(count), _length)
		_cars[i].position = get_spot(way)
		_looks[i].transparency = 1.0 - smoothstep(0.0, FADE, minf(way, _length - way))


func _find_ride() -> int:
	if _player.is_dead or not _player.is_on_floor():
		return -1
	for i in _cars.size():
		var on := _cars[i].global_transform.affine_inverse() * _player.global_position
		if absf(on.x) < deck.x * 0.5 + 0.3 and absf(on.z) < deck.z * 0.5 + 0.3 and on.y > -0.35 and on.y < 0.35:
			return i
	return -1


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	if _owner == self:
		_float_on(delta)
	var at := to_local(_player.global_position)
	var gap := INF
	for i in path.size() - 1:
		gap = minf(gap, Geometry3D.get_closest_point_to_segment(at, path[i], path[i + 1]).distance_to(at))
	var close := gap < NEAR
	if close != _hum.playing:
		_hum.playing = close
	if not close:
		_gone = fposmod(_gone + pace * delta, _length)
		_rode = false
		return
	_hum.position = Vector3(path[0].x, at.y, path[0].z) if look == Look.CABIN else Vector3(path[0].x, path[0].y + hang, at.z)
	var ride := _find_ride()
	var was := _cars[ride].position if ride >= 0 else Vector3.ZERO
	_gone = fposmod(_gone + pace * delta, _length)
	_pose()
	if _has_ram() and not _player.is_dead:
		_crush()
	if ride < 0:
		if _rode:
			_leave()
		_rode = false
		return
	var step := _cars[ride].position - was
	if step.length() > 1.0:
		return
	_drift = global_basis * step / delta
	var flat := Vector3(_drift.x, 0.0, _drift.z)
	if not _rode:
		_board(flat)
	_rode = true
	if flat.length() > 0.01:
		_player.move_and_collide(flat * delta)
	_player.global_position.y += step.y


func _board(flat: Vector3) -> void:
	if _owner == null:
		_came = Vector2(_player.velocity.x, _player.velocity.z).length()
	var push := flat - _free
	_free = Vector3.ZERO
	_owner = null
	if push.length() < 0.5:
		return
	var way := push.normalized()
	var along := _player.velocity.dot(way)
	if along > 0.0:
		_player.velocity -= way * minf(along, push.length())


func _leave() -> void:
	if _player.is_dead:
		return
	if _player.is_on_floor():
		return
	_free = Vector3(_drift.x, 0.0, _drift.z)
	_owner = self if _free.length() > 0.5 else null


func _float_on(delta: float) -> void:
	if _player.is_dead:
		_owner = null
		_free = Vector3.ZERO
		return
	if _player.is_on_floor():
		for loop: PlatformLoop in get_tree().get_nodes_in_group(&"platform_loops"):
			if loop != self and loop._find_ride() >= 0:
				return
		if _find_ride() < 0:
			_give_back()
		return
	if _player._is_wallrunning or _player.grapple_mode != PlayerController.GrappleMode.NONE:
		_give_back()
		return
	_player.move_and_collide(_free * delta)


func _give_back() -> void:
	var own := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var whole := own + _free
	var most := maxf(own.length(), minf(whole.length(), _came))
	if whole.length() > 0.1:
		whole = whole.normalized() * most
		_player.velocity.x = whole.x
		_player.velocity.z = whole.z
	_free = Vector3.ZERO
	_owner = null
