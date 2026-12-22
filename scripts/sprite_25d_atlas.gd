class_name Sprite25DAtlas
extends RefCounted


static var _tex_cache: Dictionary = {}


static func load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var t := ResourceLoader.load(path) as Texture2D
	if t != null:
		_tex_cache[path] = t
	return t


static func get_abstract_enemy_textures(enemy_type: int) -> Dictionary:
	if enemy_type == 6:
		var mite_tex := get_projectile_tex("enemy_seeker")
		return {
			"idle_a": mite_tex,
			"idle_b": mite_tex,
			"attack": mite_tex,
			"pain": mite_tex,
			"death": mite_tex,
		}
	if enemy_type == 7:
		return {
			"idle_a": load_tex("res://assets/sprites/enemies/head/heada1.png"),
			"idle_b": load_tex("res://assets/sprites/enemies/head/headb1.png"),
			"attack": load_tex("res://assets/sprites/enemies/head/headc1.png"),
			"pain": load_tex("res://assets/sprites/enemies/head/heade1.png"),
			"death": load_tex("res://assets/sprites/enemies/head/headl0.png"),
		}
	if enemy_type == 8:
		return {
			"idle_a": load_tex("res://assets/sprites/enemies/skul/skula1.png"),
			"idle_b": load_tex("res://assets/sprites/enemies/skul/skulb1.png"),
			"attack": load_tex("res://assets/sprites/enemies/skul/skulc1.png"),
			"pain": load_tex("res://assets/sprites/enemies/skul/skule1.png"),
			"death": load_tex("res://assets/sprites/enemies/skul/skulk0.png"),
		}
	var slug := _abstract_enemy_slug(enemy_type)
	var base := "res://assets/sprites/abstract_enemies/%d_%s/" % [enemy_type, slug]
	return {
		"idle_a": load_tex(base + "idle_a.png"),
		"idle_b": load_tex(base + "idle_b.png"),
		"attack": load_tex(base + "attack.png"),
		"pain": load_tex(base + "pain.png"),
		"death": load_tex(base + "death.png"),
	}


static func _abstract_enemy_slug(enemy_type: int) -> String:
	match enemy_type:
		0:
			return "signal_wraith"
		1:
			return "monolith_eye"
		2:
			return "geometric_seraph"
		3:
			return "rebar_hound"
		4:
			return "furnace_cenotaph"
		5:
			return "phase_prism"
		_:
			return "signal_wraith"


static func get_projectile_tex(key: String) -> Texture2D:
	return load_tex("res://assets/sprites/projectiles/proj_%s.png" % key)


static func get_weapon_textures(perk_type: int) -> Dictionary:
	var slug := _weapon_slug(perk_type)
	var base := "res://assets/sprites/weapons/%d_%s/" % [perk_type, slug]
	return {
		"idle": load_tex(base + "idle.png"),
		"recoil": load_tex(base + "recoil.png"),
		"reload": load_tex(base + "reload.png"),
		"flash": load_tex(base + "flash.png"),
		"pickup": load_tex("res://assets/sprites/pickups/%d_%s.png" % [perk_type, slug]),
	}


static func _weapon_slug(perk_type: int) -> String:
	match perk_type:
		0:
			return "smg"
		1:
			return "sniper"
		2:
			return "shotgun"
		3:
			return "rocket"
		4:
			return "doublebarrel"
		5:
			return "gravorb"
		6:
			return "needler"
		7:
			return "orbital"
		8:
			return "railgun"
		_:
			return "smg"
