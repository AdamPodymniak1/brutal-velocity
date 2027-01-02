class_name RocketRain
extends Node3D


const LOOK: Shader = preload("res://shaders/rocket_mark.gdshader")
const FLY_SEC := 1.3
const REACH := 2.5
const HURT := 24.0
const HIGH := 24.0
const CALL := 120.0

@export var wide: float = 16.0
@export var deep: float = 30.0
@export var spots: PackedVector3Array = PackedVector3Array()
@export var beats: PackedFloat32Array = PackedFloat32Array()

var _clock: float = -1.0
var _shots: Array[Dictionary] = []
var _next: int = 0
var _used: bool = false
var _player: PlayerController


func _ready() -> void:
	add_to_group(&"resettable_set_pieces")
	process_mode = Node.PROCESS_MODE_PAUSABLE


func reset_set_piece() -> void:
	_clock = -1.0
	_next = 0
	_used = false
	for shot in _shots:
		_drop(shot)
	_shots.clear()


func _drop(shot: Dictionary) -> void:
	for key: String in ["body", "mark"]:
		if is_instance_valid(shot[key]):
			(shot[key] as Node).queue_free()


func _find_bug() -> KineticEnemy:
	var best: KineticEnemy = null
	var near := CALL
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or e.enemy_type != KineticEnemy.EnemyType.RUNNER or not e.is_alive or not e.is_spawned:
			continue
		var gap := e.global_position.distance_to(_player.global_position)
		if gap < near:
			near = gap
			best = e
	return best


func _physics_process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _player.console_open:
		return
	if _clock < 0.0:
		if _used or _player.is_dead:
			return
		var at := to_local(_player.global_position)
		if at.z < 0.0 and at.z > -deep and absf(at.x) < wide and absf(at.y) < 20.0 and _find_bug() != null:
			_used = true
			_clock = 0.0
		return
	_clock += delta
	while _next < spots.size() and _clock >= beats[_next] - FLY_SEC:
		_fire(_next)
		_next += 1
	for i in range(_shots.size() - 1, -1, -1):
		if _move(_shots[i], delta):
			_drop(_shots[i])
			_shots.remove_at(i)


func _fire(i: int) -> void:
	var bug := _find_bug()
	var to := to_global(spots[i])
	var from := to + Vector3(18.0 if spots[i].x < 0.0 else -18.0, 16.0, -46.0)
	if bug != null:
		var mind := bug._mind as RackMind
		from = mind.body.get_muzzle(i % 16) if mind != null and mind.body != null and is_instance_valid(mind.body) else bug.global_position + Vector3(0.0, 3.0, 0.0)
		if mind != null and mind.body != null and is_instance_valid(mind.body):
			mind.body.jolt((from - to).normalized() * 5.0)
	var body := MeshInstance3D.new()
	body.mesh = BugArt.get_part("rocket")
	body.top_level = true
	add_child(body)
	body.global_position = from
	var fire := MeshInstance3D.new()
	fire.mesh = CurvyMissile.get_flame()
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.position = Vector3(0.0, 0.0, 0.60)
	body.add_child(fire)
	var mark := MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2.ONE * REACH * 2.2
	mark.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = LOOK
	mark.material_override = mat
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	mark.position = spots[i] + Vector3(0.0, 0.16, 0.0)
	_shots.append({"body": body, "mark": mark, "mat": mat, "from": from, "to": to, "t": 0.0, "puff": 0.0})
	KineticAudio.play_world_3d("rack_fire_0%d" % (1 + i % 2), from, -2.0, randf_range(0.92, 1.1), 0.03, 24.0, 150.0, KineticAudio.BUS_WORLD)
	RocketSmoke.of(self).puff(from, 1.5, RocketSmoke.Kind.BLAST)


func _move(shot: Dictionary, delta: float) -> bool:
	shot["t"] = float(shot["t"]) + delta / FLY_SEC
	var f := minf(float(shot["t"]), 1.0)
	var from: Vector3 = shot["from"]
	var to: Vector3 = shot["to"]
	var body: MeshInstance3D = shot["body"]
	var was := body.global_position
	var now := from.lerp(to, f) + Vector3(0.0, sin(f * PI) * HIGH * (0.45 + 0.55 * clampf(from.distance_to(to) / 60.0, 0.0, 1.0)), 0.0)
	var way := now - was
	body.global_position = now
	if way.length_squared() > 0.0001:
		body.global_basis = Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT).scaled(Vector3(2.3, 2.3, 1.8))
	(shot["mat"] as ShaderMaterial).set_shader_parameter(&"due", f)
	shot["puff"] = float(shot["puff"]) - delta
	if float(shot["puff"]) <= 0.0:
		shot["puff"] = 0.032
		RocketSmoke.of(self).puff(now - way.normalized() * 1.6, 0.7)
	if f < 1.0:
		return false
	_burst(to)
	return true


func _burst(at: Vector3) -> void:
	var smoke := RocketSmoke.of(self)
	smoke.puff(at + Vector3(0.0, 1.0, 0.0), 3.6, RocketSmoke.Kind.BLAST)
	for k in 5:
		smoke.puff(at + Vector3(randf_range(-1.4, 1.4), randf_range(0.3, 1.6), randf_range(-1.4, 1.4)), 1.5, RocketSmoke.Kind.PLAIN)
	var fx := ImpactFx.of(self)
	fx.sparks(at + Vector3(0.0, 0.5, 0.0), 12, 12.0, Color(1.0, 0.62, 0.26), 0.11, 0.5)
	fx.flash(at + Vector3(0.0, 1.0, 0.0), Color(1.0, 0.56, 0.24), 2.6, 9.0)
	fx.dust(at, Vector3.UP, 7, 1.0)
	fx.hit_props_around(at, 3.0, 80.0, 12.0)
	KineticAudio.play_world_3d("explosion_3d", at, -5.0, randf_range(1.15, 1.35), 0.05, 20.0, 140.0, KineticAudio.BUS_WEAPONS)
	var gap := _player.global_position - at
	var flat := Vector2(gap.x, gap.z).length()
	_player._shake_trauma = clampf(_player._shake_trauma + 0.34 * (1.0 - clampf(flat / 16.0, 0.0, 1.0)), 0.0, 1.0)
	if not _player.is_dead and flat < REACH and absf(gap.y) < 2.6:
		_player.take_damage(HURT, at, 8.0, "ROCKETS")
