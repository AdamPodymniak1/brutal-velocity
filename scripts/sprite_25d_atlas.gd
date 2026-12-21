class_name Sprite25DAtlas
extends RefCounted


const ENEMY_MANIFEST_PATH := "res://assets/sprites/enemies/manifest.json"

static var _enemy_tables: Dictionary = {}
static var _tex_cache: Dictionary = {}
static var _manifest_loaded: bool = false


static func load_tex(path: String) -> Texture2D:
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D
	if not ResourceLoader.exists(path):
		return null
	var t := ResourceLoader.load(path) as Texture2D
	if t != null:
		_tex_cache[path] = t
	return t


static func _ensure_manifest() -> void:
	if _manifest_loaded:
		return
	_manifest_loaded = true
	if not FileAccess.file_exists(ENEMY_MANIFEST_PATH):
		return
	var f := FileAccess.open(ENEMY_MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return
	var txt := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return
	var manifest := parsed as Dictionary
	for prefix in manifest.keys():
		var p_str := String(prefix)
		var table: Dictionary = {}
		var files: Array = manifest[prefix]
		for fn_v in files:
			var fn := String(fn_v)
			if fn.length() < 6:
				continue
			var rest := fn.substr(4)
			var f1 := rest.substr(0, 1)
			var r1 := int(rest.substr(1, 1))
			var full_path := "res://assets/sprites/enemies/%s/%s.png" % [p_str, fn]
			if not table.has(f1):
				table[f1] = {}
			var map1: Dictionary = table[f1]
			map1[r1] = {"path": full_path, "flip": false}
			if rest.length() >= 4:
				var f2 := rest.substr(2, 1)
				var r2 := int(rest.substr(3, 1))
				if not table.has(f2):
					table[f2] = {}
				var map2: Dictionary = table[f2]
				map2[r2] = {"path": full_path, "flip": true}
		_enemy_tables[p_str] = table


static func get_enemy_frame(prefix: String, frame_letter: String, angle_1_to_8: int) -> Dictionary:
	_ensure_manifest()
	if not _enemy_tables.has(prefix):
		return {}
	var table: Dictionary = _enemy_tables[prefix]
	var letter := frame_letter.to_lower()
	if not table.has(letter):
		if table.has("a"):
			letter = "a"
		else:
			return {}
	var rmap: Dictionary = table[letter]
	var entry: Dictionary = {}
	if rmap.has(0):
		entry = rmap[0]
	elif rmap.has(angle_1_to_8):
		entry = rmap[angle_1_to_8]
	elif rmap.has(1):
		entry = rmap[1]
	else:
		for rk in rmap.keys():
			entry = rmap[rk]
			break
	if entry.is_empty():
		return {}
	var tex := load_tex(String(entry["path"]))
	if tex == null:
		return {}
	return {"tex": tex, "flip": bool(entry["flip"])}


static func get_abstract_enemy_textures(enemy_type: int) -> Dictionary:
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
