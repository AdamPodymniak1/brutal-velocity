class_name MimicBody
extends Node3D


const LOOKS := {
	"fridge": {"tall": 2.795, "cut": 0.44},
	"locker": {"tall": 2.925, "cut": 0.50},
	"vending": {"tall": 2.743, "cut": 0.42},
	"cabinet": {"tall": 2.392, "cut": 0.52},
	"water_heater": {"tall": 3.224, "cut": 0.46},
	"phone_booth": {"tall": 3.445, "cut": 0.46},
}
const ROPES := 5
const SIZE := 0.43

static var _mouths: Dictionary = {}

var legs: BugLegs
var open: float = 0.0
var reach: float = 0.0
var reach_at: Vector3 = Vector3.ZERO
var shake: float = 0.0
var hop: float = 0.0
var tilt: float = 0.0
var hidden: bool = true
var tone: Color = Color.WHITE
var half: Vector2 = Vector2(0.8, 1.5)

var _whole: Sprite3D
var _pivot: Node3D
var _low: Sprite3D
var _lid: Node3D
var _top: Sprite3D
var _jaw_low: MeshInstance3D
var _jaw_top: MeshInstance3D
var _ropes: SinewString
var _t: float = 0.0
var _open: float = 0.0
var _cut: float = 1.0
var _wide: float = 1.0
var _shown: bool = false


func setup(kind: String) -> void:
	var info: Dictionary = LOOKS[kind]
	var tex := load(PropSprite25D.FOLDER % kind) as Texture2D
	var tall: float = info["tall"]
	var px := tall / float(tex.get_height())
	_wide = float(tex.get_width()) * px
	half = Vector2(_wide, tall) * 0.5
	var rows := tex.get_height()
	var low_rows := int(float(rows) * float(info["cut"]))
	_cut = float(low_rows) * px
	_whole = _card(tex, px)
	_whole.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_whole.offset = Vector2(0.0, float(rows) * 0.5)
	add_child(_whole)
	_pivot = Node3D.new()
	_pivot.top_level = true
	add_child(_pivot)
	_low = _card(tex, px)
	_low.region_enabled = true
	_low.region_rect = Rect2(0.0, float(rows - low_rows), float(tex.get_width()), float(low_rows))
	_low.offset = Vector2(0.0, float(low_rows) * 0.5)
	_pivot.add_child(_low)
	_lid = Node3D.new()
	_lid.position = Vector3(0.0, _cut, -0.30)
	_pivot.add_child(_lid)
	_top = _card(tex, px)
	_top.region_enabled = true
	_top.region_rect = Rect2(0.0, 0.0, float(tex.get_width()), float(rows - low_rows))
	_top.offset = Vector2(0.0, float(rows - low_rows) * 0.5)
	_top.position.z = 0.30
	_lid.add_child(_top)
	_jaw_low = _make_jaw(_wide, false)
	_jaw_low.position = Vector3(0.0, _cut, -0.04)
	_pivot.add_child(_jaw_low)
	_jaw_top = _make_jaw(_wide, true)
	_jaw_top.position = Vector3(0.0, 0.0, 0.26)
	_lid.add_child(_jaw_top)
	_ropes = SinewString.new()
	add_child(_ropes)
	_ropes.setup(ROPES)
	legs = BugLegs.new()
	legs.count = 4
	legs.size = SIZE
	legs.sound = "mimic_step_0%d"
	legs.sound_vol = -8.0
	add_child(legs)
	_show(false)


func _card(tex: Texture2D, px: float) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = px
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.alpha_scissor_threshold = 0.5
	s.shaded = true
	s.double_sided = true
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s


static func _make_jaw(wide: float, upper: bool) -> MeshInstance3D:
	var key := "%d_%s" % [int(wide * 20.0), upper]
	if not _mouths.has(key):
		BugArt._rng.seed = hash(key)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var s := -1.0 if upper else 1.0
		BugArt.box(st, Vector3(0.0, -0.11 * s, -0.12), Vector3(wide * 0.90, 0.22, 0.52), BugArt.MEAT.darkened(0.25))
		for i in 5:
			var x := lerpf(-0.40, 0.40, float(i) / 4.0) * wide
			BugArt.lump(st, Vector3(x, -0.02 * s, 0.10), Vector3(wide * 0.13, 0.12, 0.14), BugArt.RAW)
			BugArt.lump(st, Vector3(x * 0.8, 0.02 * s, -0.20), Vector3(wide * 0.12, 0.10, 0.14), BugArt.MEAT)
		var many := maxi(5, int(wide * 6.0))
		for i in many:
			var x := lerpf(-0.44, 0.44, (float(i) + (0.5 if upper else 0.0)) / float(many)) * wide
			var long := 0.20 + 0.16 * absf(sin(float(i) * 2.3 + (1.0 if upper else 0.0)))
			BugArt.tube(st, Vector3(x, 0.02 * s, 0.14), Vector3(x + 0.02, long * s, 0.20), 0.055, 0.004, 4, BugArt.BONE)
			if i % 2 == 0:
				BugArt.tube(st, Vector3(x, 0.02 * s, -0.12), Vector3(x, long * 0.8 * s, -0.08), 0.05, 0.004, 4, BugArt.BONE.darkened(0.2))
		if not upper:
			BugArt.pipe(st, [Vector3(0.0, 0.0, -0.14), Vector3(0.04, 0.16, 0.06), Vector3(-0.02, 0.12, 0.30), Vector3(0.06, -0.10, 0.44)], 0.15, 0.05, 6, BugArt.RAW)
		_mouths[key] = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _mouths[key]
	mi.material_override = BugArt.get_paint()
	return mi


func _show(alive: bool) -> void:
	_shown = alive
	_whole.visible = not alive
	_pivot.visible = alive
	_ropes.visible = alive
	if not alive:
		legs.rest()


func get_core() -> Vector3:
	return global_position + Vector3(0.0, 0.62, 0.0)


func update(delta: float, yaw: float, vel: Vector3) -> void:
	_t += delta
	_open = lerpf(_open, open, clampf(delta * 18.0, 0.0, 1.0))
	if hidden and _open < 0.03:
		if _shown:
			_show(false)
		_whole.position = Vector3(sin(_t * 77.0), 0.0, 0.0) * 0.035 * shake
		_whole.modulate = tone
		return
	if not _shown:
		_show(true)
		legs.wake(get_core(), Basis(Vector3.UP, yaw))
	var up := 0.0 if hidden else 0.34
	var pace := clampf(Vector2(vel.x, vel.z).length() / 8.0, 0.0, 1.3)
	var rise := up + absf(sin(_t * 11.0)) * 0.20 * pace + hop
	var turn := Basis.from_euler(Vector3(tilt, yaw + PI, sin(_t * 11.0) * 0.10 * pace + sin(_t * 63.0) * 0.05 * shake))
	_pivot.global_transform = Transform3D(turn, global_position + Vector3(sin(_t * 71.0) * 0.04 * shake, rise, 0.0))
	_lid.rotation.x = -_open * 1.02
	_lid.position.y = _cut + _open * 0.22
	for s: Sprite3D in [_low, _top]:
		s.modulate = tone
	var at := _pivot.global_transform
	var lid := _lid.global_transform
	for i in 2:
		var x := (-0.42 if i == 0 else 0.42) * _wide
		_ropes.lay(i, at * Vector3(x, _cut - 0.1, -0.12), lid * Vector3(x, 0.10, 0.16), 0.05, 0.0, 0.01, _t)
	for i in 3:
		if reach <= 0.01:
			_ropes.hide_row(2 + i)
		else:
			var from := at * Vector3((float(i) - 1.0) * 0.2, _cut + 0.1, 0.1)
			_ropes.lay(2 + i, from, from.lerp(reach_at + Vector3(sin(_t * 20.0 + i * 2.0), cos(_t * 23.0 + i), 0.0) * 0.22, reach), 0.055, 0.0, 0.10, _t + float(i))
	_ropes.push()
	legs.update(delta, get_core(), Basis(Vector3.UP, yaw), vel)
