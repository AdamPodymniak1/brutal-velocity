@tool
class_name GaleRide
extends Node3D


enum Snag { COMB_LEFT, COMB_RIGHT, LOW, BLOCK, STALK_LEFT, STALK_RIGHT }
enum Car { A, S, G, K, C, H, W, M }

const STEEL: Material = preload("res://materials/rust_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const DARK: Material = preload("res://materials/dark_concrete.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const ICE: Material = preload("res://materials/icicle.tres")
const SNOW: Material = preload("res://materials/snow_cover.tres")
const CRATE: Material = preload("res://materials/frost_boards.tres")
const SHEET: Material = preload("res://materials/rust_corrugated.tres")
const PACE := 17.0
const SPEED_UP := 3.2
const ROPE_Y := 5.6
const FOES_ID := "gale_ride"
const LANES: Array[Vector3] = [
	Vector3(0.0, 0.0, -6.6),
	Vector3(-6.0, 0.3, -8.0),
	Vector3(13.2, 0.8, -9.0),
	Vector3(8.7, -0.6, -8.0),
	Vector3(5.4, -3.2, -20.5),
	Vector3(-9.4, -2.4, -21.0),
	Vector3(-4.2, -3.0, -21.0),
	Vector3(-0.3, 1.2, -22.0),
]
const SIZES: Array[Vector2] = [
	Vector2(5.0, 12.0),
	Vector2(3.8, 8.0),
	Vector2(4.4, 10.0),
	Vector2(3.2, 9.0),
	Vector2(5.6, 18.0),
	Vector2(4.6, 11.0),
	Vector2(3.0, 9.0),
	Vector2(4.8, 26.0),
]
const COMES: Array[Vector3] = [
	Vector3(-9.0, -8.0, 0.0),
	Vector3(5.0, 8.6, -150.0),
	Vector3(8.0, 11.4, 150.0),
	Vector3(12.4, 17.6, 0.0),
	Vector3(14.8, 18.6, -165.0),
	Vector3(23.6, 27.2, 150.0),
	Vector3(28.6, 34.2, 0.0),
	Vector3(31.0, 35.2, 160.0),
]
const WARNS: PackedFloat32Array = [16.8, 17.6, 20.2, 900.0, 34.4, 36.4, 900.0, 49.6]
const DROPS: PackedFloat32Array = [21.8, 22.6, 22.8, 900.0, 39.6, 41.0, 900.0, 55.0]
const PASS_FAR := 120.0
const LIFT := Vector2(40.4, 44.6)
const SHIFT := Vector2(43.0, 49.4)
const SINK := Vector2(45.6, 50.0)
const HIGH := 4.4
const LOW := 4.7
const M_X := 7.6
const START_ROPE := 15.4
const ROPES_IN: PackedFloat32Array = [-9.0, 2.0, 2.0, 3.6, 8.6, 11.0, 17.0, 14.0, 36.0]
const ROPES_OUT: PackedFloat32Array = [21.8, 22.6, 22.8, 23.6, 39.6, 41.0, 41.6, 55.0]
const RODS: Array[int] = [Car.A, Car.S, Car.G, Car.C, Car.H]
const SAVES: PackedFloat32Array = [22.9, 55.3]
const SAVE_ENDS: PackedFloat32Array = [28.0, 57.0]
const D_COMES := Vector2(45.6, 50.8)
const D_TILTS := 64.4
const TILT_D := 0.10
const BRAKE := Vector2(68.6, 73.8)
const D_DROPS := 80.2
const CLEARS := Vector2(56.4, 64.4)
const LANE_D := Vector3(10.6, -8.6, -29.0)
const DRUM := Vector2(4.2, 24.0)
const DRUM_ROPE := 6.5
const MOUTH_Z := -52.5
const FLOOR_Y := -10.0
const GAP_HALF := 43.0
const RINGS: Array[Vector2] = [
	Vector2(58.5, 0.0),
	Vector2(60.9, 90.0),
	Vector2(63.3, 180.0),
	Vector2(65.7, -90.0),
	Vector2(68.1, 0.0),
]
const STEP := 62.0
const PYLONS := 4
const BEAM_Y := 12.6
const SNAGS: Array[Vector3] = [
	Vector3(5.2, Snag.COMB_LEFT, Car.A),
	Vector3(7.8, Snag.LOW, Car.A),
	Vector3(10.8, Snag.BLOCK, Car.A),
	Vector3(13.6, Snag.LOW, Car.A),
	Vector3(13.6, Snag.LOW, Car.S),
	Vector3(16.2, Snag.COMB_RIGHT, Car.A),
	Vector3(18.4, Snag.BLOCK, Car.S),
	Vector3(25.2, Snag.LOW, Car.C),
	Vector3(28.0, Snag.COMB_LEFT, Car.C),
	Vector3(30.6, Snag.BLOCK, Car.C),
	Vector3(33.2, Snag.COMB_RIGHT, Car.C),
	Vector3(41.8, Snag.STALK_LEFT, Car.M),
	Vector3(44.6, Snag.STALK_RIGHT, Car.M),
	Vector3(47.4, Snag.STALK_LEFT, Car.M),
]
const FOES: Array[Array] = [
	[KineticEnemy.EnemyType.STRIKER, Car.G, Vector3(-0.6, 1.0, 2.6), 10.6],
	[KineticEnemy.EnemyType.STRIKER, Car.G, Vector3(-0.6, 1.0, -2.8), 11.0],
	[KineticEnemy.EnemyType.STRIKER, Car.H, Vector3(0.6, 1.0, -3.0), 26.4],
	[KineticEnemy.EnemyType.STRIKER, Car.H, Vector3(0.6, 1.0, 2.8), 26.8],
	[KineticEnemy.EnemyType.HOLLOW_ORB, -1, Vector3(-8.0, 4.0, -46.0), 24.4],
]
const GUNS: Array[Array] = [
	[0, Car.A, Vector3(-0.2, 0.02, -2.4)],
	[2, Car.S, Vector3(0.0, 0.02, 1.6)],
	[1, Car.C, Vector3(-0.2, 0.02, 1.2)],
]
const PASSERS: Array[Vector3] = [
	Vector3(6.0, -14.0, 2.4),
	Vector3(20.6, 18.8, 3.0),
	Vector3(37.6, 15.0, -1.0),
	Vector3(52.4, 20.4, -7.0),
]
const HURT := 42.0
const LOW_BODY := 0.9
const ALARM_RED := Color(1.0, 0.16, 0.06)

@export var behind: float = 190.0

var _player: PlayerController
var _director: LevelElevenDirector
var _switch: BunkerSwitch
var _cars: Array[AnimatableBody3D] = []
var _skins: Array[GripPlate] = []
var _ropes: Array[Node3D] = []
var _alarms: Array[Dictionary] = []
var _pylons: Array[Node3D] = []
var _rods: Array[Array] = []
var _snags: Array[Node3D] = []
var _struck: Array[bool] = []
var _passers: Array[Node3D] = []
var _foes: Array[KineticEnemy] = []
var _seats: Array[Vector3] = []
var _guns: Array[PerkPickup] = []
var _mouth: Node3D
var _floor: StaticBody3D
var _drum: Node3D
var _skin: GripPlate
var _rings: Array[Node3D] = []
var _bitten: Array[bool] = []
var _stage: int = -1
var _rear: Node3D
var _t: float = -1.0
var _gone: float = 0.0
var _past: Array[Node3D] = []
var _past_at: PackedFloat32Array = PackedFloat32Array()
var _fall: PackedFloat32Array = PackedFloat32Array()
var _fall_d: float = 0.0
var _roll: AudioStreamPlayer3D
var _creak_t: float = 0.0
var _said: Dictionary = {}
var _after: Array[Node3D] = []
var _leaves: Array[AnimatableBody3D] = []
var _line_d: Node3D
var _arrived: bool = false
var _ajar: float = 0.0


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for list: Array in [_cars, _skins, _ropes, _alarms, _pylons, _rods, _snags, _rings, _passers, _foes, _guns, _leaves, _seats]:
		list.clear()
	_fall.resize(LANES.size())
	_fall.fill(0.0)
	_rear = Node3D.new()
	add_child(_rear)
	for i in LANES.size():
		_cars.append(_body(LANES[i]))
	_build_start()
	_build_side()
	_build_gun_car(Car.G, 1.0)
	_build_box_car(Car.K, 3.4)
	_build_long_car()
	_build_gun_car(Car.H, -1.0)
	_build_box_car(Car.W, 3.0)
	_build_belly()
	_build_drum()
	_line_d = _build_line()
	for i in LANES.size():
		_build_rope(i)
		_alarms.append(_build_alarm(i))
	for p in PASSERS:
		_build_passer()
	for i in PYLONS:
		_build_pylon()
	for s in SNAGS:
		_build_snag(int(s.y))
	for r in RINGS:
		_build_ring(r.y)
	_build_mouth()
	_struck.resize(SNAGS.size())
	_bitten.resize(RINGS.size())
	if Engine.is_editor_hint():
		_pose()
		return
	process_physics_priority = 15
	add_to_group(&"resettable_set_pieces")
	_roll = KineticAudio.attach_loop_3d(self, "cart_roll", -60.0, 16.0, 90.0)
	_add_guns()
	_add_foes()
	_pose()
	_hide_after.call_deferred()


func _hide_after() -> void:
	_after.assign(get_tree().get_nodes_in_group(&"ride_end"))
	_show_after(false)


func _show_after(on: bool) -> void:
	for n in _after:
		if is_instance_valid(n):
			n.visible = on


func _add_guns() -> void:
	for g: Array in GUNS:
		var gun := PerkPickup.new()
		gun.perk_type = g[0]
		gun.respawn_time = 9999.0
		gun.draw_on_pickup = true
		gun.pickup_scale = 1.15
		gun.position = g[2]
		_cars[g[1]].add_child(gun)
		_guns.append(gun)


func _add_foes() -> void:
	for q: Array in FOES:
		var e := KineticEnemy.new()
		e.enemy_type = q[0]
		e.arena_id = FOES_ID
		e.spawn_on_arena_enter = true
		e.position = q[2] + (LANES[q[1]] if q[1] >= 0 else Vector3.ZERO)
		add_child(e)
		_foes.append(e)
		_seats.append(Vector3.INF)


func _carry_foes() -> void:
	for i in _foes.size():
		var e := _foes[i]
		var car: int = FOES[i][1]
		if not is_instance_valid(e):
			continue
		if not e.is_spawned:
			if e.is_alive and not _said.has("foe%d" % i) and _t > float(FOES[i][3]) and _t < float(FOES[i][3]) + 3.0:
				_said["foe%d" % i] = true
				_seats[i] = Vector3.INF
				if car >= 0:
					e.global_position = _cars[car].to_global(FOES[i][2])
				e.unstow(0.0)
			continue
		if car < 0:
			if _t > DROPS[Car.C] + 3.0 and e.is_alive:
				e.stow()
			continue
		if _fall[car] > 30.0:
			if e.is_alive:
				e.stow()
			elif e._visual_root != null:
				e._visual_root.visible = false
			continue
		if _seats[i] == Vector3.INF:
			if e._settled:
				_seats[i] = _cars[car].to_local(e.global_position)
			else:
				e.global_position = _cars[car].to_global(FOES[i][2])
				continue
		e.global_position = _cars[car].to_global(_seats[i])


func _box(to: Node3D, size: Vector3, at: Vector3, mat: Material, solid: bool = false, turn: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	mi.rotation_degrees = turn
	to.add_child(mi)
	if solid:
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		col.position = at
		col.rotation_degrees = turn
		to.add_child(col)
	return mi


func _body(at: Vector3) -> AnimatableBody3D:
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_to_group(&"no_wallrun")
	body.position = at
	add_child(body)
	return body


func _hang(to: Node3D, z: float, wide: float) -> void:
	for s: float in [-1.0, 1.0]:
		_box(to, Vector3(0.16, ROPE_Y + 0.1, 0.16), Vector3(s * (wide * 0.5 - 0.1), ROPE_Y * 0.5, z), STEEL)
		_box(to, Vector3(0.20, 0.46, 1.5), Vector3(s, ROPE_Y + 0.05, z), STEEL)
		for dz: float in [-0.5, 0.5]:
			var wheel := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 0.24
			disc.bottom_radius = 0.24
			disc.height = 0.16
			disc.radial_segments = 12
			wheel.mesh = disc
			wheel.material_override = MovingPaint.of(STEEL)
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(s, ROPE_Y + 0.28, z + dz)
			to.add_child(wheel)
	_box(to, Vector3(wide, 0.2, 0.24), Vector3(0.0, ROPE_Y - 0.2, z), STEEL)


func _deck(to: Node3D, wide: float, z0: float, z1: float) -> void:
	var long := z0 - z1
	var mid := (z0 + z1) * 0.5
	_box(to, Vector3(wide, 0.3, long), Vector3(0.0, -0.15, mid), PLATE, true)
	_box(to, Vector3(wide - 0.8, 0.34, 0.3), Vector3(0.0, -0.42, mid), STEEL)
	for s: float in [-1.0, 1.0]:
		_box(to, Vector3(0.24, 0.42, long - 0.06), Vector3(s * (wide * 0.5 - 0.1), -0.24, mid), STEEL)
	for z: float in [z0 - 0.06, z1 + 0.06]:
		_box(to, Vector3(wide + 0.07, 0.34, 0.14), Vector3(0.0, -0.15, z), TRIM)


func _boards(to: Node3D, wide: float, z0: float, z1: float, s: float, high: float = 1.0) -> void:
	_box(to, Vector3(0.14, high, z0 - z1), Vector3(s * (wide * 0.5 - 0.07), high * 0.5, (z0 + z1) * 0.5), PLATE, true)
	_box(to, Vector3(0.24, 0.12, z0 - z1 + 0.1), Vector3(s * (wide * 0.5 - 0.07), high + 0.04, (z0 + z1) * 0.5), STEEL)
	_box(to, Vector3(0.26, 0.07, z0 - z1 - 0.2), Vector3(s * (wide * 0.5 - 0.07), high + 0.13, (z0 + z1) * 0.5), SNOW)


func _lamp(to: Node3D, at: Vector3) -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.78, 0.48)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.72, 0.42)
	glow.emission_energy_multiplier = 2.2
	_box(to, Vector3(0.34, 0.22, 0.34), at, glow)
	_box(to, Vector3(0.5, 0.10, 0.5), at + Vector3(0.0, 0.16, 0.0), STEEL)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.74, 0.44)
	light.light_energy = 1.7
	light.omni_range = 12.0
	light.position = at - Vector3(0.0, 0.5, 0.0)
	to.add_child(light)


func _build_start() -> void:
	var car := _cars[Car.A]
	var size := SIZES[Car.A]
	var h := size.y * 0.5
	_deck(car, size.x, h, -h)
	_boards(car, size.x, h - 1.4, -h + 1.0, -1.0, 0.7)
	_boards(car, size.x, h - 1.4, h - 5.0, 1.0)
	for z: float in [h - 1.0, -h + 1.0]:
		_hang(car, z, size.x)
	_lamp(car, Vector3(0.0, ROPE_Y - 0.5, h - 1.0))
	_box(car, Vector3(1.3, 2.1, 0.14), Vector3(1.55, 1.05, h - 1.14), PLATE, true)
	_switch = BunkerSwitch.new()
	_switch.position = Vector3(1.55, 1.35, h - 1.22)
	_switch.rotation.y = PI
	_switch.reach = Vector3(5.0, 4.6, 4.0)
	_switch.reach_at = Vector3(1.0, -0.2, 1.4)
	_switch.rise = 0.4
	_switch.keeps = false
	car.add_child(_switch)
	_switch.pushed.connect(_depart)
	_crate(car, Vector3(1.75, 0.0, 0.2), Vector3(1.2, 1.9, 1.5))
	_crate(car, Vector3(1.75, 0.0, -4.6), Vector3(1.2, 1.9, 1.3))
	_fire(car, Vector3(-1.7, 0.0, 2.4))


func _build_side() -> void:
	var car := _cars[Car.S]
	var size := SIZES[Car.S]
	_deck(car, size.x, size.y * 0.5, -size.y * 0.5)
	_boards(car, size.x, size.y * 0.5 - 0.3, -size.y * 0.5 + 0.3, -1.0, 0.8)
	_hang(car, 0.0, size.x)
	_lamp(car, Vector3(0.0, ROPE_Y - 0.5, 0.0))
	_crate(car, Vector3(1.25, 0.0, -2.7), Vector3(1.1, 1.8, 1.4))


func _build_gun_car(id: int, side: float) -> void:
	var car := _cars[id]
	var size := SIZES[id]
	var h := size.y * 0.5
	_deck(car, size.x, h, -h)
	_boards(car, size.x, h - 0.2, -h + 0.2, side, 1.0)
	for z: float in [h - 1.0, -h + 1.0]:
		_hang(car, z, size.x)
	_lamp(car, Vector3(0.0, ROPE_Y - 0.5, 0.0))
	for z: float in [h - 2.2, 0.0, -h + 2.2]:
		for k in 3:
			_box(car, Vector3(0.5, 0.24, 1.7 - 0.2 * k), Vector3(-side * (size.x * 0.5 - 0.34), 0.13 + 0.24 * k, z), DARK, k == 1)
	_box(car, Vector3(0.9, 2.6, 2.4), Vector3(side * 1.0, 1.3, -h + 1.9), SHEET, true)


func _build_box_car(id: int, high: float) -> void:
	var car := _cars[id]
	var size := SIZES[id]
	var h := size.y * 0.5
	_box(car, Vector3(size.x, high, size.y), Vector3(0.0, high * 0.5, 0.0), SHEET, true)
	for z: float in [h + 0.02, 0.0, -h - 0.02]:
		_box(car, Vector3(size.x + 0.1, 0.24, 0.24), Vector3(0.0, high, z), STEEL)
		for s: float in [-1.0, 1.0]:
			_box(car, Vector3(0.22, high + 0.1, 0.26), Vector3(s * size.x * 0.5, high * 0.5, z), STEEL)
	for s: float in [-1.0, 1.0]:
		_box(car, Vector3(0.06, 0.5, size.y - 0.4), Vector3(s * (size.x * 0.5 + 0.01), high * 0.55, 0.0), TRIM)
	_box(car, Vector3(size.x - 0.1, 0.14, size.y - 0.1), Vector3(0.0, high + 0.06, 0.0), SNOW)
	for z: float in [h - 1.0, -h + 1.0]:
		for s: float in [-1.0, 1.0]:
			_box(car, Vector3(0.16, ROPE_Y - high + 0.1, 0.16), Vector3(s * (size.x * 0.5 - 0.2), (ROPE_Y + high) * 0.5, z), STEEL)
		_box(car, Vector3(size.x, 0.2, 0.24), Vector3(0.0, ROPE_Y - 0.2, z), STEEL)


func _build_long_car() -> void:
	var car := _cars[Car.C]
	var size := SIZES[Car.C]
	var h := size.y * 0.5
	_deck(car, size.x, h, -h)
	_boards(car, size.x, h - 4.0, -h + 0.6, 1.0)
	_boards(car, size.x, h - 3.0, h - 6.4, -1.0, 0.6)
	for z: float in [h - 1.2, -h + 1.4]:
		_hang(car, z, size.x)
		_lamp(car, Vector3(0.0, ROPE_Y - 0.5, z))
	_crate(car, Vector3(-1.9, 0.0, 3.6), Vector3(1.5, 2.2, 1.8))
	_crate(car, Vector3(-1.9, 0.0, -3.4), Vector3(1.5, 2.2, 1.8))
	_fire(car, Vector3(1.8, 0.0, 0.2))


func _build_belly() -> void:
	var car := _cars[Car.M]
	var size := SIZES[Car.M]
	var h := size.y * 0.5
	var skin := GripPlate.new()
	skin.left = PackedVector3Array([Vector3(size.x * 0.5, 0.0, h), Vector3(size.x * 0.5, 0.0, -h)])
	skin.right = PackedVector3Array([Vector3(-size.x * 0.5, 0.0, h), Vector3(-size.x * 0.5, 0.0, -h)])
	skin.guarded = false
	skin.turning = true
	car.add_child(skin)
	_skins.append(skin)
	_box(car, Vector3(size.x - 0.1, 0.4, size.y - 0.1), Vector3(0.0, 0.32, 0.0), DARK, true)
	for s: float in [-1.0, 1.0]:
		_box(car, Vector3(0.24, 1.3, size.y), Vector3(s * (size.x * 0.5 - 0.1), 1.1, 0.0), STEEL)
		_box(car, Vector3(0.2, 0.2, size.y), Vector3(s * (size.x * 0.5 - 0.1), 3.1, 0.0), STEEL)
		for k in 9:
			_box(car, Vector3(0.16, 1.6, 0.16), Vector3(s * (size.x * 0.5 - 0.1), 2.3, h - 0.3 - k * (size.y - 0.6) / 8.0), STEEL)
	for k in 5:
		_box(car, Vector3(size.x, 0.18, 0.2), Vector3(0.0, 3.1, h - 0.3 - k * (size.y - 0.6) / 4.0), STEEL)
	_box(car, Vector3(size.x - 0.5, 1.1, 5.0), Vector3(0.0, 1.1, 5.0), SHEET)
	_box(car, Vector3(size.x - 0.5, 1.6, 4.0), Vector3(0.0, 1.3, -5.0), CRATE)
	_box(car, Vector3(size.x - 0.6, 0.12, 4.9), Vector3(0.0, 1.7, 5.0), SNOW)
	for z: float in [h - 1.2, -h + 1.2]:
		for s: float in [-1.0, 1.0]:
			_box(car, Vector3(0.16, ROPE_Y - 2.9, 0.16), Vector3(s * (size.x * 0.5 - 0.2), (ROPE_Y + 3.1) * 0.5, z), STEEL)
		_box(car, Vector3(size.x, 0.2, 0.24), Vector3(0.0, ROPE_Y - 0.2, z), STEEL)
	for z: float in [h - 0.1, -h + 0.1]:
		_box(car, Vector3(size.x + 0.2, 0.3, 0.2), Vector3(0.0, 0.3, z), TRIM)
	for z: float in [7.0, -1.0, -8.0]:
		var s := 1.0 if z == -1.0 else -1.0
		var fire := CokeBrazier.new()
		fire.position = Vector3(s * 3.1, -1.5, z)
		car.add_child(fire)
		_box(car, Vector3(1.0, 0.12, 0.16), Vector3(s * 2.8, 0.62, z), STEEL)
		for dx: float in [-0.48, 0.48]:
			_box(car, Vector3(0.06, 2.1, 0.06), Vector3(s * 3.1 + dx, -0.4, z), STEEL)
		_box(car, Vector3(1.1, 0.08, 1.1), Vector3(s * 3.1, -1.52, z), STEEL)
	for z: float in [6.0, -6.0]:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.74, 0.44)
		light.light_energy = 1.5
		light.omni_range = 12.0
		light.position = Vector3(0.0, -3.0, z)
		car.add_child(light)


func _crate(to: Node3D, at: Vector3, size: Vector3) -> void:
	_box(to, size, at + Vector3(0.0, size.y * 0.5, 0.0), CRATE, true)
	for y: float in [0.12, size.y - 0.12]:
		_box(to, Vector3(size.x + 0.08, 0.16, size.z + 0.08), at + Vector3(0.0, y, 0.0), STEEL)
	_box(to, Vector3(size.x - 0.06, 0.08, size.z - 0.06), at + Vector3(0.0, size.y + 0.03, 0.0), SNOW)


func _fire(to: Node3D, at: Vector3) -> void:
	var fire := CokeBrazier.new()
	fire.position = at
	to.add_child(fire)


func _build_rope(i: int) -> void:
	_ropes.append(_build_line())
	if i == Car.A:
		for s: float in [-1.0, 1.0]:
			_box(_rear, Vector3(0.09, 0.09, 185.0), Vector3(s, ROPE_Y, 15.4 + 92.5), STEEL)


func _build_line() -> Node3D:
	var line := Node3D.new()
	add_child(line)
	for s: float in [-1.0, 1.0]:
		_box(line, Vector3(0.09, 0.09, 700.0), Vector3(s, 0.0, -350.0), STEEL)
	return line


func _build_alarm(i: int) -> Dictionary:
	var car := _cars[i]
	var h := SIZES[i].y * 0.5
	var lamps: Array[OmniLight3D] = []
	var hoods: Array[StandardMaterial3D] = []
	var frays: Array[Node3D] = []
	if DROPS[i] > 800.0:
		return {"lamps": lamps, "hoods": hoods, "frays": frays, "bell": 0.0, "spark": 0.0}
	for z: float in [h - 1.0, -h + 1.0]:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.20, 0.03, 0.02)
		mat.emission_enabled = true
		mat.emission = ALARM_RED
		mat.emission_energy_multiplier = 0.0
		hoods.append(mat)
		var low := i == Car.M
		var y := -0.34 if low else ROPE_Y - 1.0
		for s: float in [-1.0, 1.0]:
			_box(car, Vector3(0.34, 0.5, 0.34), Vector3(s * (SIZES[i].x * 0.5 - 0.1), y, z), mat)
			_box(car, Vector3(0.44, 0.10, 0.44), Vector3(s * (SIZES[i].x * 0.5 - 0.1), y + 0.28, z), STEEL)
		var lamp := OmniLight3D.new()
		lamp.light_color = ALARM_RED
		lamp.light_energy = 0.0
		lamp.omni_range = 15.0
		lamp.position = Vector3(0.0, -1.6 if low else 3.0, z)
		car.add_child(lamp)
		lamps.append(lamp)
		var fray := Node3D.new()
		fray.position = Vector3(0.0, ROPE_Y, z)
		fray.visible = false
		car.add_child(fray)
		frays.append(fray)
		for k in 12:
			var s := -1.0 if k % 2 == 0 else 1.0
			_box(fray, Vector3(0.035, 0.9 + 0.3 * (k % 3), 0.035), Vector3(s + 0.12 * (k % 4 - 1.5), 0.3, 0.2 * (k % 5 - 2.0)), STEEL, false, Vector3(34.0 * (k % 5 - 2.0), 0.0, 26.0 * (k % 4 - 1.5)))
	return {"lamps": lamps, "hoods": hoods, "frays": frays, "bell": 0.0, "spark": 0.0}


func _build_passer() -> void:
	var p := Node3D.new()
	add_child(p)
	_passers.append(p)
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color(0.9, 0.66, 0.36)
	pane.emission_enabled = true
	pane.emission = Color(1.0, 0.68, 0.36)
	pane.emission_energy_multiplier = 1.3
	_box(p, Vector3(3.0, 2.8, 6.0), Vector3(0.0, 1.4, 0.0), SHEET)
	_box(p, Vector3(3.2, 0.24, 6.2), Vector3(0.0, 2.9, 0.0), STEEL)
	_box(p, Vector3(3.1, 0.12, 6.1), Vector3(0.0, 3.06, 0.0), SNOW)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.8, 0.0, 1.8]:
			_box(p, Vector3(0.08, 0.9, 1.1), Vector3(s * 1.5, 1.7, z), pane)
		_box(p, Vector3(0.14, 2.8, 0.14), Vector3(s, 4.3, 0.0), STEEL)
		_box(p, Vector3(0.09, 0.09, 260.0), Vector3(s, ROPE_Y, 0.0), STEEL)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.74, 0.44)
	light.light_energy = 1.8
	light.omni_range = 14.0
	light.position = Vector3(0.0, 1.6, 4.2)
	p.add_child(light)


func _build_pylon() -> void:
	var p := Node3D.new()
	add_child(p)
	_pylons.append(p)
	for x: float in [-18.0, 24.0]:
		for dx: float in [-0.7, 0.7]:
			for dz: float in [-0.7, 0.7]:
				_box(p, Vector3(0.24, 116.0, 0.24), Vector3(x + dx, BEAM_Y - 57.4, dz), STEEL)
		for k in 15:
			var y := BEAM_Y - k * 4.4
			_box(p, Vector3(1.6, 0.14, 1.6), Vector3(x, y, 0.0), STEEL)
			_box(p, Vector3(0.12, 4.7, 0.12), Vector3(x, y - 2.2, 0.7), STEEL, false, Vector3(0.0, 0.0, 18.0 if k % 2 == 0 else -18.0))
	_box(p, Vector3(43.6, 0.9, 1.1), Vector3(3.0, BEAM_Y, 0.0), STEEL)
	_box(p, Vector3(43.8, 0.2, 1.2), Vector3(3.0, BEAM_Y + 0.54, 0.0), SNOW)
	_box(p, Vector3(12.6, 0.4, 0.6), Vector3(18.0, LANE_D.y + DRUM_ROPE + 0.3, 0.0), STEEL)
	_box(p, Vector3(2.5, 0.3, 0.7), Vector3(LANE_D.x, LANE_D.y + DRUM_ROPE - 0.2, 0.0), TRIM)
	var rods: Array[Node3D] = []
	for i: int in [Car.A, Car.S, Car.G, Car.C, Car.H]:
		var rod := Node3D.new()
		p.add_child(rod)
		rods.append(rod)
		var y := LANES[i].y + ROPE_Y
		_box(rod, Vector3(2.5, 0.3, 0.7), Vector3(LANES[i].x, y - 0.24, 0.0), TRIM)
		for s: float in [-1.0, 1.0]:
			_box(rod, Vector3(0.2, BEAM_Y - y, 0.2), Vector3(LANES[i].x + s * 1.3, (BEAM_Y + y) * 0.5, 0.0), STEEL)
	var arm := Node3D.new()
	p.add_child(arm)
	rods.append(arm)
	_box(arm, Vector3(2.5, 0.05, 0.7), Vector3(0.0, -0.02, 0.0), TRIM)
	for s: float in [-1.0, 1.0]:
		_box(arm, Vector3(0.2, 1.0, 0.2), Vector3(s * 1.3, 0.5, 0.0), STEEL)
	_rods.append(rods)
	for i in 18:
		var cone := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.11
		mesh.bottom_radius = 0.01
		mesh.height = 0.7 + 0.9 * fmod(i * 0.37, 1.0)
		mesh.radial_segments = 5
		cone.mesh = mesh
		cone.material_override = ICE
		cone.position = Vector3(-15.0 + i * 2.1, BEAM_Y - 0.5 - mesh.height * 0.5, 0.4)
		p.add_child(cone)


func _round(to: Node3D, radius: float, long: float, at: Vector3, mat: Material, sides: int = 20) -> void:
	var mi := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = radius
	tube.bottom_radius = radius
	tube.height = long
	tube.radial_segments = sides
	mi.mesh = tube
	mi.material_override = MovingPaint.of(mat)
	mi.rotation.x = PI * 0.5
	mi.position = at
	to.add_child(mi)


func _build_drum() -> void:
	_drum = Node3D.new()
	_drum.position = LANE_D
	add_child(_drum)
	var half := DRUM.y * 0.5
	_skin = GripPlate.new()
	var low := PackedVector3Array()
	var high := PackedVector3Array()
	for i in 49:
		var a := TAU * float(i) / 48.0
		var at := Vector3(sin(a), cos(a), 0.0) * DRUM.x
		low.append(at + Vector3(0.0, 0.0, -half))
		high.append(at + Vector3(0.0, 0.0, half))
	_skin.left = low
	_skin.right = high
	_skin.guarded = false
	_skin.turning = true
	_drum.add_child(_skin)
	_round(_drum, DRUM.x - 0.5, DRUM.y - 0.6, Vector3.ZERO, DARK)
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(0.9, 0.34, 0.12)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.36, 0.10)
	ember.emission_energy_multiplier = 1.5
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		for z: float in [-7.0, 0.0, 7.0]:
			_box(_drum, Vector3(0.5, 0.12, 4.0), Vector3(sin(a), cos(a), 0.0) * (DRUM.x - 0.47) + Vector3(0.0, 0.0, z), ember, false, Vector3(0.0, 0.0, -rad_to_deg(a)))
	for s: float in [-1.0, 1.0]:
		_round(_drum, DRUM.x - 0.02, 0.4, Vector3(0.0, 0.0, s * (half - 0.12)), STEEL)
		_round(_drum, 0.5, 1.6, Vector3(0.0, 0.0, s * (half + 0.5)), STEEL, 10)
		var z := s * (half + 0.9)
		_box(_drum, Vector3(DRUM.x * 2.0 + 1.5, 0.5, 0.34), Vector3(0.0, 0.0, z), STEEL)
		for x: float in [-1.0, 1.0]:
			_box(_drum, Vector3(0.24, DRUM_ROPE, 0.24), Vector3(x * (DRUM.x + 0.6), DRUM_ROPE * 0.5, z), STEEL)
			_box(_drum, Vector3(0.20, 0.5, 1.6), Vector3(x, DRUM_ROPE - 0.1, z), TRIM)
		_box(_drum, Vector3(DRUM.x * 2.0 + 1.6, 0.34, 0.34), Vector3(0.0, DRUM_ROPE - 0.3, z), STEEL)
		_lamp(_drum, Vector3(0.0, DRUM_ROPE - 0.8, z))


func _build_ring(gap: float) -> void:
	var p := Node3D.new()
	add_child(p)
	_rings.append(p)
	for k in 24:
		var a := TAU * (k + 0.5) / 24.0
		_box(p, Vector3(2.0, 0.42, 0.42), Vector3(sin(a), cos(a), 0.0) * 7.5, STEEL, false, Vector3(0.0, 0.0, -rad_to_deg(a)))
	for k in 40:
		var deg := 360.0 * k / 40.0
		if absf(wrapf(deg - gap, -180.0, 180.0)) < GAP_HALF + 4.0:
			continue
		var out := Vector3(sin(deg_to_rad(deg)), cos(deg_to_rad(deg)), 0.0)
		var cone := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.36
		mesh.bottom_radius = 0.05
		mesh.height = 2.7
		mesh.radial_segments = 6
		cone.mesh = mesh
		cone.material_override = ICE
		cone.position = out * 5.95
		cone.rotation.z = -deg_to_rad(deg)
		p.add_child(cone)
	for s: float in [-1.0, 1.0]:
		var deg := gap + s * (GAP_HALF + 1.0)
		var out := Vector3(sin(deg_to_rad(deg)), cos(deg_to_rad(deg)), 0.0)
		_box(p, Vector3(0.34, 2.8, 0.5), out * 5.95, TRIM, false, Vector3(0.0, 0.0, -deg))
		var side := s * 7.7
		for z: float in [-0.5, 0.5]:
			_box(p, Vector3(0.24, 110.0, 0.24), Vector3(side, -55.0, z), STEEL)
		for k in 9:
			_box(p, Vector3(0.14, 0.14, 1.2), Vector3(side, -2.0 - k * 4.4, 0.0), STEEL)
	_box(p, Vector3(4.0, 0.2, 0.9), Vector3(0.0, 7.8, 0.0), SNOW)


func _build_gantry(to: Node3D, y: float) -> void:
	_box(to, Vector3(41.0, 0.6, 0.6), Vector3(3.0, y, 0.0), STEEL)
	_box(to, Vector3(41.0, 0.12, 0.7), Vector3(3.0, y + 0.36, 0.0), SNOW)
	for x: float in [-17.4, 23.4]:
		_box(to, Vector3(0.5, 90.0, 0.5), Vector3(x, y - 44.8, 0.0), STEEL)


func _build_snag(kind: int) -> void:
	var p := Node3D.new()
	add_child(p)
	_snags.append(p)
	var top := BEAM_Y - 0.3
	match kind:
		Snag.COMB_LEFT, Snag.COMB_RIGHT:
			var s := -1.0 if kind == Snag.COMB_LEFT else 1.0
			_build_gantry(p, BEAM_Y)
			_box(p, Vector3(5.6, 0.5, 0.5), Vector3(0.0, 4.7, 0.0), TRIM)
			for x: float in [-2.6, 2.6]:
				_box(p, Vector3(0.2, top - 4.7, 0.2), Vector3(x, (top + 4.7) * 0.5, 0.0), STEEL)
			for i in 6:
				_spike(p, Vector3(s * (0.15 + i * 0.44), 2.5, 0.0), 4.0, 0.30)
		Snag.LOW:
			_build_gantry(p, BEAM_Y)
			_box(p, Vector3(6.4, 0.9, 0.7), Vector3(0.0, 2.0, 0.0), TRIM)
			_box(p, Vector3(6.4, 0.14, 0.8), Vector3(0.0, 2.5, 0.0), SNOW)
			for s: float in [-1.0, 1.0]:
				_box(p, Vector3(0.24, top - 2.4, 0.24), Vector3(s * 3.0, (top + 2.4) * 0.5, 0.0), STEEL)
		Snag.BLOCK:
			_build_gantry(p, BEAM_Y)
			_box(p, Vector3(5.6, 1.0, 1.2), Vector3(0.0, 0.6, 0.0), ICE)
			_box(p, Vector3(5.4, 0.16, 1.1), Vector3(0.0, 1.14, 0.0), SNOW)
			for s: float in [-1.0, 1.0]:
				_box(p, Vector3(0.10, top - 1.0, 0.10), Vector3(s * 2.9, (top + 1.0) * 0.5, 0.0), STEEL)
		Snag.STALK_LEFT, Snag.STALK_RIGHT:
			var s := -1.0 if kind == Snag.STALK_LEFT else 1.0
			_build_gantry(p, -3.4)
			_box(p, Vector3(2.7, 0.4, 0.8), Vector3(s * 1.3, -2.9, 0.0), TRIM)
			for i in 5:
				_spike(p, Vector3(s * (0.2 + i * 0.52), -1.55, 0.0), 2.6, 0.28, true)


func _spike(to: Node3D, at: Vector3, high: float, wide: float, up: bool = false) -> void:
	var cone := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.03 if up else wide
	mesh.bottom_radius = wide if up else 0.03
	mesh.height = high
	mesh.radial_segments = 6
	cone.mesh = mesh
	cone.material_override = ICE
	cone.position = at
	to.add_child(cone)


func _build_mouth() -> void:
	_mouth = Node3D.new()
	add_child(_mouth)
	_box(_mouth, Vector3(120.0, 260.0, 60.0), Vector3(-72.0, -20.0, -30.0), DARK)
	_box(_mouth, Vector3(120.0, 260.0, 60.0), Vector3(82.0, -20.0, -30.0), DARK)
	_box(_mouth, Vector3(34.1, 120.0, 60.0), Vector3(5.0, 62.5, -30.0), DARK)
	_box(_mouth, Vector3(34.1, 130.0, 60.0), Vector3(5.0, FLOOR_Y - 65.6, -30.0), DARK)
	_box(_mouth, Vector3(35.0, 1.0, 1.0), Vector3(5.0, 2.9, 0.4), TRIM)
	_floor = StaticBody3D.new()
	_floor.collision_mask = 0
	_mouth.add_child(_floor)
	_box(_floor, Vector3(34.0, 0.6, 26.0), Vector3(5.0, FLOOR_Y - 0.3, -10.4), PLATE, true)
	_box(_floor, Vector3(34.0, 0.5, 0.3), Vector3(5.0, FLOOR_Y - 0.28, 2.66), TRIM)
	_box(_floor, Vector3(20.7, 13.0, 1.0), Vector3(-1.65, FLOOR_Y + 6.4, -22.6), DARK, true)
	_box(_floor, Vector3(9.5, 13.0, 1.0), Vector3(17.25, FLOOR_Y + 6.4, -22.6), DARK, true)
	_box(_floor, Vector3(3.9, 8.7, 0.98), Vector3(10.6, FLOOR_Y + 8.55, -22.6), DARK, true)
	for s: float in [-1.0, 1.0]:
		_box(_floor, Vector3(0.6, 13.0, 23.0), Vector3(5.0 + s * 16.8, FLOOR_Y + 6.4, -11.4), DARK, true)
		_box(_floor, Vector3(0.4, 4.6, 0.5), Vector3(10.6 + s * 2.1, FLOOR_Y + 2.3, -22.0), STEEL)
		_lamp(_floor, Vector3(10.6 + s * 4.4, FLOOR_Y + 4.0, -21.6))
		_lamp(_mouth, Vector3(5.0 + s * 15.0, FLOOR_Y + 5.0, 0.8))
		var leaf := _body(Vector3.ZERO)
		leaf.reparent(_mouth, false)
		leaf.position = Vector3(10.6 + s * 1.95, FLOOR_Y, -23.0)
		_box(leaf, Vector3(1.9, 4.16, 0.2), Vector3(-s * 0.97, 2.1, 0.0), PLATE, true)
		_box(leaf, Vector3(1.6, 0.16, 0.26), Vector3(-s * 0.97, 1.2, 0.0), STEEL)
		_box(leaf, Vector3(0.16, 0.9, 0.34), Vector3(-s * 1.66, 1.5, 0.0), STEEL)
		_leaves.append(leaf)
	_box(_floor, Vector3(4.7, 0.4, 0.5), Vector3(10.6, FLOOR_Y + 4.5, -22.0), STEEL)
	for x: float in [-4.0, 5.0, 14.0]:
		for z: float in [-5.0, -14.0]:
			_box(_floor, Vector3(0.10, 4.6, 0.10), Vector3(x, FLOOR_Y + 10.2, z), STEEL)
			_lamp(_floor, Vector3(x, FLOOR_Y + 7.7, z))
	for x: float in [-7.0, 1.0, 16.5]:
		_box(_floor, Vector3(3.2, 0.46, 0.7), Vector3(x, FLOOR_Y + 0.5, -21.4), PLATE, true)
		for s: float in [-1.0, 1.0]:
			_box(_floor, Vector3(0.14, 0.32, 0.6), Vector3(x + s * 1.3, FLOOR_Y + 0.15, -21.4), STEEL)
	var plate := WallSign.make_plate(Vector2(6.4, 1.1), Color(0.78, 0.74, 0.62), Color(0.42, 0.08, 0.06), 11.0)
	plate.position = Vector3(10.6, FLOOR_Y + 6.0, -21.96)
	_floor.add_child(plate)
	_floor.add_child(WallSign.make_text("DOLNA STACJA", Vector2(5.6, 0.72), Vector3(10.6, FLOOR_Y + 6.0, -21.88), Color(0.42, 0.08, 0.06)))
	for k in 6:
		_box(_mouth, Vector3(273.0, 1.4, 1.2), Vector3(5.0, 20.0 + k * 17.0, 0.2), STEEL)


func _get_pace(t: float) -> float:
	return PACE * smoothstep(0.4, SPEED_UP, t) * (1.0 - smoothstep(BRAKE.x, BRAKE.y, t))


func _get_gone(t: float) -> float:
	var gone := 0.0
	var at := 0.0
	while at < t:
		gone += _get_pace(at) / 60.0
		at += 1.0 / 60.0
	return gone


func _get_way_left(t: float) -> float:
	var long := BRAKE.y - BRAKE.x
	var f := clampf((t - BRAKE.x) / long, 0.0, 1.0)
	return PACE * (maxf(0.0, BRAKE.x - t) + long * (0.5 - f + f * f * f - 0.5 * f * f * f * f))


func get_time() -> float:
	return _t


func _depart() -> void:
	if _t >= 0.0 or _player == null or _player.is_dead or (_director != null and _director._finish_active):
		return
	_t = 0.0
	_gone = 0.0
	_gather_past()
	KineticAudio.play_world_3d("blast_door_unlatch", global_position, -10.0, 0.85, 0.02, 14.0, 80.0, KineticAudio.BUS_WORLD)
	_scream("struct_screech_03", _cars[0], -18.0, 0.7)


func _gather_past() -> void:
	_past.clear()
	_past_at.clear()
	var root := get_parent()
	for n in root.get_children():
		var it := n as Node3D
		if it == null or it == self or it is WaveArena or it is KineticEnemy or it.is_in_group(&"ride_end"):
			continue
		if it is Estate or absf(it.position.z - position.z) < behind:
			_past.append(it)
			_past_at.append(it.position.z)


func _restore_past() -> void:
	for i in _past.size():
		if is_instance_valid(_past[i]):
			_past[i].position.z = _past_at[i]
			_past[i].visible = true
	_past.clear()
	_past_at.clear()


func _get_spot(stage: int) -> Vector3:
	if stage == 0:
		return to_global(LANES[Car.C] + Vector3(0.2, 0.1, 5.8))
	return to_global(LANE_D + Vector3(0.0, DRUM.x + 0.1, 3.0))


func _save(stage: int) -> void:
	_stage = stage
	_player.active_respawn = Transform3D(Basis.IDENTITY, _get_spot(stage))
	_player._save_loadout()
	_player._trigger_kinetic_feedback("CHECKPOINT", 0.0, 0.45)


func _get_saved_stage() -> int:
	if _player == null:
		return -1
	var at := _player.active_respawn.origin
	for i in _stage + 1:
		if at.distance_to(_get_spot(i)) < 3.0:
			return i
	if _arrived and to_local(at).z < MOUTH_Z - 23.0:
		return SAVES.size()
	return -1


func reset_set_piece() -> void:
	_struck.fill(false)
	_bitten.fill(false)
	_said.clear()
	var back := _get_saved_stage()
	if back == SAVES.size():
		return
	if _director != null:
		_director.clearing = 0.0
	_arrived = false
	_ajar = 0.0
	_show_after(false)
	if back >= 0:
		_t = SAVES[back]
		_gone = _get_gone(_t)
		_stage = back
		for i in _fall.size():
			_fall[i] = 400.0 if _t >= DROPS[i] else 0.0
			if _t >= WARNS[i]:
				_said["warn%d" % i] = true
			if _t >= DROPS[i]:
				_said["drop%d" % i] = true
		for i in PASSERS.size():
			if _t > PASSERS[i].x - 2.0:
				_said["pass%d" % i] = true
		for i in FOES.size():
			if _t > float(FOES[i][3]):
				_said["foe%d" % i] = true
	else:
		_restore_past()
		_t = -1.0
		_gone = 0.0
		_stage = -1
		_fall.fill(0.0)
		_switch.reset_set_piece()
	_fall_d = 0.0
	for e in _foes:
		if is_instance_valid(e):
			e.reset_enemy()
	_seats.fill(Vector3.INF)
	for gun in _guns:
		gun.reset_pickup(true)
		gun.visible = true
	for i in _cars.size():
		_cars[i].collision_layer = 1 if _fall[i] < 1.0 else 0
	_skins[0].collision_layer = 1 if _fall[Car.M] < 1.0 else 0
	_skin.collision_layer = 1
	_pose()


func _scream(key: String, from: Node3D, vol: float, pitch: float) -> void:
	KineticAudio.play_world_3d(key, from.global_position + Vector3(0.0, 4.0, 0.0), vol, pitch, 0.04, 22.0, 140.0, KineticAudio.BUS_WORLD)


func _once(key: String) -> bool:
	if _said.has(key):
		return false
	_said[key] = true
	return true


func _ease_in(t: float, span: Vector2) -> float:
	var f := clampf((t - span.x) / (span.y - span.x), 0.0, 1.0)
	return pow(1.0 - f, 1.8)


func _get_base(i: int, t: float) -> Vector3:
	var at := LANES[i]
	var span := COMES[i]
	if span.z != 0.0:
		at.z += span.z * _ease_in(t, Vector2(span.x, span.y))
	elif i != Car.A:
		if t < span.x:
			at.z -= PASS_FAR * pow(clampf((span.x - t) / 3.4, 0.0, 1.0), 1.8)
		elif t > span.y:
			at.z += PASS_FAR * pow((t - span.y) / 3.4, 1.8)
		at.z += lerpf(-1.6, 1.6, clampf((t - span.x) / (span.y - span.x), 0.0, 1.0))
	if i == Car.M:
		at.y += HIGH * smoothstep(LIFT.x, LIFT.y, t) - LOW * smoothstep(SINK.x, SINK.y, t)
		at.x = lerpf(at.x, M_X, smoothstep(SHIFT.x, SHIFT.y, t))
	return at


func _is_here(i: int, t: float) -> bool:
	if i == Car.A:
		return true
	var span := COMES[i]
	return t > span.x - (1.0 if span.z != 0.0 else 3.4) and (span.z != 0.0 or t < span.y + 5.0)


func _get_worry(i: int, t: float) -> float:
	return clampf((t - WARNS[i]) / (DROPS[i] - WARNS[i]), 0.0, 1.0)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"world_drift", Vector3.ZERO)


func _pose() -> void:
	var t := maxf(_t, 0.0)
	if not Engine.is_editor_hint():
		RenderingServer.global_shader_parameter_set(&"world_drift", Vector3(0.0, 0.0, _gone))
	for i in _cars.size():
		var base := _get_base(i, t)
		var car := _cars[i]
		var side := 1.0 if i % 2 == 0 else -1.0
		var u := _get_worry(i, t) * 4.0
		var jolt := (floorf(u) + smoothstep(0.0, 0.22, fposmod(u, 1.0))) * 0.25
		var shiver := sin(t * 31.0 + i) * 0.006 * signf(u)
		var swing := Vector3(sin(t * 0.9 + i) * 0.006, 0.0, sin(t * 0.62 + i * 1.7) * 0.012) * smoothstep(0.0, 4.0, t)
		var slip := Vector3(0.0, -0.30 * jolt - _fall[i], 0.0)
		var lean := Vector3(-0.045 * jolt, 0.0, side * 0.085 * jolt + shiver)
		if i == Car.M:
			slip = Vector3(-minf(_fall[i] * 1.5, 30.0), -_fall[i], 0.0)
			lean = Vector3(0.0, 0.0, 0.012 * jolt + shiver * 0.5 - minf(_fall[i] * 0.10, 1.2))
		else:
			lean += Vector3(-0.03, 0.0, side * 0.02) * minf(_fall[i], 30.0)
		var was_up := car.visible
		car.position = base + slip
		car.rotation = swing + lean
		car.visible = _is_here(i, t) and _fall[i] < 300.0
		if was_up != car.visible and _fall[i] < 1.0:
			car.collision_layer = 1 if car.visible else 0
			if i == Car.M:
				_skins[0].collision_layer = car.collision_layer
		_pose_rope(i, t, base)
	_drum.position = LANE_D + Vector3(0.0, -_fall_d, -190.0 * _ease_in(t, D_COMES))
	var nose := 0.0
	if t > D_TILTS:
		nose = TILT_D * (1.0 - exp(-(t - D_TILTS) * 3.0) * cos((t - D_TILTS) * 6.5))
	_drum.rotation = Vector3(-nose - 0.03 * minf(_fall_d, 30.0), 0.0, sin(t * 1.1) * 0.02)
	_drum.visible = t > D_COMES.x - 1.0 and _fall_d < 300.0
	_line_d.position = Vector3(LANE_D.x, LANE_D.y + DRUM_ROPE, minf(200.0, PACE * (t - ROPES_IN[LANES.size()]) - 120.0))
	_line_d.visible = _line_d.position.z > -119.0
	_pose_pylons(t)
	_pose_snags(t)
	for i in _passers.size():
		var z := (t - PASSERS[i].x) * PACE * 2.0
		_passers[i].position = Vector3(PASSERS[i].y, PASSERS[i].z, z)
		_passers[i].visible = _t >= 0.0 and z > -210.0 and z < 150.0
	_rear.visible = _gone > 24.0 and _fall[Car.A] < 1.0
	_mouth.visible = t > CLEARS.x - 2.0
	_mouth.position = Vector3(0.0, 0.0, MOUTH_Z - _get_way_left(t))
	var open := smoothstep(0.0, 1.0, _ajar) * 1.72
	_leaves[0].rotation.y = open
	_leaves[1].rotation.y = -open
	var firm := 1 if t > BRAKE.y - 1.2 else 0
	_floor.collision_layer = firm
	for leaf in _leaves:
		leaf.collision_layer = firm


func _pose_rope(i: int, t: float, base: Vector3) -> void:
	var rope := _ropes[i]
	var near := START_ROPE if i == Car.A else minf(200.0, PACE * (t - ROPES_IN[i]) - 120.0)
	var gone := maxf(0.0, t - ROPES_OUT[i])
	rope.position = Vector3(base.x, base.y + ROPE_Y - 13.0 * gone * gone, near)
	rope.visible = near > -119.0 and gone < 4.0


func _pose_pylons(t: float) -> void:
	for i in _pylons.size():
		var z := fposmod(_gone - 30.0 - STEP * i, STEP * PYLONS) - STEP * PYLONS + 62.0
		var p := _pylons[i]
		p.position.z = z
		p.visible = (_gone > 1.0 or z < -16.0) and (t < CLEARS.x or z > MOUTH_Z - _get_way_left(t) + 14.0)
		var meet := t - (z + 10.0) / PACE
		for k in RODS.size():
			var car := RODS[k]
			_rods[i][k].visible = meet > ROPES_IN[car] + 6.0 and meet < ROPES_OUT[car] or car == Car.A and meet < ROPES_OUT[car]
		var far := _get_base(Car.M, maxf(meet, COMES[Car.M].y))
		var arm: Node3D = _rods[i][RODS.size()]
		arm.visible = meet > COMES[Car.M].x and meet < ROPES_OUT[Car.M]
		arm.position = Vector3(far.x, far.y + ROPE_Y, 0.0)
		arm.scale.y = maxf(BEAM_Y - far.y - ROPE_Y, 0.1)


func _pose_snags(t: float) -> void:
	for i in _snags.size():
		var car := int(SNAGS[i].z)
		var eta := SNAGS[i].x - t
		var at := _get_base(car, SNAGS[i].x)
		_snags[i].position = Vector3(at.x, at.y, at.z - eta * PACE)
		_snags[i].visible = _t >= 0.0 and eta * PACE < 170.0 and eta * PACE > -90.0 and (not _struck[i] or not _breaks(int(SNAGS[i].y)))
	for i in _rings.size():
		var eta := RINGS[i].x - t
		_rings[i].position = Vector3(LANE_D.x, LANE_D.y, LANE_D.z - eta * PACE)
		_rings[i].visible = _t >= 0.0 and t > DROPS[Car.M] - 8.0 and eta * PACE < 190.0 and eta * PACE > -50.0


func _breaks(kind: int) -> bool:
	return kind != Snag.LOW


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		_director = get_tree().get_first_node_in_group(&"tutorial_director") as LevelElevenDirector
		return
	if _player.console_open or _t < 0.0 or _t > D_DROPS + 5.0:
		return
	if _arrived:
		_ajar = minf(1.0, _ajar + delta / 1.3)
	_t += delta
	var pace := _get_pace(_t)
	_gone += pace * delta
	for i in _past.size():
		if is_instance_valid(_past[i]):
			_past[i].position.z = _past_at[i] + _gone
			if _gone > 210.0 and not _past[i] is Estate:
				_past[i].visible = false
	for i in _cars.size():
		if _t <= DROPS[i]:
			continue
		_fall[i] += delta * (4.0 + 22.0 * (_t - DROPS[i]))
		if _t > DROPS[i] + 0.5:
			_cars[i].collision_layer = 0
			if i == Car.M:
				_skins[0].collision_layer = 0
	if _t > D_DROPS:
		_fall_d += delta * (4.0 + 22.0 * (_t - D_DROPS))
		if _t > D_DROPS + 0.3:
			_skin.collision_layer = 0
	_pose()
	for gun in _guns:
		gun.visible = gun._available
	_carry_foes()
	_ring_alarms(delta)
	_sound(delta, pace)
	_meet_rings()
	_meet_snags()
	_try_save()
	if _director != null:
		_director.clearing = smoothstep(CLEARS.x, CLEARS.y, _t)
	if not _arrived and _t > BRAKE.y and not _player.is_dead:
		var here := to_local(_player.global_position)
		if here.z < MOUTH_Z + 1.0 and absf(here.y - FLOOR_Y) < 1.0 and _player.is_on_floor():
			_arrive()


func _try_save() -> void:
	for i in SAVES.size():
		if _stage >= i or _t < SAVES[i] or _t > SAVE_ENDS[i] or _player.is_dead:
			continue
		var here := to_local(_player.global_position)
		if i == 0 and _player.is_on_floor() and absf(here.y - LANES[Car.C].y) < 0.7 or i == 1 and _player.grip.on and _player.grip.plate == _skin:
			_save(i)


func _arrive() -> void:
	_arrived = true
	_show_after(true)
	KineticAudio.play_world_3d("blast_door_unlatch", _leaves[0].global_position, -8.0, 0.8, 0.02, 16.0, 90.0, KineticAudio.BUS_WORLD)


func _ring_alarms(delta: float) -> void:
	for i in _alarms.size():
		var kit := _alarms[i]
		if (kit["lamps"] as Array).is_empty():
			continue
		var u := _get_worry(i, _t)
		var on := u > 0.0 and _fall[i] < 60.0
		var beat := lerpf(1.7, 5.0, u)
		kit["bell"] = float(kit["bell"]) + delta * beat if on else 0.0
		var lit := on and fposmod(float(kit["bell"]), 1.0) < 0.5
		for lamp: OmniLight3D in kit["lamps"]:
			lamp.light_energy = 5.0 if lit else 0.0
		for mat: StandardMaterial3D in kit["hoods"]:
			mat.emission_energy_multiplier = 4.0 if lit else 0.15
		for fray: Node3D in kit["frays"]:
			fray.visible = on
		if not on or u >= 1.0:
			continue
		if floorf(float(kit["bell"])) > floorf(float(kit["bell"]) - delta * beat):
			KineticAudio.play_world_3d("line_bell", _cars[i].to_global(Vector3(0.0, 2.0, 0.0)), lerpf(-13.0, -7.0, u), 1.0, 0.0, 12.0, 70.0, KineticAudio.BUS_WORLD)
		kit["spark"] = float(kit["spark"]) - delta
		if float(kit["spark"]) <= 0.0:
			kit["spark"] = lerpf(0.55, 0.14, u)
			var fx := ImpactFx.of(self)
			var frays: Array = kit["frays"]
			if fx != null:
				fx.sparks((frays[randi() % frays.size()] as Node3D).global_position, 9, 7.0, Color(1.0, 0.72, 0.36), 0.06, 0.6)


func _sound(delta: float, pace: float) -> void:
	if _roll != null:
		_roll.position = Vector3(3.0, 3.0, -6.0)
		_roll.volume_db = lerpf(-50.0, -20.0, pace / PACE)
		_roll.pitch_scale = lerpf(0.5, 0.95, pace / PACE)
	_creak_t -= delta
	if _creak_t <= 0.0 and not _arrived:
		_creak_t = randf_range(2.2, 3.8)
		KineticAudio.play_world_3d("cable_creak_0%d" % randi_range(1, 3), _player.global_position + Vector3(0.0, 5.0, 0.0), -15.0, randf_range(0.8, 1.0), 0.05, 14.0, 80.0, KineticAudio.BUS_WORLD)
	for i in _cars.size():
		if _t > WARNS[i] and _once("warn%d" % i):
			_scream("struct_screech_0%d" % (1 + i % 2), _cars[i], -5.0, 0.95)
			_player._shake_trauma = maxf(_player._shake_trauma, 0.35)
		if _t > DROPS[i] and _once("drop%d" % i):
			_snap(_cars[i])
	for i in _passers.size():
		if _t > PASSERS[i].x - 0.25 and _once("pass%d" % i):
			KineticAudio.play_world_3d("hammer_pass", _passers[i].global_position, -9.0, 0.8, 0.03, 18.0, 90.0, KineticAudio.BUS_WORLD)
	if _t > D_TILTS and _once("d_tilts"):
		_snap(_drum)
	if _t > BRAKE.x and _once("brakes"):
		_scream("struct_screech_02", _drum, -4.0, 0.8)
	if _t > D_DROPS - 2.4 and _once("d_bends"):
		_scream("struct_screech_03", _drum, -3.0, 0.9)
		_player._shake_trauma = maxf(_player._shake_trauma, 0.5)
	if _t > D_DROPS and _once("d_snaps"):
		_snap(_drum)


func _snap(car: Node3D) -> void:
	_scream("struct_screech_03", car, 0.0, 1.25)
	_scream("metal_slam_01", car, 1.0, 1.1)
	_player._shake_trauma = maxf(_player._shake_trauma, 0.6)
	var fx := ImpactFx.of(self)
	if fx != null:
		for s: float in [-1.0, 1.0]:
			fx.sparks(car.global_position + Vector3(s, ROPE_Y, 0.0), 26, 12.0, Color(1.0, 0.75, 0.4), 0.08, 0.8)


func _get_hit_box(kind: int) -> AABB:
	match kind:
		Snag.COMB_LEFT:
			return AABB(Vector3(-2.7, 0.5, -0.3), Vector3(2.7, 4.2, 0.6))
		Snag.COMB_RIGHT:
			return AABB(Vector3(0.0, 0.5, -0.3), Vector3(2.7, 4.2, 0.6))
		Snag.LOW:
			return AABB(Vector3(-3.2, 1.56, -0.35), Vector3(6.4, 0.9, 0.7))
		Snag.STALK_LEFT:
			return AABB(Vector3(-2.7, -3.0, -0.35), Vector3(2.6, 2.7, 0.7))
		Snag.STALK_RIGHT:
			return AABB(Vector3(0.1, -3.0, -0.35), Vector3(2.6, 2.7, 0.7))
	return AABB(Vector3(-2.8, 0.1, -0.6), Vector3(5.6, 1.0, 1.2))


func _meet_snags() -> void:
	if _player.is_dead:
		return
	var tall := minf(_player._current_col_height - 0.05, LOW_BODY if Input.is_action_pressed("slide") else 2.0)
	for i in _snags.size():
		if _struck[i]:
			continue
		var feet := _snags[i].to_local(_player.global_position)
		if absf(feet.z) > 3.0:
			continue
		var head := feet + _player.up_direction * tall
		var me := AABB(feet, Vector3.ZERO).expand(head).grow(0.30)
		me = AABB(me.position + Vector3(0.0, 0.34, 0.0), me.size - Vector3(0.0, 0.68, 0.0))
		if not _get_hit_box(int(SNAGS[i].y)).intersects(me):
			continue
		_struck[i] = true
		var from := _snags[i].global_position + Vector3(0.0, 1.0, 0.0)
		_player.take_damage(HURT, from, 0.0, "THE PYLON")
		if not _player.grip.on:
			_player.velocity += Vector3(0.0, 3.0, 9.0)
		KineticAudio.play_world_3d("ice_crack_01", from, 0.0, 1.0, 0.05, 16.0, 90.0, KineticAudio.BUS_WORLD)
		if _breaks(int(SNAGS[i].y)):
			_snags[i].visible = false
			var fx := ImpactFx.of(self)
			if fx != null:
				fx.scatter("glass", (_player.global_position + _snags[i].to_global(head)) * 0.5, Vector3(0.0, 0.4, 1.0), 26, 1.3, _player.global_position.y - 2.0)


func _meet_rings() -> void:
	if _player.is_dead:
		return
	var body := _player.global_position + _player.up_direction * 0.9
	for i in _rings.size():
		if _bitten[i]:
			continue
		var at := _rings[i].to_local(body)
		if absf(at.z) > 0.7 or Vector2(at.x, at.y).length() > 7.2:
			continue
		if absf(wrapf(rad_to_deg(atan2(at.x, at.y)) - RINGS[i].y, -180.0, 180.0)) < GAP_HALF:
			continue
		_bitten[i] = true
		_player.take_damage(HURT, body + Vector3(0.0, 0.0, -1.0), 0.0, "THE PYLON")
		_player._shake_trauma = maxf(_player._shake_trauma, 0.5)
		KineticAudio.play_world_3d("ice_crack_01", body, 0.0, 1.0, 0.05, 16.0, 90.0, KineticAudio.BUS_WORLD)
		var fx := ImpactFx.of(self)
		if fx != null:
			fx.scatter("glass", body, Vector3(0.0, 0.3, 1.0), 26, 1.3, body.y - 1.0)
