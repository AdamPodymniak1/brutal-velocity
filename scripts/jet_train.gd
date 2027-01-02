@tool
class_name JetTrain
extends LiftCar


const CREAM: Material = preload("res://materials/train_cream.tres")
const RED: Material = preload("res://materials/train_red.tres")
const ALLOY: Material = preload("res://materials/train_steel.tres")
const WOOD: Material = preload("res://materials/bunker_planks.tres")
const FLAME: Shader = preload("res://shaders/jet_flame.gdshader")
const HALF := 1.75
const HIGH := 3.5
const BACK := 11.0
const FACE := -9.2
const TIP := -14.6
const SILL := 1.12
const HEAD := 2.62
const DOOR_Z := 4.6
const DOOR_W := 2.0
const WAGONS := 2
const WAGON_LONG := 20.0
const WAGON_GAP := 1.1
const DESK := Vector3(1.02, 1.16, -8.46)
const SMALL := 0.46
const STAND := Vector3(-0.34, 0.02, -7.35)
const ENGINE_AT := Vector3(1.02, 4.95, -7.2)
const ENGINE_R := 0.82
const ENGINE_LONG := 5.0
const LIT_AT := 2.95
const GO_AT := 3.5
const SHUT := Vector2(0.2, 1.5)
const PUSH := 8.5
const FASTEST := 72.0
const JOINT := 26.0
const WARM := Color(1.0, 0.76, 0.46)
const PORTAL := Vector3(4.66, 8.5, 0.34)
const PORTAL_Z := TIP - 1.62
const PORTAL_LOW := -1.88
const RAISE := Vector2(0.7, 3.1)

@export var has_portal: bool = true

var _leaf: Array[MeshInstance3D] = []
var _fans: Array[MeshInstance3D] = []
var _plumes: Array[MeshInstance3D] = []
var _plume_mat: ShaderMaterial
var _blaze: OmniLight3D
var _beam: SpotLight3D
var _start_sound: AudioStreamPlayer3D
var _roar: AudioStreamPlayer
var _gone: float = 0.0
var _clack: float = JOINT
var _spool: float = 0.0
var _quiet: float = 1.0
var _portal: AnimatableBody3D


func _get_button() -> Vector3:
	return DESK


func _get_stand(_at: Vector3) -> Vector3:
	return STAND


func _get_top_speed() -> float:
	return FASTEST


func _get_way() -> Vector3:
	return Vector3.FORWARD


func _ready() -> void:
	_leaf.clear()
	_fans.clear()
	_plumes.clear()
	super()
	(_door_col.shape as BoxShape3D).size = Vector3(0.2, HIGH, DOOR_W)
	_door_col.position = Vector3(HALF, HIGH * 0.5, DOOR_Z)
	if has_portal:
		_build_portal()
	if Engine.is_editor_hint():
		return
	_start_sound = AudioStreamPlayer3D.new()
	_start_sound.stream = load("res://assets/audio/aurora/jet_start.wav")
	_start_sound.bus = KineticAudio.BUS_WORLD
	_start_sound.unit_size = 24.0
	_start_sound.max_distance = 220.0
	_start_sound.position = Vector3(0.0, ENGINE_AT.y, ENGINE_AT.z)
	_car.add_child(_start_sound)
	_roar = AudioStreamPlayer.new()
	_roar.stream = KineticAudio.get_loop("res://assets/audio/aurora/jet_loop.wav")
	_roar.bus = KineticAudio.BUS_WORLD
	_roar.volume_linear = 0.0
	add_child(_roar)


func _build_portal() -> void:
	_portal = AnimatableBody3D.new()
	_portal.sync_to_physics = false
	_portal.collision_layer = 1
	_portal.collision_mask = 0
	_portal.add_to_group(&"no_wallrun")
	_portal.add_to_group(&"hollow")
	add_child(_portal)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = PORTAL
	col.shape = box
	_portal.add_child(col)
	var slats := 14
	for i in slats:
		var high := PORTAL.y / float(slats)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(PORTAL.x, high - 0.05, PORTAL.z - (0.10 if i % 2 == 0 else 0.0))
		mi.mesh = bm
		mi.material_override = MovingPaint.of(ALLOY if i > 1 else RED)
		mi.position.y = high * (float(i) + 0.5) - PORTAL.y * 0.5
		_portal.add_child(mi)
	_portal.position = Vector3(0.0, PORTAL_LOW + PORTAL.y * 0.5, PORTAL_Z)


func _build_sill() -> void:
	pass


func _build_panel() -> void:
	super()
	_switch.scale = Vector3.ONE * SMALL
	_switch.reach = Vector3(3.2, 3.4, 1.7) / SMALL
	_switch.reach_at = Vector3(-0.92, 0.0, 0.8) / SMALL
	_switch.rise = 0.0


func _pose_doors(shut: float) -> void:
	for i in _leaf.size():
		var s := -1.0 if i == 0 else 1.0
		_leaf[i].position = Vector3(HALF + 0.07, 1.28, DOOR_Z + s * lerpf(DOOR_W * 0.76, DOOR_W * 0.25, shut))


func _rod(from: Vector3, to: Vector3, thick: float, mat: Material) -> void:
	var way := to - from
	var mi := _add_box(Vector3(thick, thick, way.length()), (from + to) * 0.5, mat)
	mi.basis = Basis.looking_at(way.normalized(), Vector3.RIGHT if absf(way.normalized().y) > 0.98 else Vector3.UP)


func _tube(r0: float, r1: float, long: float, at: Vector3, mat: Material, sides: int = 16, open: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = r0
	cyl.bottom_radius = r1
	cyl.height = long
	cyl.radial_segments = sides
	cyl.rings = 1
	cyl.cap_top = not open
	cyl.cap_bottom = not open
	mi.mesh = cyl
	mi.material_override = MovingPaint.of(mat)
	mi.position = at
	mi.rotation.x = -PI * 0.5
	_car.add_child(mi)
	return mi


func _loft(slices: Array, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = (slices[0] as PackedVector3Array).size()
	for k in slices.size() - 1:
		var a: PackedVector3Array = slices[k]
		var b: PackedVector3Array = slices[k + 1]
		for i in n - 1:
			for p: Vector3 in [a[i], b[i], a[i + 1], a[i + 1], b[i], b[i + 1]]:
				st.set_uv(Vector2(p.z, p.x + p.y) * 0.2)
				st.add_vertex(p)
	st.generate_normals()
	st.generate_tangents()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = MovingPaint.of(mat)
	_car.add_child(mi)


static func _rim(z: float, wide: float, low: float, top: float, round_by: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.append(Vector3(-wide, low, z))
	for i in 9:
		var a := PI - PI * float(i) / 8.0
		out.append(Vector3(cos(a) * wide * lerpf(1.0, 0.86, sin(a) * round_by * 0.4), top - round_by + sin(a) * round_by, z))
	out.append(Vector3(wide, low, z))
	return out


func _build_shell() -> void:
	_build_body(FACE, BACK, true)
	_build_cab()
	_build_nose()
	for s: float in [-1.0, 1.0]:
		_build_engine(s)
	_build_pylon()
	var z := BACK + WAGON_GAP
	for k in WAGONS:
		_build_body(z, z + WAGON_LONG, false)
		_add_solid(Vector3(1.9, 2.5, WAGON_GAP + 0.1), Vector3(0.0, 1.35, z - WAGON_GAP * 0.5), DARK)
		z += WAGON_LONG + WAGON_GAP
	for i in 2:
		_leaf.append(_add_box(Vector3(0.10, 2.5, DOOR_W * 0.5), Vector3.ZERO, RED))
	_blaze = OmniLight3D.new()
	_blaze.light_color = Color(1.0, 0.55, 0.24)
	_blaze.omni_range = 26.0
	_blaze.light_energy = 0.0
	_blaze.position = Vector3(0.0, ENGINE_AT.y + 0.4, ENGINE_AT.z + ENGINE_LONG * 0.5 + 2.5)
	_car.add_child(_blaze)
	_beam = SpotLight3D.new()
	_beam.light_color = Color(1.0, 0.88, 0.66)
	_beam.light_energy = 9.0
	_beam.spot_range = 95.0
	_beam.spot_angle = 24.0
	_beam.shadow_enabled = false
	_beam.position = Vector3(0.0, 1.3, TIP - 0.3)
	_beam.rotation.x = -0.05
	_car.add_child(_beam)


func _build_body(z0: float, z1: float, lead: bool) -> void:
	var long := z1 - z0
	var mid := (z0 + z1) * 0.5
	_add_solid(Vector3(HALF * 2.0, 0.34, long), Vector3(0.0, -0.17, mid), DARK)
	_add_solid(Vector3(HALF * 2.0, 0.22, long), Vector3(0.0, HIGH + 0.11, mid), ALLOY)
	_loft([_rim(z0, HALF + 0.06, HIGH - 0.12, HIGH + 0.62, 0.62), _rim(z1, HALF + 0.06, HIGH - 0.12, HIGH + 0.62, 0.62)], CREAM)
	_add_box(Vector3(HALF * 2.0 - 0.1, 0.55, 0.1), Vector3(0.0, HIGH + 0.2, z1 - 0.06), CREAM)
	for s: float in [-1.0, 1.0]:
		var parts := [[z0, z1]]
		if lead and s > 0.0:
			parts = [[z0, DOOR_Z - DOOR_W * 0.5], [DOOR_Z + DOOR_W * 0.5, z1]]
		for q: Array in parts:
			var ln: float = q[1] - q[0]
			var m: float = (q[0] + q[1]) * 0.5
			_add_box(Vector3(0.14, SILL + 0.34, ln), Vector3(s * HALF, (SILL - 0.34) * 0.5, m), CREAM)
			_add_box(Vector3(0.18, 0.46, ln), Vector3(s * HALF, 0.66, m), RED)
			_add_box(Vector3(0.05, 1.0, ln - 0.1), Vector3(s * (HALF - 0.09), 0.5, m), WOOD)
			_add_shape(Vector3(0.2, HIGH, ln), Vector3(s * HALF, HIGH * 0.5, m))
			var n := maxi(1, int(ln / 1.9))
			for i in n + 1:
				_add_box(Vector3(0.15, HEAD - SILL, 0.34 if i > 0 and i < n else 0.5), Vector3(s * HALF, (SILL + HEAD) * 0.5, q[0] + ln * float(i) / float(n) + (0.25 if i == 0 else (-0.25 if i == n else 0.0))), CREAM)
		_add_box(Vector3(0.16, HIGH - HEAD, long), Vector3(s * HALF, (HIGH + HEAD) * 0.5, mid), CREAM)
		_add_box(Vector3(0.20, 0.10, long), Vector3(s * HALF, HEAD, mid), ALLOY)
		_add_box(Vector3(0.10, 0.72, long - 0.6), Vector3(s * (HALF - 0.05), -0.62, mid), ALLOY)
		_add_box(Vector3(0.34, 0.07, long - 2.6), Vector3(s * (HALF - 0.34), HEAD + 0.18, mid), ALLOY)
	for z: float in [z0 + 3.4, z1 - 3.4]:
		_build_bogie(z)
	_add_solid(Vector3(HALF * 2.0, HIGH, 0.16), Vector3(0.0, HIGH * 0.5, z1 - 0.08), CREAM)
	if not lead:
		_add_solid(Vector3(HALF * 2.0, HIGH, 0.16), Vector3(0.0, HIGH * 0.5, z0 + 0.08), CREAM)
	var benches := int((long - 7.0) / 2.5)
	for k in benches:
		var z := z1 - 2.0 - 2.5 * float(k)
		for s: float in [-1.0, 1.0]:
			if lead and s > 0.0 and absf(z - DOOR_Z) < DOOR_W * 0.5 + 0.9:
				continue
			if lead:
				_add_solid(Vector3(0.95, 0.12, 0.95), Vector3(s * 1.16, 0.46, z), WOOD)
			else:
				_add_box(Vector3(0.95, 0.12, 0.95), Vector3(s * 1.16, 0.46, z), WOOD)
			_add_box(Vector3(0.95, 0.9, 0.10), Vector3(s * 1.16, 0.95, z + 0.46), WOOD)
			_add_box(Vector3(0.10, 0.42, 0.8), Vector3(s * 0.78, 0.2, z), ALLOY)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.86, 0.60)
	glow.emission_enabled = true
	glow.emission = WARM
	glow.emission_energy_multiplier = 1.8
	for k in 3:
		var z := lerpf(z0 + 4.0, z1 - 3.0, float(k) / 2.0)
		_add_box(Vector3(0.34, 0.10, 0.34), Vector3(0.0, HIGH - 0.06, z), ALLOY)
		_add_box(Vector3(0.22, 0.12, 0.22), Vector3(0.0, HIGH - 0.16, z), glow)
		if lead or k == 1:
			var lamp := OmniLight3D.new()
			lamp.light_color = WARM
			lamp.light_energy = 1.1
			lamp.omni_range = 7.5
			lamp.position = Vector3(0.0, HIGH - 0.7, z)
			_car.add_child(lamp)


func _build_bogie(z: float) -> void:
	_add_box(Vector3(2.3, 0.34, 3.2), Vector3(0.0, -0.72, z), DARK)
	for s: float in [-1.0, 1.0]:
		_add_box(Vector3(0.16, 0.4, 3.3), Vector3(s * 1.02, -0.86, z), ALLOY)
		for q: float in [-1.05, 1.05]:
			var wheel := _tube(0.46, 0.46, 0.15, Vector3(s * 0.80, -0.98, z + q), ALLOY, 14)
			wheel.rotation = Vector3(0.0, 0.0, PI * 0.5)


func _build_cab() -> void:
	for s: float in [-1.0, 1.0]:
		_add_solid(Vector3(0.95, HIGH, 0.12), Vector3(s * 1.28, HIGH * 0.5, -4.4), WOOD)
		_rod(Vector3(s * HALF, SILL + 0.1, FACE - 0.9), Vector3(s * (HALF - 0.12), HEAD + 0.5, FACE + 0.35), 0.18, CREAM)
	_rod(Vector3(0.0, SILL + 0.1, FACE - 1.0), Vector3(0.0, HEAD + 0.5, FACE + 0.35), 0.11, CREAM)
	_add_box(Vector3(HALF * 2.0, 0.2, 0.3), Vector3(0.0, HEAD + 0.52, FACE + 0.34), ALLOY)
	_add_shape(Vector3(HALF * 2.0, HIGH, 0.24), Vector3(0.0, HIGH * 0.5, FACE - 0.05))
	_add_solid(Vector3(HALF * 2.0 - 0.2, 0.94, 0.5), Vector3(0.0, 0.47, FACE + 0.30), ALLOY)
	_add_box(Vector3(HALF * 2.0 - 0.1, 0.08, 1.2), Vector3(0.0, 0.97, FACE + 0.06), DARK)
	_add_box(Vector3(0.66, 0.96, 0.16), Vector3(DESK.x, 1.14, DESK.z - 0.09), DARK)
	for k in 6:
		var x := -1.34 + 0.30 * float(k)
		var dial := _tube(0.11, 0.11, 0.05, Vector3(x, 1.10, FACE + 0.44), ALLOY, 12)
		dial.rotation.x = -PI * 0.5 + 0.5
		var face := StandardMaterial3D.new()
		face.albedo_color = Color(0.82, 0.78, 0.62)
		face.emission_enabled = true
		face.emission = Color(0.50, 0.40, 0.20)
		var glass := _tube(0.085, 0.085, 0.02, Vector3(x, 1.112, FACE + 0.472), face, 12)
		glass.rotation.x = dial.rotation.x
	for s: float in [-1.0, 1.0]:
		_rod(Vector3(s * 1.25, 0.96, FACE + 0.35), Vector3(s * 1.25, 1.30, FACE + 0.52), 0.05, ALLOY)
		_add_box(Vector3(0.13, 0.10, 0.10), Vector3(s * 1.25, 1.33, FACE + 0.54), RED)


func _build_nose() -> void:
	var low := -0.34
	var slices := []
	for q: Array in [[FACE - 0.02, HALF + 0.07, SILL + 0.30, 0.25], [FACE - 1.1, HALF + 0.05, SILL + 0.22, 0.42], [-11.9, HALF - 0.08, 1.30, 0.55], [-13.2, HALF - 0.38, 1.02, 0.55], [-14.1, HALF - 0.85, 0.68, 0.45], [TIP, 0.42, 0.34, 0.25]]:
		slices.append(_rim(q[0], q[1], low, q[2], q[3]))
	slices.reverse()
	_loft(slices, CREAM)
	var belt := []
	for q: Array in [[FACE - 0.02, HALF + 0.11, 0.89], [FACE - 1.1, HALF + 0.09, 0.87], [-11.9, HALF - 0.03, 0.82], [-13.2, HALF - 0.32, 0.72], [-14.1, HALF - 0.78, 0.56], [TIP - 0.05, 0.47, 0.40]]:
		belt.append(PackedVector3Array([Vector3(-q[1], q[2] - 0.44, q[0]), Vector3(-q[1], q[2], q[0])]))
	belt.reverse()
	_loft(belt, RED)
	var other := []
	for line: PackedVector3Array in belt:
		other.append(PackedVector3Array([line[1] * Vector3(-1.0, 1.0, 1.0), line[0] * Vector3(-1.0, 1.0, 1.0)]))
	_loft(other, RED)
	_add_shape(Vector3(HALF * 1.8, 1.5, 5.0), Vector3(0.0, 0.45, -11.8))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.94, 0.78)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.90, 0.68)
	glow.emission_energy_multiplier = 3.0
	for s: float in [-1.0, 1.0]:
		_tube(0.30, 0.34, 0.5, Vector3(s * 0.84, 0.74, -13.42), ALLOY, 16)
		_tube(0.235, 0.235, 0.05, Vector3(s * 0.84, 0.74, -13.69), glow, 16)
	_tube(0.40, 0.46, 0.5, Vector3(0.0, 0.10, TIP - 0.05), ALLOY, 16)
	_tube(0.30, 0.30, 0.05, Vector3(0.0, 0.10, TIP - 0.32), glow, 16)
	for s: float in [-1.0, 1.0]:
		_rod(Vector3(s * 1.5, -0.75, -12.3), Vector3(0.0, -0.95, TIP - 0.5), 0.5, DARK)


func _build_pylon() -> void:
	for s: float in [-1.0, 1.0]:
		_rod(Vector3(s * 1.3, HIGH + 0.4, ENGINE_AT.z - 1.0), Vector3(s * ENGINE_AT.x, ENGINE_AT.y - ENGINE_R * 0.8, ENGINE_AT.z - 1.0), 0.34, ALLOY)
		_rod(Vector3(s * 1.3, HIGH + 0.4, ENGINE_AT.z + 1.2), Vector3(s * ENGINE_AT.x, ENGINE_AT.y - ENGINE_R * 0.8, ENGINE_AT.z + 1.2), 0.34, ALLOY)
	_loft([_rim(FACE + 0.1, 1.55, HIGH, HIGH + 0.66, 0.5), _rim(ENGINE_AT.z - 1.5, 1.45, HIGH, ENGINE_AT.y - 0.35, 0.5), _rim(ENGINE_AT.z + 1.7, 1.35, HIGH, ENGINE_AT.y - 0.35, 0.5), _rim(ENGINE_AT.z + 4.2, 1.2, HIGH, HIGH + 0.66, 0.4)], CREAM)
	_add_box(Vector3(0.9, 0.42, 3.4), Vector3(0.0, ENGINE_AT.y + 0.1, ENGINE_AT.z), ALLOY)
	_add_shape(Vector3(3.7, 1.8, ENGINE_LONG), Vector3(0.0, ENGINE_AT.y, ENGINE_AT.z))


func _build_engine(s: float) -> void:
	var at := Vector3(s * ENGINE_AT.x, ENGINE_AT.y, ENGINE_AT.z)
	var half := ENGINE_LONG * 0.5
	_tube(ENGINE_R, ENGINE_R, ENGINE_LONG * 0.62, at, CREAM, 20, true)
	_tube(ENGINE_R, ENGINE_R * 0.92, 0.55, at + Vector3(0.0, 0.0, -ENGINE_LONG * 0.31 - 0.27), ALLOY, 20, true).rotation.x = PI * 0.5
	_tube(ENGINE_R * 0.64, ENGINE_R, ENGINE_LONG * 0.24, at + Vector3(0.0, 0.0, ENGINE_LONG * 0.43), ALLOY, 20, true).rotation.x = PI * 0.5
	_tube(ENGINE_R * 0.80, ENGINE_R * 0.80, 0.06, at + Vector3(0.0, 0.0, -ENGINE_LONG * 0.30), DARK, 20)
	_tube(ENGINE_R * 0.60, ENGINE_R * 0.60, 0.06, at + Vector3(0.0, 0.0, half - 0.12), DARK, 20)
	var lip := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = ENGINE_R * 0.82
	ring.outer_radius = ENGINE_R * 1.06
	ring.rings = 22
	ring.ring_segments = 8
	lip.mesh = ring
	lip.material_override = MovingPaint.of(ALLOY)
	lip.rotation.x = PI * 0.5
	lip.position = at + Vector3(0.0, 0.0, -ENGINE_LONG * 0.31 - 0.5)
	_car.add_child(lip)
	for z: float in [-1.1, 0.0, 1.1]:
		var band := MeshInstance3D.new()
		var hoop := TorusMesh.new()
		hoop.inner_radius = ENGINE_R * 0.97
		hoop.outer_radius = ENGINE_R * 1.05
		hoop.rings = 20
		hoop.ring_segments = 5
		band.mesh = hoop
		band.material_override = MovingPaint.of(RED if z == 0.0 else ALLOY)
		band.rotation.x = PI * 0.5
		band.position = at + Vector3(0.0, 0.0, z)
		_car.add_child(band)
	var fan := MeshInstance3D.new()
	var blades := SurfaceTool.new()
	blades.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 15:
		var a := TAU * float(k) / 15.0
		var b := a + 0.26
		var r := ENGINE_R * 0.80
		for p: Vector3 in [Vector3(cos(a) * 0.2, sin(a) * 0.2, 0.0), Vector3(cos(a) * r, sin(a) * r, 0.05), Vector3(cos(b) * r, sin(b) * r, -0.08), Vector3(cos(a) * 0.2, sin(a) * 0.2, 0.0), Vector3(cos(b) * r, sin(b) * r, -0.08), Vector3(cos(b) * 0.2, sin(b) * 0.2, -0.05)]:
			blades.set_normal(Vector3.FORWARD)
			blades.add_vertex(p)
	fan.mesh = blades.commit()
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color(0.50, 0.50, 0.50)
	skin.metallic = 0.5
	skin.roughness = 0.55
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	fan.material_override = skin
	fan.position = at + Vector3(0.0, 0.0, -ENGINE_LONG * 0.31 - 0.10)
	_car.add_child(fan)
	_fans.append(fan)
	_tube(0.03, 0.24, 0.6, at + Vector3(0.0, 0.0, -ENGINE_LONG * 0.31 - 0.34), RED, 12)
	_tube(0.10, 0.34, 0.9, at + Vector3(0.0, 0.0, half + 0.1), DARK, 12).rotation.x = PI * 0.5
	if _plume_mat == null:
		_plume_mat = ShaderMaterial.new()
		_plume_mat.shader = FLAME
	var plume := MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.16
	cone.bottom_radius = ENGINE_R * 0.56
	cone.height = 1.0
	cone.radial_segments = 14
	cone.rings = 8
	cone.cap_top = false
	cone.cap_bottom = false
	plume.mesh = cone
	plume.material_override = _plume_mat
	plume.rotation.x = PI * 0.5
	plume.position = at + Vector3(0.0, 0.0, half)
	plume.visible = false
	plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_car.add_child(plume)
	_plumes.append(plume)


func press() -> void:
	super()
	if _t != 0.0:
		return
	_start_sound.play()
	KineticAudio.play_world_3d("train_horn", to_global(Vector3(0.0, 4.0, TIP)), -4.0, 1.0, 0.0, 30.0, 300.0, KineticAudio.BUS_WORLD)


func fade_hum(left: float) -> void:
	_quiet = left


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _t < 0.0 or _player == null or _player.console_open:
		return
	var before := _t
	_t += delta
	_pose_doors(smoothstep(SHUT.x, SHUT.y, _t))
	if before < SHUT.y and _t >= SHUT.y:
		KineticAudio.play_world_3d("gate_slam_shut", to_global(Vector3(HALF, 1.5, DOOR_Z)), -15.0, 1.2, 0.02, 12.0, 70.0, KineticAudio.BUS_WORLD)
	if _portal != null:
		if before < RAISE.x and _t >= RAISE.x:
			KineticAudio.play_world_3d("deck_lift_02", _portal.global_position, -3.0, 1.15, 0.0, 20.0, 110.0, KineticAudio.BUS_WORLD)
		_portal.position.y = PORTAL_LOW + PORTAL.y * 0.5 + (PORTAL.y + 0.3) * smoothstep(RAISE.x, RAISE.y, _t)
	_spool = smoothstep(0.3, LIT_AT, _t)
	for fan in _fans:
		fan.rotate_z(delta * lerpf(0.0, 47.0, _spool * _spool))
	var lit := smoothstep(LIT_AT, LIT_AT + 0.25, _t)
	var flick := 0.92 + 0.08 * sin(_t * 71.0) * sin(_t * 43.0)
	for plume in _plumes:
		plume.visible = lit > 0.01
		var long := lerpf(0.6, 5.6, lit) * flick * (1.0 + 0.5 * exp(-(_t - LIT_AT) * 2.2) * lit)
		plume.scale = Vector3(1.0, long, 1.0)
		plume.position.z = ENGINE_AT.z + ENGINE_LONG * 0.5 + long * 0.5 - 0.1
	_blaze.light_energy = 7.0 * lit * flick
	if before < LIT_AT and _t >= LIT_AT:
		_player._shake_trauma = maxf(_player._shake_trauma, 0.6)
	if _t >= GO_AT:
		_speed = move_toward(_speed, FASTEST, delta * PUSH * smoothstep(0.0, 1.2, _t - GO_AT))
		_gone += _speed * delta
		_clack -= _speed * delta
		if _clack <= 0.0:
			_clack += JOINT
			KineticAudio.play_world_3d("rail_clack", _car.to_global(Vector3(0.0, -0.6, -4.0)), -12.0 + 2.0 * randf(), 1.0, 0.05, 10.0, 60.0, KineticAudio.BUS_WORLD)
		_player._shake_trauma = maxf(_player._shake_trauma, lerpf(0.30, 0.13, smoothstep(0.0, 5.0, _t - GO_AT)))
	var sway := clampf(_speed / 40.0, 0.0, 1.0)
	_car.position = Vector3(0.0, 0.0, -_gone)
	_car.rotation = Vector3(sin(_t * 2.3) * 0.0016, 0.0, sin(_t * 1.7) * 0.0040) * sway
	if _t > 7.2 and not _roar.playing:
		_roar.play()
	_roar.volume_linear = minf(smoothstep(7.2, 9.0, _t) * 0.42, 0.42) * _quiet
	_start_sound.volume_linear = 0.85 * _quiet * (1.0 - smoothstep(8.0, 9.0, _t))
	var goal := _car.to_global(_stand)
	_player.global_position = _player.global_position.lerp(goal, clampf(delta * 6.0, 0.0, 1.0)) if _t < GO_AT - 0.4 else goal
