@tool
class_name RisingWater
extends Node3D


const TIDE: Material = preload("res://materials/bunker_tide.tres")
const JET: Material = preload("res://materials/bunker_jet.tres")
const FOAM: Material = preload("res://materials/bunker_foam.tres")
const STREAM: ShaderMaterial = preload("res://materials/bunker_stream.tres")
const STEEL: Material = preload("res://materials/bunker_steel.tres")
const WOOD: Material = preload("res://materials/bunker_planks.tres")
const GATE_SEC := 0.55
const GROAN_SEC := 5.0
const HORN_SEC := 6.5
const FLOW := Vector2(3.6, 8.5)
const FRONT_PACE := 1.5
const NEAR_JET := 24.0
const QUIET := -60.0
const RUSH_DB := -19.0
const BURST_DB := 2.0
const BURST_LEAD := 1.3
const DREAD_DB := -5.0
const PULSE_DB := Vector2(-12.0, -2.0)
const DROWN_SEC := 0.7
const DROWN_DEEP := 1.7
const DROWN_STEP := 0.1
const DEEP_DROP := 140.0
const CARRY_PACE := 1.25

@export var areas: Array[Rect2] = []
@export var area_caps: PackedFloat32Array = PackedFloat32Array()
@export var top: float = 24.0
@export var pace: float = 1.5
@export var delay_sec: float = 0.6
@export var start_at: PackedVector3Array = PackedVector3Array()
@export var start_size: PackedVector3Array = PackedVector3Array()
@export var start_level: PackedFloat32Array = PackedFloat32Array()
@export var hold_top: float = 1000.0
@export var open_from: float = 1000.0
@export var arena_id: String = ""
@export var stage_tops: PackedFloat32Array = PackedFloat32Array()
@export var stage_floors: PackedFloat32Array = PackedFloat32Array()
@export var stage_pace: float = 0.3
@export var stage_rush: float = 0.36
@export var last_pace: float = 1.0
@export var rafts: PackedVector3Array = PackedVector3Array()
@export var raft_caps: PackedFloat32Array = PackedFloat32Array()
@export var raft_size: Vector3 = Vector3(4.4, 0.5, 3.4)
@export var alarms: PackedVector3Array = PackedVector3Array()
@export var spouts: PackedVector3Array = PackedVector3Array()
@export var spout_girth: PackedFloat32Array = PackedFloat32Array()
@export var spout_stage: PackedInt32Array = PackedInt32Array()
@export var buoys: PackedVector3Array = PackedVector3Array()
@export var streams: Array[PackedVector3Array] = []
@export var stream_wide: float = 4.3
@export var gate_at: Vector3 = Vector3.ZERO
@export var gate_size: Vector3 = Vector3.ZERO

var _player: PlayerController
var _diver: WaterDiver
var _arena: WaveArena
var _foes: Array[KineticEnemy] = []
var _soaked: Dictionary = {}
var _foe_t: float = 0.0
var _boats: Array[AnimatableBody3D] = []
var _floats: Array[Node3D] = []
var _stage: int = -1
var _face: Node3D
var _plates: Array[MeshInstance3D] = []
var _pools: Array[StillWater] = []
var _gate: AnimatableBody3D
var _bulb: StandardMaterial3D
var _lamps: Array[OmniLight3D] = []
var _jets: Array[MeshInstance3D] = []
var _foams: Array[MeshInstance3D] = []
var _mists: Array[GPUParticles3D] = []
var _spans: PackedVector3Array = PackedVector3Array()
var _lows: PackedFloat32Array = PackedFloat32Array()
var _low_t: float = 0.0
var _tilts: PackedVector3Array = PackedVector3Array()
var _ribbons: Node3D
var _ribbon_mat: ShaderMaterial
var _rush: AudioStreamPlayer3D
var _dread: AudioStreamPlayer
var _pulse: AudioStreamPlayer
var _y: float = 0.0
var _run_t: float = -1.0
var _tense: float = 0.0
var _lead: float = 0.0
var _groan_t: float = 1.6
var _horn_t: float = 1.0
var _touched: int = -1
var _stood: float = 0.0
var _aboard: bool = false


func _ready() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_jets.clear()
	_foams.clear()
	_mists.clear()
	_lamps.clear()
	_boats.clear()
	_spans.clear()
	_lows.clear()
	_plates.clear()
	_face = Node3D.new()
	add_child(_face)
	for area in areas:
		for flip: bool in [false, true]:
			var mi := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = area.size
			plane.flip_faces = flip
			mi.mesh = plane
			mi.material_override = TIDE
			mi.position = Vector3(area.get_center().x, 0.0, area.get_center().y)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_face.add_child(mi)
			_plates.append(mi)
	_build_alarms()
	_build_jets()
	_build_streams()
	_build_rafts()
	_build_buoys()
	if gate_size != Vector3.ZERO:
		_build_gate()
	if Engine.is_editor_hint():
		return
	_rush = AudioStreamPlayer3D.new()
	_rush.stream = KineticAudio.get_loop("res://assets/audio/bunker/flood_rush.wav")
	_rush.bus = KineticAudio.BUS_WORLD
	_rush.unit_size = 7.0
	_rush.max_distance = 70.0
	_rush.volume_db = RUSH_DB
	add_child(_rush)
	_dread = _make_bed("flood_dread")
	_pulse = _make_bed("flood_pulse")
	add_to_group(&"resettable_set_pieces")
	add_to_group(WaterDiver.GROUP)
	_wake_diver.call_deferred()


func _wake_diver() -> void:
	_diver = WaterDiver.of(get_tree())
	_pools.clear()
	for n in get_tree().get_nodes_in_group(StillWater.LINKED):
		_pools.append(n as StillWater)
	for n in get_tree().get_nodes_in_group(&"wave_arenas"):
		if (n as WaveArena).arena_id == arena_id and not arena_id.is_empty():
			_arena = n as WaveArena


func _make_bed(key: String) -> AudioStreamPlayer:
	var bed := AudioStreamPlayer.new()
	bed.stream = KineticAudio.get_loop("res://assets/audio/bunker/%s.wav" % key)
	bed.bus = KineticAudio.BUS_AMBIENCE
	bed.volume_db = QUIET
	add_child(bed)
	return bed


func _build_rafts() -> void:
	for at in rafts:
		var boat := AnimatableBody3D.new()
		boat.sync_to_physics = false
		boat.collision_layer = 1
		boat.collision_mask = 0
		boat.add_to_group(&"no_wallrun")
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = raft_size
		col.shape = box
		boat.add_child(col)
		var planks := int(raft_size.x / 0.55)
		for i in planks:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(raft_size.x / float(planks) - 0.05, 0.14, raft_size.z)
			mi.mesh = bm
			mi.material_override = MovingPaint.of(WOOD)
			mi.position = Vector3((float(i) + 0.5) * raft_size.x / float(planks) - raft_size.x * 0.5, raft_size.y * 0.5 - 0.07, 0.0)
			boat.add_child(mi)
		for z: float in [-0.36, 0.0, 0.36]:
			var beam := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(raft_size.x, raft_size.y - 0.14, 0.34)
			beam.mesh = bm
			beam.material_override = MovingPaint.of(WOOD)
			beam.position = Vector3(0.0, -0.07, z * raft_size.z)
			boat.add_child(beam)
		boat.position = at + Vector3(0.0, raft_size.y * 0.5, 0.0)
		add_child(boat)
		_boats.append(boat)


func _build_buoys() -> void:
	_floats.clear()
	for at in buoys:
		var body := Node3D.new()
		body.position = at
		add_child(body)
		_floats.append(body)
		for part: Array in [[0.52, 0.52, 0.34, 0.0, SwitchPiece.TRIM], [0.30, 0.52, 0.30, 0.30, STEEL], [0.52, 0.30, 0.26, -0.28, STEEL], [0.07, 0.07, 0.9, 0.85, STEEL]]:
			var mi := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = part[0]
			cyl.bottom_radius = part[1]
			cyl.height = part[2]
			cyl.radial_segments = 14
			cyl.rings = 0
			mi.mesh = cyl
			mi.material_override = MovingPaint.of(part[4])
			mi.position.y = part[3]
			body.add_child(mi)
		var bulb := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.22, 0.24)
		bulb.mesh = bm
		bulb.material_override = _bulb
		bulb.position.y = 1.36
		body.add_child(bulb)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.22, 0.12)
		lamp.omni_range = 11.0
		lamp.light_energy = 0.0
		lamp.position.y = 1.7
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 45.0
		lamp.distance_fade_length = 15.0
		body.add_child(lamp)
		_lamps.append(lamp)


func _bob() -> void:
	for i in _floats.size():
		var up := maxf(buoys[i].y, _y + 0.10)
		var wave := _run_t * 1.7 + float(i) * 1.9
		var loose := 1.0 if up > buoys[i].y else 0.0
		_floats[i].position.y = up + 0.07 * sin(wave) * loose
		_floats[i].rotation = Vector3(0.10 * sin(wave * 0.8), 0.0, 0.12 * cos(wave)) * loose


func _is_due(i: int) -> bool:
	if i >= spout_stage.size() or spout_stage[i] < 0:
		return true
	return _arena != null and (_arena._completed or _arena._active and _arena.get_wave_now() >= spout_stage[i])


func _burst_pipe(loud: float, late: float = 0.0) -> void:
	var from := _player.global_position
	var best := INF
	var spot := from + Vector3(0.0, 3.0, 0.0)
	for i in spouts.size():
		if not _is_due(i):
			continue
		var at := to_global(spouts[i])
		var gap := at.distance_to(from)
		if gap < best:
			best = gap
			spot = at
	spot = from + (spot - from).limit_length(9.0)
	if late > 0.0:
		await get_tree().create_timer(late, false).timeout
		if _run_t < 0.0 and _stage < 1:
			return
	KineticAudio.play_world_3d("pipe_burst_01" if late <= 0.0 else "pipe_burst_02", spot, loud, 1.0, 0.03, 26.0, 140.0, KineticAudio.BUS_WORLD)


func _open_stage(step: int) -> void:
	if step <= _stage:
		return
	_stage = step
	if step == 0:
		return
	_player._shake_trauma = maxf(_player._shake_trauma, 0.45)
	_horn_t = 0.4
	_burst_pipe(BURST_DB - 8.0)
	_burst_pipe(BURST_DB - 16.0, 0.85)
	KineticAudio.play_world_3d("metal_moan_02", _player.global_position, -32.0, 0.75, 0.0, 30.0, 160.0, KineticAudio.BUS_WORLD)


func _build_alarms() -> void:
	_bulb = StandardMaterial3D.new()
	_bulb.emission_enabled = true
	_bulb.albedo_color = Color(0.3, 0.06, 0.04)
	_bulb.emission = Color(1.0, 0.20, 0.10)
	_bulb.emission_energy_multiplier = 0.05
	for at in alarms:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.34, 0.20, 0.34)
		mi.mesh = bm
		mi.material_override = _bulb
		mi.position = at
		add_child(mi)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.22, 0.12)
		lamp.omni_range = 15.0
		lamp.light_energy = 0.0
		lamp.position = at - Vector3(0.0, 0.5, 0.0)
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 50.0
		lamp.distance_fade_length = 15.0
		add_child(lamp)
		_lamps.append(lamp)


func _build_jets() -> void:
	for at in spouts:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.13
		cyl.bottom_radius = 0.27
		cyl.height = 1.0
		cyl.radial_segments = 10
		cyl.rings = 0
		cyl.cap_top = false
		cyl.cap_bottom = false
		mi.mesh = cyl
		mi.material_override = JET
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = at
		mi.visible = false
		add_child(mi)
		_jets.append(mi)
		var foam := MeshInstance3D.new()
		var disc := PlaneMesh.new()
		disc.size = Vector2(1.9, 1.9)
		foam.mesh = disc
		foam.material_override = FOAM
		foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		foam.visible = false
		add_child(foam)
		_foams.append(foam)
		var mist := WaterDiver.make_spray(64, 0.62, 4.6, 48.0, Vector3(0.24, 0.03, 0.24))
		add_child(mist)
		_mists.append(mist)


func _find_spans() -> void:
	var space := get_world_3d().direct_space_state
	for i in spouts.size():
		var from := to_global(spouts[i])
		var up := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 9.0, 1))
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * DEEP_DROP, 1))
		var high := to_local(up.position).y if not up.is_empty() else spouts[i].y + 2.0
		var low := to_local(down.position).y if not down.is_empty() else spouts[i].y - 1.4
		_spans.append(Vector3(high, low, 0.0))
		_lows.append(low)
		_tilts.append(down.normal if not down.is_empty() else Vector3.UP)
		var mouth := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.30
		cyl.bottom_radius = 0.20
		cyl.height = 0.22
		cyl.radial_segments = 12
		mouth.mesh = cyl
		mouth.material_override = STEEL
		mouth.position = Vector3(spouts[i].x, high - 0.10, spouts[i].z)
		add_child(mouth)


func _build_streams() -> void:
	_ribbons = Node3D.new()
	_ribbons.visible = false
	add_child(_ribbons)
	_ribbon_mat = STREAM.duplicate() as ShaderMaterial
	for path in streams:
		if path.size() < 2:
			continue
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		var last := path.size() - 1
		for i in path.size():
			var way := path[mini(i + 1, last)] - path[maxi(i - 1, 0)]
			var side := Vector3(way.x, 0.0, way.z).normalized().cross(Vector3.UP) * stream_wide * 0.5
			left.append(path[i] - side)
			right.append(path[i] + side)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var gone := 0.0
		var row := 0
		for i in last:
			var step := path[i + 1] - path[i]
			var ln := step.length()
			var steep := clampf(absf(step.y) / maxf(ln, 0.01) / 0.13, 0.0, 1.0)
			var cuts := maxi(1, int(ln))
			for k in cuts + 1:
				var f := float(k) / float(cuts)
				var at := gone + ln * f / lerpf(FLOW.x, FLOW.y, steep)
				for pair: Array in [[left, 0.0], [right, 1.0]]:
					var line: PackedVector3Array = pair[0]
					tool.set_color(Color(steep, 0.0, 0.0))
					tool.set_uv(Vector2(pair[1], at))
					tool.set_normal(Vector3.UP)
					tool.add_vertex(line[i].lerp(line[i + 1], f) + Vector3(0.0, 0.035 + 0.085 * steep, 0.0))
				if k > 0:
					for q: int in [-2, -1, 0, -1, 1, 0]:
						tool.add_index(row + q)
				row += 2
			gone += ln / lerpf(FLOW.x, FLOW.y, steep)
		var mi := MeshInstance3D.new()
		mi.mesh = tool.commit()
		mi.material_override = _ribbon_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ribbons.add_child(mi)


func _build_gate() -> void:
	_gate = AnimatableBody3D.new()
	_gate.sync_to_physics = false
	_gate.collision_layer = 1
	_gate.collision_mask = 0
	_gate.add_to_group(&"no_wallrun")
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = gate_size
	col.shape = box
	_gate.add_child(col)
	for part: Array in [[gate_size, 0.0, SwitchPiece.PLATE], [Vector3(gate_size.x + 0.02, 0.64, gate_size.z + 0.10), 0.3 - gate_size.y * 0.5, SwitchPiece.TRIM], [Vector3(gate_size.x + 0.01, 0.3, gate_size.z + 0.16), 0.0, SwitchPiece.STEEL]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = part[0]
		mi.mesh = bm
		mi.material_override = MovingPaint.of(part[2])
		mi.position.y = part[1]
		_gate.add_child(mi)
	add_child(_gate)
	_pose_gate(0.0)


func _pose_gate(shut: float) -> void:
	_gate.position = gate_at + Vector3(0.0, gate_size.y * (0.5 + 0.98 * (1.0 - shut * shut)), 0.0)


func reset_set_piece() -> void:
	if _gate != null:
		_pose_gate(0.0)
	_run_t = -1.0
	_stage = -1
	_low_t = 0.0
	_set_level(0.0)
	for pool in _pools:
		pool.set_tide(-INF)
	_tense = 0.0
	_touched = -1
	_groan_t = 1.6
	_horn_t = 1.0
	_soaked.clear()
	_ribbons.visible = false
	for i in _jets.size():
		_jets[i].visible = false
		_foams[i].visible = false
		_mists[i].emitting = false
	for lamp in _lamps:
		lamp.light_energy = 0.0
	_bulb.emission_energy_multiplier = 0.05
	_float(0.0)
	_rush.stop()
	for bed: AudioStreamPlayer in [_dread, _pulse]:
		bed.stop()
		bed.volume_db = QUIET


func get_surface(point: Vector3) -> float:
	if _run_t < 0.0:
		return -INF
	var at := to_local(point)
	if at.y > _y + 8.0 or not _is_inside(at):
		return -INF
	return global_position.y + _y


func is_wet(point: Vector3) -> bool:
	return _run_t >= 0.0 and _on_stream(to_local(point))


func _is_open(which: int) -> bool:
	return which >= area_caps.size() or area_caps[which] <= 0.0 or _y < area_caps[which]


func _set_level(to: float) -> void:
	_y = to
	_face.position.y = to
	for i in _plates.size():
		_plates[i].visible = _is_open(i / 2)
	for pool in _pools:
		if is_instance_valid(pool):
			pool.set_tide(global_position.y + to)


func _is_inside(at: Vector3) -> bool:
	for i in areas.size():
		if _is_open(i) and areas[i].has_point(Vector2(at.x, at.z)):
			return true
	return false


func _find_start(at: Vector3) -> int:
	for i in start_at.size():
		var q := (at - start_at[i]).abs()
		if q.x < start_size[i].x * 0.5 and q.y < start_size[i].y * 0.5 and q.z < start_size[i].z * 0.5:
			return i
	return -1


func _start(which: int) -> void:
	_stood = to_local(_player.global_position).y
	_run_t = 0.0 if which == 0 else GATE_SEC + 0.01
	_lead = BURST_LEAD if which == 0 else 0.0
	_set_level(start_level[which] if which < start_level.size() else 0.0)
	if which > 0 and _gate != null:
		_pose_gate(1.0)
	_ribbons.visible = true
	_rush.play()
	_dread.play()
	_pulse.play()
	if which > 0:
		return
	_player._shake_trauma = maxf(_player._shake_trauma, 0.6)
	_burst_pipe(BURST_DB)
	_burst_pipe(BURST_DB - 13.0, 1.05)
	KineticAudio.play_world_3d("metal_moan_02", _player.global_position, -16.0, 0.8, 0.0, 30.0, 160.0, KineticAudio.BUS_WORLD)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().root.find_child("Player", true, false) as PlayerController
		return
	if _spans.size() < spouts.size():
		_find_spans()
	if _player.console_open:
		return
	var at := to_local(_player.global_position)
	if _run_t < 0.0:
		var which := _find_start(at) if not _player.is_dead else -1
		if which >= 0:
			_start(which)
		return
	var before := _run_t
	_run_t += delta
	if _gate != null and before < GATE_SEC:
		_pose_gate(minf(_run_t / GATE_SEC, 1.0))
		if _run_t >= GATE_SEC:
			KineticAudio.play_world_3d("gate_slam_shut", to_global(gate_at), -5.0, 0.8, 0.0, 30.0, 160.0, KineticAudio.BUS_WORLD)
	if _run_t > delay_sec:
		_rise(at, delta)
	var inside := _is_inside(at) and at.y < top + 8.0
	_show_flood(at)
	_sound_flood(at, inside, delta)
	if _player.is_dead:
		return
	_soak_player(at)
	_foe_t += delta
	if _foe_t >= DROWN_STEP:
		_drown_foes(_foe_t)
		_foe_t = 0.0


func _rise(at: Vector3, delta: float) -> void:
	var goal := minf(top, hold_top)
	if _player.is_on_floor():
		_stood = at.y
	var gap := minf(at.y, _stood + 0.6) - _y
	var speed := pace * clampf(remap(gap, -0.9, 3.4, 0.14, 2.8), 0.14, 2.8)
	if _y > open_from and _stood > open_from + 0.5:
		speed = pace * (0.8 if gap < -0.9 else clampf(remap(gap, 0.8, 5.0, 0.12, 2.6), 0.12, 2.6))
	if _aboard:
		speed = maxf(speed, CARRY_PACE)
	elif _stood <= open_from + 0.5:
		goal = minf(goal, open_from + 1.0)
	if _arena != null and not stage_tops.is_empty() and (_arena._active or _arena._completed):
		var step := clampi(_arena.get_wave_now(), 0, stage_tops.size() - 1)
		goal = top if _arena._completed else stage_tops[step]
		speed = last_pace if _arena._completed else stage_pace
		if not _arena._completed and step < stage_floors.size() and _y < stage_floors[step] - 0.5:
			speed = stage_rush
		_open_stage(stage_tops.size() if _arena._completed else step)
	if _y >= goal:
		return
	_set_level(minf(goal, _y + speed * delta))
	_float(delta)


func _float(delta: float) -> void:
	_aboard = false
	for i in _boats.size():
		var boat := _boats[i]
		var home := rafts[i] + Vector3(0.0, raft_size.y * 0.5, 0.0)
		var was := boat.position
		var most := raft_caps[i] - raft_size.y * 0.5 if i < raft_caps.size() else INF
		boat.position.y = clampf(_y - raft_size.y * 0.5 + 0.34, home.y, maxf(home.y, most))
		if delta <= 0.0 or boat.position == was:
			continue
		var on := _player.global_position - boat.global_position
		if _player.is_on_floor() and absf(on.x) < raft_size.x * 0.5 + 0.3 and absf(on.z) < raft_size.z * 0.5 + 0.3 and absf(on.y - raft_size.y * 0.5) < 0.4:
			_player.global_position.y += boat.position.y - was.y
			_aboard = true


func _collect_foes() -> void:
	_foes.clear()
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e.arena_id == arena_id:
			_foes.append(e)


func _drown_foes(step: float) -> void:
	if _arena == null or not (_arena._active or _arena._completed):
		return
	_collect_foes()
	for e in _foes:
		if not e.is_alive or not e.is_spawned:
			continue
		var at := to_local(e.global_position)
		if _y - at.y < DROWN_DEEP or not _is_inside(at):
			_soaked.erase(e)
			continue
		_soaked[e] = float(_soaked.get(e, 0.0)) + step
		if _soaked[e] < DROWN_SEC:
			continue
		_soaked.erase(e)
		KineticAudio.play_world_3d("splash_big", Vector3(e.global_position.x, global_position.y + _y, e.global_position.z), -9.0, 0.8, 0.08, 12.0, 80.0, KineticAudio.BUS_WORLD)
		e.drown()


func _show_flood(at: Vector3) -> void:
	var beat := 0.35 + 0.65 * absf(sin(_run_t * 3.2))
	for lamp in _lamps:
		lamp.light_energy = 1.9 * beat
	_bulb.emission_energy_multiplier = 3.0 * beat
	_bob()
	_ribbon_mat.set_shader_parameter(&"front", _run_t * FRONT_PACE)
	_ribbon_mat.set_shader_parameter(&"tide", global_position.y + _y)
	var fresh := _run_t >= _low_t
	if fresh:
		_low_t = _run_t + 0.1
	for i in _jets.size():
		var high := _spans[i].x - 0.18
		if fresh:
			var rest := to_global(Vector3(spouts[i].x, maxf(_spans[i].y, _y) + 0.05, spouts[i].z))
			_lows[i] = maxf(_spans[i].y, WaterDiver.surface_at(get_tree(), rest) - global_position.y)
		var low := _lows[i]
		var open := high - low > 0.12 and _is_due(i)
		var close := open and Vector2(spouts[i].x - at.x, spouts[i].z - at.z).length() < NEAR_JET and absf(low - at.y) < NEAR_JET * 0.5
		_jets[i].visible = open
		_foams[i].visible = open
		if _mists[i].emitting != close:
			_mists[i].emitting = close
		if not open:
			continue
		var girth := spout_girth[i] if i < spout_girth.size() else 1.0
		var broad := clampf(1.0 + (high - low - 4.0) * 0.05, 1.0, 2.0) * girth
		_jets[i].scale = Vector3(broad, high - low, broad)
		_jets[i].position.y = (high + low) * 0.5
		var flat := low > _spans[i].y + 0.01
		var up := Vector3.UP if flat else _tilts[i]
		_foams[i].position = Vector3(spouts[i].x, low, spouts[i].z) + up * 0.055
		_foams[i].basis = Basis(Quaternion(Vector3.UP, up)).scaled(Vector3.ONE * sqrt(broad))
		_mists[i].position = _foams[i].position


func _sound_flood(at: Vector3, inside: bool, delta: float) -> void:
	_lead = maxf(0.0, _lead - delta)
	_tense = move_toward(_tense, 1.0 if inside and not _player.is_dead and _lead <= 0.0 else 0.0, delta / (1.6 if inside else 3.0))
	var spot := Vector3(at.x, maxf(_y, at.y - 3.0), at.z)
	var best := 9.0
	for i in _jets.size():
		var far := Vector2(spouts[i].x - at.x, spouts[i].z - at.z).length() + absf(_lows[i] - at.y)
		if _jets[i].visible and far < best:
			best = far
			spot = Vector3(spouts[i].x, _lows[i] + 0.6, spouts[i].z)
	_rush.position = _rush.position.lerp(spot, clampf(delta * 6.0, 0.0, 1.0))
	_rush.volume_db = lerpf(QUIET, RUSH_DB, sqrt(_tense))
	var close := clampf(1.0 - (at.y + 1.3 - _y) / 4.0, 0.0, 1.0)
	_dread.volume_db = lerpf(QUIET, DREAD_DB + 3.0 * close, sqrt(_tense))
	_pulse.volume_db = lerpf(QUIET, lerpf(PULSE_DB.x, PULSE_DB.y, close), sqrt(_tense))
	_pulse.pitch_scale = move_toward(_pulse.pitch_scale, lerpf(0.94, 1.34, close), delta * 0.35)
	if _tense < 0.3:
		return
	_groan_t -= delta
	if _groan_t <= 0.0:
		_groan_t = GROAN_SEC * randf_range(0.8, 1.4)
		KineticAudio.play_world_3d("metal_moan_0%d" % randi_range(1, 2), _player.global_position + Vector3(randf_range(-6.0, 6.0), 4.0, randf_range(-6.0, 6.0)), -13.0, randf_range(0.7, 0.95), 0.0, 14.0, 80.0, KineticAudio.BUS_WORLD)
	_horn_t -= delta
	if _horn_t <= 0.0 and not alarms.is_empty():
		_horn_t = HORN_SEC
		var pick := alarms[0]
		for spot2 in alarms:
			if absf(spot2.distance_to(at) - 22.0) < absf(pick.distance_to(at) - 22.0):
				pick = spot2
		KineticAudio.play_world_3d("flood_horn", to_global(pick), -14.0, 0.94, 0.0, 12.0, 90.0, KineticAudio.BUS_WORLD)


func _on_stream(at: Vector3) -> bool:
	for path in streams:
		for i in path.size() - 1:
			var near := Geometry3D.get_closest_point_to_segment(at, path[i], path[i + 1])
			if absf(near.y - at.y) < 0.35 and Vector2(near.x - at.x, near.z - at.z).length() < stream_wide * 0.5:
				return true
	return false


func _soak_player(at: Vector3) -> void:
	var hit := -1
	for i in spouts.size():
		if _jets[i].visible and Vector2(spouts[i].x - at.x, spouts[i].z - at.z).length() < 0.75 and at.y > _spans[i].y - 0.6 and at.y < _spans[i].x:
			hit = i
	if hit >= 0 and _diver != null:
		_diver.soak(1.0)
		if hit != _touched:
			KineticAudio.play_world_3d("splash_out", _player.global_position, -14.0, 1.1, 0.08, 8.0, 50.0, KineticAudio.BUS_WORLD)
	_touched = hit
