class_name CurvyMissile
extends SinewKnot


const CLIMB := 0.42
const TURN := 1.62
const SLOW := 11.5
const FAST := 17.5
const CATCH := 0.95
const HURT := 11.0
const LIFE := 6.4
const PUFF_GAP := 0.032
const FOE_HURT := 48.0
const FLAME := preload("res://shaders/fx_flame.gdshader")
const FLAME_SHEET := preload("res://assets/sprites/fx/rocket_flame.png")

static var _noise_frame: int = 0
static var _flame: ArrayMesh

var bug: KineticEnemy = null
var heading: Vector3 = Vector3.UP
var wide: float = 6.0
var spin: float = 4.2
var phase: float = 0.0
var is_over: bool = false

var _t: float = 0.0
var _puff_t: float = 0.0
var _passed: bool = false
var _skin: MeshInstance3D
var _hiss: AudioStreamPlayer3D
var _check: int = 0


static func launch(from: KineticEnemy, at: Vector3, way: Vector3, order: int) -> CurvyMissile:
	var m := CurvyMissile.new()
	m.bug = from
	m.heading = way.normalized()
	m.phase = float(order) * 2.1
	m.spin = (3.4 + 0.5 * float(order % 4)) * (1.0 if order % 2 == 0 else -1.0)
	m.wide = 5.2 + 1.3 * float(order % 3)
	m._check = order
	from.add_child(m)
	m.global_position = at
	m.is_spawned = true
	return m


func _ready() -> void:
	super()
	hp = 6.0
	max_hp = 6.0
	add_to_group(&"curvy_missiles")
	_skin = MeshInstance3D.new()
	_skin.mesh = BugArt.get_part("rocket")
	_skin.scale = Vector3(1.9, 1.9, 1.5)
	add_child(_skin)
	var fire := MeshInstance3D.new()
	fire.mesh = get_flame()
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.position = Vector3(0.0, 0.0, 0.60)
	_skin.add_child(fire)
	if _check % 2 == 0:
		_hiss = KineticAudio.attach_loop_3d(self, "rocket_loop", -13.0, 5.0, 46.0)


static func get_flame() -> ArrayMesh:
	if _flame != null:
		return _flame
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cards := [
		[Vector3(-0.17, 0.0, 0.0), Vector3(0.17, 0.0, 0.0), Vector3(0.17, 0.0, 0.92), Vector3(-0.17, 0.0, 0.92), Color.BLACK],
		[Vector3(0.0, -0.17, 0.0), Vector3(0.0, 0.17, 0.0), Vector3(0.0, 0.17, 0.92), Vector3(0.0, -0.17, 0.92), Color.BLACK],
		[Vector3(-0.19, -0.19, 0.16), Vector3(0.19, -0.19, 0.16), Vector3(0.19, 0.19, 0.16), Vector3(-0.19, 0.19, 0.16), Color.RED]]
	for card: Array in cards:
		for k: int in [0, 1, 2, 0, 2, 3]:
			st.set_color(card[4])
			st.set_normal(Vector3.UP)
			st.set_uv([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)][k])
			st.add_vertex(card[k])
	_flame = st.commit()
	var hot := ShaderMaterial.new()
	hot.shader = FLAME
	hot.set_shader_parameter(&"sheet", FLAME_SHEET)
	_flame.surface_set_material(0, hot)
	return _flame


func get_archetype_color() -> Color:
	return Color(1.0, 0.48, 0.22)


func get_short_danger_name() -> String:
	return "ROCKET"


func kick_away(throw: Vector3, _force: float) -> void:
	heading = throw.normalized()
	_passed = true
	_t = maxf(_t, CLIMB)


func take_damage(amount: float, _hit_pos: Vector3, _knockback: Vector3 = Vector3.ZERO, _heft: float = 1.0) -> bool:
	if is_over or amount <= 0.0:
		return false
	burst(false)
	return true


func burst(hits: bool) -> void:
	if is_over:
		return
	is_over = true
	is_alive = false
	is_spawned = false
	var at := global_position
	var smoke := RocketSmoke.of(self)
	smoke.puff(at, 2.7, RocketSmoke.Kind.BLAST)
	for k in 4:
		smoke.puff(at + Vector3(randf_range(-0.6, 0.6), randf_range(-0.4, 0.6), randf_range(-0.6, 0.6)), 1.15, RocketSmoke.Kind.PLAIN)
	var fx := ImpactFx.of(self)
	fx.sparks(at, 9, 11.0, Color(1.0, 0.62, 0.26), 0.10, 0.4)
	fx.flash(at, Color(1.0, 0.56, 0.24), 2.2, 7.0)
	var frame := Engine.get_physics_frames()
	if frame - _noise_frame > 5:
		_noise_frame = frame
		KineticAudio.play_world_3d("explosion_3d", at, -7.0, randf_range(1.35, 1.6), 0.05, 18.0, 130.0, KineticAudio.BUS_WEAPONS)
	if hits:
		fx.hit_props_around(at, 2.4, 60.0, 10.0)
	queue_free()


func _physics_process(delta: float) -> void:
	if is_over or bug == null:
		return
	var p := bug._player
	if p == null or p.console_open:
		return
	_t += delta
	if _t > LIFE or p.is_dead and _t > 1.0:
		burst(false)
		return
	var me := global_position
	var body := p.global_position + Vector3(0.0, 0.5 if p._is_sliding else 0.95, 0.0)
	var gap := body - me
	var far := gap.length()
	if _t > CLIMB and not _passed:
		var want := (body + p.velocity * 0.12 - me).normalized()
		var turn := TURN * smoothstep(CLIMB, CLIMB + 0.5, _t) * (1.0 if _t < 4.4 else 0.45)
		var angle := heading.angle_to(want)
		if angle > 0.001:
			heading = heading.slerp(want, minf(1.0, turn * delta / angle)).normalized()
		if far < 7.0 and heading.dot(gap) < 0.0:
			_passed = true
	var speed := lerpf(SLOW, FAST, clampf(_t / 2.8, 0.0, 1.0))
	var side := heading.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.01 else Vector3.RIGHT
	var ang := _t * spin + phase
	var swirl := (side * cos(ang) + side.cross(heading) * sin(ang) * 0.75) * wide * smoothstep(0.15, 0.8, _t) * clampf((far - 2.0) / 9.0, 0.15, 1.0)
	var step := (heading * speed + swirl) * delta
	var next := me + step
	var q := PhysicsRayQueryParameters3D.create(me, next + step.normalized() * 0.3, 1)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		global_position = (hit["position"] as Vector3) - step.normalized() * 0.2
		var wall := hit["collider"] as BreakableWall
		if wall != null and wall.is_solid():
			wall.take_hit(30.0, hit["position"], step.normalized())
		burst(true)
		return
	if not p.is_dead and Geometry3D.get_closest_point_to_segment(body, me, next).distance_to(body) < CATCH:
		global_position = next
		p.take_damage(HURT, me, 5.0, "ROCKETS")
		burst(true)
		return
	global_position = next
	if step.length_squared() > 0.000001:
		_skin.global_basis = Basis.looking_at(step.normalized(), Vector3.UP if absf(step.normalized().y) < 0.95 else Vector3.RIGHT).scaled(Vector3(1.9, 1.9, 1.5))
	_puff_t -= delta
	if _puff_t <= 0.0:
		_puff_t = PUFF_GAP
		RocketSmoke.of(self).puff(next - step.normalized() * 1.5, 0.62)
	_check += 1
	if _t > 0.7 and _check % 4 == 0:
		_meet_foes(next)


func _meet_foes(at: Vector3) -> void:
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or e == bug or e is SinewKnot or not e.is_alive or not e.is_spawned or e.is_asleep():
			continue
		if e.get_aim_target_pos().distance_to(at) < 1.35:
			e.take_damage(FOE_HURT, at, heading * 9.0)
			burst(true)
			return
