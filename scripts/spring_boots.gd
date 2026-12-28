@tool
class_name SpringBoots
extends Area3D


const ART := "res://assets/sprites/items/boots/"
const RAISE_SEC := 0.26
const LOWER_AT := 0.62
const LOWER_SEC := 0.24
const STEPS: Array[float] = [0.92, 1.12]
const DONE_AT := 1.32

@export var trigger_size: Vector3 = Vector3(27.0, 7.0, 4.0)

var _pair: Sprite3D
var _light: OmniLight3D
var _bob_t: float = 0.0
var _t: float = -1.0
var _player: PlayerController
var _director: Node
var _from_pos: Vector3
var _glide: Vector3
var _from_pitch: float = 0.0
var _layer: CanvasLayer
var _held: Sprite2D
var _fired: Dictionary = {}


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	_build_world_visual()
	if Engine.is_editor_hint():
		return
	add_to_group(&"spring_boots")
	body_entered.connect(_on_body_entered)


func _build_world_visual() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.65, 0.64)
	steel.roughness = 0.72
	_add_box(Vector3(1.3, 0.08, 0.9), Vector3(0.0, 0.92, 0.0), steel)
	_add_box(Vector3(1.2, 0.05, 0.8), Vector3(0.0, 0.34, 0.0), steel)
	for sx: float in [-0.58, 0.58]:
		for sz: float in [-0.38, 0.38]:
			_add_box(Vector3(0.06, 0.92, 0.06), Vector3(sx, 0.46, sz), steel)
	_pair = Sprite3D.new()
	_pair.texture = load(ART + "pair.png")
	_pair.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	_pair.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_pair.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_pair.modulate = Color(0.86, 0.90, 0.92)
	_pair.pixel_size = 0.0215
	add_child(_pair)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.80, 0.54)
	_light.omni_range = 6.0
	_light.position = Vector3(0.0, 2.1, 0.7)
	add_child(_light)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = trigger_size
	shape.shape = box
	shape.position.y = trigger_size.y * 0.5
	add_child(shape)
	_animate_world(0.0)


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
	if _pair != null:
		_pair.position = Vector3(0.0, 1.70 + absf(sin(_bob_t * 2.1)) * 0.12, 0.0)
	if _light != null:
		_light.light_energy = 0.65 + 0.25 * sin(_bob_t * 2.1)


func _on_body_entered(body: Node3D) -> void:
	var p := body as PlayerController
	if p == null or _t >= 0.0 or p.intro_locked or p.is_dead:
		return
	_player = p
	var found := get_tree().get_nodes_in_group(&"tutorial_director")
	_director = found[0] if not found.is_empty() else null
	_from_pos = p.global_position
	_glide = Vector3(p.velocity.x, 0.0, p.velocity.z).limit_length(9.0) * 0.11
	_from_pitch = p._pitch
	p._release_grapple()
	p.velocity = Vector3.ZERO
	p.intro_locked = true
	p.cutscene_hold_player = true
	_t = 0.0
	_pair.visible = false
	_light.visible = false
	_set_hud_visible(false)
	_layer = CanvasLayer.new()
	_layer.layer = 6
	add_child(_layer)
	_held = Sprite2D.new()
	_held.texture = load(ART + "held.png")
	_held.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_layer.add_child(_held)
	_sfx("gear_equip_01", 0.0, 0.95)


func _set_hud_visible(on: bool) -> void:
	if _director != null and _director._hud_layer != null:
		_director._hud_layer.visible = on


func _once(key: String, at: float) -> bool:
	if _t < at or _fired.has(key):
		return false
	_fired[key] = true
	return true


func _sfx(key: String, vol: float, pitch: float) -> void:
	KineticAudio.play_world_3d(key, _player.global_position + Vector3(0.0, 0.6, 0.0), vol, pitch, 0.0, 20.0, 90.0, KineticAudio.BUS_WORLD)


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
	var look_down := smoothstep(LOWER_AT, STEPS[0], _t) * (1.0 - smoothstep(STEPS[1], DONE_AT, _t))
	_player._pitch = lerpf(_from_pitch, minf(_from_pitch, deg_to_rad(-24.0)), look_down)

	var up := 1.0 - pow(1.0 - clampf(_t / RAISE_SEC, 0.0, 1.0), 3.0)
	var down := pow(clampf((_t - LOWER_AT) / LOWER_SEC, 0.0, 1.0), 2.0)
	var vp := get_viewport().get_visible_rect().size
	var k := vp.y / 200.0
	var tall := float(_held.texture.get_height()) * k
	_held.scale = Vector2(k, k)
	_held.rotation = (1.0 - up) * 0.10 + sin(_t * 5.0) * 0.012
	_held.position = Vector2(vp.x * 0.5, vp.y - tall * 0.5 + 6.0 * k + sin(_t * 6.5) * 1.6 * k + (1.0 - up + down) * tall * 1.1)

	for i in 2:
		if _once("step%d" % i, STEPS[i]):
			_sfx("land_heavy_01", -7.0, 1.4 + 0.12 * i)
			_sfx("mech_latch_01" if i == 0 else "mech_latch_02", -1.0, 1.0)
			_player._cam_land_vel -= 1.5
	if _t >= DONE_AT:
		_finish()


func _finish() -> void:
	_player.cutscene_hold_player = false
	_player.intro_locked = false
	_player.set_ability_unlocked(GameSettings.UPGRADE_DOUBLE_JUMP, true)
	_player.double_jump_unlocked = true
	_player._recharge_air_jump()
	_set_hud_visible(true)
	if _director != null:
		_director.show_slowmo_prompt("l2_double_jump", "DOUBLE JUMP", "JUMP, THEN PRESS [{JUMP}] AGAIN IN MID-AIR.", "jump", "jump")
	queue_free()


func skip() -> void:
	if _player != null:
		_player.cutscene_hold_player = false
		_player.intro_locked = false
		_set_hud_visible(true)
	queue_free()
