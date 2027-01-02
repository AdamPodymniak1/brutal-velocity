class_name GripWalk
extends RefCounted


const LATCH_COS := 0.985
const LEVEL_COS := 0.996
const FLOOR_COS := 0.90
const RAMP_COS := 0.70
const TURN_RATE := 18.0
const EASE_SEC := 0.36
const FLIP_SEC := 0.52
const REGRAB := 0.22
const PUSH := 9.4
const MIDDLE := 0.9
const REACH := 0.72
const PRESS := 1.2
const LOOK_LIMIT := 0.95
const SWEPT_MAX := 9.0
const DOWNHILL := 17.0

var p: PlayerController
var on: bool = false
var up: Vector3 = Vector3.UP
var plate: GripPlate
var plumb: float = 0.0

var _wait: float = 0.0
var _clock: float = 1.0
var _long: float = EASE_SEC
var _from: Transform3D
var _fresh: bool = false
var _turn: Quaternion = Quaternion.IDENTITY
var _shift: Vector3 = Vector3.ZERO
var _prior: Vector3 = Vector3.ZERO
var _seat: Transform3D = Transform3D.IDENTITY
var _swept: Vector3 = Vector3.ZERO


func _init(player: PlayerController) -> void:
	p = player


func reset() -> void:
	on = false
	plate = null
	up = Vector3.UP
	p.up_direction = Vector3.UP
	_clock = 1.0
	_fresh = false
	_wait = 0.0
	plumb = 0.0
	if p.global_basis.y.dot(Vector3.UP) < 0.9999:
		var look := -p.global_basis.z
		p.global_basis = Basis(Vector3.UP, atan2(-look.x, -look.z))


func process(move_dt: float, delta: float) -> bool:
	_wait = maxf(0.0, _wait - delta)
	plumb = move_toward(plumb, 1.0 if on and up.y < 0.9 else 0.0, delta * 5.0)
	if not p.spikes_unlocked:
		if on:
			let_go(p.velocity)
		return false
	if p.grapple_mode != PlayerController.GrappleMode.NONE:
		if on:
			let_go(p.velocity)
			_wait = REGRAB
		return false
	if not on:
		var found := _find_touch()
		if found.is_empty():
			_prior = p.velocity
			return false
		_latch(found["plate"], found["at"], found["up"])
	_ride(delta)
	if p._jump_buffer_timer > 0.0:
		_push_off()
		return false
	return _walk(move_dt, delta)


func _ride(delta: float) -> void:
	var now := plate.global_transform
	var moved := now * _seat.affine_inverse()
	_seat = now
	_swept = Vector3.ZERO
	if moved.is_equal_approx(Transform3D.IDENTITY):
		return
	var was := p.global_position
	p.global_transform = Transform3D((moved.basis * p.global_basis).orthonormalized(), moved * was)
	p.velocity = moved.basis * p.velocity
	up = (moved.basis * up).normalized()
	p.up_direction = up
	_swept = (p.global_position - was) / maxf(delta, 0.0001)


func settle(delta: float) -> void:
	if _clock >= 1.0:
		return
	var cam := p.camera
	var goal := cam.global_transform
	if _fresh:
		_fresh = false
		_turn = (_from.basis.orthonormalized() * goal.basis.orthonormalized().inverse()).get_rotation_quaternion()
		_shift = _from.origin - goal.origin
	_clock = minf(1.0, _clock + delta / _long)
	var left := 1.0 - smoothstep(0.0, 1.0, _clock)
	cam.global_transform = Transform3D(Basis(Quaternion.IDENTITY.slerp(_turn, left)) * goal.basis, goal.origin + _shift * left)


func _begin_ease(turned: float) -> void:
	_from = p.camera.global_transform
	_fresh = true
	_clock = 0.0
	_long = lerpf(EASE_SEC, FLIP_SEC, smoothstep(PI * 0.5, PI, turned))


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.collide_with_areas = false
	return p.get_world_3d().direct_space_state.intersect_ray(q)


func _read(hit: Dictionary) -> Dictionary:
	if hit.is_empty():
		return {}
	var found := hit["collider"] as GripPlate
	if found == null or not found.is_front(int(hit["shape"])):
		return {}
	return {"plate": found, "at": hit["position"], "up": found.get_up_at(hit["position"])}


func _find_touch() -> Dictionary:
	var feet := p.global_position
	var grounded := p.is_on_floor() and not p._just_launched
	if grounded:
		var under := _read(_ray(feet + Vector3.UP * 0.5, feet - Vector3.UP * 0.35))
		if not under.is_empty() and ((under["up"] as Vector3).y < LATCH_COS or (under["plate"] as GripPlate).turning):
			return under
	if _wait > 0.0:
		return {}
	var wish := p.global_basis * Vector3(Input.get_axis("move_left", "move_right"), 0.0, Input.get_axis("move_forward", "move_backward"))
	for i in p.get_slide_collision_count():
		var bump := p.get_slide_collision(i)
		var touched := bump.get_collider() as GripPlate
		if touched == null or not touched.is_front(bump.get_collider_shape_index()):
			continue
		var n := touched.get_up_at(bump.get_position())
		if n.y > LATCH_COS and not touched.turning or grounded and wish.dot(-n) < 0.4:
			continue
		return {"plate": touched, "at": bump.get_position(), "up": n}
	if grounded:
		return {}
	var middle := feet + Vector3.UP * MIDDLE
	var ways: Array[Vector3] = [Vector3.UP]
	if p.velocity.length() > 1.0:
		ways.append(p.velocity.normalized())
	for k in 8:
		ways.append(Vector3.FORWARD.rotated(Vector3.UP, TAU * float(k) / 8.0))
	for way: Vector3 in ways:
		var seen := _read(_ray(middle, middle + way * (REACH + (0.5 if absf(way.y) > 0.7 else 0.0))))
		if seen.is_empty():
			continue
		var n: Vector3 = seen["up"]
		if (n.y < LATCH_COS or (seen["plate"] as GripPlate).turning) and p.velocity.dot(n) < 1.5:
			return seen
	return {}


func _latch(to: GripPlate, at: Vector3, n: Vector3) -> void:
	var was := up if on else Vector3.UP
	var cosine := clampf(was.dot(n), -1.0, 1.0)
	var turned := acos(cosine)
	var fwd := -p.global_basis.z
	var q := Quaternion(fwd.normalized(), PI) if cosine < -0.98 else Quaternion(was, n)
	if turned > 0.30:
		_begin_ease(turned)
		_clank(turned)
	var speed := p.velocity
	if not on and _prior.dot(n) < speed.dot(n) and _prior.length() < p._effective_speed_cap() + 4.0:
		speed = _prior
	var into := minf(0.0, speed.dot(n))
	var flat := speed - n * speed.dot(n)
	if absf(cosine) < 0.9:
		flat += q * (n * into)
	on = true
	plate = to
	_seat = to.global_transform
	_swept = Vector3.ZERO
	up = n
	p.velocity = flat.limit_length(maxf(p._recent_horiz_vel.length(), p.get_run_speed()))
	var turned_basis := Basis(q) * p.global_basis
	p.global_transform = Transform3D(_square(turned_basis, n), at if turned > 0.30 else p.global_position)
	p.up_direction = n
	p.floor_snap_length = 0.0
	p._end_wallrun()
	p._is_sliding = false
	p._is_slamming = false
	p._was_slamming = false
	p.great_stomp_active = false
	p._recharge_air_jump()


func _square(b: Basis, n: Vector3) -> Basis:
	var back := b.z - n * b.z.dot(n)
	if back.length_squared() < 0.0001:
		back = b.y - n * b.y.dot(n)
	back = back.normalized()
	return Basis(n.cross(back).normalized(), n, back)


func _tilt_to(n: Vector3) -> void:
	if n.dot(up) > 0.999999:
		return
	var q := Quaternion(up, n)
	p.global_basis = _square(Basis(q) * p.global_basis, n)
	p.velocity = q * p.velocity
	up = n
	p.up_direction = n


func _find_ground() -> Dictionary:
	var feet := p.global_position
	var hit := _ray(feet + up * 0.8, feet - up * 0.8)
	if hit.is_empty():
		return {}
	var found := _read(hit)
	return found if not found.is_empty() else {"plate": null, "at": hit["position"], "up": hit["normal"]}


func _walk(move_dt: float, delta: float) -> bool:
	var input := p._get_input_vector()
	var b := p.global_basis
	var pace_in := p.velocity.length()
	p.velocity = b.inverse() * p.velocity
	p.velocity.y = 0.0
	p._is_sliding = false
	p._process_ground_movement(move_dt, Vector3(input.x, 0.0, input.y).normalized(), input)
	p._is_sliding = false
	p.velocity = b * p.velocity
	var drop := -p.velocity.normalized().y
	var wish := (b * Vector3(input.x, 0.0, input.y)).normalized()
	if drop > 0.45 and wish.dot(p.velocity.normalized()) > 0.6:
		p.velocity = p.velocity.normalized() * maxf(p.velocity.length(), pace_in + DOWNHILL * drop * delta)
	var cap := p._effective_speed_cap()
	p.velocity = p.velocity.limit_length(cap)
	var speed := p.velocity
	var pace := clampf(p.movement_time_scale, 0.35, 1.0)
	p.floor_snap_length = 0.0
	p.velocity = speed * pace - up * PRESS
	p.move_and_slide()
	for i in p.get_slide_collision_count():
		var bump := p.get_slide_collision(i)
		var n := bump.get_normal()
		if speed.dot(n) > -0.8:
			continue
		var other := bump.get_collider() as GripPlate
		if other != null and other.is_front(bump.get_collider_shape_index()) and other != plate:
			var turn := other.get_up_at(bump.get_position())
			if turn.dot(up) < 0.85:
				p.velocity = speed
				_latch(other, bump.get_position(), turn)
				return true
		elif other == null and n.y > FLOOR_COS and up.y < 0.75:
			p.global_position = bump.get_position() + up * 0.45
			let_go(n.cross(speed.cross(n)))
			_wait = REGRAB
			return false
	p.velocity = speed
	var under := _find_ground()
	if under.is_empty():
		let_go(speed)
		_wait = REGRAB
		return false
	var next: Vector3 = under["up"]
	if under["plate"] == null:
		if next.y > FLOOR_COS and up.y > RAMP_COS:
			_step_down()
		else:
			let_go(speed)
			_wait = REGRAB
		return false
	if next.y > LEVEL_COS and not (under["plate"] as GripPlate).turning:
		_step_down()
		return false
	if plate != under["plate"]:
		plate = under["plate"]
		_seat = plate.global_transform
	var spot: Vector3 = under["at"]
	p.global_position = plate.keep_in(spot)
	var held := p.global_position - spot
	if held.length() > 0.0005:
		var inward := held.normalized()
		p.velocity -= inward * minf(0.0, p.velocity.dot(inward))
	_tilt_to(up.slerp(next, 1.0 - exp(-TURN_RATE * delta)).normalized())
	p.velocity -= up * p.velocity.dot(up)
	p.horiz_speed = p.velocity.length()
	p._was_on_floor = true
	p._air_time = 0.0
	p._peak_fall_speed = 0.0
	p._coyote_timer = 0.0
	return true


func _step_down() -> void:
	var level := Vector3(p.velocity.x, 0.0, p.velocity.z).normalized() * p.velocity.length()
	_begin_ease(0.0)
	var look := -p.global_basis.z
	on = false
	plate = null
	up = Vector3.UP
	p.up_direction = Vector3.UP
	p.global_basis = Basis(Vector3.UP, atan2(-look.x, -look.z))
	p.velocity = level


func _push_off() -> void:
	p._jump_buffer_timer = 0.0
	var leap := p.velocity + up * PUSH + _swept.limit_length(SWEPT_MAX)
	var steep := up.y
	p._just_launched = true
	KineticAudio.play_world_3d("grip_off", p.global_position, -5.0, 1.0, 0.05, 14.0, 60.0, KineticAudio.BUS_WORLD)
	let_go(leap)
	_wait = REGRAB
	if steep > 0.7:
		p.velocity.y = maxf(p.velocity.y, PUSH)


func let_go(leave_with: Vector3) -> void:
	if not on:
		return
	var cam := p.camera.global_basis.orthonormalized()
	_begin_ease(acos(clampf(up.y, -1.0, 1.0)))
	var look := -cam.z
	var flat := Vector3(look.x, 0.0, look.z)
	if flat.length() < 0.42:
		flat = Vector3(cam.y.x, 0.0, cam.y.z) * -signf(look.y)
	if flat.length() < 0.01:
		flat = Vector3(up.x, 0.0, up.z)
	var middle := p.global_position + up * MIDDLE
	p.global_transform = Transform3D(Basis(Vector3.UP, atan2(-flat.x, -flat.z)), middle - Vector3.UP * MIDDLE)
	p._pitch = clampf(asin(clampf(look.y, -1.0, 1.0)), -LOOK_LIMIT, LOOK_LIMIT)
	p.velocity = leave_with
	p.up_direction = Vector3.UP
	p._just_launched = true
	p._recharge_air_jump()
	on = false
	plate = null
	up = Vector3.UP


func _clank(turned: float) -> void:
	var hard := clampf(turned / PI, 0.3, 1.0)
	p._shake_trauma = clampf(p._shake_trauma + 0.16 * hard, 0.0, 1.0)
	KineticAudio.play_world_3d("grip_on", p.global_position, -4.0 + 2.0 * hard, 1.0, 0.05, 14.0, 60.0, KineticAudio.BUS_WORLD)
