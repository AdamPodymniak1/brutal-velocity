extends Node3D
class_name EnemyScrap

const PIECES: Array[Texture2D] = [
	preload("res://assets/sprites/enemies/scrap/scrap_0.png"),
	preload("res://assets/sprites/enemies/scrap/scrap_1.png"),
	preload("res://assets/sprites/enemies/scrap/scrap_2.png"),
	preload("res://assets/sprites/enemies/scrap/scrap_3.png"),
	preload("res://assets/sprites/enemies/scrap/scrap_4.png"),
	preload("res://assets/sprites/enemies/scrap/scrap_5.png"),
	preload("res://assets/sprites/enemies/scrap/scrap_6.png"),
	preload("res://assets/sprites/enemies/scrap/scrap_7.png"),
	preload("res://assets/sprites/enemies/scrap/scrap_8.png"),
	preload("res://assets/sprites/enemies/scrap/scrap_9.png"),
]
const MAX_BURSTS := 9
const LIFE := 6.0
const PIXEL := 0.026

static var _bursts: Array = []

var _bits: Array[Dictionary] = []
var _clock := 0.0
var _smoke_left := 0
var _smoke_cd := 0.0
var _smoke_from: Node3D


static func burst(host: Node, at: Vector3, push: Vector3, count: int, size: float, smoke_from: Node3D = null) -> void:
	_bursts = _bursts.filter(func(b): return is_instance_valid(b))
	while _bursts.size() >= MAX_BURSTS:
		(_bursts.pop_front() as Node).queue_free()
	var s := EnemyScrap.new()
	host.add_child(s)
	_bursts.append(s)
	s._throw(at, push, count, size)
	s._smoke_from = smoke_from
	s._smoke_left = 5 if smoke_from != null else 0


func _throw(at: Vector3, push: Vector3, count: int, size: float) -> void:
	for i in count:
		var a := TAU * float(i) / float(count) + randf_range(-0.4, 0.4)
		var speed := randf_range(3.5, 9.0)
		var vel := Vector3(cos(a) * speed, randf_range(4.0, 10.5), sin(a) * speed) + push * randf_range(0.25, 0.7)
		var tex := PIECES[randi() % PIECES.size()]
		var sp := _make_sprite(tex, PIXEL * size * randf_range(0.8, 1.15))
		sp.global_position = at + Vector3(cos(a), 0.0, sin(a)) * 0.3
		_bits.append({"s": sp, "v": vel, "r": randf() * TAU, "w": randf_range(-14.0, 14.0), "h": float(tex.get_height()) * sp.pixel_size * 0.36, "rest": false})


func _make_sprite(tex: Texture2D, pixel: float) -> Sprite3D:
	var sp := Sprite3D.new()
	sp.texture = tex
	sp.pixel_size = pixel
	sp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	sp.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	sp.shaded = false
	sp.double_sided = true
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sp)
	return sp


func _puff() -> void:
	var fx := ImpactFx.of(self)
	if fx == null:
		return
	var from := _smoke_from.global_position + Vector3(randf_range(-0.4, 0.4), 0.9, randf_range(-0.4, 0.4))
	fx.puff(from, Vector3(randf_range(-0.4, 0.4), 1.7, randf_range(-0.4, 0.4)), randf_range(0.9, 1.5), randf_range(0.9, 1.4), Color(0.17, 0.16, 0.15, 0.45), 1.0)


func _physics_process(delta: float) -> void:
	_clock += delta
	if _clock >= LIFE:
		queue_free()
		return
	if _smoke_left > 0 and _clock > 0.35:
		_smoke_cd -= delta
		if _smoke_cd <= 0.0 and is_instance_valid(_smoke_from) and _smoke_from.is_inside_tree():
			_smoke_cd = 0.32
			_smoke_left -= 1
			_puff()
	var space := get_world_3d().direct_space_state
	var shrink := clampf((LIFE - _clock) / 0.8, 0.0, 1.0)
	for b in _bits:
		var sp: Sprite3D = b["s"]
		if not sp.visible:
			continue
		sp.scale = Vector3.ONE * maxf(shrink, 0.01)
		if b["rest"]:
			continue
		var vel: Vector3 = b["v"]
		vel.y -= 26.0 * delta
		var from := sp.global_position
		var to := from + vel * delta
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to + vel.normalized() * float(b["h"]), 1))
		if hit.is_empty():
			sp.global_position = to
		else:
			var n: Vector3 = hit["normal"]
			sp.global_position = (hit["position"] as Vector3) + n * float(b["h"])
			vel = vel.bounce(n) * 0.38
			b["w"] = float(b["w"]) * 0.45
			if n.y > 0.6 and vel.length() < 2.4:
				b["rest"] = true
		b["v"] = vel
		b["r"] = float(b["r"]) + float(b["w"]) * delta


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var face := cam.global_transform.basis.orthonormalized()
	for b in _bits:
		var sp: Sprite3D = b["s"]
		if sp.visible:
			sp.transparency = 1.0 if sp.global_position.distance_squared_to(cam.global_position) < 7.0 else 0.0
			var keep := sp.scale
			sp.global_transform.basis = (face * Basis(Vector3.BACK, float(b["r"]))).scaled_local(keep)
