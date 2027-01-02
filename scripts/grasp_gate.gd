@tool
class_name GraspGate
extends GraspPiece


signal shut_down

const STEEL: Material = preload("res://materials/bunker_steel.tres")
const PLATE: Material = preload("res://materials/bunker_plate.tres")
const TRIM: Material = preload("res://materials/slide_hazard.tres")
const LINE := -2.4
const JUMP_SEC := 0.40
const DROP_AT := 0.24
const DROP_SEC := 0.26
const GRIND_SEC := 1.15
const SLAM_SEC := 0.10
const LOCK_AT := 2.45
const BODY_TOP := 3.05
const CAUSE := "THE GATE"

@export var hole: Vector2 = Vector2(8.0, 6.0)
@export var thick: float = 1.5
@export var spent: bool = false

var _slab: AnimatableBody3D
var _bolts: Array[MeshInstance3D] = []
var _lift: float = 0.0
var _stage: int = 0
var _start: Vector3 = Vector3.ZERO
var _crushed: bool = false
var _locked: bool = false
var _pool: MeshInstance3D


func _build() -> void:
	_bolts.clear()
	_slab = AnimatableBody3D.new()
	_slab.sync_to_physics = false
	_slab.collision_layer = 1
	_slab.collision_mask = 0
	_slab.add_to_group(&"no_wallrun")
	_slab.add_to_group(&"hollow")
	add_child(_slab)
	var size := Vector3(hole.x + 0.9, hole.y + 0.3, thick)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position.y = size.y * 0.5
	_slab.add_child(col)
	_add_box(Vector3(size.x, size.y - 0.5, thick - 0.36), Vector3(0.0, size.y * 0.5 + 0.25, 0.0), PLATE, _slab)
	for k in 4:
		_add_box(Vector3(size.x - 0.3, 0.42, thick - 0.06), Vector3(0.0, 1.35 + float(k) * (size.y - 1.8) / 3.4, 0.0), STEEL, _slab)
	for k in 5:
		_add_box(Vector3(0.34, size.y - 0.7, thick - 0.16), Vector3((float(k) - 2.0) * size.x * 0.22, size.y * 0.5 + 0.2, 0.0), STEEL, _slab)
	_add_box(Vector3(size.x, 0.62, thick), Vector3(0.0, 0.31, 0.0), TRIM, _slab)
	for s: float in [-1.0, 1.0]:
		for y: float in [1.5, 3.8]:
			var bolt := MeshInstance3D.new()
			var rod := CylinderMesh.new()
			rod.top_radius = 0.26
			rod.bottom_radius = 0.26
			rod.height = 1.9
			rod.radial_segments = 10
			bolt.mesh = rod
			bolt.material_override = STEEL
			bolt.rotation.z = PI * 0.5
			bolt.position = Vector3(s * (hole.x * 0.5 + 1.0), y, -thick * 0.5 - 0.34)
			bolt.set_meta(&"home", bolt.position.x)
			add_child(bolt)
			_bolts.append(bolt)
			_add_box(Vector3(0.5, 0.8, 0.7), Vector3(s * (hole.x * 0.5 - 0.35), y, -thick * 0.5 - 0.32), PLATE, _slab)
	_lift = hole.y
	_slab.position.y = _lift
	if Engine.is_editor_hint():
		return
	_pool = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.012
	disc.radial_segments = 22
	_pool.mesh = disc
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.055, 0.006, 0.006)
	wet.roughness = 0.12
	wet.metallic_specular = 0.8
	_pool.material_override = wet
	_pool.visible = false
	add_child(_pool)
	if spent:
		_show_spent()


func reset_set_piece() -> void:
	if spent or _stage == 0:
		return
	super.reset_set_piece()
	_stage = 0
	_crushed = false
	_locked = false
	_lift = hole.y
	_slab.position.y = _lift
	_pool.visible = false
	for bolt in _bolts:
		bolt.position.x = float(bolt.get_meta(&"home"))


func _show_spent() -> void:
	_stage = 2
	_lift = 0.07
	_slab.position.y = _lift
	for bolt in _bolts:
		bolt.position.x -= signf(bolt.position.x) * 0.95
	_pool.visible = true
	_pool.position = Vector3(0.0, 0.012, -thick * 0.5 - 0.35)
	_pool.scale = Vector3(3.3, 1.0, 2.0)
	var body := Grasp.new()
	body.quiet = true
	body.still_arms = true
	add_child(body)
	body.place(to_global(Vector3(0.0, 0.10, 0.15)), -global_basis.z)
	body.wide = 1.62
	body.squash = 0.06
	body.limp = 1.0
	body.open = 0.55
	body.hunger = 0.0
	body.center = to_global(Vector3(0.0, 0.10, 0.15))
	body.prey = to_global(Vector3(0.0, 0.0, -40.0))
	for k in 40:
		body.update(1.0 / 60.0)


func is_closing() -> bool:
	return _stage > 0


func get_clock() -> float:
	return _t


func _physics_process(delta: float) -> void:
	if spent or not _find_player():
		return
	var at := _get_offset()
	var chase := GraspChase.of(self)
	if _stage == 0:
		if at.z < LINE and at.z > -24.0 and absf(at.x) < hole.x * 0.5 + 1.0 and absf(at.y) < 4.0 and not _player.is_dead:
			_begin(chase)
		return
	var was := _t
	_t += delta
	_move_slab(was)
	if chase != null and chase.has_lent(self):
		_move_body(chase.body, delta)
	if _t > LOCK_AT and not _locked:
		_locked = true
		KineticAudio.play_world_3d("mech_latch_02", global_position, 7.0, 0.55, 0.0, 30.0, 120.0, KineticAudio.BUS_WORLD)
		KineticAudio.play_world_3d("far_door_01", global_position, 2.0, 1.1, 0.0, 30.0, 120.0, KineticAudio.BUS_WORLD)
		shut_down.emit()
	if _t > LOCK_AT:
		var f := smoothstep(LOCK_AT, LOCK_AT + 0.22, _t)
		for bolt in _bolts:
			var home := float(bolt.get_meta(&"home"))
			bolt.position.x = home - signf(home) * 0.95 * f
	if _pool.visible:
		var wide := smoothstep(1.5, 6.0, _t)
		_pool.scale = Vector3(0.6 + 2.7 * wide, 1.0, 0.5 + 1.5 * wide)


func _begin(chase: GraspChase) -> void:
	_stage = 1
	_t = 0.0
	KineticAudio.play_world_3d("mech_latch_01", global_position + Vector3.UP * 4.0, 5.0, 0.6, 0.0, 30.0, 120.0, KineticAudio.BUS_WORLD)
	if chase == null or not chase.awake or not chase.lend(self):
		return
	var body := chase.body
	if not body.visible or body.center.distance_to(global_position) > 26.0:
		body.visible = true
		body.place(to_global(Vector3(0.0, hole.y * 0.5, 13.0)), -global_basis.z)
	_start = to_local(body.center)
	body.ahead = Callable()
	body.wide = 1.12
	body.squash = 1.0
	body.grip_far = 8.0
	body.forward = -global_basis.z
	_sound("grasp_open", Vector3(0.0, 3.0, 4.0), 4.0, 1.3, 26.0)


func _move_slab(was: float) -> void:
	var fall_end := DROP_AT + DROP_SEC
	var grind_end := fall_end + GRIND_SEC
	var slam_end := grind_end + SLAM_SEC
	if _t < DROP_AT:
		_lift = hole.y
	elif _t < fall_end:
		var f := (_t - DROP_AT) / DROP_SEC
		_lift = lerpf(hole.y, BODY_TOP, f * f)
	elif _t < grind_end:
		var f := (_t - fall_end) / GRIND_SEC
		_lift = lerpf(BODY_TOP, 1.75, f) + sin(_t * 61.0) * 0.035
	elif _t < slam_end:
		var f := (_t - grind_end) / SLAM_SEC
		_lift = lerpf(1.75, 0.16, f * f)
	else:
		_lift = lerpf(0.16, 0.07, smoothstep(slam_end, slam_end + 0.8, _t))
	_slab.position.y = _lift
	if was < fall_end and _t >= fall_end:
		_hit(0.8, false)
	if was < fall_end + 0.35 and _t >= fall_end + 0.35:
		_sound("struct_screech_01", Vector3(0.0, 4.0, 0.0), 3.0, 0.7, 26.0)
	if was < slam_end and _t >= slam_end:
		_hit(1.0, true)
	var at := _get_offset()
	if _t < slam_end and _t > DROP_AT and absf(at.z) < thick * 0.5 + 0.3 and absf(at.x) < hole.x * 0.5 and _lift < at.y + 1.7 and not _player.is_dead:
		_player._trigger_player_death(CAUSE, _player.player_hp, global_position)


func _hit(power: float, last: bool) -> void:
	var spot := global_position + Vector3.UP * (0.4 if last else 2.4)
	KineticAudio.play_world_3d("press_slam", global_position, 5.0 if last else 1.0, 0.72 if last else 0.95, 0.0, 34.0, 150.0, KineticAudio.BUS_WORLD)
	_player._shake_trauma = maxf(_player._shake_trauma, power)
	_player._spawn_dust_burst(global_position - global_basis.z * 1.2, Vector3.UP, 20 if last else 10, 1.8)
	var chase := GraspChase.of(self)
	if chase == null or not chase.has_lent(self):
		return
	KineticAudio.play_world_3d("grasp_crush", global_position, 7.0 if last else 1.0, 0.92 if last else 1.18, 0.0, 34.0, 150.0, KineticAudio.BUS_WORLD)
	var fx := GoreFx.of(self)
	if fx != null:
		for k in 3 if last else 1:
			fx.burst(spot + global_basis.x * (float(k) - 1.0) * 1.7, -global_basis.z, 1.0 if last else 0.6)
	if last:
		_crushed = true
		_pool.visible = true
		_pool.position = Vector3(0.0, 0.012, -thick * 0.5 - 0.35)
		_pool.scale = Vector3(0.6, 1.0, 0.5)


func _move_body(body: Grasp, delta: float) -> void:
	var fall_end := DROP_AT + DROP_SEC
	var slam_end := fall_end + GRIND_SEC + SLAM_SEC
	var f := clampf(_t / JUMP_SEC, 0.0, 1.0)
	var under := Vector3(0.0, 1.62, 0.15)
	var spot := _start.lerp(under, f * f * (3.0 - 2.0 * f)) + Vector3.UP * sin(f * PI) * 0.7
	body.forward = -global_basis.z
	if _t > fall_end:
		var press := clampf(_lift / BODY_TOP, 0.0, 1.0)
		body.squash = maxf(press * 0.92, 0.06)
		body.wide = lerpf(1.62, 1.12, press)
		spot.y = maxf(_lift * 0.5, 0.10)
		spot += Vector3(sin(_t * 53.0), 0.0, sin(_t * 41.0)) * 0.05 * press
	if _t > slam_end:
		body.limp = move_toward(body.limp, 1.0, delta * 1.5)
		body.still_arms = true
		body.open = move_toward(body.open, 0.55, delta * 0.7)
		body.hunger = 0.0
	else:
		body.open = 1.0 if _t < fall_end else 0.75 + 0.25 * sin(_t * 30.0)
	body.center = to_global(spot)
