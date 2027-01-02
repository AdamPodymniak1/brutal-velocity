class_name ImpactFx
extends Node3D

enum Motion { CHIP, SHEET, DROP, FLUFF, SPARK }
enum Surface { NONE, GATE, STONE, METAL, WOOD, GLASS }

const PROP_LAYER := 1 << 20
const BITS := 900
const SMOKE := 150
const OIL_SPLATS := 200
const HOLES := 110
const SHATTERS := 9
const SHARDS := Vector2i(4, 5)
const SHATTER_LIFE := 7.0
const ARCS := 14
const BITS_PER_FRAME := 230
const EMIT_FLAGS := GPUParticles3D.EMIT_FLAG_POSITION | GPUParticles3D.EMIT_FLAG_ROTATION_SCALE | GPUParticles3D.EMIT_FLAG_VELOCITY | GPUParticles3D.EMIT_FLAG_COLOR | GPUParticles3D.EMIT_FLAG_CUSTOM
const OIL := Color(0.075, 0.052, 0.030)
const DUST := Color(0.66, 0.63, 0.57, 0.60)
const EVERYWHERE := AABB(Vector3.ONE * -9000.0, Vector3.ONE * 18000.0)
const WOOD_TINTS: Array[Color] = [Color(0.46, 0.27, 0.14), Color(0.36, 0.21, 0.11), Color(0.56, 0.36, 0.20)]
const STONE_TINTS: Array[Color] = [Color(0.56, 0.54, 0.50), Color(0.44, 0.43, 0.41), Color(0.66, 0.62, 0.56)]
const METAL_TINTS: Array[Color] = [Color(0.46, 0.47, 0.46), Color(0.34, 0.24, 0.18), Color(0.58, 0.58, 0.55)]
const GLASS_TINTS: Array[Color] = [Color(0.62, 0.76, 0.74), Color(0.78, 0.86, 0.84)]

const STUFF := {
	"paper": {"cells": [0, 0, 1], "motion": Motion.SHEET, "size": 0.36, "speed": 9.5, "life": 8.0, "tints": [Color(0.86, 0.83, 0.74), Color(0.78, 0.72, 0.58), Color(0.90, 0.88, 0.82)]},
	"books": {"cells": [2, 3], "motion": Motion.CHIP, "size": 0.36, "speed": 6.0, "life": 8.0, "tints": [Color(0.50, 0.16, 0.12), Color(0.20, 0.32, 0.24), Color(0.22, 0.30, 0.42), Color(0.62, 0.46, 0.18)]},
	"wood": {"cells": [4, 5, 6, 7], "motion": Motion.CHIP, "size": 0.42, "speed": 7.5, "life": 7.0, "tints": WOOD_TINTS},
	"glass": {"cells": [8, 9], "motion": Motion.CHIP, "size": 0.21, "speed": 8.5, "life": 5.5, "tints": GLASS_TINTS},
	"metal": {"cells": [10, 10, 11, 12], "motion": Motion.CHIP, "size": 0.30, "speed": 8.0, "life": 7.0, "tints": METAL_TINTS},
	"gears": {"cells": [13, 11, 12], "motion": Motion.CHIP, "size": 0.24, "speed": 7.5, "life": 7.0, "tints": METAL_TINTS},
	"ceramic": {"cells": [14], "motion": Motion.CHIP, "size": 0.30, "speed": 7.5, "life": 7.0, "tints": [Color(0.86, 0.83, 0.74), Color(0.74, 0.70, 0.60)]},
	"stone": {"cells": [15, 16], "motion": Motion.CHIP, "size": 0.32, "speed": 6.5, "life": 7.0, "tints": STONE_TINTS},
	"leaves": {"cells": [17, 18], "motion": Motion.SHEET, "size": 0.30, "speed": 7.0, "life": 8.0, "tints": [Color(0.24, 0.40, 0.20), Color(0.18, 0.30, 0.16), Color(0.42, 0.44, 0.18)]},
	"fluff": {"cells": [19], "motion": Motion.FLUFF, "size": 0.27, "speed": 6.0, "life": 7.0, "tints": [Color(0.84, 0.80, 0.68), Color(0.74, 0.66, 0.50)]},
	"cloth": {"cells": [20, 21], "motion": Motion.SHEET, "size": 0.62, "speed": 5.5, "life": 8.0, "tints": [Color(0.40, 0.17, 0.14), Color(0.28, 0.33, 0.40), Color(0.46, 0.42, 0.28), Color(0.68, 0.64, 0.54)]},
	"linen": {"cells": [20], "motion": Motion.SHEET, "size": 0.58, "speed": 5.5, "life": 8.0, "tints": [Color(0.74, 0.71, 0.62), Color(0.62, 0.60, 0.54)]},
	"food": {"cells": [24, 24, 25], "motion": Motion.CHIP, "size": 0.30, "speed": 6.0, "life": 8.0, "tints": [Color(0.82, 0.80, 0.72), Color(0.42, 0.56, 0.36), Color(0.72, 0.58, 0.30)]},
	"pills": {"cells": [26, 26, 25], "motion": Motion.CHIP, "size": 0.21, "speed": 6.5, "life": 7.0, "tints": [Color(0.90, 0.88, 0.80), Color(0.60, 0.36, 0.16)]},
	"keys": {"cells": [27, 27, 28], "motion": Motion.CHIP, "size": 0.32, "speed": 8.0, "life": 8.0, "tints": [Color(0.92, 0.90, 0.82)]},
	"coins": {"cells": [29], "motion": Motion.CHIP, "size": 0.16, "speed": 7.5, "life": 7.0, "tints": [Color(0.80, 0.62, 0.28), Color(0.70, 0.68, 0.62)]},
	"soil": {"cells": [30], "motion": Motion.CHIP, "size": 0.22, "speed": 5.0, "life": 6.0, "tints": [Color(0.20, 0.13, 0.08), Color(0.28, 0.19, 0.12)]},
	"types": {"cells": [31], "motion": Motion.CHIP, "size": 0.16, "speed": 8.0, "life": 7.0, "tints": [Color(0.92, 0.90, 0.84)]},
	"straw": {"cells": [4, 12], "motion": Motion.SHEET, "size": 0.28, "speed": 5.0, "life": 7.0, "tints": [Color(0.74, 0.60, 0.30), Color(0.62, 0.48, 0.24)]},
	"sparks": {"cells": [23], "motion": Motion.SPARK, "size": 0.060, "speed": 14.0, "life": 0.9, "tints": [Color(1.0, 0.66, 0.24), Color(1.0, 0.86, 0.52)]},
	"water": {"cells": [22], "motion": Motion.DROP, "size": 0.13, "speed": 7.5, "life": 1.6, "tints": [Color(0.50, 0.60, 0.62), Color(0.66, 0.74, 0.75)]},
	"oil": {"cells": [22], "motion": Motion.DROP, "size": 0.17, "speed": 8.0, "life": 1.8, "tints": [OIL, Color(0.13, 0.09, 0.05)]},
}

static var _live: ImpactFx

var _bits: GPUParticles3D
var _bits_mat: ShaderMaterial
var _smoke: GPUParticles3D
var _splats: MultiMeshInstance3D
var _splat_mat: ShaderMaterial
var _oil_next := 0
var _hole_next := 0
var _splat_clock := 0.0
var _splat_fresh := 0.0
var _shatter_nodes: Array[MultiMeshInstance3D] = []
var _shatter_age := PackedFloat32Array()
var _shatter_next := 0
var _arcs: MultiMeshInstance3D
var _arc_mat: ShaderMaterial
var _arc_next := 0
var _arc_left := 0.0
var _lights: Array[OmniLight3D] = []
var _light_power := PackedFloat32Array()
var _light_next := 0
var _jets: Array[Dictionary] = []
var _later: Array[Dictionary] = []
var _budget := BITS_PER_FRAME
var _load := 0.0
var _bits_idle := 0.0
var _smoke_idle := 0.0
var _surface_of := {}
var _ray := PhysicsRayQueryParameters3D.new()
var _prop_ray := PhysicsRayQueryParameters3D.new()
var _ball := SphereShape3D.new()
var _prop_ball := PhysicsShapeQueryParameters3D.new()
var _sound_ms := {}


static func of(near: Node) -> ImpactFx:
	if _live != null and is_instance_valid(_live) and _live.is_inside_tree():
		return _live
	if near == null or not near.is_inside_tree():
		return null
	var tree := near.get_tree()
	_live = ImpactFx.new()
	_live.name = "ImpactFx"
	(tree.current_scene if tree.current_scene != null else near.get_parent()).add_child(_live)
	return _live


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	_ray.collision_mask = 1
	_prop_ray.collision_mask = PROP_LAYER
	_prop_ray.collide_with_areas = true
	_prop_ray.collide_with_bodies = false
	_prop_ray.hit_from_inside = true
	_prop_ball.shape = _ball
	_prop_ball.collision_mask = PROP_LAYER
	_prop_ball.collide_with_areas = true
	_prop_ball.collide_with_bodies = false
	_bits = _make_emitter(BITS, "fx_bits", "bits")
	_bits_mat = _bits.process_material as ShaderMaterial
	_smoke = _make_emitter(SMOKE, "fx_smoke", "smoke")
	_smoke.sorting_offset = 60.0
	_splats = _make_batch(OIL_SPLATS + HOLES, "fx_splat")
	_splat_mat = _splats.material_override as ShaderMaterial
	_splat_mat.set_shader_parameter(&"atlas", preload("res://assets/sprites/fx/splats.png"))
	_arcs = _make_batch(ARCS, "fx_arc")
	_arc_mat = _arcs.material_override as ShaderMaterial
	for i in SHATTERS:
		var s := _make_batch(SHARDS.x * SHARDS.y, "fx_shatter")
		for k in SHARDS.x * SHARDS.y:
			s.multimesh.set_instance_transform(k, Transform3D.IDENTITY)
			s.multimesh.set_instance_custom_data(k, Color(k % SHARDS.x, k / SHARDS.x, 0.0, 0.0))
		s.custom_aabb = AABB(Vector3(-22.0, -14.0, -22.0), Vector3(44.0, 28.0, 44.0))
		s.visible = false
		_shatter_nodes.append(s)
		_shatter_age.append(-1.0)
	for i in 3:
		var l := OmniLight3D.new()
		l.shadow_enabled = false
		l.visible = false
		add_child(l)
		_lights.append(l)
		_light_power.append(0.0)
	_warm_up.call_deferred()


func _make_emitter(count: int, shader: String, tex: String) -> GPUParticles3D:
	var run := ShaderMaterial.new()
	run.shader = load("res://shaders/%s_process.gdshader" % shader)
	var look := ShaderMaterial.new()
	look.shader = load("res://shaders/%s.gdshader" % shader)
	look.set_shader_parameter(&"atlas", load("res://assets/sprites/fx/%s.png" % tex))
	var quad := QuadMesh.new()
	quad.material = look
	var e := GPUParticles3D.new()
	e.amount = count
	e.lifetime = 600.0
	e.emitting = false
	e.fixed_fps = 0
	e.interpolate = false
	e.local_coords = false
	e.process_material = run
	e.draw_pass_1 = quad
	e.visibility_aabb = EVERYWHERE
	e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(e)
	return e


func _make_batch(count: int, shader: String) -> MultiMeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % shader)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -9000.0, 0.0)))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(0.0, 0.0, 0.0, 0.0))
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.custom_aabb = EVERYWHERE
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	return inst


func _warm_up() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := cam.global_position - cam.global_basis.z * 3.0 + cam.global_basis.y * 1.2
	for m in 5:
		_bit(0, m, at, Vector3.ZERO, 0.002, Color.WHITE, 0.2, at.y - 30.0)
	puff(at, Vector3.ZERO, 0.004, 0.2, Color(1.0, 1.0, 1.0, 0.02))
	_shatter_at(load("res://assets/sprites/fx/bits.png"), at, Vector2(0.003, 0.003), Vector3.ZERO, Vector3.ZERO, 0.0, 1.0)
	_shatter_age[0] = SHATTER_LIFE - 0.2
	arc(at, at + Vector3(0.0, 0.003, 0.0), 0.002, 0.2)


func _process(delta: float) -> void:
	_budget = BITS_PER_FRAME
	_load = maxf(0.0, _load - delta * float(BITS) / 6.0)
	_bits_mat.set_shader_parameter(&"hurry", 1.0 if _load < BITS * 0.55 else 5.0)
	_splat_clock += delta
	if _splat_fresh > 0.0:
		_splat_fresh -= delta
		_splat_mat.set_shader_parameter(&"now", _splat_clock)
	if _arc_left > 0.0:
		_arc_left -= delta
		_arc_mat.set_shader_parameter(&"now", _splat_clock)
	_arcs.visible = _arc_left > 0.0
	_bits_idle += delta
	_bits.visible = _bits_idle < 11.0
	_smoke_idle += delta
	_smoke.visible = _smoke_idle < 4.0
	for i in SHATTERS:
		if _shatter_age[i] < 0.0:
			continue
		_shatter_age[i] += delta
		if _shatter_age[i] >= SHATTER_LIFE:
			_shatter_age[i] = -1.0
			_shatter_nodes[i].visible = false
			continue
		(_shatter_nodes[i].material_override as ShaderMaterial).set_shader_parameter(&"age", _shatter_age[i])
	for i in _lights.size():
		if _light_power[i] > 0.0:
			_light_power[i] = maxf(0.0, _light_power[i] - delta * 4.6)
			_lights[i].light_energy = _light_power[i] * _light_power[i] * 5.0
			_lights[i].visible = _light_power[i] > 0.0
	_run_jets(delta)
	_run_later(delta)


func _run_later(delta: float) -> void:
	var i := _later.size() - 1
	while i >= 0:
		var q := _later[i]
		q["wait"] = float(q["wait"]) - delta
		if float(q["wait"]) <= 0.0:
			_later.remove_at(i)
			(q["run"] as Callable).call()
		i -= 1


func _run_jets(delta: float) -> void:
	var i := _jets.size() - 1
	while i >= 0:
		var j := _jets[i]
		j["left"] = float(j["left"]) - delta
		j["due"] = float(j["due"]) + delta * float(j["rate"]) * clampf(float(j["left"]) / float(j["span"]) + 0.25, 0.0, 1.0)
		var at: Vector3 = j["at"]
		var dir: Vector3 = j["dir"]
		while float(j["due"]) >= 1.0:
			j["due"] = float(j["due"]) - 1.0
			match String(j["kind"]):
				"water":
					scatter("water", at, dir * 0.9 + _rand_dir() * 0.22, 1, 1.0, float(j["ground"]))
				"steam":
					puff(at, dir * randf_range(3.0, 6.0) + _rand_dir() * 0.8, randf_range(1.0, 2.0), randf_range(0.7, 1.2), Color(0.80, 0.82, 0.82, 0.36), 1.4)
				"gas":
					puff(at, dir * randf_range(1.0, 2.0) + _rand_dir() * 0.5, randf_range(0.7, 1.3), randf_range(0.6, 1.0), Color(0.16, 0.15, 0.14, 0.62), 2.6)
					if randf() < 0.6:
						scatter("sparks", at, Vector3.UP * 0.5 + _rand_dir() * 0.4, 1, 0.5, float(j["ground"]))
				"power":
					if randf() < 0.24:
						scatter("sparks", at + _rand_dir() * 0.4, dir * 0.4 + Vector3.UP * 0.4, 9, 0.8, float(j["ground"]))
					var end := at + (_rand_dir() + Vector3(0.0, -0.3, 0.0)) * randf_range(1.0, 2.8)
					arc(at + _rand_dir() * 0.35, end, 0.8, 0.10)
					if randf() < 0.45:
						flash(at, Color(0.66, 0.78, 1.0), 0.62, 9.0)
					if randf() < 0.13:
						_sound("zap", 3, at, -3.0, 1.15)
		if float(j["left"]) <= 0.0:
			_jets.remove_at(i)
		i -= 1


func jet(kind: String, at: Vector3, dir: Vector3, span: float, rate: float, ground: float) -> void:
	if _jets.size() >= 7:
		_jets.pop_front()
	_jets.append({"kind": kind, "at": at, "dir": dir, "left": span, "span": span, "rate": rate, "due": 1.0, "ground": ground})


func _rand_dir() -> Vector3:
	return Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()


func _bit(cell: int, motion: int, at: Vector3, vel: Vector3, size: float, tint: Color, life: float, ground: float) -> void:
	if _budget <= 0:
		return
	_budget -= 1
	_load += life / 6.0
	_bits_idle = 0.0
	_bits.visible = true
	_bits.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * size), at), vel, tint, Color(float(cell + motion * 32), ground, life, randf()), EMIT_FLAGS)


func puff(at: Vector3, vel: Vector3, size: float, life: float, tint: Color, rise: float = 0.35) -> void:
	_smoke_idle = 0.0
	_smoke.visible = true
	_smoke.emit_particle(Transform3D(Basis.from_scale(Vector3.ONE * size), at), vel, tint, Color(float(randi() % 4), rise, life, randf()), EMIT_FLAGS)


func scatter(stuff: String, at: Vector3, push: Vector3, count: int, power: float, ground: float, spread: Vector3 = Vector3.ZERO) -> void:
	var s: Dictionary = STUFF[stuff]
	var cells: Array = s["cells"]
	var tints: Array = s["tints"]
	var speed := float(s["speed"]) * power
	var far := at.distance_squared_to(_eye()) > 3600.0
	for i in (ceili(count * 0.4) if far else count):
		var d := _rand_dir()
		d.y = absf(d.y) * 0.9 + 0.08
		var vel := (d * randf_range(0.35, 1.0) + push * randf_range(0.5, 1.25)) * speed
		var from := at + Vector3(randf_range(-1.0, 1.0) * spread.x, randf_range(-1.0, 1.0) * spread.y, randf_range(-1.0, 1.0) * spread.z)
		_bit(int(cells.pick_random()), int(s["motion"]), from, vel, float(s["size"]) * randf_range(0.7, 1.3), tints.pick_random(), float(s["life"]) * randf_range(0.7, 1.0), ground)


func sparks(at: Vector3, count: int, speed: float, tint: Color, size: float, life: float, out: Vector3 = Vector3.ZERO) -> void:
	var ground := at.y - 40.0
	for i in count:
		var d := (_rand_dir() + Vector3(0.0, 0.4, 0.0) + out).normalized()
		_bit(23, Motion.SPARK, at, d * randf_range(0.55, 1.25) * speed, size * randf_range(0.7, 1.2), tint, life * randf_range(0.75, 1.25), ground)


func dust(at: Vector3, normal: Vector3, count: int, power: float) -> void:
	var ground := find_ground(at + normal * 0.3)
	for i in maxi(1, count / 2):
		var side := (_rand_dir() + normal * 0.6).normalized()
		puff(at + side * 0.25, side * randf_range(2.4, 6.0) * power, randf_range(1.1, 2.2) * clampf(power, 0.6, 1.5), randf_range(0.6, 1.1), DUST)
	scatter("stone", at + normal * 0.15, normal * 0.5, maxi(2, count / 2), power * 0.8, ground)


func splash_up(at: Vector3, tint: Color, power: float) -> void:
	for i in roundi(46.0 * power):
		var side := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
		var vel := (side * randf_range(1.0, 4.5) + Vector3(0.0, randf_range(4.0, 13.0), 0.0)) * power
		_bit(22, Motion.DROP, at + side * 0.5, vel, randf_range(0.14, 0.30), tint.lightened(randf_range(0.0, 0.25)), randf_range(0.9, 1.7), at.y - 0.3)


func flash(at: Vector3, tint: Color, power: float, reach: float) -> void:
	var l := _lights[_light_next]
	_light_power[_light_next] = power
	_light_next = (_light_next + 1) % _lights.size()
	l.global_position = at
	l.light_color = tint
	l.omni_range = reach
	l.light_energy = power * power * 5.0
	l.visible = true


func arc(from: Vector3, to: Vector3, width: float, life: float) -> void:
	var along := to - from
	if along.length_squared() < 0.000001:
		return
	var mm := _arcs.multimesh
	mm.set_instance_transform(_arc_next, Transform3D(Basis(Vector3.RIGHT, along, Vector3.BACK), from))
	mm.set_instance_custom_data(_arc_next, Color(_splat_clock + life, 0.0, width, randf()))
	_arc_next = (_arc_next + 1) % ARCS
	_arc_left = maxf(_arc_left, life + 0.05)


func _eye() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam != null else Vector3.ZERO


func find_ground(at: Vector3, reach: float = 14.0) -> float:
	_ray.from = at
	_ray.to = at + Vector3(0.0, -reach, 0.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else at.y - 60.0


func get_surface(body: Object) -> int:
	var id := body.get_instance_id()
	if _surface_of.has(id):
		return _surface_of[id]
	var kind := _read_surface(body as Node)
	_surface_of[id] = kind
	return kind


func _takes_marks(body: Object) -> bool:
	return get_surface(body) > Surface.GATE


func _read_surface(body: Node) -> int:
	if body is ArenaBarrier or body != null and body.get_parent() is RollerShutter:
		return Surface.GATE
	if body == null or body is BreakableWall or body is CollapsingDeck or body is AnimatableBody3D:
		return Surface.NONE
	var up := body.get_parent()
	for k in 3:
		if up == null:
			break
		if up is MovingPiece or up is LiftCar or up is SteamLift or up is WaveArena or up is TriggerHatch:
			return Surface.NONE
		up = up.get_parent()
	for c in body.get_children():
		var m := c as MeshInstance3D
		if m == null or m.mesh == null:
			continue
		var mat := m.get_active_material(0)
		var tex: Texture2D = null
		if mat is BaseMaterial3D:
			tex = (mat as BaseMaterial3D).albedo_texture
		elif mat is ShaderMaterial:
			tex = (mat as ShaderMaterial).get_shader_parameter(&"tex_albedo") as Texture2D
		if tex == null:
			return Surface.METAL
		var called := tex.resource_path.get_file()
		if called.contains("metal") or called.contains("iron") or called.contains("rust"):
			return Surface.METAL
		if called.contains("plank") or called.contains("wood"):
			return Surface.WOOD
		return Surface.STONE
	return Surface.STONE


func _mark(first: int, count: int, next: int, cell: int, at: Vector3, normal: Vector3, size: float, tint: Color, drip: float, gloss: bool) -> int:
	var up := Vector3.UP
	if absf(normal.y) > 0.7:
		up = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU)
	var x := up.cross(normal).normalized()
	var y := normal.cross(x).normalized()
	var mirror := 1.0 if randf() < 0.5 else -1.0
	var lift := 0.012 + 0.004 * float(next % 8)
	var mm := _splats.multimesh
	mm.set_instance_transform(first + next, Transform3D(Basis(x * size * mirror, y * size, normal), at + normal * lift))
	mm.set_instance_color(first + next, tint)
	mm.set_instance_custom_data(first + next, Color(float(cell), _splat_clock, drip, 1.0 if gloss else 0.0))
	_splat_fresh = 9.0
	return (next + 1) % count


func _fits(at: Vector3, normal: Vector3, half: float) -> bool:
	var side := normal.cross(Vector3.UP if absf(normal.y) < 0.7 else Vector3.RIGHT).normalized()
	var other := normal.cross(side)
	var space := get_world_3d().direct_space_state
	for q: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var p := at + (side * q.x + other * q.y) * half
		_ray.from = p + normal * 0.3
		_ray.to = p - normal * 0.2
		var under := space.intersect_ray(_ray)
		if under.is_empty() or not _takes_marks(under["collider"]):
			return false
	return true


func splash_oil(hit: Dictionary, size: float, tint: Color = OIL, cells: Array = [0, 1, 2, 3, 4, 5]) -> void:
	if not is_instance_valid(hit["collider"]) or not _takes_marks(hit["collider"]):
		return
	var at: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	var s := size
	for k in 3:
		if _fits(at, n, s * 0.36):
			_oil_next = _mark(0, OIL_SPLATS, _oil_next, int(cells.pick_random()), at, n, s, tint, randf_range(0.12, 0.40) if absf(n.y) < 0.6 else 0.0, true)
			return
		s *= 0.58


func pool_oil(from: Vector3, size: float) -> void:
	_ray.from = from
	_ray.to = from + Vector3(0.0, -2.5, 0.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty() or not _takes_marks(hit["collider"]):
		return
	var at: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	for part: float in [1.0, 0.6]:
		if _fits(at, n, size * part * 0.36):
			_oil_next = _mark(0, OIL_SPLATS, _oil_next, 7, at, n, size * part, OIL, -3.5, true)
			return


func throw_oil(from: Vector3, dir: Vector3, reach: float, size: float) -> void:
	_ray.from = from
	_ray.to = from + dir * reach
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return
	var wait := from.distance_to(hit["position"]) / 24.0
	_later.append({"wait": wait, "run": splash_oil.bind(hit, size)})


func hit_enemy(at: Vector3, dir: Vector3, power: float) -> void:
	var ground := find_ground(at)
	var way := dir.normalized()
	scatter("oil", at, way * 0.75, clampi(int(3.0 + power * 9.0), 3, 14), 0.8 + power * 0.5, ground)
	if randf() < 0.35 + power:
		throw_oil(at, (way + _rand_dir() * 0.28).normalized(), 7.0 + power * 5.0, randf_range(0.5, 0.9) + power * 0.7)
	if randf() < 0.4:
		throw_oil(at, (Vector3.DOWN + way * 0.7 + _rand_dir() * 0.4).normalized(), 5.0, randf_range(0.4, 0.8))
	sparks(at, 2 + int(power * 5.0), 11.0, Color(1.0, 0.78, 0.42), 0.055, 0.34, -way * 0.6)


func burst_enemy(at: Vector3, push: Vector3, bulk: float) -> void:
	var ground := find_ground(at)
	var hard := clampf(push.length() / 30.0, 0.0, 1.4)
	var way := push.normalized() if push.length() > 1.0 else Vector3.ZERO
	scatter("oil", at, way * (0.5 + hard * 0.7) + Vector3(0.0, 0.25, 0.0), int(20.0 * bulk + 14.0 * hard), 1.15, ground, Vector3.ONE * 0.3)
	scatter("gears", at, way * 0.6, int(6.0 * bulk), 1.1, ground)
	for i in int(5.0 * bulk):
		throw_oil(at, (_rand_dir() + way * 1.3 * hard + Vector3(0.0, -0.15, 0.0)).normalized(), 7.0 + 5.0 * hard, randf_range(0.8, 1.7) * bulk)
	if way != Vector3.ZERO:
		throw_oil(at, (way + _rand_dir() * 0.12).normalized(), 9.0 + 9.0 * hard, 1.5 + 1.1 * bulk * hard)
	throw_oil(at, Vector3.DOWN, 6.0, 1.7 * bulk)
	for i in 3:
		puff(at, _rand_dir() * 2.4 + way * 3.0, randf_range(1.2, 2.2) * bulk, randf_range(0.7, 1.3), Color(0.17, 0.16, 0.15, 0.55), 1.0)


func slam_enemy(at: Vector3, normal: Vector3, speed: float, bulk: float) -> void:
	var hard := clampf(speed / 30.0, 0.2, 1.5)
	dust(at, normal, int(8.0 + 10.0 * hard), 0.8 + 0.5 * hard)
	scatter("oil", at, normal * 0.5, int(10.0 + 14.0 * hard), 0.9, find_ground(at + normal * 0.3))
	throw_oil(at + normal * 0.5, -normal, 2.5, (1.2 + 1.2 * hard) * bulk)
	_ray.from = at + normal * 0.4
	_ray.to = at - normal * 1.6
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if speed > 17.0 and not hit.is_empty() and get_surface(hit["collider"]) == Surface.STONE and _fits(hit["position"], hit["normal"], 0.7):
		_hole_next = _mark(OIL_SPLATS, HOLES, _hole_next, 11, hit["position"], hit["normal"], 1.6 + 0.8 * hard, Color.WHITE, 0.0, false)


func hit_wall(hit: Dictionary, dir: Vector3, power: float) -> void:
	if not is_instance_valid(hit["collider"]):
		return
	var kind := get_surface(hit["collider"])
	var at: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	if n.length_squared() < 0.5:
		n = -dir.normalized()
	var bounce := (dir.bounce(n) + n * 1.4).normalized()
	var ground := find_ground(at + n * 0.3)
	var near := at.distance_squared_to(_eye()) < 2500.0
	match kind:
		Surface.METAL, Surface.GATE:
			sparks(at + n * 0.05, 4 + int(power * 9.0), 10.0 + power * 6.0, Color(1.0, 0.74, 0.34), 0.055, 0.5, bounce)
			puff(at + n * 0.1, n * 1.6, 0.6 + power * 0.7, 0.6, Color(0.44, 0.43, 0.42, 0.34))
			if near:
				_sound("metal_hit", 3, at, -13.0 + power * 6.0, 1.35, 70)
		Surface.WOOD:
			scatter("wood", at + n * 0.05, bounce * 0.7, 2 + int(power * 7.0), 0.75, ground)
			puff(at + n * 0.1, n * 2.0, 0.7 + power * 0.8, 0.7, Color(0.48, 0.38, 0.28, 0.42))
			if near:
				_sound("wood_hit", 3, at, -13.0 + power * 6.0, 1.2, 70)
		_:
			var tint := DUST
			tint.a = 0.30 + 0.30 * minf(power, 1.0)
			puff(at + n * 0.12, n * (2.0 + power * 3.0) + _rand_dir() * 0.6, 0.8 + power * 1.3, 0.8 + power * 0.6, tint)
			if near and randf() < 0.35 + power:
				puff(at + n * 0.2, bounce * (4.0 + power * 6.0), 0.6 + power * 1.0, 0.6 + power * 0.5, tint)
			scatter("stone", at + n * 0.05, bounce * 0.9, 1 + int(power * 8.0), 0.62 + power * 0.3, ground)
			if randf() < 0.4 + power:
				sparks(at + n * 0.05, 1 + int(power * 3.0), 9.0, Color(1.0, 0.80, 0.48), 0.045, 0.3, bounce)
	if kind > Surface.GATE:
		var size := (0.34 + power * 0.62) * (0.5 if kind == Surface.METAL else 1.0) * randf_range(0.85, 1.15)
		_hole_next = _mark(OIL_SPLATS, HOLES, _hole_next, 10 if kind == Surface.METAL else (9 if randf() < 0.5 else 8), at, n, size, WOOD_TINTS[0] * 1.5 if kind == Surface.WOOD else Color.WHITE, 0.0, false)


func blast(at: Vector3, radius: float) -> void:
	var ground := find_ground(at + Vector3(0.0, 0.4, 0.0))
	var big := clampf(radius / 9.0, 0.3, 1.4)
	for i in int(9.0 * big) + 2:
		var d := _rand_dir()
		d.y = absf(d.y)
		puff(at + d * 0.6 * big, d * randf_range(4.0, 11.0) * big, randf_range(2.0, 4.2) * big, randf_range(0.8, 1.7), Color(0.30, 0.28, 0.26, 0.55) if i % 3 else Color(0.62, 0.59, 0.54, 0.45), 1.2)
	scatter("stone", at, Vector3(0.0, 0.7, 0.0), int(22.0 * big), 1.7, ground, Vector3.ONE * 0.4)
	sparks(at, int(20.0 * big), 22.0, Color(1.0, 0.62, 0.22), 0.075, 0.7)
	flash(at + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.72, 0.42), 0.9 * big, 8.0 + radius)
	_ray.from = at + Vector3(0.0, 0.5, 0.0)
	_ray.to = at + Vector3(0.0, -2.6, 0.0)
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	if not hit.is_empty() and _takes_marks(hit["collider"]) and _fits(hit["position"], hit["normal"], radius * 0.16):
		_hole_next = _mark(OIL_SPLATS, HOLES, _hole_next, 12, hit["position"], hit["normal"], radius * 0.5, Color.WHITE, 0.0, false)


func hit_props(from: Vector3, to: Vector3, amount: float, push: Vector3, limit: int = 3) -> int:
	var space := get_world_3d().direct_space_state
	var skip: Array[RID] = []
	var found := 0
	_prop_ray.from = from
	_prop_ray.to = to
	for k in limit:
		_prop_ray.exclude = skip
		var hit := space.intersect_ray(_prop_ray)
		if hit.is_empty():
			break
		skip.append(hit["rid"])
		var prop := hit["collider"] as PropSprite25D
		if prop != null:
			prop.take_hit(amount, hit["position"], push)
			found += 1
	return found


func hit_props_around(at: Vector3, radius: float, amount: float, push: float, away: Vector3 = Vector3.ZERO) -> int:
	_ball.radius = radius
	_prop_ball.transform = Transform3D(Basis.IDENTITY, at)
	var found := 0
	for hit in get_world_3d().direct_space_state.intersect_shape(_prop_ball, 24):
		var prop := hit["collider"] as PropSprite25D
		if prop == null or prop.is_broken():
			continue
		var mid := prop.get_middle()
		var way := away if away != Vector3.ZERO else (mid - at).normalized() + Vector3(0.0, 0.25, 0.0)
		prop.take_hit(amount * clampf(1.3 - mid.distance_to(at) / (radius * 1.6), 0.35, 1.0), mid.lerp(at, 0.3), way * push)
		found += 1
	return found


func hurt_prop(prop: PropSprite25D, info: Dictionary, at: Vector3, push: Vector3, part: float) -> void:
	var stuff: Dictionary = info["stuff"]
	var ground := _floor_of(prop)
	var way := push.normalized() * 0.5
	for k: String in stuff:
		scatter(k, at, way, maxi(1, int(ceilf(float(stuff[k]) * 0.16 * part))), 0.75, ground)
	puff(at, way * 3.0 + Vector3(0.0, 0.4, 0.0), 0.8 + 0.7 * part, 0.7, info.get("smoke", DUST))
	_play_prop(info, at, false)


func _floor_of(prop: PropSprite25D) -> float:
	return prop.global_position.y if prop.mount == PropSprite25D.Mount.STANDING else find_ground(prop.get_middle() + prop.global_basis.z * 0.3)


func break_prop(prop: PropSprite25D, info: Dictionary, tex: Texture2D, extent: Vector2, at: Vector3, push: Vector3) -> void:
	var stuff: Dictionary = info["stuff"]
	var mid := prop.get_middle()
	var on_wall := prop.mount == PropSprite25D.Mount.WALL
	var foot := prop.global_position
	if prop.mount != PropSprite25D.Mount.STANDING:
		foot = Vector3(mid.x, _floor_of(prop), mid.z)
	if on_wall:
		var out := prop.global_basis.z.normalized()
		push = push.slide(out) * 0.5 + out * clampf(push.length() * 0.3, 2.0, 5.0)
	var hard := clampf(push.length() / 16.0, 0.35, 2.4)
	var way := push.normalized() * minf(hard, 1.5) * 0.62
	var room := Vector3(extent.x * 0.32, extent.y * 0.32, extent.x * 0.32)
	if on_wall:
		room = (prop.global_basis.x.normalized() * room.x).abs() + Vector3(0.0, room.y, 0.0)
	elif prop.mount == PropSprite25D.Mount.FLOOR:
		room = (prop.global_basis.x.normalized() * room.x).abs() + (prop.global_basis.z.normalized() * room.y).abs()
	for k: String in stuff:
		scatter(k, mid, way, int(stuff[k]), 0.85 + 0.25 * hard, foot.y, room)
	var tint: Color = info.get("smoke", DUST)
	for i in int(info.get("puffs", 4)):
		puff(mid + Vector3(randf_range(-1.0, 1.0) * room.x, randf_range(-1.0, 1.0) * room.y, randf_range(-1.0, 1.0) * room.z), way * randf_range(2.0, 6.0) + _rand_dir() * 2.2, randf_range(2.0, 3.8), randf_range(0.8, 1.7), tint)
	if prop.mount != PropSprite25D.Mount.FLOOR:
		var base := mid - Vector3(0.0, extent.y * 0.5, 0.0)
		_shatter_at(tex, base, extent, push * 0.62, at - base, foot.y - base.y, _clear_way(mid, push), prop.get_shatter_side())
	if info.has("spill"):
		_ray.from = mid
		_ray.to = mid + Vector3(0.0, -extent.y - 1.0, 0.0)
		var floor_hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if not floor_hit.is_empty():
			splash_oil(floor_hit, maxf(extent.x, 1.2) * randf_range(1.1, 1.5), info["spill"], [7, 2, 0])
	if info.get("oily", false):
		for i in 5:
			throw_oil(mid, (_rand_dir() + way).normalized(), 7.0, randf_range(0.9, 1.7))
	match String(info.get("jet", "")):
		"water":
			jet("water", foot + Vector3(0.0, extent.y * 0.45, 0.0), Vector3(randf_range(-0.3, 0.3), 1.0, randf_range(-0.3, 0.3)), 2.6, 70.0, foot.y)
		"steam":
			jet("steam", foot + Vector3(0.0, extent.y * 0.5, 0.0), (Vector3(randf_range(-0.7, 0.7), 1.0, randf_range(-0.7, 0.7))).normalized(), 2.4, 20.0, foot.y)
			_sound("steam_hiss", 1, mid, -2.0, 1.0)
		"gas":
			jet("gas", foot + Vector3(0.0, extent.y * 0.4, 0.0), Vector3.UP, 2.6, 15.0, foot.y)
			flash(mid, Color(1.0, 0.62, 0.28), 0.8, 10.0)
		"power":
			jet("power", mid, Vector3.UP, 2.6 if info.get("zaps", false) else 1.3, 17.0, foot.y)
			flash(mid, Color(0.70, 0.82, 1.0), 1.0, 14.0)
			_sound("zap", 3, mid, 3.0, 0.95)
	_play_prop(info, mid, true)


func _clear_way(from: Vector3, push: Vector3) -> float:
	var flat := Vector3(push.x, 0.0, push.z)
	if flat.length_squared() < 0.01:
		return 3.0
	_ray.from = from
	_ray.to = from + flat.normalized() * 16.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
	return maxf(0.3, from.distance_to(hit["position"]) - 0.3) if not hit.is_empty() else 16.0


func _shatter_at(tex: Texture2D, foot: Vector3, extent: Vector2, push: Vector3, hit: Vector3, ground: float, reach: float, along: Vector3 = Vector3.ZERO) -> void:
	var side := along
	if side == Vector3.ZERO:
		var cam := get_viewport().get_camera_3d()
		side = cam.global_basis.x if cam != null else Vector3.RIGHT
	side = Vector3(side.x, 0.0, side.z).normalized()
	var s := _shatter_nodes[_shatter_next]
	_shatter_age[_shatter_next] = 0.0
	_shatter_next = (_shatter_next + 1) % SHATTERS
	s.global_position = foot
	s.visible = true
	var mat := s.material_override as ShaderMaterial
	mat.set_shader_parameter(&"tex", tex)
	mat.set_shader_parameter(&"size", extent)
	mat.set_shader_parameter(&"push", push.limit_length(26.0))
	mat.set_shader_parameter(&"side", side)
	mat.set_shader_parameter(&"hit", hit)
	mat.set_shader_parameter(&"ground", ground)
	mat.set_shader_parameter(&"reach", reach)
	mat.set_shader_parameter(&"age", 0.0)
	mat.set_shader_parameter(&"life", SHATTER_LIFE)


func _play_prop(info: Dictionary, at: Vector3, whole: bool) -> void:
	for k: String in info["sound"]:
		match k:
			"wood":
				_sound("wood_break" if whole else "wood_hit", 4 if whole else 3, at, 2.0 if whole else -4.0, 0.95 if whole else 1.15)
				if whole:
					KineticAudio.play_any_3d("wood_fall", 2, at, -3.0, 0.95, 0.38)
			"metal":
				_sound("metal_hit", 3, at, 3.0 if whole else -4.0, 0.82 if whole else 1.1)
				if whole:
					KineticAudio.play_any_3d("metal_fall", 2, at, -1.0, 0.95, 0.34)
			"glass":
				_sound("glass_break" if whole else "glass_hit", 6 if whole else 2, at, 3.0 if whole else -3.0, 1.05)
				if whole:
					KineticAudio.play_any_3d("glass_fall", 4, at, -3.0, 1.0, 0.36)
			"ceramic":
				_sound("glass_break", 6, at, 1.0 if whole else -8.0, 0.68)
				if whole:
					KineticAudio.play_any_3d("rock_fall", 3, at, -4.0, 1.25, 0.30)
			"stone":
				_sound("rock_break", 3, at, 3.0 if whole else -6.0, 1.05)
			"paper":
				_sound("paper_burst", 3, at, 2.0 if whole else -5.0, 1.0 if whole else 1.2)
			"cloth":
				_sound("paper_burst", 3, at, -3.0 if whole else -9.0, 0.62)


func _sound(stem: String, count: int, at: Vector3, vol: float, pitch: float, gap_ms: int = 45) -> void:
	var now := Time.get_ticks_msec()
	if now - int(_sound_ms.get(stem, -999)) < gap_ms:
		return
	_sound_ms[stem] = now
	KineticAudio.play_any_3d(stem, count, at, vol, pitch)
