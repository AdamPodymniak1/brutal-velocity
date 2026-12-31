@tool
class_name HookGift
extends Area3D


const ART := "res://assets/sprites/items/hook/"
const RAISE_SEC := 0.24
const CRANKS: Array[float] = [0.46, 0.62, 0.78]
const LOWER_AT := 1.02
const LOWER_SEC := 0.24
const DONE_AT := 1.26

@export var trigger_size: Vector3 = Vector3(24.0, 7.0, 4.0)

var _thing: Sprite3D
var _light: OmniLight3D
var _bob_t: float = 0.0
var _t: float = -1.0
var _player: PlayerController
var _from_pos: Vector3
var _glide: Vector3
var _layer: CanvasLayer
var _held: Sprite2D
var _fired: Dictionary = {}
var _kick: float = 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	_build_world_visual()
	if Engine.is_editor_hint():
		return
	add_to_group(&"hook_gifts")
	body_entered.connect(_on_body_entered)


func _build_world_visual() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var steel := load("res://materials/rust_steel.tres") as Material
	var wood := StandardMaterial3D.new()
	wood.albedo_texture = load("res://assets/textures/interior/old_planks.png")
	wood.albedo_color = Color(0.80, 0.74, 0.66)
	wood.roughness = 0.85
	wood.uv1_triplanar = true
	wood.uv1_scale = Vector3.ONE * 0.45
	_add_box(Vector3(2.6, 0.14, 1.1), Vector3(0.0, 1.02, 0.0), wood)
	for sx: float in [-1.1, 1.1]:
		for sz: float in [-0.42, 0.42]:
			_add_box(Vector3(0.10, 0.96, 0.10), Vector3(sx, 0.48, sz), steel)
	_add_box(Vector3(2.2, 0.08, 0.10), Vector3(0.0, 0.34, 0.42), steel)
	_add_box(Vector3(2.2, 0.08, 0.10), Vector3(0.0, 0.34, -0.42), steel)
	_thing = Sprite3D.new()
	_thing.texture = load(_get_art() + "rest.png")
	_thing.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_thing.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_thing.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_thing.pixel_size = 0.030
	add_child(_thing)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.82, 0.56)
	_light.omni_range = 7.0
	_light.position = Vector3(0.0, 2.9, 0.8)
	add_child(_light)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = trigger_size
	shape.shape = box
	shape.position.y = trigger_size.y * 0.5
	add_child(shape)
	_animate_world(0.0)


func _get_art() -> String:
	return ART


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _animate_world(delta: float) -> void:
	_bob_t += delta
	if _thing != null:
		_thing.position = Vector3(0.0, 1.76 + absf(sin(_bob_t * 2.1)) * 0.10, 0.0)
	if _light != null:
		_light.light_energy = 0.8 + 0.25 * sin(_bob_t * 2.1)


func _on_body_entered(body: Node3D) -> void:
	var p := body as PlayerController
	if p == null or _t >= 0.0 or p.intro_locked or p.is_dead:
		return
	_player = p
	_from_pos = p.global_position
	_glide = Vector3(p.velocity.x, 0.0, p.velocity.z).limit_length(9.0) * 0.11
	p._release_grapple()
	p.velocity = Vector3.ZERO
	p.intro_locked = true
	p.cutscene_hold_player = true
	_t = 0.0
	_thing.visible = false
	_light.visible = false
	var director := get_tree().get_first_node_in_group(&"tutorial_director")
	if director != null:
		var layer: Variant = director.get(&"_hud_layer")
		if layer is CanvasLayer:
			(layer as CanvasLayer).visible = false
	_layer = CanvasLayer.new()
	_layer.layer = 6
	add_child(_layer)
	_held = Sprite2D.new()
	_held.texture = load(_get_art() + "held.png")
	_held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.add_child(_held)
	_sfx("gear_equip_01", 0.0, 0.95)


func _give() -> void:
	_player.set_ability_unlocked(GameSettings.UPGRADE_GRAPPLE, true)
	_player.grapple_unlocked = true
	_player.grapple_stamina = 1.0
	_player.grapple_stamina_depleted = false


func _show_hud() -> void:
	var director := get_tree().get_first_node_in_group(&"tutorial_director")
	if director != null and director.get(&"_hud_layer") is CanvasLayer:
		(director.get(&"_hud_layer") as CanvasLayer).visible = true


func _sfx(key: String, vol: float, pitch: float) -> void:
	KineticAudio.play_world_3d(key, _player.global_position + Vector3(0.0, 1.0, 0.0), vol, pitch, 0.0, 20.0, 90.0, KineticAudio.BUS_WORLD)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or _t < 0.0:
		_animate_world(delta)
		return
	if get_tree().paused or _player.console_open:
		return
	_t += delta
	var stop := clampf(_t / 0.22, 0.0, 1.0)
	_player.global_position = _from_pos + _glide * (1.0 - pow(1.0 - stop, 2.0))
	_player.velocity = Vector3.ZERO
	for i in CRANKS.size():
		if _t >= CRANKS[i] and not _fired.has(i):
			_fired[i] = true
			_kick = 1.0
			_sfx("mech_latch_01" if i < 2 else "mech_latch_02", -1.0, 1.0 + 0.10 * i)
	_kick = move_toward(_kick, 0.0, delta * 7.0)
	var up := 1.0 - pow(1.0 - clampf(_t / RAISE_SEC, 0.0, 1.0), 3.0)
	var down := pow(clampf((_t - LOWER_AT) / LOWER_SEC, 0.0, 1.0), 2.0)
	var vp := get_viewport().get_visible_rect().size
	var k := vp.y / 200.0
	var tall := float(_held.texture.get_height()) * k
	_held.scale = Vector2(k, k)
	_held.rotation = (1.0 - up) * 0.12 + sin(_t * 5.0) * 0.012 - _kick * 0.05
	_held.position = Vector2(vp.x * 0.5 + _kick * 2.0 * k, vp.y - tall * 0.5 + 4.0 * k + sin(_t * 6.5) * 1.4 * k - _kick * 3.0 * k + (1.0 - up + down) * tall * 1.05)
	if _t >= DONE_AT:
		_player.cutscene_hold_player = false
		_player.intro_locked = false
		_give()
		_show_hud()
		var director := get_tree().get_first_node_in_group(&"tutorial_director")
		if director != null and director.has_method(&"teach_hook"):
			director.call(&"teach_hook")
		queue_free()


func skip() -> void:
	if _player != null:
		_player.cutscene_hold_player = false
		_player.intro_locked = false
		_show_hud()
	queue_free()
