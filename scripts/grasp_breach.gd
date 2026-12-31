@tool
class_name GraspBreach
extends GraspPiece


const LUNGE_SEC := 0.24
const RUN_SEC := 0.9
const LAMP_WARM := Color(1.0, 0.70, 0.40)

@export var nest: Vector3 = Vector3(0.0, 8.0, -8.0)
@export var perch: Vector3 = Vector3(0.0, 2.5, -8.0)
@export var cover_at: Vector3 = Vector3(0.0, 5.2, -8.0)
@export var cover_size: Vector3 = Vector3(5.0, 0.4, 5.0)
@export var cover_skin: Material
@export var plug_at: Vector3 = Vector3(3.8, 2.5, 0.0)
@export var plug_size: Vector3 = Vector3(0.5, 5.0, 7.0)
@export var plug_skin: Material
@export var side: float = 1.0
@export var hide_far: float = 78.0

var _cover: StaticBody3D
var _plug: StaticBody3D
var _bits: Array[GraspRubble] = []
var _side_lamp: OmniLight3D
var _dived: bool = false
var _dive_t: float = 0.0
var _done: bool = false


func _build() -> void:
	_cover = _add_wall(cover_size, cover_at, cover_skin)
	_plug = _add_wall(plug_size, plug_at, plug_skin)
	if Engine.is_editor_hint():
		return
	for k in 2:
		var bits := GraspRubble.new()
		add_child(bits)
		bits.setup(34, CHUNK, 0.9)
		_bits.append(bits)
	_side_lamp = OmniLight3D.new()
	_side_lamp.light_color = LAMP_WARM
	_side_lamp.omni_range = 19.0
	_side_lamp.light_energy = 2.4
	_side_lamp.position = Vector3(plug_at.x + side * 4.0, plug_at.y + 1.6, 0.0)
	_side_lamp.visible = false
	add_child(_side_lamp)


func reset_set_piece() -> void:
	super.reset_set_piece()
	_dived = false
	_done = false
	_show_wall(_cover, true)
	_show_wall(_plug, true)
	_side_lamp.visible = false
	for bits in _bits:
		bits.hush()


func is_open() -> bool:
	return _t >= 0.0


func _fire(chase: GraspChase) -> void:
	_t = 0.0
	_show_wall(_cover, false)
	_show_wall(_plug, false)
	_side_lamp.visible = true
	var out := (perch - nest).normalized()
	_bits[0].burst(to_global(cover_at), cover_size, global_basis * (out * 9.0), global_position.y)
	_bits[1].burst(to_global(plug_at), plug_size, global_basis * Vector3(side * 8.0, 1.0, 0.0), global_position.y)
	_break_noise(cover_at, true)
	_shake(cover_at, 0.85)
	if chase != null and chase.has_lent(self):
		chase.body.visible = true
		chase.body.ahead = Callable()
		chase.body.wide = 1.12
		chase.body.squash = 1.0
		chase.body.grip_far = 6.0
		chase.body.place(to_global(nest), global_basis * out)


func _physics_process(delta: float) -> void:
	if _done or not _find_player():
		return
	var at := _get_offset()
	var chase := GraspChase.of(self)
	if not _dived:
		if at.z > 0.0 and at.z < hide_far and absf(at.x) < 9.0 and absf(at.y) < 9.0 and not _player.is_dead:
			_dived = true
			_dive_t = 0.0
			if chase != null and chase.awake:
				chase.lend(self)
		return
	var mine := chase != null and chase.has_lent(self)
	if _t < 0.0:
		_dive_t += delta
		if mine:
			var gone := smoothstep(0.0, 0.3, _dive_t)
			if chase.body.visible:
				chase.body.center += Vector3.UP * delta * 26.0 * gone
				chase.body.visible = _dive_t < 0.3
			chase.hush_to(_player.global_position + Vector3.UP * 7.0 + global_basis.z * lerpf(14.0, -34.0, clampf(_dive_t / RUN_SEC, 0.0, 1.0)))
		if _is_due(at, lead_sec):
			_fire(chase)
		return
	_t += delta
	if not mine:
		return
	var body := chase.body
	var f := clampf(_t / LUNGE_SEC, 0.0, 1.0)
	var spot := nest.lerp(perch, 1.0 - pow(1.0 - f, 2.0))
	spot += Vector3(sin(_t * 3.1) * 0.25, sin(_t * 4.3) * 0.18, clampf(_t - 0.5, 0.0, 1.2) * 0.8)
	body.center = to_global(spot)
	body.forward = global_basis.z
	chase.hush_to(body.center)
	if _t - delta < LUNGE_SEC and _t >= LUNGE_SEC:
		_sound("grasp_open", perch, 1.0, 1.25)
	if at.x * side > absf(plug_at.x) + 1.4 and at.z < plug_size.z:
		_done = true
		body.grip_far = 16.0
		chase.give_back(9.5)
