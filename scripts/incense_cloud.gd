class_name IncenseCloud
extends Node3D


const PULL := 24.0
const RADIUS := 3.3
const BURN_SEC := 5.2
const FADE_SEC := 0.9
const TICK := 0.42
const PUFFS := 9
const WET_DEEP := 0.10
const STEAM := Color(0.66, 0.68, 0.66)

var burns_robots: bool = false

var _vel: Vector3 = Vector3.ZERO
var _p: PlayerController
var _hurt: float = 9.0
var _life: float = 0.0
var _lit: bool = false
var _out: bool = false
var _tick: float = 0.0
var _coal: Sprite3D
var _glow: OmniLight3D
var _puffs: Array[Sprite3D] = []
var _hiss: AudioStreamPlayer3D

static var _frames: Array[Texture2D] = []


func throw_from(maker: KineticEnemy, from: Vector3, vel: Vector3, player: PlayerController, hurt: float) -> void:
	_vel = vel
	_p = player
	_hurt = hurt
	maker.get_tree().current_scene.add_child(self)
	global_position = from


func _ready() -> void:
	add_to_group(&"incense_clouds")
	if _frames.is_empty():
		for i in 4:
			_frames.append(load("res://assets/sprites/enemies/scrap/smoke_%d.png" % i) as Texture2D)
	_coal = Sprite3D.new()
	_coal.texture = _frames[0]
	_coal.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_coal.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_coal.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_coal.pixel_size = 0.018
	add_child(_coal)
	_glow = OmniLight3D.new()
	_glow.light_color = Color(1.0, 0.50, 0.18)
	_glow.light_energy = 1.6
	_glow.omni_range = 8.0
	add_child(_glow)


func _physics_process(delta: float) -> void:
	if _p == null or not is_instance_valid(_p) or _p.console_open:
		return
	_life += delta
	if not _out and WaterDiver.surface_at(get_tree(), global_position) > global_position.y + (WET_DEEP if _lit else 0.0):
		_douse()
	if not _lit:
		_fly(delta)
		return
	_burn(delta)


func _fly(delta: float) -> void:
	_vel.y -= PULL * delta
	var next := global_position + _vel * delta
	var q := PhysicsRayQueryParameters3D.create(global_position, next + _vel.normalized() * 0.3, 1)
	q.collide_with_areas = false
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_coal.rotation.z += delta * 9.0
	if hit.is_empty():
		global_position = next
		if _life > 5.0:
			queue_free()
		return
	var n: Vector3 = hit["normal"]
	global_position = (hit["position"] as Vector3) + n * 0.15
	if n.y > 0.6:
		_catch_fire()
	else:
		_vel = _vel.bounce(n) * 0.3


func _catch_fire() -> void:
	_lit = true
	_life = 0.0
	_coal.visible = false
	KineticAudio.play_world_3d("incense_burst", global_position, -2.0, 1.1, 0.08, 10.0, 55.0, KineticAudio.BUS_WORLD)
	_make_puffs()
	_glow.position = Vector3(0.0, 1.1, 0.0)
	_glow.omni_range = 9.5
	_hiss = AudioStreamPlayer3D.new()
	_hiss.stream = KineticAudio.get_loop("res://assets/audio/bunker/incense_loop.wav")
	_hiss.bus = KineticAudio.BUS_WORLD
	_hiss.volume_db = -16.0
	_hiss.unit_size = 5.0
	_hiss.max_distance = 30.0
	add_child(_hiss)
	_hiss.play(randf())


func _douse() -> void:
	_out = true
	var surface := WaterDiver.surface_at(get_tree(), global_position)
	global_position.y = surface - 0.3
	_coal.visible = false
	_glow.visible = false
	if _hiss != null:
		_hiss.stop()
	if not _lit:
		_lit = true
		_make_puffs()
	for puff in _puffs:
		puff.modulate = STEAM
	_life = BURN_SEC
	var splash := WaterDiver.make_spray(40, 0.6, 5.0, 45.0, Vector3(0.7, 0.03, 0.7))
	splash.one_shot = true
	splash.explosiveness = 0.9
	add_child(splash)
	splash.position.y = 0.32
	splash.emitting = true
	KineticAudio.play_world_3d("laser_burn", global_position, -12.0, 0.55, 0.06, 9.0, 45.0, KineticAudio.BUS_WORLD)


func _make_puffs() -> void:
	for i in PUFFS:
		var puff := Sprite3D.new()
		puff.texture = _frames[randi() % 4]
		puff.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		puff.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		puff.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		puff.pixel_size = 0.034
		var angle := TAU * float(i) / float(PUFFS) + randf() * 0.5
		var far := RADIUS * (0.25 if i % 3 == 0 else 0.74)
		puff.position = Vector3(cos(angle) * far, 0.5, sin(angle) * far)
		puff.set_meta(&"phase", randf() * 4.0)
		add_child(puff)
		_puffs.append(puff)


func fade() -> void:
	if not _lit:
		queue_free()
		return
	_life = maxf(_life, BURN_SEC)


func _burn(delta: float) -> void:
	var left := 1.0 - clampf((_life - BURN_SEC) / FADE_SEC, 0.0, 1.0)
	var grow := smoothstep(0.0, 0.35, _life) * left
	_glow.light_energy = (1.5 + 0.35 * sin(_life * 17.0)) * grow
	for puff in _puffs:
		var phase: float = puff.get_meta(&"phase")
		var beat := fposmod(_life * 0.75 + phase, 1.0)
		puff.position.y = 0.35 + beat * 1.9
		puff.scale = Vector3.ONE * maxf(grow * (0.55 + 0.75 * sin(PI * beat)), 0.01)
		puff.texture = _frames[mini(int(beat * 4.0), 3)]
	if left <= 0.0:
		queue_free()
		return
	_tick -= delta
	if _out or _tick > 0.0 or left < 0.6:
		return
	_tick = TICK
	var chest := _p.global_position + Vector3(0.0, 0.8, 0.0)
	if _is_in(chest) and not _p.is_dead:
		_p.take_damage(_hurt, global_position, 0.0, "INCENSE")
	if not burns_robots:
		return
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e != null and e.is_alive and e.is_spawned and _is_in(e.global_position + Vector3(0.0, 1.0, 0.0)):
			e.take_damage(26.0, e.get_aim_target_pos(), Vector3.ZERO)


func _is_in(at: Vector3) -> bool:
	var off := at - global_position
	return absf(off.y) < 2.4 and Vector2(off.x, off.z).length() < RADIUS
