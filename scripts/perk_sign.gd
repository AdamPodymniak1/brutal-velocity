@tool
class_name PerkSign
extends RefCounted


const RIDE := 9
const CELL := 48.0
const HUD_CELL := 36.0
const GUN_ICON := Vector2(60.0, 30.0)
const BOARD: Shader = preload("res://shaders/perk_sign.gdshader")
const COLORS: Array[Color] = [
	Color(0.10, 0.44, 0.44),
	Color(0.24, 0.48, 0.70),
	Color(0.80, 0.38, 0.10),
	Color(0.68, 0.14, 0.10),
	Color(0.86, 0.63, 0.13),
	Color(0.38, 0.26, 0.56),
	Color(0.20, 0.48, 0.25),
	Color(0.86, 0.80, 0.64),
	Color(0.46, 0.47, 0.47),
	Color(0.62, 0.16, 0.10),
]
const POSES: Array[int] = [1, 1, 2, 1, 2, 2, 1, 1, 2, 1]
const HELD: Array[int] = [0, 1, 2, 5, 6]
const HINTS: Array[String] = [
	"FLY WHERE YOU AIM",
	"DIVE FAST, THEN SOAR",
	"LEAP, DIVE, LET GO LATE",
	"THROW IT, FLY THROUGH IT",
	"SMASH THROUGH WALLS",
	"LET GO AND YOU ARE THERE",
	"GO BACK IN TIME",
	"PRESS TWICE ON THE BEAT",
	"MAKE A FLOOR OR A WALL",
	"JUMP ON YOUR ROCKET",
]

static var _sheets: Dictionary = {}
static var _icons: Dictionary = {}


static func get_color(sign: int) -> Color:
	return COLORS[sign] if sign >= 0 and sign < COLORS.size() else Color(0.76, 0.78, 0.78)


static func get_sheet(sign: int) -> Texture2D:
	var id := clampi(sign, 0, RIDE)
	if not _sheets.has(id):
		_sheets[id] = load("res://assets/sprites/perks/sign_%d.png" % id)
	return _sheets[id]


static func get_frame(pose: int) -> Rect2:
	return Rect2(float(pose) * CELL, 0.0, CELL, CELL)


static func get_hud_sheet(sign: int) -> Texture2D:
	var id := clampi(sign, 0, RIDE)
	if not _icons.has(id):
		_icons[id] = load("res://assets/sprites/perks/hud_%d.png" % id)
	return _icons[id]


static func get_hud_frame(pose: int) -> Rect2:
	return Rect2(float(pose) * HUD_CELL, 0.0, HUD_CELL, HUD_CELL)


static func get_gun_icon(perk: int) -> Texture2D:
	var id := clampi(perk, 0, 8)
	if not _icons.has(id + 100):
		_icons[id + 100] = load("res://assets/sprites/perks/gun_%d.png" % id)
	return _icons[id + 100]


static func make_board(sign: int, side: float, facing: bool = false) -> MeshInstance3D:
	var mat := ShaderMaterial.new()
	mat.shader = BOARD
	mat.set_shader_parameter(&"sheet", get_sheet(sign))
	mat.set_shader_parameter(&"side", side)
	mat.set_shader_parameter(&"facing", facing)
	var box := BoxMesh.new()
	box.size = Vector3(side, side, 0.05)
	var node := MeshInstance3D.new()
	node.mesh = box
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 300.0
	return node
