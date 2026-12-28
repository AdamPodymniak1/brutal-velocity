@tool
class_name PropSprite25D
extends Sprite3D

const HP_TIN := 90.0
const HP_WOOD := 60.0
const HP_FRAIL := 30.0
const HP_THIN := 12.0
const STEAM := Color(0.80, 0.82, 0.82, 0.42)
const SOOT := Color(0.20, 0.19, 0.18, 0.60)
const CHALK := Color(0.86, 0.85, 0.80, 0.60)
const WET := Color(0.11, 0.13, 0.14)
const KINDS := {
	"armchair": {"hp": HP_WOOD, "stuff": {"fluff": 26, "cloth": 5, "wood": 9}, "sound": ["cloth", "wood"]},
	"barrels": {"hp": HP_TIN, "stuff": {"oil": 44, "metal": 12, "sparks": 14}, "sound": ["metal"], "spill": ImpactFx.OIL, "oily": true, "smoke": SOOT},
	"bathtub": {"hp": HP_TIN, "stuff": {"ceramic": 26, "water": 26, "metal": 4}, "sound": ["ceramic", "metal"], "jet": "water", "spill": WET},
	"bed": {"hp": HP_WOOD, "stuff": {"fluff": 36, "linen": 8, "metal": 6}, "sound": ["cloth", "metal"]},
	"bench": {"hp": HP_WOOD, "stuff": {"wood": 20, "linen": 3}, "sound": ["wood"]},
	"bicycle": {"hp": HP_FRAIL, "stuff": {"gears": 16, "metal": 7, "sparks": 12}, "sound": ["metal"], "puffs": 1},
	"blackboard": {"hp": HP_WOOD, "stuff": {"stone": 16, "wood": 12}, "sound": ["wood", "stone"], "smoke": CHALK, "puffs": 9},
	"bookshelf": {"hp": HP_WOOD, "stuff": {"paper": 70, "books": 20, "wood": 14}, "sound": ["paper", "wood"], "opens": true},
	"bust": {"hp": HP_TIN, "stuff": {"stone": 30}, "sound": ["stone"], "puffs": 8},
	"cabinet": {"hp": HP_TIN, "stuff": {"paper": 66, "metal": 10, "sparks": 10}, "sound": ["metal", "paper"], "opens": true},
	"chair": {"hp": HP_FRAIL, "stuff": {"wood": 14, "metal": 4}, "sound": ["wood"], "puffs": 2},
	"coat_rack": {"hp": HP_FRAIL, "stuff": {"cloth": 14, "wood": 7}, "sound": ["wood", "cloth"], "puffs": 2},
	"console": {"hp": HP_TIN, "stuff": {"sparks": 40, "glass": 14, "metal": 12, "gears": 6}, "sound": ["glass", "metal"], "jet": "power", "zaps": true, "smoke": SOOT, "puffs": 6},
	"crates": {"hp": HP_WOOD, "stuff": {"wood": 32, "straw": 22}, "sound": ["wood"], "puffs": 5},
	"desk": {"hp": HP_WOOD, "stuff": {"wood": 20, "paper": 28}, "sound": ["wood", "paper"]},
	"ficus": {"hp": HP_FRAIL, "stuff": {"leaves": 38, "soil": 20, "ceramic": 9}, "sound": ["ceramic", "cloth"], "smoke": Color(0.32, 0.24, 0.16, 0.45), "puffs": 3, "spill": Color(0.16, 0.11, 0.07)},
	"floor_lamp": {"hp": HP_FRAIL, "stuff": {"glass": 12, "sparks": 18, "linen": 3, "wood": 4}, "sound": ["glass"], "jet": "power", "puffs": 1, "lamp": true},
	"fridge": {"hp": HP_TIN, "stuff": {"food": 18, "metal": 8, "ceramic": 6}, "sound": ["metal", "glass"], "smoke": STEAM, "puffs": 7, "opens": true},
	"fusebox": {"hp": HP_WOOD, "stuff": {"sparks": 60, "ceramic": 12, "metal": 12, "gears": 8}, "sound": ["metal", "glass"], "jet": "power", "zaps": true, "smoke": SOOT, "puffs": 7, "opens": true},
	"globe": {"hp": HP_WOOD, "stuff": {"paper": 18, "books": 9, "wood": 14}, "sound": ["wood", "paper"]},
	"kitchen_table": {"hp": HP_WOOD, "stuff": {"wood": 14, "ceramic": 12, "glass": 10, "linen": 3}, "sound": ["wood", "ceramic"]},
	"locker": {"hp": HP_TIN, "stuff": {"cloth": 10, "paper": 12, "metal": 12, "sparks": 10}, "sound": ["metal"], "opens": true, "puffs": 3},
	"med_cabinet": {"hp": HP_WOOD, "stuff": {"glass": 26, "pills": 28, "metal": 5}, "sound": ["glass", "metal"], "opens": true, "puffs": 2},
	"phone_booth": {"hp": HP_TIN, "stuff": {"glass": 42, "metal": 9, "sparks": 12, "paper": 10}, "sound": ["glass", "metal"], "opens": true},
	"piano": {"hp": HP_TIN, "stuff": {"keys": 30, "wood": 24, "gears": 14}, "sound": ["wood", "metal"], "puffs": 5},
	"radiator": {"hp": HP_TIN, "stuff": {"metal": 12, "water": 24, "sparks": 6}, "sound": ["metal"], "jet": "steam", "smoke": STEAM, "spill": WET},
	"radio_table": {"hp": HP_FRAIL, "stuff": {"sparks": 22, "gears": 9, "wood": 12, "glass": 5}, "sound": ["wood", "glass"], "jet": "power", "smoke": SOOT, "puffs": 2},
	"school_desk": {"hp": HP_FRAIL, "stuff": {"wood": 14, "paper": 20, "books": 3}, "sound": ["wood", "paper"], "puffs": 2},
	"screen": {"hp": HP_FRAIL, "stuff": {"linen": 16, "metal": 6}, "sound": ["cloth"], "puffs": 1},
	"sewing": {"hp": HP_FRAIL, "stuff": {"gears": 16, "cloth": 9, "wood": 8}, "sound": ["metal", "wood"], "puffs": 2},
	"sofa": {"hp": HP_WOOD, "stuff": {"fluff": 42, "cloth": 7, "wood": 10}, "sound": ["cloth", "wood"]},
	"stove": {"hp": HP_TIN, "stuff": {"ceramic": 14, "metal": 12, "sparks": 24}, "sound": ["metal", "ceramic"], "jet": "gas", "smoke": SOOT, "puffs": 6},
	"theatre_seats": {"hp": HP_WOOD, "stuff": {"fluff": 26, "cloth": 6, "wood": 14}, "sound": ["cloth", "wood"]},
	"tv": {"hp": HP_FRAIL, "stuff": {"glass": 22, "sparks": 32, "gears": 9, "wood": 8}, "sound": ["glass", "wood"], "jet": "power", "smoke": SOOT, "puffs": 4, "opens": true},
	"typewriter": {"hp": HP_FRAIL, "stuff": {"types": 26, "paper": 26, "wood": 12, "gears": 5}, "sound": ["metal", "paper"], "puffs": 2},
	"vending": {"hp": HP_TIN, "stuff": {"water": 34, "coins": 26, "glass": 10, "metal": 9, "sparks": 14}, "sound": ["metal", "glass"], "jet": "water", "opens": true, "spill": WET},
	"wardrobe": {"hp": HP_TIN, "stuff": {"cloth": 18, "wood": 24, "glass": 8}, "sound": ["wood", "cloth"], "opens": true},
	"washbasin": {"hp": HP_WOOD, "stuff": {"ceramic": 20, "glass": 12, "water": 22}, "sound": ["ceramic", "glass"], "jet": "water", "spill": WET},
	"water_heater": {"hp": HP_TIN, "stuff": {"metal": 14, "water": 20, "sparks": 12}, "sound": ["metal"], "jet": "steam", "smoke": STEAM, "puffs": 7, "spill": WET},
	"wheelchair": {"hp": HP_FRAIL, "stuff": {"gears": 12, "metal": 8, "linen": 4}, "sound": ["metal"], "puffs": 2},
	"smita0": {"hp": HP_FRAIL, "stuff": {"metal": 6, "sparks": 20, "glass": 6}, "sound": ["metal", "glass"], "jet": "power", "puffs": 1, "lamp": true},
	"tre1a0": {"hp": 130.0, "stuff": {"wood": 34, "soil": 10}, "sound": ["wood"], "puffs": 5},
	"tre2a0": {"hp": 130.0, "stuff": {"wood": 34, "straw": 10, "soil": 8}, "sound": ["wood"], "puffs": 5},
	"tlmpa0": {"hp": HP_WOOD, "stuff": {"leaves": 46, "wood": 18, "soil": 8}, "sound": ["wood", "cloth"], "puffs": 3},
	"altar": {"hp": HP_WOOD, "stuff": {"wood": 18, "linen": 5, "sparks": 16, "glass": 8}, "sound": ["wood", "glass"], "puffs": 4, "lamp": true},
	"aquarium": {"hp": HP_FRAIL, "stuff": {"glass": 34, "water": 60, "stone": 10, "metal": 4}, "sound": ["glass"], "jet": "water", "spill": WET, "puffs": 1, "lamp": true},
	"clock_tall": {"hp": HP_WOOD, "stuff": {"gears": 20, "wood": 20, "glass": 12}, "sound": ["wood", "glass", "metal"], "puffs": 3},
	"gramophone": {"hp": HP_FRAIL, "stuff": {"gears": 12, "metal": 8, "wood": 16}, "sound": ["wood", "metal"], "puffs": 2},
	"suitcases": {"hp": HP_FRAIL, "stuff": {"cloth": 14, "linen": 6, "paper": 14, "wood": 6}, "sound": ["cloth", "wood"], "puffs": 2},
	"painting_a": {"hp": HP_THIN, "stuff": {"wood": 12, "linen": 4}, "sound": ["wood"], "puffs": 2},
	"painting_b": {"hp": HP_THIN, "stuff": {"wood": 10, "linen": 3}, "sound": ["wood"], "puffs": 2},
	"painting_c": {"hp": HP_THIN, "stuff": {"wood": 12, "linen": 4}, "sound": ["wood"], "puffs": 2},
	"painting_d": {"hp": HP_THIN, "stuff": {"wood": 9, "linen": 3}, "sound": ["wood"], "puffs": 2},
	"portrait_a": {"hp": HP_THIN, "stuff": {"wood": 8, "linen": 2, "glass": 6}, "sound": ["wood", "glass"], "puffs": 1},
	"portrait_b": {"hp": HP_THIN, "stuff": {"wood": 8, "linen": 2, "glass": 6}, "sound": ["wood", "glass"], "puffs": 1},
	"portrait_c": {"hp": HP_THIN, "stuff": {"wood": 8, "linen": 2, "glass": 6}, "sound": ["wood", "glass"], "puffs": 1},
	"icon_a": {"hp": HP_THIN, "stuff": {"wood": 9, "linen": 5, "coins": 6}, "sound": ["wood"], "puffs": 2},
	"icon_b": {"hp": HP_THIN, "stuff": {"wood": 9, "coins": 6, "glass": 6, "sparks": 8}, "sound": ["wood", "glass"], "puffs": 1},
	"cross_a": {"hp": HP_THIN, "stuff": {"wood": 10, "ceramic": 4}, "sound": ["wood"], "puffs": 1},
	"cross_b": {"hp": HP_THIN, "stuff": {"metal": 6, "coins": 5, "sparks": 8}, "sound": ["metal"], "puffs": 1},
	"mirror_a": {"hp": HP_THIN, "stuff": {"glass": 36, "metal": 4}, "sound": ["glass"], "puffs": 0},
	"mirror_b": {"hp": HP_THIN, "stuff": {"glass": 42, "wood": 9}, "sound": ["glass", "wood"], "puffs": 0},
	"mirror_c": {"hp": HP_THIN, "stuff": {"glass": 34, "ceramic": 5}, "sound": ["glass"], "puffs": 0},
	"tapestry": {"hp": HP_THIN, "stuff": {"cloth": 9, "fluff": 14, "wood": 4}, "sound": ["cloth"], "puffs": 3},
	"rug_a": {"hp": HP_THIN, "stuff": {"cloth": 8, "fluff": 18}, "sound": ["cloth"], "puffs": 4},
	"rug_b": {"hp": HP_THIN, "stuff": {"cloth": 8, "fluff": 18}, "sound": ["cloth"], "puffs": 4},
	"rug_c": {"hp": HP_THIN, "stuff": {"cloth": 8, "fluff": 18}, "sound": ["cloth"], "puffs": 4},
	"clock_wall": {"hp": HP_THIN, "stuff": {"gears": 14, "glass": 10, "wood": 8}, "sound": ["wood", "glass"], "puffs": 1},
	"photos": {"hp": HP_THIN, "stuff": {"paper": 12, "glass": 16, "wood": 8}, "sound": ["glass", "paper"], "puffs": 0},
	"map": {"hp": HP_THIN, "stuff": {"paper": 26, "wood": 5}, "sound": ["paper"], "puffs": 1},
	"chart": {"hp": HP_THIN, "stuff": {"glass": 12, "paper": 8, "metal": 3}, "sound": ["glass"], "puffs": 0},
	"tools": {"hp": HP_THIN, "stuff": {"metal": 14, "gears": 6, "wood": 9, "sparks": 8}, "sound": ["metal", "wood"], "puffs": 1},
	"guitar": {"hp": HP_THIN, "stuff": {"wood": 14, "metal": 3}, "sound": ["wood"], "puffs": 1},
	"shelf": {"hp": HP_THIN, "stuff": {"books": 9, "glass": 14, "wood": 8, "food": 6}, "sound": ["glass", "wood"], "puffs": 1},
	"radio": {"hp": HP_THIN, "stuff": {"sparks": 18, "wood": 9, "gears": 5}, "sound": ["wood"], "jet": "power", "smoke": SOOT, "puffs": 1},
	"sconce": {"hp": HP_THIN, "stuff": {"glass": 16, "sparks": 18, "metal": 3}, "sound": ["glass"], "jet": "power", "puffs": 0, "lamp": true},
	"sconce_b": {"hp": HP_THIN, "stuff": {"glass": 10, "sparks": 18, "metal": 4}, "sound": ["glass", "metal"], "jet": "power", "puffs": 0, "lamp": true},
	"shade": {"hp": HP_THIN, "stuff": {"cloth": 6, "glass": 10, "sparks": 18}, "sound": ["glass", "cloth"], "jet": "power", "puffs": 0, "lamp": true},
	"bulb": {"hp": HP_THIN, "stuff": {"glass": 14, "sparks": 18, "ceramic": 5}, "sound": ["glass"], "jet": "power", "puffs": 0, "lamp": true},
	"fcana0": {"hp": HP_WOOD, "stuff": {"sparks": 54, "metal": 10}, "sound": ["metal"], "jet": "gas", "smoke": SOOT, "puffs": 7, "lamp": true},
}
const FOLDER := "res://assets/sprites/props/soviet/soviet_%s.png"
const PLAIN := {"hp": HP_WOOD, "stuff": {"wood": 14, "metal": 5}, "sound": ["wood"]}

enum Mount { STANDING, WALL, FLOOR, CEILING }

static var _shapes := {}

@export var mount: Mount = Mount.STANDING

@export var frame_paths: Array[String] = []:
	set(v):
		frame_paths = v
		if is_inside_tree():
			_reload_frames()
@export var anim_fps: float = 5.0
@export var world_height: float = 1.6:
	set(v):
		world_height = maxf(0.2, v)
		if is_inside_tree() and not _frames.is_empty():
			_last_idx = -1
			_apply_frame(0)

var _frames: Array[Texture2D] = []
var _clock: float = 0.0
var _last_idx: int = -1
var _info: Dictionary = PLAIN
var _hp := 0.0
var _target := RID()
var _broken := false
var _opened := false
var _shake := 0.0
var _dark_lamps: Array[Light3D] = []


func _ready() -> void:
	billboard = BaseMaterial3D.BILLBOARD_DISABLED if mount == Mount.WALL or mount == Mount.FLOOR else BaseMaterial3D.BILLBOARD_FIXED_Y
	if mount == Mount.FLOOR:
		axis = Vector3.AXIS_Y
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	alpha_scissor_threshold = 0.5
	shaded = true
	double_sided = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 245.0 if mount == Mount.STANDING else 110.0
	visibility_range_end_margin = 22.0 if mount == Mount.STANDING else 10.0
	_reload_frames()
	if not Engine.is_editor_hint() and not _frames.is_empty():
		_info = KINDS.get(get_kind(), PLAIN)
		_hp = float(_info["hp"])
		_make_target()
		set_notify_transform(true)
		add_to_group(&"resettable_set_pieces")
		add_to_group(&"props")


func _exit_tree() -> void:
	if _target.is_valid():
		PhysicsServer3D.free_rid(_target)
		_target = RID()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSFORM_CHANGED and _target.is_valid():
		PhysicsServer3D.area_set_transform(_target, Transform3D(_get_target_basis(), get_middle()))


func get_kind() -> String:
	return frame_paths[0].get_file().get_basename().trim_prefix("soviet_") if not frame_paths.is_empty() else ""


func get_extent() -> Vector2:
	return Vector2(texture.get_width(), texture.get_height()) * pixel_size * absf(global_basis.get_scale().y)


func get_middle() -> Vector3:
	match mount:
		Mount.STANDING:
			return global_position + Vector3(0.0, get_extent().y * 0.5, 0.0)
		Mount.CEILING:
			return global_position - Vector3(0.0, get_extent().y * 0.72, 0.0)
	return global_position


func get_shatter_side() -> Vector3:
	return global_basis.x.normalized() if mount == Mount.WALL else Vector3.ZERO


func _get_target_basis() -> Basis:
	return global_basis.orthonormalized() if mount == Mount.WALL or mount == Mount.FLOOR else Basis.IDENTITY


func _get_anchor(h_px: float) -> Vector2:
	match mount:
		Mount.STANDING:
			return Vector2(0.0, h_px * 0.5)
		Mount.CEILING:
			return Vector2(0.0, -h_px * 0.5)
	return Vector2.ZERO


func _make_shape(size: Vector2) -> Shape3D:
	if mount == Mount.WALL or mount == Mount.FLOOR:
		var b := BoxShape3D.new()
		b.size = Vector3(size.x, size.y, 0.36) if mount == Mount.WALL else Vector3(size.x, 0.30, size.y)
		return b
	var c := CylinderShape3D.new()
	c.radius = maxf(0.3, size.x * 0.42)
	c.height = size.y if mount == Mount.STANDING else size.y * 0.56
	return c


func is_broken() -> bool:
	return _broken


func _make_target() -> void:
	var size := get_extent()
	var key := Vector3i(roundi(size.x * 10.0), roundi(size.y * 10.0), mount)
	if not _shapes.has(key):
		_shapes[key] = _make_shape(size)
	_target = PhysicsServer3D.area_create()
	PhysicsServer3D.area_set_space(_target, get_world_3d().space)
	PhysicsServer3D.area_add_shape(_target, (_shapes[key] as Shape3D).get_rid())
	PhysicsServer3D.area_set_transform(_target, Transform3D(_get_target_basis(), get_middle()))
	PhysicsServer3D.area_set_collision_layer(_target, ImpactFx.PROP_LAYER)
	PhysicsServer3D.area_set_collision_mask(_target, 0)
	PhysicsServer3D.area_attach_object_instance_id(_target, get_instance_id())


func take_hit(amount: float, at: Vector3, push: Vector3) -> bool:
	if _broken or amount <= 0.0:
		return false
	var fx := ImpactFx.of(self)
	if fx == null:
		return false
	var full := float(_info["hp"])
	var can_open: bool = _info.get("opens", false) and not _opened
	if can_open and amount < full * 2.4:
		_hp = maxf(_hp - amount, 1.0)
	else:
		_hp -= amount
	if _hp <= 0.0:
		_break(fx, at, push)
		return true
	_shake = 1.0
	set_process(true)
	if can_open and _hp < full * 0.62:
		_open()
		fx.hurt_prop(self, _info, at, push, 2.4)
	else:
		fx.hurt_prop(self, _info, at, push, clampf(amount / full, 0.3, 1.0))
	return false


func _open() -> void:
	var tex := Sprite25DAtlas.load_tex(FOLDER % (get_kind() + "_open"))
	_opened = true
	if tex == null:
		return
	texture = tex
	offset = _get_anchor(tex.get_height())
	pixel_size = world_height / maxf(float(tex.get_height()), 8.0)


func _break(fx: ImpactFx, at: Vector3, push: Vector3) -> void:
	_broken = true
	visible = false
	set_process(false)
	PhysicsServer3D.area_set_collision_layer(_target, 0)
	fx.break_prop(self, _info, texture, get_extent(), at, push)
	if _info.get("lamp", false):
		_put_out_lamps()
	if _info.get("zaps", false):
		_zap_enemies(fx)


func _put_out_lamps() -> void:
	var near := get_middle()
	for l: Node in get_parent().get_children():
		var lamp := l as OmniLight3D
		if lamp != null and lamp.visible and lamp.global_position.distance_to(near) < 2.4:
			lamp.visible = false
			_dark_lamps.append(lamp)


func _zap_enemies(fx: ImpactFx) -> void:
	var from := get_middle()
	var player := get_tree().root.find_child("Player", true, false) as PlayerController
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var to := e.get_aim_target_pos()
		if to.distance_to(from) > 8.5:
			continue
		fx.arc(from, to, 1.5, 0.45)
		fx.sparks(to, 12, 14.0, Color(0.76, 0.86, 1.0), 0.06, 0.5)
		var killed := e.take_damage(70.0, to, (to - from).normalized() * 9.0 + Vector3(0.0, 4.0, 0.0))
		if player != null:
			player.notify_enemy_hit(killed, e.is_minor_enemy())


func reset_set_piece() -> void:
	if _target.is_valid():
		PhysicsServer3D.area_set_collision_layer(_target, ImpactFx.PROP_LAYER)
	_hp = float(_info["hp"])
	_shake = 0.0
	if not _broken and not _opened:
		return
	_broken = false
	_opened = false
	visible = true
	_last_idx = -1
	_apply_frame(0)
	set_process(_frames.size() > 1)
	for l in _dark_lamps:
		if is_instance_valid(l):
			l.visible = true
	_dark_lamps.clear()


func _reload_frames() -> void:
	_frames.clear()
	_last_idx = -1
	for p in frame_paths:
		var t := Sprite25DAtlas.load_tex(p)
		if t != null:
			_frames.append(t)
	if not _frames.is_empty():
		_apply_frame(0)
	if _frames.size() <= 1 or Engine.is_editor_hint():
		set_process(false)
	else:
		set_process(true)
		_clock = randf_range(0.0, 4.0)


func _apply_frame(idx: int) -> void:
	if idx == _last_idx or idx < 0 or idx >= _frames.size():
		return
	_last_idx = idx
	var tex := _frames[idx]
	texture = tex
	var h_px := maxf(float(tex.get_height()), 8.0)
	pixel_size = world_height / h_px
	offset = _get_anchor(h_px)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta * 4.5)
		offset.x = sin(_shake * 26.0) * _shake * 0.09 / pixel_size
		if _shake <= 0.0 and _frames.size() <= 1:
			set_process(false)
	if _frames.size() <= 1 or _opened:
		return
	_clock += delta
	var idx := int(_clock * anim_fps) % _frames.size()
	_apply_frame(idx)
