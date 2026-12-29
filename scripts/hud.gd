class_name KineticHUD
extends Control


@export var player_path: NodePath

static var instance: KineticHUD = null

const UI_SETTINGS_PATH := "user://ui_settings.cfg"

var _player: PlayerController
var _font: Font
var _font_mono: Font
var _font_display: Font
var _hud_visible: bool = true
var minimal_ui: bool = true

var _event_label: String = ""
var _event_bonus: float = 0.0
var _event_timer: float = 0.0
var _event_color: Color = Color(0.18, 0.86, 1.0)

var _finish_banner_timer: float = 0.0
var _last_finish_time: float = 0.0
var _last_finish_peak: float = 0.0
var _last_finish_chain: int = 0
var _last_finish_is_best: bool = false
var _last_finish_unlocked_cassette: bool = false
var _pickup_anims: Array[Dictionary] = []
var _hp_ghost: float = 100.0
var _hud_clock: float = 0.0
var _loc_banner_title: String = ""
var _loc_banner_sector: String = ""
var _loc_banner_elapsed: float = 99.0
var _loc_banner_duration: float = 3.5
var _loc_banner_origin: Vector3 = Vector3.ZERO
var _loc_banner_dismiss_dist: float = 54.0
var _loc_banner_fading_out: bool = false
var _loc_banner_fade_t: float = 0.0

const COL_BG := Color(0.08, 0.09, 0.10, 0.74)
const COL_HEAVY := Color(0.72, 0.68, 0.60, 0.94)
const COL_FLOW := Color(0.34, 0.74, 0.76, 0.96)
const COL_OVERDRIVE := Color(0.88, 0.68, 0.30, 0.98)
const COL_OVERCAP := Color(0.46, 0.82, 0.52, 0.98)
const COL_CAP_WARN := Color(0.84, 0.30, 0.24, 0.98)
const COL_TEXT := Color(0.92, 0.93, 0.92, 0.96)
const COL_MUTED := Color(0.62, 0.65, 0.68, 0.88)

const MIN_BG := Color(0.06, 0.07, 0.075, 0.76)
const MIN_BORDER := Color(0.56, 0.58, 0.57, 0.44)
const MIN_BONE := Color(0.86, 0.87, 0.84, 0.94)
const MIN_MUTED := Color(0.58, 0.60, 0.59, 0.84)
const MIN_SLATE := Color(0.42, 0.64, 0.64, 0.92)
const MIN_AMBER := Color(0.82, 0.62, 0.28, 0.96)
const MIN_RUST := Color(0.76, 0.26, 0.22, 0.96)
const MIN_OLIVE := Color(0.48, 0.68, 0.44, 0.94)
const BUTTON_SEE := 26.0
const BUTTON_MARK := Color(0.66, 0.80, 0.40)
const TOLD_EVENTS: Array[String] = ["SHIELDED", "TOO ", "NO ", "NOTHING TO REWIND", "GRAPPLE LOCKED", "ANCHOR OUT", "FIRE THE ROCKET", "ROCKET AWAY", "RIDING", "HOOKED", "ENCORE  -", "DRY CLICK", "CLICK", "EMPTY", "GOD MODE", "NOCLIP", "SANDBOX", "SECTION TEST", "TP //"]
const MIN_SHADOW := Color(0.03, 0.035, 0.04, 0.78)


func _ready() -> void:
	instance = self
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_font_mono = _load_pixel_font("res://assets/fonts/Silkscreen-Regular.ttf")
	_font_display = _load_pixel_font("res://assets/fonts/Silkscreen-Bold.ttf")
	_load_ui_settings()

	if player_path != NodePath():
		_player = get_node_or_null(player_path) as PlayerController
	if _player == null:
		_player = get_tree().root.find_child("Player", true, false) as PlayerController

	if _player != null:
		_player.kinetic_event.connect(_on_kinetic_event)
		_player.course_finished.connect(_on_course_finished)
		_player.perk_collected.connect(_on_perk_collected)
		_player.perk_used.connect(_on_perk_used)


func _exit_tree() -> void:
	if instance == self:
		instance = null


func _load_pixel_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var src := ResourceLoader.load(path) as FontFile
		if src != null:
			var dup := src.duplicate() as FontFile
			dup.antialiasing = TextServer.FONT_ANTIALIASING_NONE
			dup.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
			dup.hinting = TextServer.HINTING_NONE
			dup.multichannel_signed_distance_field = false
			return dup
	return _font


func set_ui_mode(use_minimal: bool) -> void:
	minimal_ui = use_minimal
	_save_ui_settings()
	queue_redraw()


func _load_ui_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(UI_SETTINGS_PATH) == OK:
		minimal_ui = bool(cfg.get_value("hud", "minimal_ui", true))


func _save_ui_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("hud", "minimal_ui", minimal_ui)
	cfg.save(UI_SETTINGS_PATH)


func _unhandled_input(event: InputEvent) -> void:
	if _player != null and _player.console_open:
		return
	if event.is_action_pressed("toggle_hud"):
		_hud_visible = not _hud_visible
		queue_redraw()


func _on_perk_collected(perk_type: int, perk_name: String, perk_sub: String, perk_color: Color, slot_index: int) -> void:
	_pickup_anims.append({
		"type": perk_type,
		"name": perk_name,
		"sub": perk_sub,
		"color": perk_color,
		"slot": slot_index,
		"held": _player.perks[slot_index],
		"t": 0.0,
	})


func _on_perk_used(_perk_type: int, _perk_name: String, _perk_color: Color) -> void:
	_sync_pickup_anims()


func _sync_pickup_anims() -> void:
	for a in range(_pickup_anims.size() - 1, -1, -1):
		var at := -1
		for i in range(_player.perks.size()):
			if is_same(_player.perks[i], _pickup_anims[a]["held"]):
				at = i
		if at < 0:
			_pickup_anims.remove_at(a)
		else:
			_pickup_anims[a]["slot"] = at


func _on_kinetic_event(label: String, bonus: float, _intensity: float, _pos: Vector3) -> void:
	if not TOLD_EVENTS.any(func(told: String) -> bool: return label.begins_with(told)):
		return
	_event_label = label
	_event_bonus = bonus
	_event_timer = 1.35
	if label.contains("OVERCAP"):
		_event_color = COL_OVERCAP
	elif label.contains("VOID UPDRAFT") or label.contains("VOID CONSUMED"):
		_event_color = Color(0.18, 0.94, 1.0)
	elif label.contains("+30 HP") or label.contains("+20 HP") or label.contains("ARENA CLEARED") or label.contains("CHAMBERED"):
		_event_color = Color(0.24, 1.0, 0.65)
	elif label.contains("ELIMINATED") or label.contains("SHOTGUN") or label.contains("FLAK") or label.contains("BLAST"):
		_event_color = Color(1.0, 0.30, 0.24)
	elif label.contains("CAP"):
		_event_color = COL_CAP_WARN
	elif label.contains("SIDE DASH"):
		_event_color = Color(0.86, 0.30, 1.0)
	elif label.contains("GREAT STOMP"):
		_event_color = Color(1.0, 0.38, 0.16)
	elif label.contains("PULL GRAPPLE"):
		_event_color = Color(0.18, 0.94, 1.0)
	elif label.contains("REPULSION"):
		_event_color = Color(1.0, 0.22, 0.36)
	elif label.contains("VELOCITY CONVERT"):
		_event_color = Color(1.0, 0.80, 0.18)
	elif label.contains("SPATIAL ECHO"):
		_event_color = Color(0.16, 1.0, 0.72)
	elif label.contains("CONCRETE CONJURE"):
		_event_color = Color(0.48, 0.84, 1.0)
	elif label.contains("KINETIC RICOCHET") or label.contains("RICOCHET ARMED"):
		_event_color = Color(1.0, 0.28, 0.84)
	elif label.contains("COMPLETE") or label.contains("SLAM IMPACT") or label.contains("RICOCHET") or label.contains("TETHER"):
		_event_color = COL_OVERDRIVE
	else:
		_event_color = COL_FLOW


func show_location_banner(title: String, sector: String, origin_pos: Vector3) -> void:
	_loc_banner_title = title.to_upper()
	_loc_banner_sector = sector.to_upper()
	_loc_banner_elapsed = 0.0
	_loc_banner_duration = 3.4
	_loc_banner_origin = origin_pos
	_loc_banner_dismiss_dist = 54.0
	_loc_banner_fading_out = false
	_loc_banner_fade_t = 0.0
	queue_redraw()


func _on_course_finished(final_time: float, peak_spd: float, max_ch: int) -> void:
	_last_finish_time = final_time
	_last_finish_peak = peak_spd
	_last_finish_chain = max_ch
	_last_finish_is_best = (_player != null and _player.course_best_time > 0.0 and absf(_player.course_best_time - final_time) < 0.02)
	_last_finish_unlocked_cassette = (_player != null and _player.last_finish_unlocked_cassette)
	_finish_banner_timer = 7.5


func _process(delta: float) -> void:
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	_hud_clock += real_dt
	if _player != null:
		if _player.player_hp > _hp_ghost:
			_hp_ghost = _player.player_hp
		else:
			_hp_ghost = lerpf(_hp_ghost, _player.player_hp, clampf(4.2 * real_dt, 0.0, 1.0))
	if _event_timer > 0.0:
		_event_timer = maxf(0.0, _event_timer - real_dt)
	if _finish_banner_timer > 0.0:
		_finish_banner_timer = maxf(0.0, _finish_banner_timer - real_dt)
	if _loc_banner_elapsed < _loc_banner_duration:
		_loc_banner_elapsed += real_dt
		if _player != null and not _loc_banner_fading_out and _loc_banner_elapsed > 0.65:
			var dist_from_start := _player.global_position.distance_to(_loc_banner_origin)
			if dist_from_start >= _loc_banner_dismiss_dist:
				_loc_banner_fading_out = true
				_loc_banner_fade_t = 0.0
		if _loc_banner_fading_out:
			_loc_banner_fade_t += real_dt / 0.42
			if _loc_banner_fade_t >= 1.0:
				_loc_banner_elapsed = _loc_banner_duration + 1.0
	if not _pickup_anims.is_empty():
		_sync_pickup_anims()
	var i := _pickup_anims.size() - 1
	while i >= 0:
		var item: Dictionary = _pickup_anims[i]
		item["t"] = float(item["t"]) + real_dt
		if float(item["t"]) >= 1.18:
			_pickup_anims.remove_at(i)
		i -= 1
	queue_redraw()


func _get_phase_color(spd: float) -> Color:
	if spd > _player.max_hard_speed + 0.1:
		return COL_OVERCAP
	if spd < _player.flow_threshold:
		return COL_HEAVY
	elif spd < _player.overdrive_threshold:
		var t := smoothstep(_player.flow_threshold, _player.overdrive_threshold, spd)
		return COL_FLOW.lerp(COL_OVERDRIVE, t * 0.35)
	else:
		var t := smoothstep(_player.overdrive_threshold, 28.0, spd)
		return COL_FLOW.lerp(COL_OVERDRIVE, 0.35 + t * 0.65)


func _get_state_label() -> String:
	if _player.horiz_speed > _player.max_hard_speed + 0.1:
		return "OVERCAP SURGE"
	match _player.moves.mode:

		PerkMoves.Mode.REWIND:
			return "REWINDING"

	match _player.state:
		PlayerController.MoveState.IDLE:
			return "READY"
		PlayerController.MoveState.HEAVY_ACCEL:
			return "HEAVY ACCEL"
		PlayerController.MoveState.FLOW_RUN:
			return "OVERDRIVE" if _player.horiz_speed >= _player.overdrive_threshold else "FLOW"
		PlayerController.MoveState.SLIDING:
			return "KINETIC SLIDE"
		PlayerController.MoveState.SLAM_DIVE:
			return "GREAT STOMP" if _player.great_stomp_active else "GROUND SLAM"
		PlayerController.MoveState.WALL_RUN:
			return "WALL CAP DRAG" if _player.wall_cap_drag > 0.08 else "WALL RUN"
		PlayerController.MoveState.VAULTING:
			return "FLOW VAULT"
		PlayerController.MoveState.RAIL_GRIND:
			return "RAIL GRIND"
		PlayerController.MoveState.GRAPPLE_TETHER:
			return "TETHER SWING [RMB]"
		PlayerController.MoveState.GRAPPLE_PULL:
			return "PULL GRAPPLE"
		_:
			return "OVERDRIVE AIR" if _player.horiz_speed >= _player.overdrive_threshold else "AIRBORNE"


func _draw_restart_hold(center: Vector2) -> void:
	if _player.restart_hold < 0.25:
		return
	var wide := 176.0
	var at := center + Vector2(-wide * 0.5, 92.0)
	var fs := 14
	var text := "RESTART LEVEL"
	var tw := _font_display.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_rect(Rect2(at - Vector2(8.0, 22.0), Vector2(wide + 16.0, 38.0)), MIN_BG)
	draw_string(_font_display, at + Vector2((wide - tw) * 0.5, -4.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, MIN_BONE)
	draw_rect(Rect2(at + Vector2(0.0, 4.0), Vector2(wide, 5.0)), MIN_BORDER)
	draw_rect(Rect2(at + Vector2(0.0, 4.0), Vector2(roundf(wide * _player.restart_hold), 5.0)), MIN_AMBER)


func _draw() -> void:
	if _player == null or _font == null:
		return

	var sz := get_viewport_rect().size
	var center := sz * 0.5
	_draw_restart_hold(center)

	if minimal_ui:
		_draw_minimal_hud(sz, center)
		return

	_draw_crosshair_and_arc(center)
	_draw_incoming_threat_radar(center)
	_draw_damage_direction_indicators(center)

	if not _hud_visible:
		return

	_draw_crosshair_hp_indicator(center)
	_draw_wall_cap_meter(center)
	_draw_grapple_timer_meter(center)
	_draw_rail_lean(center)
	_draw_grapple_assist_lock(center)
	_draw_enemy_target_markers(sz, center)
	_draw_gun_lock_reticle()
	_draw_button_marks()
	_draw_hitmarker(center)
	_draw_kinetic_callout(center)
	_draw_arena_clear_pulse(sz, center)
	_draw_perk_inventory_left(sz)
	_draw_perk_pickup_anims(sz, center)
	if _player.reload_active:
		_draw_reload_gesture_ui(center)
	_draw_armed_bars(center)
	_draw_spatial_echo_marker()
	_draw_perk_aids(sz * 0.5)
	_draw_health_and_damage(sz)
	_draw_top_left_info()
	_draw_top_right_course(sz)
	_draw_speed_graph(sz)

	if _loc_banner_elapsed < _loc_banner_duration:
		_draw_location_banner(sz, center)

	if _player.death_cause_timer > 0.0 and not _player.death_cause_text.is_empty() and not get_tree().paused and not _player.is_dead:
		_draw_death_cause_banner(sz, center)

	if _finish_banner_timer > 0.0:
		_draw_finish_banner(center)

	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _player.console_open and not _player.cassette_open and not get_tree().paused:
		_draw_mouse_paused_hint(center)


func _muted_brutal_accent(col: Color) -> Color:
	var luma := col.r * 0.299 + col.g * 0.587 + col.b * 0.114
	var desat := Color(luma, luma, luma, col.a).lerp(col, 0.62)
	return desat.lerp(MIN_BONE, 0.10)


func _get_minimal_speed_color(spd: float) -> Color:
	if spd > _player.max_hard_speed + 0.1:
		return MIN_OLIVE
	if spd < _player.flow_threshold:
		return MIN_BONE.lerp(MIN_MUTED, 0.25)
	if spd < _player.overdrive_threshold:
		var t := smoothstep(_player.flow_threshold, _player.overdrive_threshold, spd)
		return MIN_SLATE.lerp(MIN_AMBER, t * 0.35)
	var t2 := smoothstep(_player.overdrive_threshold, 28.0, spd)
	return MIN_SLATE.lerp(MIN_AMBER, 0.35 + t2 * 0.65)


func _px(v: Vector2, grid: float = 2.0) -> Vector2:
	return Vector2(floorf(v.x / grid) * grid, floorf(v.y / grid) * grid)


func _draw_px_rect(pos: Vector2, sz: Vector2, col: Color, grid: float = 2.0) -> void:
	var p := _px(pos, grid)
	var s := Vector2(maxf(grid, roundf(sz.x / grid) * grid), maxf(grid, roundf(sz.y / grid) * grid))
	draw_rect(Rect2(p, s), col, true)


func _draw_px_line(p0: Vector2, p1: Vector2, col: Color, px_sz: float = 2.0, with_shadow: bool = false) -> void:
	var a := _px(p0, px_sz)
	var b := _px(p1, px_sz)
	var d := b - a
	var steps := maxi(1, int(maxf(absf(d.x), absf(d.y)) / px_sz))
	var shadow_c := Color(MIN_SHADOW.r, MIN_SHADOW.g, MIN_SHADOW.b, col.a * 0.78)
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var pt := _px(a.lerp(b, t), px_sz)
		if with_shadow:
			draw_rect(Rect2(pt + Vector2(px_sz, px_sz), Vector2(px_sz, px_sz)), shadow_c, true)
		draw_rect(Rect2(pt, Vector2(px_sz, px_sz)), col, true)


func _draw_px_diamond(center: Vector2, radius: float, col: Color, px_sz: float = 4.0, with_shadow: bool = true) -> void:
	var c := _px(center, px_sz)
	var r := roundf(radius / px_sz) * px_sz
	var top := c + Vector2(0.0, -r)
	var right := c + Vector2(r, 0.0)
	var bot := c + Vector2(0.0, r)
	var left := c + Vector2(-r, 0.0)
	_draw_px_line(top, right, col, px_sz, with_shadow)
	_draw_px_line(right, bot, col, px_sz, with_shadow)
	_draw_px_line(bot, left, col, px_sz, with_shadow)
	_draw_px_line(left, top, col, px_sz, with_shadow)


func _draw_px_box(rect: Rect2, bg_col: Color, border_col: Color, accent_col: Color = Color.TRANSPARENT, accent_side: int = 0) -> void:
	var p := _px(rect.position, 2.0)
	var s := Vector2(maxf(8.0, roundf(rect.size.x / 2.0) * 2.0), maxf(8.0, roundf(rect.size.y / 2.0) * 2.0))
	var g := 2.0
	var sh := Color(MIN_SHADOW.r, MIN_SHADOW.g, MIN_SHADOW.b, bg_col.a * 0.85)
	draw_rect(Rect2(p + Vector2(g, g), s), sh, true)

	draw_rect(Rect2(p.x + g, p.y, s.x - g * 2.0, s.y), bg_col, true)
	draw_rect(Rect2(p.x, p.y + g, s.x, s.y - g * 2.0), bg_col, true)

	draw_rect(Rect2(p.x + g, p.y, s.x - g * 2.0, g), border_col, true)
	draw_rect(Rect2(p.x + g, p.y + s.y - g, s.x - g * 2.0, g), border_col, true)
	draw_rect(Rect2(p.x, p.y + g, g, s.y - g * 2.0), border_col, true)
	draw_rect(Rect2(p.x + s.x - g, p.y + g, g, s.y - g * 2.0), border_col, true)

	if accent_col.a > 0.01:
		if accent_side == -1:
			draw_rect(Rect2(p.x, p.y + g, g * 2.0, s.y - g * 2.0), accent_col, true)
		elif accent_side == 1:
			draw_rect(Rect2(p.x + s.x - g * 2.0, p.y + g, g * 2.0, s.y - g * 2.0), accent_col, true)


func _draw_px_brackets(pt: Vector2, radius: float, arm: float, col: Color, px_sz: float = 2.0) -> void:
	var c := _px(pt, px_sz)
	var r := roundf(radius / px_sz) * px_sz
	var b := maxf(px_sz * 2.0, roundf(arm / px_sz) * px_sz)
	var sh := Color(MIN_SHADOW.r, MIN_SHADOW.g, MIN_SHADOW.b, col.a * 0.82)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var cx := c.x + sx * r
			var cy := c.y + sy * r
			var hx := cx - b if sx > 0.0 else cx
			var hy := cy - px_sz if sy > 0.0 else cy
			var vx := cx - px_sz if sx > 0.0 else cx
			var vy := cy - b if sy > 0.0 else cy
			draw_rect(Rect2(hx + px_sz, hy + px_sz, b, px_sz), sh, true)
			draw_rect(Rect2(vx + px_sz, vy + px_sz, px_sz, b), sh, true)
			draw_rect(Rect2(hx, hy, b, px_sz), col, true)
			draw_rect(Rect2(vx, vy, px_sz, b), col, true)


func _draw_px_arc(center: Vector2, radius: float, start_a: float, end_a: float, segments: int, fill_ratio: float, track_col: Color, fill_col: Color, px_sz: float = 4.0, ghost_ratio: float = -1.0, ghost_col: Color = Color.TRANSPARENT) -> void:
	var total_span := end_a - start_a
	var step := total_span / float(segments)
	var sh_base := Color(MIN_SHADOW.r, MIN_SHADOW.g, MIN_SHADOW.b, 0.70)
	for i in range(segments):
		var seg_frac := (float(i) + 0.5) / float(segments)
		var col := track_col
		var lit := false
		if seg_frac <= fill_ratio:
			col = fill_col
			lit = true
		elif ghost_ratio > fill_ratio and seg_frac <= ghost_ratio:
			col = ghost_col
			lit = true
		var a := start_a + (float(i) + 0.5) * step
		var pt := _px(center + Vector2(cos(a), sin(a)) * radius - Vector2(px_sz * 0.5, px_sz * 0.5), 2.0)
		if lit:
			draw_rect(Rect2(pt + Vector2(2.0, 2.0), Vector2(px_sz, px_sz)), Color(sh_base.r, sh_base.g, sh_base.b, col.a * 0.72), true)
		draw_rect(Rect2(pt, Vector2(px_sz, px_sz)), col, true)


func _draw_px_text(font: Font, pos: Vector2, text: String, align: HorizontalAlignment, width: float, font_size: int, col: Color, with_shadow: bool = true) -> void:
	var p := _px(pos, 2.0)
	if with_shadow:
		draw_string(font, p + Vector2(2.0, 2.0), text, align, width, font_size, Color(MIN_SHADOW.r, MIN_SHADOW.g, MIN_SHADOW.b, col.a * 0.85))
	draw_string(font, p, text, align, width, font_size, col)


func _draw_minimal_hud(sz: Vector2, center: Vector2) -> void:
	_draw_minimal_crosshair_and_arc(center)
	_draw_minimal_incoming_radar(center)
	_draw_minimal_damage_dirs(center)

	if not _hud_visible:
		return

	_draw_minimal_crosshair_hp(center)
	_draw_minimal_wall_cap(center)
	_draw_minimal_grapple_timer(center)
	_draw_rail_lean(center)
	_draw_minimal_grapple_lock(center)
	_draw_minimal_enemy_markers(sz, center)
	_draw_minimal_gun_lock_reticle()
	_draw_button_marks()
	_draw_minimal_hitmarker(center)
	_draw_minimal_arena_clear_pulse(sz, center)
	_draw_minimal_perk_inventory(sz)
	_draw_minimal_pickup_anims(sz, center)
	if _player.reload_active:
		_draw_minimal_reload_ui(center)
	_draw_minimal_armed_bars(center)
	_draw_perk_aids(center)
	_draw_minimal_echo_marker()
	_draw_minimal_timer(sz)
	_draw_arena_tally(sz)

	if _loc_banner_elapsed < _loc_banner_duration:
		_draw_location_banner(sz, center)

	if _player.death_cause_timer > 0.0 and not _player.death_cause_text.is_empty() and not get_tree().paused and not _player.is_dead:
		_draw_death_cause_banner(sz, center)

	if _finish_banner_timer > 0.0:
		_draw_minimal_finish_banner(center)

	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _player.console_open and not _player.cassette_open and not get_tree().paused:
		_draw_minimal_paused_hint(center)


func _draw_location_banner(sz: Vector2, center: Vector2) -> void:
	if _loc_banner_title.is_empty():
		return
	var t := _loc_banner_elapsed
	var in_t := clampf(t / 0.14, 0.0, 1.0)
	var out_alpha := 1.0
	if _loc_banner_fading_out:
		out_alpha = clampf(1.0 - _loc_banner_fade_t, 0.0, 1.0)
	elif t > _loc_banner_duration - 0.65:
		out_alpha = clampf((_loc_banner_duration - t) / 0.65, 0.0, 1.0)
	var alpha := in_t * out_alpha
	if alpha <= 0.01:
		return

	var punch := 1.0 - ease(clampf(t / 0.24, 0.0, 1.0), 0.35)
	var has_sector := not _loc_banner_sector.is_empty()
	var band_y := floorf(sz.y * 0.20 / 2.0) * 2.0
	var band_h := 112.0 if has_sector else 92.0
	var bar_w := roundf(lerpf(sz.x * 0.14, minf(sz.x * 0.62, 640.0), clampf(t / 0.22, 0.0, 1.0)) / 2.0) * 2.0
	var bx := floorf((center.x - bar_w * 0.5) / 2.0) * 2.0

	draw_rect(Rect2(bx, band_y, bar_w, band_h), Color(0.04, 0.045, 0.05, 0.68 * alpha), true)
	draw_rect(Rect2(bx, band_y, bar_w, 4.0), Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.92 * alpha), true)
	draw_rect(Rect2(bx, band_y + band_h - 4.0, bar_w, 4.0), Color(MIN_BORDER.r, MIN_BORDER.g, MIN_BORDER.b, 0.72 * alpha), true)

	var flash_a := punch * 0.35 * out_alpha
	if flash_a > 0.01:
		draw_rect(Rect2(bx, band_y + 4.0, bar_w, band_h - 8.0), Color(0.92, 0.86, 0.72, flash_a), true)

	var f_title := _font_display if minimal_ui else _font
	var f_sub := _font_mono if minimal_ui else _font
	if has_sector:
		_draw_px_text(f_sub, Vector2(bx, band_y + 30.0), _loc_banner_sector, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 14, Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.95 * alpha))

	var title_sz := 44 if sz.x >= 1200.0 else 32
	var jitter_y := roundf((punch * 4.0) / 2.0) * 2.0
	var title_y := (band_y + 82.0) if has_sector else (band_y + 62.0)
	_draw_px_text(f_title, Vector2(bx, title_y + jitter_y), _loc_banner_title, HORIZONTAL_ALIGNMENT_CENTER, bar_w, title_sz, Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.98 * alpha))


func _draw_minimal_crosshair_and_arc(center: Vector2) -> void:
	var c := _px(center, 2.0)
	var spd := _player.horiz_speed
	var col := _get_minimal_speed_color(spd)
	if _player.wall_cap_drag > 0.1:
		col = col.lerp(MIN_RUST, _player.wall_cap_drag)

	var gap := roundf((lerpf(6.0, 12.0, clampf(spd / 28.0, 0.0, 1.0)) + _player.crosshair_bloom * 10.0) / 2.0) * 2.0
	var tick := roundf((4.0 + _player.crosshair_bloom * 2.0) / 2.0) * 2.0
	var c_col := MIN_BONE

	draw_rect(Rect2(c + Vector2(0.0, 0.0), Vector2(4.0, 4.0)), MIN_SHADOW, true)
	draw_rect(Rect2(c - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), c_col, true)

	var ticks: Array[Rect2] = [
		Rect2(c.x - gap - tick, c.y - 1.0, tick, 2.0),
		Rect2(c.x + gap, c.y - 1.0, tick, 2.0),
		Rect2(c.x - 1.0, c.y - gap - tick, 2.0, tick),
		Rect2(c.x - 1.0, c.y + gap, 2.0, tick),
	]
	for tr in ticks:
		var rp := _px(tr.position, 2.0)
		draw_rect(Rect2(rp + Vector2(2.0, 2.0), tr.size), MIN_SHADOW, true)
		draw_rect(Rect2(rp, tr.size), c_col, true)

	if _player.grapple_mode != PlayerController.GrappleMode.NONE or _player.grapple_target_in_range:
		var r := 14.0 if _player.grapple_mode == PlayerController.GrappleMode.NONE else 18.0
		var gcol := MIN_SLATE if _player.grapple_mode == PlayerController.GrappleMode.NONE else MIN_AMBER
		_draw_px_brackets(c, r, 6.0, gcol, 2.0)

	if not _hud_visible:
		return

	var arc_radius := 42.0
	var start_a := deg_to_rad(148.0)
	var end_a := deg_to_rad(32.0)
	var max_arc_v := _player.max_hard_speed
	var fill_t := clampf(spd / max_arc_v, 0.0, 1.0)
	_draw_px_arc(c, arc_radius, start_a, end_a, 15, fill_t, Color(0.86, 0.87, 0.84, 0.16), col, 4.0)

	var flow_t := clampf(_player.flow_threshold / max_arc_v, 0.0, 1.0)
	var od_t := clampf(_player.overdrive_threshold / max_arc_v, 0.0, 1.0)
	for notch_t: float in [flow_t, od_t]:
		var na := lerpf(start_a, end_a, notch_t)
		var np := _px(c + Vector2(cos(na), sin(na)) * (arc_radius + 6.0) - Vector2(1.0, 1.0), 2.0)
		draw_rect(Rect2(np, Vector2(2.0, 2.0)), Color(0.86, 0.87, 0.84, 0.55), true)

	if _player.double_jump_unlocked:
		var dj_ready := _player.air_jumps_left > 0
		var dj_col := Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.84) if dj_ready else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.16)
		var jp := _px(Vector2(c.x - 14.0, c.y + 50.0), 2.0)
		if dj_ready:
			draw_rect(Rect2(jp + Vector2(2.0, 2.0), Vector2(28.0, 4.0)), MIN_SHADOW, true)
		draw_rect(Rect2(jp, Vector2(28.0, 4.0)), dj_col, true)


func _draw_minimal_crosshair_hp(center: Vector2) -> void:
	var hud_a := _player.hp_hud_alpha
	if hud_a <= 0.01:
		return

	var c := _px(center, 2.0)
	var hp := _player.player_hp
	var max_hp := maxf(_player.player_max_hp, 1.0)
	var hp_t := clampf(hp / max_hp, 0.0, 1.0)
	var ghost_t := clampf(_hp_ghost / max_hp, 0.0, 1.0)
	var arc_radius := 42.0
	var start_a := deg_to_rad(212.0)
	var end_a := deg_to_rad(328.0)

	var col := Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.90 * hud_a)
	if hp_t < 0.30:
		var pulse := 0.58 + 0.42 * sin(_hud_clock * 11.0)
		col = Color(MIN_RUST.r, MIN_RUST.g, MIN_RUST.b, 0.96 * pulse * hud_a)
	elif hp_t < 0.58:
		col = Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.92 * hud_a)

	var track_c := Color(0.86, 0.87, 0.84, 0.14 * hud_a)
	var ghost_c := Color(0.92, 0.88, 0.86, 0.55 * hud_a)
	_draw_px_arc(c, arc_radius, start_a, end_a, 13, hp_t, track_c, col, 4.0, ghost_t, ghost_c)


func _draw_minimal_wall_cap(center: Vector2) -> void:
	var on_wall := _player.state == PlayerController.MoveState.WALL_RUN
	if not on_wall and _player.wall_stamina >= 0.995:
		return
	var side_x := -82.0
	var bar_pos := _px(center + Vector2(side_x, -36.0), 2.0)
	var bar_size := Vector2(8.0, 72.0)
	var bg_a := 1.0 if on_wall else 0.78
	_draw_px_box(
		Rect2(bar_pos - Vector2(2.0, 2.0), bar_size + Vector2(4.0, 4.0)),
		Color(MIN_BG.r, MIN_BG.g, MIN_BG.b, MIN_BG.a * bg_a),
		Color(MIN_BORDER.r, MIN_BORDER.g, MIN_BORDER.b, MIN_BORDER.a * bg_a)
	)
	var segs := 10
	var fill_r := clampf(_player.wall_stamina, 0.0, 1.0)
	var col := MIN_SLATE
	if on_wall:
		if _player.wall_cap_drag > 0.08 or fill_r < 0.25:
			col = MIN_RUST
		elif fill_r < 0.45:
			col = MIN_AMBER
	else:
		if _player.wall_stamina_depleted:
			var pulse := 0.45 + 0.55 * sin(_hud_clock * 18.0)
			col = Color(MIN_RUST.r, MIN_RUST.g, MIN_RUST.b, pulse)
		else:
			col = Color(MIN_SLATE.r, MIN_SLATE.g, MIN_SLATE.b, 0.75)
	for i in range(segs):
		var frac := (float(i) + 0.5) / float(segs)
		var sy := bar_pos.y + bar_size.y - float(i + 1) * 6.0 - 4.0
		draw_rect(Rect2(bar_pos.x + 2.0, sy, 4.0, 4.0), col if frac <= fill_r else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.12 * bg_a), true)


func _draw_minimal_grapple_timer(center: Vector2) -> void:
	var swinging := _player.grapple_mode == PlayerController.GrappleMode.TETHER
	if not swinging and _player.grapple_stamina >= 0.995:
		return
	var rem := clampf(_player.grapple_stamina, 0.0, 1.0)
	var bar_pos := _px(center + Vector2(74.0, -36.0), 2.0)
	var bar_size := Vector2(8.0, 72.0)
	var bg_a := 1.0 if swinging else 0.78
	_draw_px_box(
		Rect2(bar_pos - Vector2(2.0, 2.0), bar_size + Vector2(4.0, 4.0)),
		Color(MIN_BG.r, MIN_BG.g, MIN_BG.b, MIN_BG.a * bg_a),
		Color(MIN_BORDER.r, MIN_BORDER.g, MIN_BORDER.b, MIN_BORDER.a * bg_a)
	)
	var segs := 10
	var col := MIN_AMBER
	if swinging:
		var warn := rem < 0.28
		var pulse := (0.55 + 0.45 * sin(_hud_clock * 28.0)) if warn else 1.0
		col = Color(MIN_RUST.r, MIN_RUST.g, MIN_RUST.b, pulse) if warn else MIN_AMBER
	else:
		if _player.grapple_stamina_depleted:
			var pulse_d := 0.45 + 0.55 * sin(_hud_clock * 18.0)
			col = Color(MIN_RUST.r, MIN_RUST.g, MIN_RUST.b, pulse_d)
		else:
			col = Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.75)
	for i in range(segs):
		var frac := (float(i) + 0.5) / float(segs)
		var sy := bar_pos.y + bar_size.y - float(i + 1) * 6.0 - 4.0
		draw_rect(Rect2(bar_pos.x + 2.0, sy, 4.0, 4.0), col if frac <= rem else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.12 * bg_a), true)


func _draw_rail_lean(center: Vector2) -> void:
	if _player.state != PlayerController.MoveState.RAIL_GRIND or _player.intro_locked:
		return
	var c := _px(center + Vector2(0.0, 74.0), 2.0)
	var half_w := 40.0
	var turn := _player.rail_turn_hint
	var lean := _player.rail_lean
	var drive := turn * lean

	_draw_px_box(Rect2(c.x - half_w - 2.0, c.y - 4.0, half_w * 2.0 + 4.0, 8.0), MIN_BG, MIN_BORDER)
	if absf(turn) > 0.05:
		var tw := roundf(half_w * absf(turn) / 2.0) * 2.0
		draw_rect(Rect2(c.x - tw if turn > 0.0 else c.x, c.y - 2.0, tw, 4.0), Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.40), true)

	var col := MIN_BONE
	if drive > 0.03:
		col = MIN_OLIVE
	elif drive < -0.03:
		col = MIN_RUST
	draw_rect(Rect2(_px(Vector2(c.x - lean * (half_w - 3.0) - 3.0, c.y - 6.0), 2.0), Vector2(6.0, 12.0)), col, true)

	var dim := Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.28)
	var l_key := "< " + GameSettings.get_action_bind_label("move_left")
	var r_key := GameSettings.get_action_bind_label("move_right") + " >"
	_draw_px_text(_font_mono, Vector2(c.x - half_w - 88.0, c.y + 5.0), l_key, HORIZONTAL_ALIGNMENT_RIGHT, 80.0, 14, MIN_AMBER if turn > 0.05 else dim)
	_draw_px_text(_font_mono, Vector2(c.x + half_w + 8.0, c.y + 5.0), r_key, HORIZONTAL_ALIGNMENT_LEFT, 80.0, 14, MIN_AMBER if turn < -0.05 else dim)


func _draw_minimal_grapple_lock(center: Vector2) -> void:
	if not _player.grapple_using_assist or _player.camera == null:
		return
	if _player.camera.is_position_behind(_player.grapple_target_pos):
		return
	var sp := _px(_player.camera.unproject_position(_player.grapple_target_pos), 2.0)
	var col := MIN_AMBER
	if sp.distance_to(center) > 22.0:
		var steps := clampi(int(sp.distance_to(center) / 10.0), 3, 22)
		for i in range(1, steps):
			var dp := _px(center.lerp(sp, float(i) / float(steps)), 2.0)
			draw_rect(Rect2(dp, Vector2(2.0, 2.0)), Color(col.r, col.g, col.b, 0.35), true)
	_draw_px_brackets(sp, 14.0, 6.0, col, 2.0)
	draw_rect(Rect2(sp - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), col, true)


func _draw_minimal_gun_lock_reticle() -> void:
	if _player.gun_lock_enemy == null or not is_instance_valid(_player.gun_lock_enemy) or _player.camera == null:
		return
	if _player.camera.is_position_behind(_player.gun_lock_pos):
		return
	var pt := _px(_player.camera.unproject_position(_player.gun_lock_pos), 2.0)
	var pulse := 0.78 + 0.22 * sin(_hud_clock * 10.0)
	var col := Color(MIN_RUST.r, MIN_RUST.g, MIN_RUST.b, 0.94 * pulse)
	_draw_px_brackets(pt, 16.0, 6.0, col, 2.0)
	draw_rect(Rect2(pt + Vector2(-4.0, -1.0), Vector2(8.0, 2.0)), col, true)
	draw_rect(Rect2(pt + Vector2(-1.0, -4.0), Vector2(2.0, 8.0)), col, true)


func _draw_button_marks() -> void:
	if _player.camera == null or _player.is_dead:
		return
	var cam := _player.camera
	for n in get_tree().get_nodes_in_group(&"press_buttons"):
		if not n.call(&"is_button_waiting"):
			continue
		var at: Vector3 = n.call(&"get_button_pos")
		var gap := cam.global_position.distance_to(at)
		if gap > BUTTON_SEE or cam.is_position_behind(at):
			continue
		var ray := PhysicsRayQueryParameters3D.create(cam.global_position, at.move_toward(cam.global_position, 0.9), 1, [_player.get_rid()])
		if not _player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		var ready: bool = n.call(&"can_press")
		var pt := _px(cam.unproject_position(at), 2.0)
		var pulse := 0.78 + 0.22 * sin(_hud_clock * 10.0)
		var col := Color(BUTTON_MARK.r, BUTTON_MARK.g, BUTTON_MARK.b, pulse)
		var wide := roundf(lerpf(50.0, 22.0, clampf(gap / BUTTON_SEE, 0.0, 1.0)) / 2.0) * 2.0
		var shade := Color(0.03, 0.035, 0.025, 0.80)
		_draw_px_brackets(pt + Vector2(2.0, 2.0), wide, 12.0, shade, 4.0)
		_draw_px_brackets(pt, wide, 12.0, col, 4.0)
		var text := "PRESS [%s]" % GameSettings.get_action_bind_label("interact") if ready else "BUTTON"
		var plate := Rect2(_px(pt + Vector2(-58.0, wide + 12.0), 2.0), Vector2(116.0, 26.0))
		draw_rect(plate, shade, true)
		draw_rect(Rect2(plate.position, Vector2(4.0, plate.size.y)), col, true)
		_draw_px_text(_font, plate.position + Vector2(4.0, 19.0), text, HORIZONTAL_ALIGNMENT_CENTER, plate.size.x - 4.0, 16, col)


func _draw_minimal_enemy_markers(sz: Vector2, center: Vector2) -> void:
	if _player.camera == null:
		return
	var cam := _player.camera
	var cam_pos := cam.global_position
	var live_list: Array[KineticEnemy] = []
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		if cam_pos.distance_to(e.global_position) <= 165.0:
			live_list.append(e)
	if live_list.is_empty():
		return

	var show_edge_hints := live_list.size() <= 6
	var margin := 42.0
	for e in live_list:
		var pt := e.get_aim_target_pos() + Vector3(0.0, 1.65, 0.0)
		var dist := cam_pos.distance_to(pt)
		var col := _muted_brutal_accent(e.get_archetype_color())
		var behind := cam.is_position_behind(pt)
		var sp := _px(cam.unproject_position(pt), 2.0)
		var on_screen := (not behind and sp.x >= 20.0 and sp.x <= sz.x - 20.0 and sp.y >= 20.0 and sp.y <= sz.y - 20.0)
		if on_screen:
			var a := clampf(smoothstep(9.0, 22.0, dist) * 0.86, 0.40, 0.90)
			var r := 6.0 if dist > 38.0 else 8.0
			var mc := Color(col.r, col.g, col.b, a)
			var sh := Color(MIN_SHADOW.r, MIN_SHADOW.g, MIN_SHADOW.b, a * 0.85)
			draw_rect(Rect2(sp.x - r + 2.0, sp.y - r + 2.0, r * 2.0, 2.0), sh, true)
			draw_rect(Rect2(sp.x - r, sp.y - r, r * 2.0, 2.0), mc, true)
			draw_rect(Rect2(sp.x - r, sp.y + r - 2.0, r * 2.0, 2.0), mc, true)
			draw_rect(Rect2(sp.x - r, sp.y - r, 2.0, r * 2.0), mc, true)
			draw_rect(Rect2(sp.x + r - 2.0, sp.y - r, 2.0, r * 2.0), mc, true)
			draw_rect(Rect2(sp.x - 2.0, sp.y - 2.0, 4.0, 4.0), mc, true)
		elif show_edge_hints:
			var dir2 := (sp - center)
			if behind:
				dir2 = -dir2
			if dir2.length_squared() < 0.01:
				dir2 = Vector2(0.0, -1.0)
			dir2 = dir2.normalized()
			var max_x := sz.x * 0.5 - margin
			var max_y := sz.y * 0.5 - margin
			var tx := max_x / maxf(absf(dir2.x), 0.0001)
			var ty := max_y / maxf(absf(dir2.y), 0.0001)
			var edge_pos := _px(center + dir2 * minf(tx, ty), 2.0)
			var mc := Color(col.r, col.g, col.b, 0.88)
			draw_rect(Rect2(edge_pos - Vector2(2.0, 2.0), Vector2(8.0, 8.0)), MIN_SHADOW, true)
			draw_rect(Rect2(edge_pos - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), mc, true)


func _draw_minimal_hitmarker(center: Vector2) -> void:
	if _player.hitmarker_timer <= 0.0:
		return
	var c := _px(center, 2.0)
	var max_t := 0.32 if _player.hitmarker_kill else 0.16
	var p := clampf(1.0 - (_player.hitmarker_timer / max_t), 0.0, 1.0)
	var a := clampf(_player.hitmarker_timer / (0.20 if _player.hitmarker_kill else 0.14), 0.0, 1.0)
	var col := Color(MIN_RUST.r, MIN_RUST.g, MIN_RUST.b, a) if _player.hitmarker_kill else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, a)
	var expand := floorf(p * (8.0 if _player.hitmarker_kill else 4.0) / 2.0) * 2.0
	var d1 := 6.0 + expand * 0.5
	var d2 := (16.0 if _player.hitmarker_kill else 12.0) + expand
	var px_sz := 4.0 if _player.hitmarker_kill else 2.0
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			_draw_px_line(c + Vector2(sx * d1, sy * d1), c + Vector2(sx * d2, sy * d2), col, px_sz, true)
	if _player.hitmarker_kill:
		var amb := Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, a * 0.90)
		var dr := floorf(lerpf(12.0, 30.0, p) / 2.0) * 2.0
		_draw_px_diamond(c, dr, amb, 2.0, true)


func _draw_minimal_arena_clear_pulse(sz: Vector2, center: Vector2) -> void:
	var t_rem := _player.arena_clear_banner_timer
	if t_rem <= 0.0:
		return
	var total := 1.85
	var p := clampf(1.0 - (t_rem / total), 0.0, 1.0)
	var ease_p := 1.0 - pow(1.0 - p, 3.0)
	var alpha := clampf((1.0 - p) * 1.45, 0.0, 1.0)
	var jade := Color(0.48, 0.80, 0.64, alpha * 0.88)
	var bone := Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, alpha * 0.72)

	var r1 := lerpf(28.0, minf(sz.x, sz.y) * 0.54, ease_p)
	var r2 := lerpf(16.0, minf(sz.x, sz.y) * 0.36, ease_p)
	var px1 := 6.0 if p < 0.45 else 4.0
	var px2 := 4.0 if p < 0.55 else 2.0
	_draw_px_diamond(center, r1, jade, px1, true)
	_draw_px_diamond(center, r2, bone, px2, true)

	var ring_r := r2 * 0.78
	var dots := 32
	for di in range(dots):
		var a := (float(di) / float(dots)) * TAU
		var dp := _px(center + Vector2(cos(a), sin(a)) * ring_r, 4.0)
		draw_rect(Rect2(dp, Vector2(4.0, 4.0)), Color(jade.r, jade.g, jade.b, alpha * 0.45), true)

	var inset := roundf(lerpf(88.0, 24.0, ease_p) / 4.0) * 4.0
	var blen := 32.0
	var corners: Array[Vector2] = [
		Vector2(inset, inset),
		Vector2(sz.x - inset, inset),
		Vector2(inset, sz.y - inset),
		Vector2(sz.x - inset, sz.y - inset),
	]
	for idx in range(4):
		var cp := _px(corners[idx], 4.0)
		var sx: float = 1.0 if (idx == 0 or idx == 2) else -1.0
		var sy: float = 1.0 if (idx == 0 or idx == 1) else -1.0
		var hx := cp.x if sx > 0.0 else cp.x - blen
		var vy := cp.y if sy > 0.0 else cp.y - blen
		draw_rect(Rect2(hx + 4.0, cp.y + 4.0, blen, 4.0), Color(MIN_SHADOW.r, MIN_SHADOW.g, MIN_SHADOW.b, alpha * 0.65), true)
		draw_rect(Rect2(cp.x + 4.0, vy + 4.0, 4.0, blen), Color(MIN_SHADOW.r, MIN_SHADOW.g, MIN_SHADOW.b, alpha * 0.65), true)
		draw_rect(Rect2(hx, cp.y, blen, 4.0), jade, true)
		draw_rect(Rect2(cp.x, vy, 4.0, blen), jade, true)


func _draw_death_cause_banner(sz: Vector2, center: Vector2) -> void:
	var t_rem := _player.death_cause_timer
	if t_rem <= 0.0 or _player.death_cause_text.is_empty():
		return
	var alpha := clampf(t_rem / 0.55, 0.0, 1.0)
	var box_w := minf(sz.x - 48.0, 440.0)
	var box_h := 66.0
	var bx := floorf((center.x - box_w * 0.5) / 2.0) * 2.0
	var by := floorf((sz.y * 0.22) / 2.0) * 2.0
	var bg := Color(0.08, 0.03, 0.035, 0.90 * alpha)
	var bd := Color(0.96, 0.26, 0.20, 0.95 * alpha)
	_draw_px_box(Rect2(bx, by, box_w, box_h), bg, bd, bd, -1)
	var f_sub := _font_mono if minimal_ui else _font
	var f_main := _font_display if minimal_ui else _font
	_draw_px_text(f_sub, Vector2(bx, by + 22.0), "FATAL DAMAGE", HORIZONTAL_ALIGNMENT_CENTER, box_w, 10, Color(1.0, 0.52, 0.42, 0.95 * alpha))
	_draw_px_text(f_main, Vector2(bx, by + 48.0), _player.death_cause_text, HORIZONTAL_ALIGNMENT_CENTER, box_w, 16, Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.98 * alpha))


func _relative_dir_tag(world_pos: Vector3, cam_pos: Vector3, cam_fwd: Vector3, cam_right: Vector3) -> String:
	var diff := world_pos - cam_pos
	var flat := Vector3(diff.x, 0.0, diff.z)
	if flat.length_squared() < 0.001:
		return "NEAR"
	var fn := flat.normalized()
	var f_dot := fn.dot(cam_fwd)
	var r_dot := fn.dot(cam_right)
	if f_dot >= 0.58:
		return "FRONT"
	if f_dot <= -0.58:
		return "BEHIND"
	return "RIGHT" if r_dot >= 0.0 else "LEFT"


func _draw_minimal_incoming_radar(center: Vector2) -> void:
	if _player.camera == null:
		return
	var cam := _player.camera
	var cam_pos := cam.global_position
	var cam_fwd := -cam.global_basis.z
	cam_fwd.y = 0.0
	cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() >= 0.0001 else Vector3.FORWARD
	var cam_right := Vector3(-cam_fwd.z, 0.0, cam_fwd.x).normalized()
	var p_center := _player.global_position + Vector3(0.0, 0.95, 0.0)
	var radar_r := 72.0

	var best_prio := 0
	var best_text := ""
	var best_col := MIN_AMBER
	var near_mites := 0
	var closest_mite_d := 999.0
	var closest_mite_pos := Vector3.ZERO

	for n in get_tree().get_nodes_in_group(&"enemy_projectiles"):
		var ep := n as EnemyProjectile
		if ep == null or not ep.is_inside_tree():
			continue
		if ep.mode == EnemyProjectile.ProjMode.RING:
			var dy := absf(p_center.y - ep.global_position.y)
			if dy < 3.8:
				var horiz_d := Vector2(p_center.x - ep.global_position.x, p_center.z - ep.global_position.z).length()
				var gap := horiz_d - ep._ring_radius
				if gap > -1.5 and gap < 16.0 and 65 > best_prio:
					best_prio = 65
					best_text = "! JUMP SHOCKWAVE !"
					best_col = Color(0.32, 0.92, 0.98, 0.96)
			continue
		var to_p := p_center - ep.global_position
		var dist := to_p.length()
		if dist < 0.6 or dist > 48.0:
			continue
		var approach := ep.velocity.dot(to_p / dist)
		if approach < 4.0:
			continue
		var tti := dist / maxf(approach, 1.0)
		if tti > 1.75:
			continue
		var urgency := clampf(1.0 - tti / 1.75, 0.0, 1.0)
		var diff := ep.global_position - cam_pos
		var flat := Vector3(diff.x, 0.0, diff.z)
		if flat.length_squared() < 0.001:
			continue
		var fn := flat.normalized()
		var ang := atan2(-fn.dot(cam_fwd), fn.dot(cam_right))
		var dir_v := Vector2(cos(ang), sin(ang))
		var col := Color(0.92, 0.34, 0.96) if ep.mode == EnemyProjectile.ProjMode.SEEKER else MIN_AMBER.lerp(Color(1.0, 0.24, 0.18), urgency)
		col.a = clampf(0.38 + urgency * 0.60, 0.32, 0.96)
		var bsz := 6.0 if urgency > 0.55 else 4.0
		var pos := _px(center + dir_v * radar_r - Vector2(bsz * 0.5, bsz * 0.5), 2.0)
		draw_rect(Rect2(pos + Vector2(2.0, 2.0), Vector2(bsz, bsz)), Color(MIN_SHADOW.r, MIN_SHADOW.g, MIN_SHADOW.b, col.a * 0.75), true)
		draw_rect(Rect2(pos, Vector2(bsz, bsz)), col, true)
		if urgency > 0.60 and 38 > best_prio:
			best_prio = 38
			var dtag := _relative_dir_tag(ep.global_position, cam_pos, cam_fwd, cam_right)
			best_text = "%s (%s)" % [ep.get_damage_source_label(), dtag]
			best_col = col

	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var epos := e.get_aim_target_pos()
		var dist := p_center.distance_to(epos)
		var diff := epos - cam_pos
		var flat := Vector3(diff.x, 0.0, diff.z)
		var has_dir := flat.length_squared() >= 0.001
		var fn := flat.normalized() if has_dir else cam_fwd
		var ang := atan2(-fn.dot(cam_fwd), fn.dot(cam_right))
		var dir_v := Vector2(cos(ang), sin(ang))
		var dtag := _relative_dir_tag(epos, cam_pos, cam_fwd, cam_right)

		if e.enemy_type == KineticEnemy.EnemyType.SEEKER_BOMB:
			if e.is_bomb_fusing():
				var pulse := 0.55 + 0.45 * sin(_hud_clock * 36.0)
				var bcol := Color(1.0, 0.22, 0.14, 0.98 * pulse)
				_draw_px_arc(center, radar_r + 10.0, ang - deg_to_rad(18.0), ang + deg_to_rad(18.0), 9, 1.0, Color.TRANSPARENT, bcol, 6.0)
				var tip := _px(center + dir_v * (radar_r + 18.0) - Vector2(4.0, 4.0), 2.0)
				draw_rect(Rect2(tip, Vector2(8.0, 8.0)), Color(1.0, 0.92, 0.48, 0.98), true)
				if not cam.is_position_behind(epos):
					var sp := _px(cam.unproject_position(epos + Vector3(0.0, 2.2, 0.0)), 2.0)
					_draw_px_text(_font_display, sp + Vector2(-64.0, -6.0), "BLAST!", HORIZONTAL_ALIGNMENT_CENTER, 128.0, 12, Color(1.0, 0.28, 0.16, 0.98))
				if 100 > best_prio:
					best_prio = 100
					best_text = "! BOMB FUSE %dM (%s) !" % [int(round(dist)), dtag]
					best_col = Color(1.0, 0.24, 0.16, 0.98)
			elif dist <= 26.0:
				var hot := clampf(1.0 - (dist - 5.0) / 21.0, 0.25, 1.0)
				var bcol := Color(1.0, 0.46, 0.16, 0.55 + 0.42 * hot)
				var span := deg_to_rad(7.0 + hot * 7.0)
				_draw_px_arc(center, radar_r + 8.0, ang - span, ang + span, 5, 1.0, Color.TRANSPARENT, bcol, 4.0)
				var tag_p := _px(center + dir_v * (radar_r + 22.0) + Vector2(-24.0, 4.0), 2.0)
				_draw_px_text(_font_mono, tag_p, "%dM" % int(round(dist)), HORIZONTAL_ALIGNMENT_CENTER, 48.0, 9, bcol)
				var prio := 76 if dist <= 13.0 else 58
				if prio > best_prio:
					best_prio = prio
					best_text = "BOMB %dM (%s)" % [int(round(dist)), dtag]
					best_col = Color(1.0, 0.42, 0.18, 0.96)
			continue

		if e.enemy_type == KineticEnemy.EnemyType.LASER_MONOLITH:
			if e.is_laser_firing():
				var pulse := 0.55 + 0.45 * sin(_hud_clock * 32.0)
				var lcol := Color(1.0, 0.22, 0.16, 0.96 * pulse)
				_draw_px_arc(center, radar_r + 10.0, ang - deg_to_rad(15.0), ang + deg_to_rad(15.0), 7, 1.0, Color.TRANSPARENT, lcol, 6.0)
				if 95 > best_prio:
					best_prio = 95
					best_text = "! LASER SWEEP (%s) !" % dtag
					best_col = Color(1.0, 0.28, 0.18, 0.98)
			elif e.is_laser_charging():
				var prog := e.get_laser_charge_progress()
				if prog >= 0.18:
					var lcol := MIN_AMBER.lerp(Color(1.0, 0.26, 0.18), smoothstep(0.55, 1.0, prog))
					lcol.a = clampf(0.45 + prog * 0.52, 0.45, 0.98)
					var span := deg_to_rad(7.0 + prog * 8.0)
					_draw_px_arc(center, radar_r + 9.0, ang - span, ang + span, 6, 1.0, Color.TRANSPARENT, lcol, 4.0)
					var prio := 88 if prog >= 0.60 else 70
					if prio > best_prio:
						best_prio = prio
						best_text = "LASER CHARGE %d%% (%s)" % [int(round(prog * 100.0)), dtag]
						best_col = lcol
			continue

		if e.enemy_type == KineticEnemy.EnemyType.SWARM_MITE:
			if dist <= 15.0:
				near_mites += 1
				if dist < closest_mite_d:
					closest_mite_d = dist
					closest_mite_pos = epos
				var mcol := Color(0.86, 0.36, 1.0, clampf(1.0 - dist / 16.0, 0.35, 0.92))
				var mp := _px(center + dir_v * (radar_r + 4.0) - Vector2(3.0, 3.0), 2.0)
				draw_rect(Rect2(mp, Vector2(6.0, 6.0)), mcol, true)
			continue

		var lock_lvl := e.get_threat_lock_level()
		if lock_lvl <= 0.18:
			continue
		var lcol := MIN_AMBER if lock_lvl < 0.85 else MIN_RUST
		lcol.a = 0.82 * lock_lvl
		var span := deg_to_rad(6.0 + lock_lvl * 5.0)
		_draw_px_arc(center, radar_r + 8.0, ang - span, ang + span, 5, 1.0, Color.TRANSPARENT, lcol, 4.0)
		if e.enemy_type == KineticEnemy.EnemyType.INTERCEPTOR and lock_lvl >= 0.82 and 62 > best_prio:
			best_prio = 62
			best_text = "ROVER CHARGE (%s)" % dtag
			best_col = Color(0.36, 0.84, 0.96, 0.96)

	if near_mites > 0 and 52 > best_prio:
		best_prio = 52
		var mdir := _relative_dir_tag(closest_mite_pos, cam_pos, cam_fwd, cam_right)
		best_text = "SWARM x%d  %dM (%s)" % [near_mites, int(round(closest_mite_d)), mdir]
		best_col = Color(0.84, 0.74, 0.50, 0.96)

	if best_prio > 0 and not best_text.is_empty():
		var bw := 248.0
		var bh := 24.0
		var bx := floorf((center.x - bw * 0.5) / 2.0) * 2.0
		var by := floorf((center.y + 84.0) / 2.0) * 2.0
		var flash_a := (0.76 + 0.24 * sin(_hud_clock * 24.0)) if best_prio >= 85 else 0.92
		_draw_px_box(Rect2(bx, by, bw, bh), Color(0.06, 0.055, 0.06, 0.84 * flash_a), Color(best_col.r, best_col.g, best_col.b, 0.82 * flash_a), Color(best_col.r, best_col.g, best_col.b, flash_a), -1)
		_draw_px_text(_font_mono, Vector2(bx + 4.0, by + 16.0), best_text, HORIZONTAL_ALIGNMENT_CENTER, bw - 8.0, 10, Color(best_col.r, best_col.g, best_col.b, flash_a))


func _draw_minimal_damage_dirs(center: Vector2) -> void:
	if _player.camera != null and not _player.damage_indicators.is_empty():
		var cam_pos := _player.camera.global_position
		var cam_fwd := -_player.camera.global_basis.z
		cam_fwd.y = 0.0
		cam_fwd = cam_fwd.normalized() if cam_fwd.length_squared() >= 0.0001 else Vector3.FORWARD
		var cam_right := Vector3(-cam_fwd.z, 0.0, cam_fwd.x).normalized()

		for item in _player.damage_indicators:
			var src_pos: Vector3 = item["pos"]
			var dmg_amt: float = float(item.get("amount", 0.0))
			var t: float = float(item["t"])
			var dur: float = maxf(float(item["dur"]), 0.05)
			var strength: float = float(item["strength"])
			var life_t := clampf(t / dur, 0.0, 1.0)
			var alpha := (1.0 - life_t * life_t) * clampf(0.68 + strength * 0.32, 0.0, 1.0)
			if alpha <= 0.01:
				continue
			var diff := src_pos - cam_pos
			var flat := Vector3(diff.x, 0.0, diff.z)
			var dx := 0.0
			var dy := -1.0
			if flat.length_squared() > 0.001:
				var fn := flat.normalized()
				dx = fn.dot(cam_right)
				dy = -fn.dot(cam_fwd)
			var ang := atan2(dy, dx)
			var radius := 56.0 + (1.0 - minf(life_t * 5.0, 1.0)) * 8.0
			var half_span := deg_to_rad(18.0 + strength * 8.0)
			var arc_col := Color(0.96, 0.24, 0.20, alpha)
			_draw_px_arc(center, radius, ang - half_span, ang + half_span, 7, 1.0, Color.TRANSPARENT, arc_col, 4.0)
			var tip_dir := Vector2(cos(ang), sin(ang))
			var tip_p := _px(center + tip_dir * (radius + 8.0) - Vector2(3.0, 3.0), 2.0)
			draw_rect(Rect2(tip_p, Vector2(6.0, 6.0)), arc_col, true)
			if dmg_amt >= 1.0 and life_t < 0.72:
				var np := _px(center + tip_dir * (radius + 22.0) + Vector2(-18.0, 4.0), 2.0)
				_draw_px_text(_font_mono, np, "-%d" % int(round(dmg_amt)), HORIZONTAL_ALIGNMENT_CENTER, 36.0, 10, Color(1.0, 0.42, 0.34, alpha))

	if _player.last_hit_timer > 0.0 and not _player.last_hit_source.is_empty():
		var ha := clampf(_player.last_hit_timer / 0.45, 0.0, 1.0)
		var hit_txt := "-%d  %s" % [int(round(_player.last_hit_amount)), _player.last_hit_source]
		var hw := 224.0
		var hh := 22.0
		var hx := floorf((center.x - hw * 0.5) / 2.0) * 2.0
		var hy := floorf((center.y - 102.0) / 2.0) * 2.0
		_draw_px_box(Rect2(hx, hy, hw, hh), Color(0.10, 0.035, 0.035, 0.84 * ha), Color(0.94, 0.28, 0.22, 0.85 * ha), Color(0.98, 0.30, 0.22, ha), -1)
		_draw_px_text(_font_mono, Vector2(hx + 4.0, hy + 15.0), hit_txt, HORIZONTAL_ALIGNMENT_CENTER, hw - 8.0, 10, Color(1.0, 0.72, 0.64, ha))


func _draw_minimal_perk_inventory(sz: Vector2) -> void:
	if _player.perks.is_empty():
		return

	var base_x := 22.0
	var base_y := roundf(maxf(120.0, sz.y * 0.42) / 2.0) * 2.0
	var active_idx := clampi(_player.active_perk_index, 0, _player.perks.size() - 1)

	var flying_slots: Dictionary = {}
	for anim in _pickup_anims:
		flying_slots[int(anim["slot"])] = true

	var cur_y := base_y
	for idx in range(_player.perks.size()):
		var is_active := (idx == active_idx)
		var slot: Dictionary = _player.perks[idx]
		var p_type: int = int(slot["type"])
		var ammo: int = int(slot["ammo"])
		var max_ammo: int = int(slot["max_ammo"])
		var reloads_left: int = int(slot.get("reloads_left", 0))
		var max_reloads: int = int(slot.get("max_reloads", 0))
		var gun_drawn: bool = bool(slot.get("gun_drawn", false))
		var needs_reload := (ammo <= 0 and reloads_left > 0 and not PlayerController.get_gun_reload_steps(p_type).is_empty())
		var is_dry := (ammo <= 0 and not needs_reload)

		var card_h := 60.0 if is_active else 30.0
		var card_w := 264.0 if is_active else 204.0
		if flying_slots.has(idx):
			cur_y += card_h + 6.0
			continue

		var p_name := _player.get_perk_label(p_type)
		var g_name := PlayerController.get_gun_name(p_type)
		var accent := _muted_brutal_accent(PlayerController.get_perk_color(p_type))

		var rect := Rect2(base_x, cur_y, card_w, card_h)
		var bg_col := Color(0.055, 0.062, 0.068, 0.86) if is_active else Color(0.055, 0.062, 0.068, 0.60)
		var border_col := Color(MIN_BORDER.r, MIN_BORDER.g, MIN_BORDER.b, 0.72 if is_active else 0.34)
		_draw_px_box(rect, bg_col, border_col, accent if is_active else Color(accent.r, accent.g, accent.b, 0.55), -1)

		if is_active:
			_draw_px_text(_font_display, Vector2(base_x + 12.0, cur_y + 20.0), g_name, HORIZONTAL_ALIGNMENT_LEFT, 174, 11, MIN_BONE)
			var status_txt := ""
			var status_col := MIN_BONE
			if not gun_drawn:
				status_txt = "DRAW"
				status_col = MIN_AMBER
			elif needs_reload:
				status_txt = "RLD"
				status_col = MIN_AMBER
			elif is_dry:
				status_txt = "EMPTY"
				status_col = MIN_RUST
			else:
				status_txt = "%d/%d" % [ammo, max_ammo]
			_draw_px_text(_font_mono, Vector2(base_x + card_w - 76.0, cur_y + 20.0), status_txt, HORIZONTAL_ALIGNMENT_RIGHT, 66, 11, status_col)

			_draw_px_text(_font_mono, Vector2(base_x + 12.0, cur_y + 36.0), "SHF:" + p_name, HORIZONTAL_ALIGNMENT_LEFT, card_w - 22.0, 9, accent, false)

			var bar_x := base_x + 12.0
			var bar_y := cur_y + 44.0
			var bar_w := card_w - 24.0
			if max_reloads > 0:
				var dots_w := float(max_reloads) * 8.0 + 6.0
				bar_w -= dots_w
				for ri in range(max_reloads):
					var dx := base_x + card_w - 12.0 - float(max_reloads - ri) * 8.0 + 2.0
					var dc := MIN_AMBER if ri < reloads_left else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.14)
					_draw_px_rect(Vector2(dx, bar_y), Vector2(6.0, 6.0), dc)

			if max_ammo <= 10 and max_ammo > 0:
				var gap := 4.0
				var pip_w := maxf(4.0, floorf(((bar_w - gap * float(max_ammo - 1)) / float(max_ammo)) / 2.0) * 2.0)
				for pi in range(max_ammo):
					var px := bar_x + float(pi) * (pip_w + gap)
					var filled := pi < ammo
					var pc := (accent if gun_drawn else Color(accent.r, accent.g, accent.b, 0.45)) if filled else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.12)
					_draw_px_rect(Vector2(px, bar_y), Vector2(pip_w, 6.0), pc)
			else:
				var segs := 16
				var ratio := clampf(float(ammo) / maxf(float(max_ammo), 1.0), 0.0, 1.0)
				var gap := 2.0
				var seg_w := maxf(4.0, floorf(((bar_w - gap * float(segs - 1)) / float(segs)) / 2.0) * 2.0)
				for si in range(segs):
					var sfrac := (float(si) + 0.5) / float(segs)
					var sx := bar_x + float(si) * (seg_w + gap)
					var sc := (accent if gun_drawn else Color(accent.r, accent.g, accent.b, 0.45)) if sfrac <= ratio else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.12)
					_draw_px_rect(Vector2(sx, bar_y), Vector2(seg_w, 6.0), sc)
		else:
			_draw_px_text(_font_display, Vector2(base_x + 10.0, cur_y + 19.0), g_name, HORIZONTAL_ALIGNMENT_LEFT, 138, 9, Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.72), false)
			var s_tag := "DRAW" if not gun_drawn else ("RLD" if needs_reload else ("EMPTY" if is_dry else "%d" % ammo))
			var s_col := MIN_AMBER if (not gun_drawn or needs_reload) else (MIN_RUST if is_dry else MIN_MUTED)
			_draw_px_text(_font_mono, Vector2(base_x + card_w - 58.0, cur_y + 19.0), s_tag, HORIZONTAL_ALIGNMENT_RIGHT, 48, 9, s_col, false)
			if idx == (active_idx + 1) % _player.perks.size():
				_draw_px_text(_font_mono, Vector2(base_x + card_w + 8.0, cur_y + 20.0), GameSettings.get_action_bind_label("perk_next"), HORIZONTAL_ALIGNMENT_LEFT, 40, 11, MIN_MUTED)

		cur_y += card_h + 6.0


func _draw_minimal_pickup_anims(sz: Vector2, center: Vector2) -> void:
	if _pickup_anims.is_empty():
		return
	var hold_end := 0.56
	var total_dur := 1.04
	var base_y := roundf(maxf(120.0, sz.y * 0.42) / 2.0) * 2.0
	for anim in _pickup_anims:
		var t: float = float(anim["t"])
		var p_type: int = int(anim["type"])
		var p_name: String = str(anim["name"])
		var g_name := PlayerController.get_gun_name(p_type)
		var accent := _muted_brutal_accent(anim["color"] as Color)
		var slot: int = int(anim["slot"])

		var start_size := Vector2(264.0, 52.0)
		var end_size := Vector2(220.0, 42.0)
		var start_pos := center + Vector2(-start_size.x * 0.5, -138.0)
		var end_pos := Vector2(22.0, base_y + float(slot) * 36.0)
		var pos := start_pos
		var box_sz := start_size
		var alpha := 1.0
		if t < hold_end:
			var pop_t := clampf(t / 0.12, 0.0, 1.0)
			var ease_pop := 1.0 - pow(1.0 - pop_t, 3.0)
			pos = center + Vector2(-box_sz.x * 0.5, -138.0 - (1.0 - ease_pop) * 10.0)
			alpha = ease_pop
		else:
			var move_t := clampf((t - hold_end) / (total_dur - hold_end), 0.0, 1.0)
			var ease_m := move_t * move_t * (3.0 - 2.0 * move_t)
			pos = start_pos.lerp(end_pos, ease_m)
			box_sz = start_size.lerp(end_size, ease_m)

		_draw_px_box(Rect2(pos, box_sz), Color(MIN_BG.r, MIN_BG.g, MIN_BG.b, 0.90 * alpha), Color(MIN_BORDER.r, MIN_BORDER.g, MIN_BORDER.b, 0.72 * alpha), Color(accent.r, accent.g, accent.b, alpha), -1)
		_draw_px_text(_font_display, Vector2(pos.x + 12.0, pos.y + 21.0), g_name, HORIZONTAL_ALIGNMENT_LEFT, box_sz.x - 20.0, 11, Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, alpha))
		_draw_px_text(_font_mono, Vector2(pos.x + 12.0, pos.y + 38.0), "SHF:" + p_name, HORIZONTAL_ALIGNMENT_LEFT, box_sz.x - 20.0, 9, Color(accent.r, accent.g, accent.b, alpha), false)


func _get_armed_perks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []

	if _player.wrecking_timer > 0.0:
		out.append({"type": PlayerController.PerkType.WRECKING_BALL, "ratio": _player.wrecking_timer / maxf(_player.wrecking_duration, 0.1), "text": "WRECKING BALL  -  HIT CRACKED WALLS OR ENEMIES"})
	out.append_array(_player.moves.get_hud_items())
	return out


func _draw_perk_aids(center: Vector2) -> void:
	var beat := _player.moves.get_beat()
	if not beat.is_empty():
		var hot: bool = beat["hot"]
		var col := PlayerController.get_perk_color(PlayerController.PerkType.ENCORE).lightened(0.2)
		var r := lerpf(92.0, 26.0, clampf(float(beat["t"]), 0.0, 1.0))
		draw_arc(center, 26.0, 0.0, TAU, 32, Color(0.05, 0.05, 0.06, 0.70), 8.0, false)
		draw_arc(center, 26.0, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 1.0) if hot else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.8), 4.0, false)
		draw_arc(center, r, 0.0, TAU, 40, Color(0.05, 0.05, 0.06, 0.70), 9.0 if hot else 7.0, false)
		draw_arc(center, r, 0.0, TAU, 40, Color(col.r, col.g, col.b, 1.0), 5.0 if hot else 3.0, false)

	if _player.moves.placing:
		var place_col := PlayerController.get_perk_color(PlayerController.PerkType.CONCRETE_CONJURE).lightened(0.35)
		_draw_px_rect(Vector2(center.x - 214.0, center.y + 80.0), Vector2(428.0, 26.0), Color(0.05, 0.05, 0.06, 0.78))
		_draw_px_text(_font_display, Vector2(center.x - 220.0, center.y + 99.0), _player.moves.get_place_text(), HORIZONTAL_ALIGNMENT_CENTER, 440.0, 15, place_col.lightened(0.4))
	for m in _player.moves.mines:
		_draw_perk_marker(m["pos"], PlayerController.PerkType.REPULSION_BLAST)
	if _player.moves.orb_live:
		_draw_perk_marker(_player.moves.orb_pos, PlayerController.PerkType.BLINK_ORB)


func _draw_perk_marker(at: Vector3, perk_type: int, radius: float = 17.0) -> void:
	if _player.camera == null or _player.camera.is_position_behind(at):
		return
	var on_screen := _px(_player.camera.unproject_position(at), 2.0)
	_draw_px_diamond(on_screen, radius, Color(0.05, 0.05, 0.06, 0.70), 6.0, false)
	_draw_px_diamond(on_screen, radius, PlayerController.get_perk_color(perk_type).lightened(0.3), 3.0, false)


func _draw_minimal_armed_bars(center: Vector2) -> void:
	var sy := center.y + 64.0
	for item in _get_armed_perks():
		var accent := _muted_brutal_accent(PlayerController.get_perk_color(int(item["type"])))
		var ratio := clampf(float(item["ratio"]), 0.0, 1.0)
		var segs := 12
		var sx := center.x - (float(segs) * 10.0 - 2.0) * 0.5
		for i in range(segs):
			var f := (float(i) + 0.5) / float(segs)
			_draw_px_rect(Vector2(sx + float(i) * 10.0, sy), Vector2(8.0, 4.0), accent if f <= ratio else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.14))
		sy += 10.0


func _draw_minimal_echo_marker() -> void:
	if _player.perks.is_empty() or _player.camera == null or not _player.echo_ready:
		return
	var idx := clampi(_player.active_perk_index, 0, _player.perks.size() - 1)
	if int(_player.perks[idx]["type"]) != PlayerController.PerkType.SPATIAL_ECHO:
		return
	var pt := _player.echo_target_pos + Vector3(0.0, 1.1, 0.0)
	if _player.camera.is_position_behind(pt):
		return
	var sp := _px(_player.camera.unproject_position(pt), 2.0)
	var echo_col := Color(MIN_OLIVE.r, MIN_OLIVE.g, MIN_OLIVE.b, 0.58)
	_draw_px_diamond(sp, 8.0, echo_col, 2.0, false)
	draw_rect(Rect2(sp - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), echo_col, true)


func _draw_minimal_reload_ui(center: Vector2) -> void:
	var steps := _player.reload_steps
	var step_idx := _player.reload_step_idx
	if steps.is_empty() or step_idx >= steps.size():
		return
	var tile_w := 28.0
	var tile_gap := 6.0
	var strip_w := float(steps.size()) * tile_w + float(maxi(0, steps.size() - 1)) * tile_gap
	var box_w := maxf(184.0, strip_w + 28.0)
	var box := Rect2(center.x - box_w * 0.5, center.y - 124.0, box_w, 48.0)
	_draw_px_box(box, MIN_BG, MIN_BORDER)
	var start_x := roundf((center.x - strip_w * 0.5) / 2.0) * 2.0
	var tile_y := roundf((box.position.y + 10.0) / 2.0) * 2.0
	var tile_h := 28.0
	var cur_dir: String = steps[step_idx]
	for i in range(steps.size()):
		var tx := start_x + float(i) * (tile_w + tile_gap)
		var tr := Rect2(tx, tile_y, tile_w, tile_h)
		var sym := _dir_arrow_symbol(steps[i])
		if i < step_idx:
			_draw_px_box(tr, Color(MIN_OLIVE.r, MIN_OLIVE.g, MIN_OLIVE.b, 0.28), MIN_OLIVE)
			_draw_px_text(_font_mono, Vector2(tx, tile_y + 20.0), sym, HORIZONTAL_ALIGNMENT_CENTER, tile_w, 14, MIN_OLIVE, false)
		elif i == step_idx:
			_draw_px_box(tr, Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.22), MIN_BONE)
			var p := _player.reload_step_progress
			match cur_dir:
				"DOWN":
					_draw_px_rect(Vector2(tx + 2.0, tile_y + 2.0), Vector2(tile_w - 4.0, (tile_h - 4.0) * p), Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.62))
				"UP":
					var fh := (tile_h - 4.0) * p
					_draw_px_rect(Vector2(tx + 2.0, tile_y + tile_h - 2.0 - fh), Vector2(tile_w - 4.0, fh), Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.62))
				"RIGHT":
					_draw_px_rect(Vector2(tx + 2.0, tile_y + 2.0), Vector2((tile_w - 4.0) * p, tile_h - 4.0), Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.62))
				"LEFT":
					var fw := (tile_w - 4.0) * p
					_draw_px_rect(Vector2(tx + tile_w - 2.0 - fw, tile_y + 2.0), Vector2(fw, tile_h - 4.0), Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.62))
			_draw_px_text(_font_mono, Vector2(tx, tile_y + 20.0), sym, HORIZONTAL_ALIGNMENT_CENTER, tile_w, 15, MIN_BONE)
		else:
			_draw_px_box(tr, Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.06), MIN_BORDER)
			_draw_px_text(_font_mono, Vector2(tx, tile_y + 20.0), sym, HORIZONTAL_ALIGNMENT_CENTER, tile_w, 13, MIN_MUTED, false)

	var dir_vec := Vector2.ZERO
	match cur_dir:
		"UP":
			dir_vec = Vector2(0.0, -1.0)
		"DOWN":
			dir_vec = Vector2(0.0, 1.0)
		"LEFT":
			dir_vec = Vector2(-1.0, 0.0)
		"RIGHT":
			dir_vec = Vector2(1.0, 0.0)
	var guide_base := center + dir_vec * 54.0
	var guide_tip := center + dir_vec * (72.0 + _player.reload_step_progress * 12.0)
	_draw_px_line(guide_base, guide_tip, MIN_AMBER, 4.0, true)
	var perp := Vector2(-dir_vec.y, dir_vec.x)
	_draw_px_line(guide_tip + dir_vec * 6.0, guide_tip + perp * 6.0, MIN_AMBER, 4.0, false)
	_draw_px_line(guide_tip + dir_vec * 6.0, guide_tip - perp * 6.0, MIN_AMBER, 4.0, false)


func _draw_minimal_timer(sz: Vector2) -> void:
	if _player.run_untimed:
		return
	var w := 156.0
	var h := 38.0
	var x := roundf((sz.x - w - 22.0) / 2.0) * 2.0
	var y := 20.0
	var acc := MIN_AMBER if _player.course_active else MIN_MUTED
	_draw_px_box(Rect2(x, y, w, h), MIN_BG, MIN_BORDER, acc, 1)
	var time_str := _format_time(_player.course_timer) if _player.course_active else "--:--.--"
	_draw_px_text(_font_mono, Vector2(x + 6.0, y + 25.0), time_str, HORIZONTAL_ALIGNMENT_CENTER, w - 16.0, 16, MIN_BONE if _player.course_active else MIN_MUTED)


func _draw_arena_tally(sz: Vector2) -> void:
	for n in get_tree().get_nodes_in_group(&"wave_arenas"):
		var wa := n as WaveArena
		if wa == null or not wa.is_running() or not wa.seals_arena or not wa.has_single_wave():
			continue
		var tally := wa.get_tally()
		if tally.y <= 0:
			return
		var gap := 14.0
		var x := roundf((sz.x - gap * float(tally.y) + 4.0) / 4.0) * 2.0
		for i in range(tally.y):
			var alive := i >= tally.y - tally.x
			_draw_px_rect(Vector2(x + gap * float(i), 26.0 if alive else 30.0), Vector2(10.0, 14.0 if alive else 6.0), MIN_RUST if alive else Color(MIN_BONE.r, MIN_BONE.g, MIN_BONE.b, 0.30))
		return


func _draw_minimal_finish_banner(center: Vector2) -> void:
	var box_h := 104.0 if _last_finish_unlocked_cassette else 76.0
	var box := Rect2(center.x - 196.0, center.y - 156.0, 392.0, box_h)
	_draw_px_box(box, Color(0.055, 0.062, 0.068, 0.94), MIN_BORDER, MIN_AMBER, -1)
	_draw_px_text(_font_display, Vector2(box.position.x + 14.0, box.position.y + 26.0), _player.current_zone + " // CLEAR", HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 24.0, 13, MIN_BONE)
	var t_line := _format_time(_last_finish_time)
	_draw_px_text(_font_mono, Vector2(box.position.x + 14.0, box.position.y + 56.0), t_line, HORIZONTAL_ALIGNMENT_LEFT, 174.0, 18, MIN_AMBER)
	var best_txt := "NEW BEST" if _last_finish_is_best else ("BEST " + _format_time(_player.course_best_time) if _player.course_best_time > 0.0 else "")
	if not best_txt.is_empty():
		_draw_px_text(_font_mono, Vector2(box.position.x + 184.0, box.position.y + 54.0), best_txt, HORIZONTAL_ALIGNMENT_RIGHT, box.size.x - 198.0, 10, MIN_OLIVE if _last_finish_is_best else MIN_MUTED)
	if _last_finish_unlocked_cassette:
		draw_rect(Rect2(box.position.x + 12.0, box.position.y + 68.0, box.size.x - 24.0, 2.0), Color(MIN_AMBER.r, MIN_AMBER.g, MIN_AMBER.b, 0.55), true)
		_draw_px_text(_font_mono, Vector2(box.position.x + 14.0, box.position.y + 90.0), "CASSETTE PLAYER UNLOCKED IN SPEEDRUN MODE", HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 28.0, 10, MIN_AMBER)


func _draw_minimal_paused_hint(center: Vector2) -> void:
	var box := Rect2(center.x - 130.0, center.y - 18.0, 260.0, 36.0)
	_draw_px_box(box, MIN_BG, MIN_BORDER)
	_draw_px_text(_font_mono, Vector2(box.position.x, center.y + 5.0), "CLICK TO RESUME", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 11, MIN_BONE)


func _draw_crosshair_and_arc(center: Vector2) -> void:
	var spd := _player.horiz_speed
	var col := _get_phase_color(spd)
	if _player.wall_cap_drag > 0.1:
		col = col.lerp(COL_CAP_WARN, _player.wall_cap_drag)

	var gap := lerpf(4.5, 11.0, clampf(spd / 28.0, 0.0, 1.0)) + _player.crosshair_bloom * 12.5
	var tick := 5.0 + _player.crosshair_bloom * 3.5
	var tick_w := 1.6 + _player.crosshair_bloom * 1.1
	draw_circle(center, 1.8 + _player.crosshair_bloom * 0.7, Color(1, 1, 1, 0.92))
	draw_line(center + Vector2(-gap - tick, 0), center + Vector2(-gap, 0), col, tick_w, true)
	draw_line(center + Vector2(gap, 0), center + Vector2(gap + tick, 0), col, tick_w, true)
	draw_line(center + Vector2(0, -gap - tick), center + Vector2(0, -gap), col, tick_w, true)
	draw_line(center + Vector2(0, gap), center + Vector2(0, gap + tick), col, tick_w, true)

	if _player.grapple_mode != PlayerController.GrappleMode.NONE or _player.grapple_target_in_range:
		var r := 15.0 if _player.grapple_mode == PlayerController.GrappleMode.NONE else 18.0
		var gcol := Color(0.18, 0.92, 1.0, 0.55)
		if _player.grapple_mode == PlayerController.GrappleMode.TETHER:
			gcol = Color(1.0, 0.78, 0.25, 0.95)
		var pts := PackedVector2Array([
			center + Vector2(0, -r),
			center + Vector2(r, 0),
			center + Vector2(0, r),
			center + Vector2(-r, 0),
			center + Vector2(0, -r),
		])
		draw_polyline(pts, gcol, 1.5, true)

	if not _hud_visible:
		return

	var arc_radius := 42.0
	var start_a := deg_to_rad(32.0)
	var end_a := deg_to_rad(148.0)
	draw_arc(center, arc_radius, start_a, end_a, 36, Color(1, 1, 1, 0.14), 3.0, true)

	var max_arc_v := _player.max_hard_speed
	var flow_t := clampf(_player.flow_threshold / max_arc_v, 0.0, 1.0)
	var od_t := clampf(_player.overdrive_threshold / max_arc_v, 0.0, 1.0)
	for notch_t in [flow_t, od_t]:
		var na := lerpf(end_a, start_a, notch_t)
		var p1 := center + Vector2(cos(na), sin(na)) * (arc_radius - 4.0)
		var p2 := center + Vector2(cos(na), sin(na)) * (arc_radius + 4.0)
		draw_line(p1, p2, Color(1, 1, 1, 0.45), 1.5, true)

	var fill_t := clampf(spd / max_arc_v, 0.0, 1.0)
	if fill_t > 0.005:
		var fill_end := lerpf(end_a, start_a, fill_t)
		draw_arc(center, arc_radius, fill_end, end_a, 36, col, 3.6, true)

	var spd_str := "%4.1f m/s" % spd
	var state_str := _get_state_label()
	draw_string(_font, center + Vector2(-40, 64), spd_str, HORIZONTAL_ALIGNMENT_CENTER, 80, 18, col)
	draw_string(_font, center + Vector2(-70, 81), state_str, HORIZONTAL_ALIGNMENT_CENTER, 140, 12, COL_MUTED)

	if _player.double_jump_unlocked:
		var dj_ready := _player.air_jumps_left > 0
		var dj_col := Color(0.24, 0.94, 1.0, 0.92) if dj_ready else Color(1.0, 1.0, 1.0, 0.20)
		var pip_rect := Rect2(center.x - 16.0, center.y + 45.0, 32.0, 4.0)
		draw_rect(pip_rect, dj_col, true)

	if _player.bounce_chain >= 2:
		var ch_str := "CHAIN x%d" % _player.bounce_chain
		draw_string(_font, center + Vector2(-60, 97), ch_str, HORIZONTAL_ALIGNMENT_CENTER, 120, 13, COL_OVERDRIVE)


func _draw_wall_cap_meter(center: Vector2) -> void:
	var on_wall := _player.state == PlayerController.MoveState.WALL_RUN
	if not on_wall and _player.wall_stamina >= 0.995:
		return

	var side_x := -92.0
	var bar_pos := center + Vector2(side_x, -42.0)
	var bar_size := Vector2(14.0, 84.0)

	draw_rect(Rect2(bar_pos - Vector2(2, 2), bar_size + Vector2(4, 4)), COL_BG, true)

	var fill_r := clampf(_player.wall_stamina, 0.0, 1.0)
	var h := bar_size.y * fill_r
	if on_wall:
		var warn := _player.wall_cap_drag > 0.08 or fill_r < 0.25
		var col := COL_CAP_WARN if warn else COL_FLOW
		draw_rect(Rect2(bar_pos.x, bar_pos.y + (bar_size.y - h), bar_size.x, h), col, true)
		if _player.wall_cap_drag > 0.08:
			draw_string(_font, bar_pos + Vector2(-42, -8), "CAP DRAG!", HORIZONTAL_ALIGNMENT_CENTER, 98, 11, COL_CAP_WARN)
			draw_string(_font, bar_pos + Vector2(-42, bar_size.y + 16), "KICK [SPC]", HORIZONTAL_ALIGNMENT_CENTER, 98, 11, COL_OVERDRIVE)
		else:
			draw_string(_font, bar_pos + Vector2(-34, -8), "GRIP", HORIZONTAL_ALIGNMENT_CENTER, 82, 11, col)
	else:
		var col := COL_CAP_WARN if _player.wall_stamina_depleted else Color(COL_FLOW.r, COL_FLOW.g, COL_FLOW.b, 0.72)
		draw_rect(Rect2(bar_pos.x, bar_pos.y + (bar_size.y - h), bar_size.x, h), col, true)
		var lbl := "DEPLETED" if _player.wall_stamina_depleted else "GRIP"
		draw_string(_font, bar_pos + Vector2(-38, -8), lbl, HORIZONTAL_ALIGNMENT_CENTER, 90, 11, col)


func _draw_grapple_timer_meter(center: Vector2) -> void:
	var swinging := _player.grapple_mode == PlayerController.GrappleMode.TETHER
	if not swinging and _player.grapple_stamina >= 0.995:
		return
	var rem := clampf(_player.grapple_stamina, 0.0, 1.0)
	var bar_pos := center + Vector2(78.0, -42.0)
	var bar_size := Vector2(14.0, 84.0)
	draw_rect(Rect2(bar_pos - Vector2(2, 2), bar_size + Vector2(4, 4)), COL_BG, true)
	var h := bar_size.y * rem
	if swinging:
		var col := COL_CAP_WARN if rem < 0.28 else COL_OVERDRIVE
		draw_rect(Rect2(bar_pos.x, bar_pos.y + (bar_size.y - h), bar_size.x, h), col, true)
		draw_string(_font, bar_pos + Vector2(-34, -8), "TETHER", HORIZONTAL_ALIGNMENT_CENTER, 82, 11, col)
	else:
		var col := COL_CAP_WARN if _player.grapple_stamina_depleted else Color(COL_OVERDRIVE.r, COL_OVERDRIVE.g, COL_OVERDRIVE.b, 0.72)
		draw_rect(Rect2(bar_pos.x, bar_pos.y + (bar_size.y - h), bar_size.x, h), col, true)
		var lbl := "DEPLETED" if _player.grapple_stamina_depleted else "TETHER"
		draw_string(_font, bar_pos + Vector2(-38, -8), lbl, HORIZONTAL_ALIGNMENT_CENTER, 90, 11, col)


func _draw_grapple_assist_lock(center: Vector2) -> void:
	if not _player.grapple_using_assist or _player.camera == null:
		return
	if _player.camera.is_position_behind(_player.grapple_target_pos):
		return

	var screen_pt := _player.camera.unproject_position(_player.grapple_target_pos)
	var lock_col := COL_OVERDRIVE

	if screen_pt.distance_to(center) > 18.0:
		draw_line(center, screen_pt, Color(lock_col.r, lock_col.g, lock_col.b, 0.28), 1.2, true)

	var s := 18.0
	var b := 7.0
	draw_line(screen_pt + Vector2(-s, -s), screen_pt + Vector2(-s + b, -s), lock_col, 2.0, true)
	draw_line(screen_pt + Vector2(-s, -s), screen_pt + Vector2(-s, -s + b), lock_col, 2.0, true)
	draw_line(screen_pt + Vector2(s, -s), screen_pt + Vector2(s - b, -s), lock_col, 2.0, true)
	draw_line(screen_pt + Vector2(s, -s), screen_pt + Vector2(s, -s + b), lock_col, 2.0, true)
	draw_line(screen_pt + Vector2(-s, s), screen_pt + Vector2(-s + b, s), lock_col, 2.0, true)
	draw_line(screen_pt + Vector2(-s, s), screen_pt + Vector2(-s, s - b), lock_col, 2.0, true)
	draw_line(screen_pt + Vector2(s, s), screen_pt + Vector2(s - b, s), lock_col, 2.0, true)
	draw_line(screen_pt + Vector2(s, s), screen_pt + Vector2(s, s - b), lock_col, 2.0, true)

	draw_circle(screen_pt, 2.5, lock_col)
	var dist_str := "LOCK  %dm" % int(round(_player.grapple_target_dist))
	draw_string(_font, screen_pt + Vector2(-42.0, s + 14.0), dist_str, HORIZONTAL_ALIGNMENT_CENTER, 84, 11, lock_col)


func _draw_kinetic_callout(center: Vector2) -> void:
	if _event_timer <= 0.0 or _event_label.is_empty():
		return
	var alpha := clampf(_event_timer / 0.45, 0.0, 1.0)
	var rise := (1.35 - _event_timer) * 14.0
	var col := Color(_event_color.r, _event_color.g, _event_color.b, alpha)
	var txt := _event_label
	if _event_bonus >= 0.35:
		txt += "  +%.1f m/s" % _event_bonus
	draw_string(_font, center + Vector2(-130, -56.0 - rise), txt, HORIZONTAL_ALIGNMENT_CENTER, 260, 15, col)


func _draw_perk_inventory_left(sz: Vector2) -> void:
	if _player.perks.is_empty():
		return

	var base_x := 20.0
	var base_y := maxf(212.0, sz.y * 0.40)
	var active_idx := clampi(_player.active_perk_index, 0, _player.perks.size() - 1)


	var flying_slots: Dictionary = {}
	for anim in _pickup_anims:
		flying_slots[int(anim["slot"])] = true

	var cur_y := base_y
	for idx in range(_player.perks.size()):
		var is_active := (idx == active_idx)
		var slot: Dictionary = _player.perks[idx]
		var p_type: int = int(slot["type"])
		var ammo: int = int(slot["ammo"])
		var max_ammo: int = int(slot["max_ammo"])
		var reloads_left: int = int(slot.get("reloads_left", 0))
		var max_reloads: int = int(slot.get("max_reloads", 0))
		var gun_drawn: bool = bool(slot.get("gun_drawn", false))
		var needs_reload := (ammo <= 0 and reloads_left > 0 and not PlayerController.get_gun_reload_steps(p_type).is_empty())
		var is_dry := (ammo <= 0 and not needs_reload)

		var card_h := 74.0 if is_active else 36.0
		var card_w := 304.0 if is_active else 232.0
		if flying_slots.has(idx):
			cur_y += card_h + 8.0
			continue

		var p_name := _player.get_perk_label(p_type)
		var g_name := PlayerController.get_gun_name(p_type)
		var p_col := PlayerController.get_perk_color(p_type)

		var rect := Rect2(base_x, cur_y, card_w, card_h)
		var bg_col := Color(0.05, 0.06, 0.09, 0.86) if is_active else Color(0.05, 0.06, 0.08, 0.56)
		draw_rect(rect, bg_col, true)
		draw_rect(Rect2(base_x, cur_y, 4.5, card_h), p_col, true)

		if is_active:
			draw_rect(rect, p_col, false, 1.8)
			var top_title := p_name + " / " + g_name
			draw_string(_font, Vector2(base_x + 12.0, cur_y + 19.0), top_title, HORIZONTAL_ALIGNMENT_LEFT, 206, 13, p_col)
			var ammo_txt := ""
			var ammo_col := COL_TEXT
			if not gun_drawn:
				ammo_txt = "DRAW"
				ammo_col = COL_OVERDRIVE
			elif needs_reload:
				ammo_txt = "RELOAD (%d)" % reloads_left
				ammo_col = COL_OVERDRIVE
			elif is_dry:
				ammo_txt = "EMPTY"
				ammo_col = Color(1.0, 0.34, 0.28)
			elif max_reloads > 0:
				ammo_txt = "%d/%d  [%dR]" % [ammo, max_ammo, reloads_left]
			else:
				ammo_txt = "%d/%d  1-SHOT" % [ammo, max_ammo]
			draw_string(_font, Vector2(base_x + card_w - 94.0, cur_y + 19.0), ammo_txt, HORIZONTAL_ALIGNMENT_RIGHT, 84, 12, ammo_col)

			var sub_txt := ""
			if not gun_drawn:
				sub_txt = "CLICK [LMB] TO DRAW " + g_name + "  |  [SHIFT] PERK"
			elif needs_reload:
				sub_txt = "CLICK [LMB] TO RELOAD  (" + PlayerController.get_gun_reload_hint(p_type) + ")"
			elif is_dry:
				sub_txt = "[Q] THROW EMPTY GUN  |  [SHIFT] USE PERK"
			else:
				sub_txt = PlayerController.get_gun_subtitle(p_type)
			draw_string(_font, Vector2(base_x + 12.0, cur_y + 40.0), sub_txt, HORIZONTAL_ALIGNMENT_LEFT, card_w - 20.0, 10, COL_OVERDRIVE if (not gun_drawn or needs_reload or is_dry) else COL_MUTED)

			var bar_ratio := clampf(float(ammo) / maxf(float(max_ammo), 1.0), 0.0, 1.0)
			draw_rect(Rect2(base_x + 12.0, cur_y + 55.0, card_w - 24.0, 6.0), Color(1, 1, 1, 0.14), true)
			draw_rect(Rect2(base_x + 12.0, cur_y + 55.0, (card_w - 24.0) * bar_ratio, 6.0), p_col if gun_drawn else Color(p_col.r, p_col.g, p_col.b, 0.45), true)
		else:
			draw_rect(rect, Color(p_col.r, p_col.g, p_col.b, 0.35), false, 1.0)
			var small_tag := "  [HOLSTER]" if not gun_drawn else ("  [RELOAD]" if needs_reload else ("  [EMPTY]" if is_dry else ("  [%d/%d|%dR]" % [ammo, max_ammo, reloads_left] if max_reloads > 0 else "  [1-SHOT]")))
			var small_lbl := p_name + small_tag
			draw_string(_font, Vector2(base_x + 12.0, cur_y + 23.0), small_lbl, HORIZONTAL_ALIGNMENT_LEFT, card_w - 18.0, 11, Color(p_col.r, p_col.g, p_col.b, 0.82))

		cur_y += card_h + 8.0


func _draw_perk_pickup_anims(sz: Vector2, center: Vector2) -> void:
	if _pickup_anims.is_empty():
		return

	var hold_end := 0.68
	var total_dur := 1.16
	var base_y := maxf(212.0, sz.y * 0.42)

	for anim in _pickup_anims:
		var t: float = float(anim["t"])
		var p_name: String = str(anim["name"])
		var p_sub: String = str(anim["sub"])
		var p_col: Color = anim["color"]
		var slot: int = int(anim["slot"])

		var start_size := Vector2(310.0, 76.0)
		var end_size := Vector2(248.0, 56.0)
		var start_pos := center + Vector2(-start_size.x * 0.5, -148.0)
		var end_pos := Vector2(20.0, base_y + float(slot) * 44.0)

		var pos := start_pos
		var box_sz := start_size
		var alpha := 1.0
		var show_header := true

		if t < hold_end:
			var pop_t := clampf(t / 0.14, 0.0, 1.0)
			var ease_pop := 1.0 - pow(1.0 - pop_t, 3.0)
			box_sz = start_size * lerpf(0.84, 1.0, ease_pop)
			pos = center + Vector2(-box_sz.x * 0.5, -148.0 - (1.0 - ease_pop) * 14.0)
			alpha = ease_pop
		else:
			var move_t := clampf((t - hold_end) / (total_dur - hold_end), 0.0, 1.0)
			var ease_m := move_t * move_t * (3.0 - 2.0 * move_t)
			pos = start_pos.lerp(end_pos, ease_m)
			box_sz = start_size.lerp(end_size, ease_m)
			show_header = move_t < 0.35

		var rect := Rect2(pos, box_sz)
		draw_rect(rect, Color(0.04, 0.05, 0.08, 0.90 * alpha), true)
		draw_rect(Rect2(pos.x, pos.y, 5.0, box_sz.y), Color(p_col.r, p_col.g, p_col.b, alpha), true)
		draw_rect(rect, Color(p_col.r, p_col.g, p_col.b, alpha), false, 2.2)

		if show_header:
			draw_string(_font, Vector2(pos.x + 14.0, pos.y + 18.0), "PERK ACQUIRED", HORIZONTAL_ALIGNMENT_LEFT, box_sz.x - 24.0, 11, Color(COL_TEXT.r, COL_TEXT.g, COL_TEXT.b, alpha * 0.85))
			draw_string(_font, Vector2(pos.x + 14.0, pos.y + 42.0), p_name, HORIZONTAL_ALIGNMENT_LEFT, box_sz.x - 24.0, 18, Color(p_col.r, p_col.g, p_col.b, alpha))
			draw_string(_font, Vector2(pos.x + 14.0, pos.y + 62.0), p_sub, HORIZONTAL_ALIGNMENT_LEFT, box_sz.x - 24.0, 12, Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, alpha))
		else:
			draw_string(_font, Vector2(pos.x + 14.0, pos.y + 24.0), p_name, HORIZONTAL_ALIGNMENT_LEFT, box_sz.x - 24.0, 14, Color(p_col.r, p_col.g, p_col.b, alpha))
			draw_string(_font, Vector2(pos.x + 14.0, pos.y + 44.0), p_sub, HORIZONTAL_ALIGNMENT_LEFT, box_sz.x - 24.0, 11, Color(COL_MUTED.r, COL_MUTED.g, COL_MUTED.b, alpha))


func _draw_armed_bars(center: Vector2) -> void:
	var y := center.y + 112.0
	for item in _get_armed_perks():
		var col := PlayerController.get_perk_color(int(item["type"]))
		var box := Rect2(center.x - 185.0, y, 370.0, 34.0)
		draw_rect(box, Color(0.08, 0.03, 0.08, 0.84), true)
		draw_rect(box, col, false, 1.8)
		draw_string(_font, Vector2(box.position.x, box.position.y + 17.0), str(item["text"]), HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 11, col)
		draw_rect(Rect2(box.position.x + 12.0, box.position.y + 24.0, box.size.x - 24.0, 4.0), Color(1, 1, 1, 0.14), true)
		draw_rect(Rect2(box.position.x + 12.0, box.position.y + 24.0, (box.size.x - 24.0) * clampf(float(item["ratio"]), 0.0, 1.0), 4.0), col, true)
		y += 40.0


func _draw_spatial_echo_marker() -> void:
	if not _player.echo_ready or _player.perks.is_empty() or _player.camera == null:
		return
	var idx := clampi(_player.active_perk_index, 0, _player.perks.size() - 1)
	var slot: Dictionary = _player.perks[idx]
	if int(slot["type"]) != PlayerController.PerkType.SPATIAL_ECHO:
		return
	var pt := _player.echo_target_pos + Vector3(0.0, 1.1, 0.0)
	if _player.camera.is_position_behind(pt):
		return
	var screen_pt := _player.camera.unproject_position(pt)
	var col := Color(0.56, 0.68, 0.54, 0.58)
	draw_arc(screen_pt, 10.0, 0.0, TAU, 16, col, 1.4, true)
	var dist := int(round(_player.global_position.distance_to(_player.echo_target_pos)))
	draw_string(_font, screen_pt + Vector2(-46.0, 22.0), "ECHO %dm" % dist, HORIZONTAL_ALIGNMENT_CENTER, 92, 10, col)


func _draw_enemy_target_markers(sz: Vector2, center: Vector2) -> void:
	if _player.camera == null:
		return
	var cam := _player.camera
	var cam_pos := cam.global_position
	var live_list: Array[KineticEnemy] = []
	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		if cam_pos.distance_to(e.global_position) <= 165.0:
			live_list.append(e)

	if live_list.is_empty():
		return

	var show_edge_hints := live_list.size() <= 6
	var show_edge_dist := live_list.size() <= 3
	var margin := 48.0
	for e in live_list:
		var pt := e.get_aim_target_pos() + Vector3(0.0, 1.65, 0.0)
		var dist := cam_pos.distance_to(pt)
		var col := e.get_archetype_color()
		var behind := cam.is_position_behind(pt)
		var sp := cam.unproject_position(pt)
		var on_screen := (not behind and sp.x >= 20.0 and sp.x <= sz.x - 20.0 and sp.y >= 20.0 and sp.y <= sz.y - 20.0)

		if on_screen:
			var a := clampf(smoothstep(9.0, 22.0, dist) * 0.92, 0.42, 0.96)
			var mc := Color(col.r, col.g, col.b, a)
			var bg_c := Color(0.03, 0.04, 0.06, a * 0.85)
			var r := 8.5 if dist > 38.0 else 11.0
			var pts := PackedVector2Array([
				sp + Vector2(0.0, -r),
				sp + Vector2(r, 0.0),
				sp + Vector2(0.0, r),
				sp + Vector2(-r, 0.0),
				sp + Vector2(0.0, -r),
			])
			draw_polyline(pts, bg_c, 4.2, true)
			draw_polyline(pts, mc, 2.2, true)
			draw_circle(sp, 2.5, mc)
			if dist > 26.0:
				var d_txt := "%dm" % int(round(dist))
				draw_string(_font, sp + Vector2(-23.0, -r - 4.0), d_txt, HORIZONTAL_ALIGNMENT_CENTER, 48, 11, bg_c)
				draw_string(_font, sp + Vector2(-24.0, -r - 5.0), d_txt, HORIZONTAL_ALIGNMENT_CENTER, 48, 11, mc)
		elif show_edge_hints:
			var dir2 := (sp - center)
			if behind:
				dir2 = -dir2
			if dir2.length_squared() < 0.01:
				dir2 = Vector2(0.0, -1.0)
			dir2 = dir2.normalized()
			var max_x := sz.x * 0.5 - margin
			var max_y := sz.y * 0.5 - margin
			var tx := max_x / maxf(absf(dir2.x), 0.0001)
			var ty := max_y / maxf(absf(dir2.y), 0.0001)
			var edge_pos := center + dir2 * minf(tx, ty)
			var perp := Vector2(-dir2.y, dir2.x)
			var tip_bg := edge_pos + dir2 * 13.5
			var b1_bg := edge_pos - dir2 * 6.5 + perp * 9.5
			var b2_bg := edge_pos - dir2 * 6.5 - perp * 9.5
			draw_colored_polygon(PackedVector2Array([tip_bg, b1_bg, b2_bg]), Color(0.03, 0.04, 0.06, 0.85))
			var tip := edge_pos + dir2 * 11.0
			var b1 := edge_pos - dir2 * 4.5 + perp * 7.5
			var b2 := edge_pos - dir2 * 4.5 - perp * 7.5
			draw_colored_polygon(PackedVector2Array([tip, b1, b2]), Color(col.r, col.g, col.b, 0.94))
			if show_edge_dist:
				var lbl_p := edge_pos - dir2 * 18.0
				var d_str := "%dm" % int(round(dist))
				draw_string(_font, lbl_p + Vector2(-23.0, 5.0), d_str, HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(0.03, 0.04, 0.06, 0.90))
				draw_string(_font, lbl_p + Vector2(-24.0, 4.0), d_str, HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(col.r, col.g, col.b, 0.96))


func _draw_gun_lock_reticle() -> void:
	if _player.gun_lock_enemy == null or not is_instance_valid(_player.gun_lock_enemy) or _player.camera == null:
		return
	if _player.camera.is_position_behind(_player.gun_lock_pos):
		return
	var pt := _player.camera.unproject_position(_player.gun_lock_pos)
	var col := Color(1.0, 0.28, 0.32, 0.90)
	var r := 16.0
	var pts := PackedVector2Array([
		pt + Vector2(0, -r),
		pt + Vector2(r, 0),
		pt + Vector2(0, r),
		pt + Vector2(-r, 0),
		pt + Vector2(0, -r),
	])
	draw_polyline(pts, col, 1.8, true)
	draw_string(_font, pt + Vector2(-36.0, -r - 6.0), "ASSIST", HORIZONTAL_ALIGNMENT_CENTER, 72, 10, col)


func _draw_hitmarker(center: Vector2) -> void:
	if _player.hitmarker_timer <= 0.0:
		return
	var max_t := 0.32 if _player.hitmarker_kill else 0.16
	var p := clampf(1.0 - (_player.hitmarker_timer / max_t), 0.0, 1.0)
	var a := clampf(_player.hitmarker_timer / (0.20 if _player.hitmarker_kill else 0.14), 0.0, 1.0)
	var col := Color(1.0, 0.24, 0.28, a) if _player.hitmarker_kill else Color(1.0, 0.96, 0.86, a)
	var expand := p * (8.0 if _player.hitmarker_kill else 3.5)
	var d1 := 6.0 + expand * 0.45
	var d2 := (17.5 if _player.hitmarker_kill else 12.0) + expand
	var w := 3.2 if _player.hitmarker_kill else 2.0
	draw_line(center + Vector2(-d2, -d2), center + Vector2(-d1, -d1), col, w, true)
	draw_line(center + Vector2(d2, -d2), center + Vector2(d1, -d1), col, w, true)
	draw_line(center + Vector2(-d2, d2), center + Vector2(-d1, d1), col, w, true)
	draw_line(center + Vector2(d2, d2), center + Vector2(d1, d1), col, w, true)
	if _player.hitmarker_kill:
		var gold := Color(1.0, 0.86, 0.28, a * 0.88)
		var ring_r := lerpf(10.0, 30.0, p)
		draw_arc(center, ring_r, 0.0, TAU, 28, gold, 2.2 * a, true)
		var d3 := d2 + 5.0
		var d4 := d2 + 10.0
		draw_line(center + Vector2(-d4, -d4), center + Vector2(-d3, -d3), gold, 2.0, true)
		draw_line(center + Vector2(d4, -d4), center + Vector2(d3, -d3), gold, 2.0, true)
		draw_line(center + Vector2(-d4, d4), center + Vector2(-d3, d3), gold, 2.0, true)
		draw_line(center + Vector2(d4, d4), center + Vector2(d3, d3), gold, 2.0, true)


func _draw_arena_clear_pulse(sz: Vector2, center: Vector2) -> void:
	var t_rem := _player.arena_clear_banner_timer
	if t_rem <= 0.0:
		return
	var total := 1.85
	var p := clampf(1.0 - (t_rem / total), 0.0, 1.0)
	var ease_p := 1.0 - pow(1.0 - p, 3.0)
	var alpha := clampf((1.0 - p) * 1.45, 0.0, 1.0)
	var jade := Color(0.52, 0.92, 0.76, alpha * 0.85)
	var bone := Color(0.92, 0.90, 0.82, alpha * 0.65)

	var r1 := lerpf(28.0, minf(sz.x, sz.y) * 0.56, ease_p)
	var r2 := lerpf(16.0, minf(sz.x, sz.y) * 0.38, ease_p)
	var d1 := PackedVector2Array([
		center + Vector2(0.0, -r1),
		center + Vector2(r1, 0.0),
		center + Vector2(0.0, r1),
		center + Vector2(-r1, 0.0),
		center + Vector2(0.0, -r1),
	])
	var d2 := PackedVector2Array([
		center + Vector2(0.0, -r2),
		center + Vector2(r2, 0.0),
		center + Vector2(0.0, r2),
		center + Vector2(-r2, 0.0),
		center + Vector2(0.0, -r2),
	])
	draw_polyline(d1, jade, lerpf(3.6, 1.0, p), true)
	draw_polyline(d2, bone, lerpf(2.2, 0.8, p), true)
	draw_arc(center, r2 * 0.82, 0.0, TAU, 48, Color(0.52, 0.92, 0.76, alpha * 0.45), lerpf(2.5, 0.8, p), true)

	var inset := lerpf(85.0, 26.0, ease_p)
	var blen := 34.0
	var corners: Array[Vector2] = [
		Vector2(inset, inset),
		Vector2(sz.x - inset, inset),
		Vector2(inset, sz.y - inset),
		Vector2(sz.x - inset, sz.y - inset),
	]
	for idx in range(4):
		var c: Vector2 = corners[idx]
		var sx: float = 1.0 if (idx == 0 or idx == 2) else -1.0
		var sy: float = 1.0 if (idx == 0 or idx == 1) else -1.0
		draw_line(c, c + Vector2(sx * blen, 0.0), jade, 2.4, true)
		draw_line(c, c + Vector2(0.0, sy * blen), jade, 2.4, true)


func _dir_arrow_symbol(dir_name: String) -> String:
	match dir_name:
		"UP":
			return "↑"
		"DOWN":
			return "↓"
		"LEFT":
			return "←"
		"RIGHT":
			return "→"
		_:
			return "•"


func _draw_reload_gesture_ui(center: Vector2) -> void:
	var steps := _player.reload_steps
	var step_idx := _player.reload_step_idx
	if steps.is_empty() or step_idx >= steps.size():
		return

	var col := Color(0.90, 0.36, 1.0, 0.98)
	var gun_lbl := "RELOAD"
	if not _player.perks.is_empty():
		var idx := clampi(_player.active_perk_index, 0, _player.perks.size() - 1)
		var p_type: int = int(_player.perks[idx]["type"])
		col = PlayerController.get_perk_color(p_type)
		gun_lbl = "RELOAD " + PlayerController.get_gun_name(p_type)

	var tile_w := 30.0
	var tile_gap := 6.0
	var strip_w := float(steps.size()) * tile_w + float(maxi(0, steps.size() - 1)) * tile_gap
	var box_w := maxf(330.0, strip_w + 36.0)
	var box_h := 88.0
	var box := Rect2(center.x - box_w * 0.5, center.y - 156.0, box_w, box_h)
	draw_rect(box, Color(0.05, 0.05, 0.09, 0.92), true)
	draw_rect(box, col, false, 2.0)

	var cur_dir: String = steps[step_idx]
	var cur_sym := _dir_arrow_symbol(cur_dir)
	var header := "%s  (%d/%d)  —  SLIDE %s %s" % [gun_lbl, step_idx + 1, steps.size(), cur_dir, cur_sym]
	draw_string(_font, Vector2(box.position.x, box.position.y + 21.0), header, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 13, col)

	var start_x := center.x - strip_w * 0.5
	var tile_y := box.position.y + 30.0
	var tile_h := 32.0
	for i in range(steps.size()):
		var tx := start_x + float(i) * (tile_w + tile_gap)
		var tr := Rect2(tx, tile_y, tile_w, tile_h)
		var sym := _dir_arrow_symbol(steps[i])
		if i < step_idx:
			draw_rect(tr, Color(0.16, 0.85, 0.52, 0.35), true)
			draw_rect(tr, Color(0.24, 1.0, 0.65, 0.92), false, 1.5)
			draw_string(_font, Vector2(tx, tile_y + 22.0), sym, HORIZONTAL_ALIGNMENT_CENTER, tile_w, 16, Color(0.24, 1.0, 0.65))
		elif i == step_idx:
			draw_rect(tr, Color(col.r, col.g, col.b, 0.24), true)
			var p := _player.reload_step_progress
			match cur_dir:
				"DOWN":
					draw_rect(Rect2(tx + 1.0, tile_y + 1.0, tile_w - 2.0, (tile_h - 2.0) * p), Color(col.r, col.g, col.b, 0.65), true)
				"UP":
					var fh := (tile_h - 2.0) * p
					draw_rect(Rect2(tx + 1.0, tile_y + tile_h - 1.0 - fh, tile_w - 2.0, fh), Color(col.r, col.g, col.b, 0.65), true)
				"RIGHT":
					draw_rect(Rect2(tx + 1.0, tile_y + 1.0, (tile_w - 2.0) * p, tile_h - 2.0), Color(col.r, col.g, col.b, 0.65), true)
				"LEFT":
					var fw := (tile_w - 2.0) * p
					draw_rect(Rect2(tx + tile_w - 1.0 - fw, tile_y + 1.0, fw, tile_h - 2.0), Color(col.r, col.g, col.b, 0.65), true)
			draw_rect(tr, COL_TEXT, false, 2.2)
			draw_string(_font, Vector2(tx, tile_y + 22.0), sym, HORIZONTAL_ALIGNMENT_CENTER, tile_w, 18, COL_TEXT)
		else:
			draw_rect(tr, Color(1.0, 1.0, 1.0, 0.06), true)
			draw_rect(tr, Color(1.0, 1.0, 1.0, 0.22), false, 1.0)
			draw_string(_font, Vector2(tx, tile_y + 22.0), sym, HORIZONTAL_ALIGNMENT_CENTER, tile_w, 15, COL_MUTED)

	draw_string(_font, Vector2(box.position.x, box.position.y + 78.0), "CAMERA LOCKED  |  [ESC] CANCEL  |  [Q] THROW  |  [SHIFT] PERK", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 10, COL_MUTED)

	var dir_vec := Vector2.ZERO
	match cur_dir:
		"UP":
			dir_vec = Vector2(0.0, -1.0)
		"DOWN":
			dir_vec = Vector2(0.0, 1.0)
		"LEFT":
			dir_vec = Vector2(-1.0, 0.0)
		"RIGHT":
			dir_vec = Vector2(1.0, 0.0)
	var guide_base := center + dir_vec * 52.0
	var guide_tip := center + dir_vec * (74.0 + _player.reload_step_progress * 14.0)
	var perp := Vector2(-dir_vec.y, dir_vec.x)
	draw_line(guide_base, guide_tip, col, 4.0, true)
	draw_colored_polygon(PackedVector2Array([
		guide_tip + dir_vec * 10.0,
		guide_tip + perp * 8.0,
		guide_tip - perp * 8.0,
	]), col)


func _draw_incoming_threat_radar(center: Vector2) -> void:
	if _player.camera == null:
		return
	var cam := _player.camera
	var cam_pos := cam.global_position
	var cam_fwd := -cam.global_basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.0001:
		cam_fwd = Vector3.FORWARD
	else:
		cam_fwd = cam_fwd.normalized()
	var cam_right := Vector3(-cam_fwd.z, 0.0, cam_fwd.x).normalized()
	var p_center := _player.global_position + Vector3(0.0, 0.95, 0.0)
	var radar_r := 82.0
	var sniper_locked := false
	var ring_warn := false

	for n in get_tree().get_nodes_in_group(&"enemy_projectiles"):
		var ep := n as EnemyProjectile
		if ep == null or not ep.is_inside_tree():
			continue
		if ep.mode == EnemyProjectile.ProjMode.RING:
			var dy := absf(p_center.y - ep.global_position.y)
			if dy < 3.6:
				var horiz_d := Vector2(p_center.x - ep.global_position.x, p_center.z - ep.global_position.z).length()
				var gap := horiz_d - ep._ring_radius
				if gap > -1.5 and gap < 15.0:
					ring_warn = true
			continue

		var to_p := p_center - ep.global_position
		var dist := to_p.length()
		if dist < 0.6 or dist > 52.0:
			continue
		var approach := ep.velocity.dot(to_p / dist)
		if approach < 4.0:
			continue
		var tti := dist / maxf(approach, 1.0)
		if tti > 1.85:
			continue
		var urgency := clampf(1.0 - tti / 1.85, 0.0, 1.0)
		var is_seeker := ep.mode == EnemyProjectile.ProjMode.SEEKER
		var is_blade := ep.mode == EnemyProjectile.ProjMode.BLADE

		var diff := ep.global_position - cam_pos
		var flat := Vector3(diff.x, 0.0, diff.z)
		var dx := 0.0
		var dy_dir := -1.0
		if flat.length_squared() > 0.001:
			var fn := flat.normalized()
			dx = fn.dot(cam_right)
			dy_dir = -fn.dot(cam_fwd)
		var ang := atan2(dy_dir, dx)
		var dir_v := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-dir_v.y, dir_v.x)

		var pulse := 0.72 + 0.28 * sin(_hud_clock * (12.0 + urgency * 18.0))
		var col := Color(1.0, 0.72, 0.16).lerp(Color(1.0, 0.16, 0.18), urgency)
		if is_seeker:
			col = Color(1.0, 0.24, 0.92).lerp(Color(1.0, 0.14, 0.24), urgency)
		col.a = clampf((0.32 + urgency * 0.66) * pulse, 0.25, 0.96)

		var sz := lerpf(5.0, 10.5, urgency)
		var pos := center + dir_v * radar_r
		if is_seeker:
			var pts := PackedVector2Array([
				pos + dir_v * sz,
				pos + perp * (sz * 0.75),
				pos - dir_v * (sz * 0.65),
				pos - perp * (sz * 0.75),
			])
			draw_colored_polygon(pts, col)
			if dist < 30.0 and not cam.is_position_behind(ep.global_position):
				var sp := cam.unproject_position(ep.global_position)
				var d_r := lerpf(9.0, 16.0, urgency)
				var dpts := PackedVector2Array([
					sp + Vector2(0, -d_r),
					sp + Vector2(d_r, 0),
					sp + Vector2(0, d_r),
					sp + Vector2(-d_r, 0),
					sp + Vector2(0, -d_r),
				])
				draw_polyline(dpts, col, 1.8, true)
		elif is_blade:
			var span := deg_to_rad(lerpf(6.0, 12.0, urgency))
			draw_arc(center, radar_r, ang - span, ang + span, 10, col, 3.4, true)
		else:
			var tip := pos + dir_v * sz
			var b1 := pos - dir_v * (sz * 0.45) + perp * (sz * 0.62)
			var b2 := pos - dir_v * (sz * 0.45) - perp * (sz * 0.62)
			draw_colored_polygon(PackedVector2Array([tip, b1, b2]), col)

	var bomb_warn_txt := ""
	var laser_warn_txt := ""
	var near_mites_c := 0
	var closest_mite_dc := 999.0
	var closest_mite_posc := Vector3.ZERO

	for n in get_tree().get_nodes_in_group(&"kinetic_enemies"):
		var e := n as KineticEnemy
		if e == null or not e.is_alive or not e.is_spawned:
			continue
		var epos := e.get_aim_target_pos()
		var edist := p_center.distance_to(epos)
		var diff := epos - cam_pos
		var flat := Vector3(diff.x, 0.0, diff.z)
		if flat.length_squared() < 0.001:
			continue
		var fn := flat.normalized()
		var ang := atan2(-fn.dot(cam_fwd), fn.dot(cam_right))
		var dtag := _relative_dir_tag(epos, cam_pos, cam_fwd, cam_right)

		if e.enemy_type == KineticEnemy.EnemyType.SEEKER_BOMB:
			if e.is_bomb_fusing():
				var pulse := 0.55 + 0.45 * sin(_hud_clock * 32.0)
				draw_arc(center, radar_r + 8.0, ang - deg_to_rad(18.0), ang + deg_to_rad(18.0), 14, Color(1.0, 0.22, 0.14, 0.96 * pulse), 4.0, true)
				bomb_warn_txt = "! BOMB FUSE %dM (%s) !" % [int(round(edist)), dtag]
			elif edist <= 26.0:
				var hot := clampf(1.0 - (edist - 5.0) / 21.0, 0.25, 1.0)
				draw_arc(center, radar_r + 7.0, ang - deg_to_rad(10.0), ang + deg_to_rad(10.0), 10, Color(1.0, 0.48, 0.16, 0.55 + 0.42 * hot), 2.6, true)
				if bomb_warn_txt.is_empty():
					bomb_warn_txt = "BOMB %dM (%s)" % [int(round(edist)), dtag]
			continue
		if e.enemy_type == KineticEnemy.EnemyType.SWARM_MITE:
			if edist <= 15.0:
				near_mites_c += 1
				if edist < closest_mite_dc:
					closest_mite_dc = edist
					closest_mite_posc = epos
			continue
		var lock_lvl := e.get_threat_lock_level()
		if lock_lvl <= 0.05:
			continue
		if e.enemy_type == KineticEnemy.EnemyType.LASER_MONOLITH:
			if e.is_laser_firing():
				sniper_locked = true
				laser_warn_txt = "! LASER SWEEP (%s) !" % dtag
			elif e.is_laser_charging() and laser_warn_txt.is_empty():
				laser_warn_txt = "LASER CHARGE %d%% (%s)" % [int(round(e.get_laser_charge_progress() * 100.0)), dtag]
		var pulse := 0.55 + 0.45 * sin(_hud_clock * 28.0)
		var lcol := Color(1.0, 0.84, 0.18, 0.85 * lock_lvl) if lock_lvl < 0.95 else Color(1.0, 0.22, 0.18, 0.95 * pulse)
		var span := deg_to_rad(8.0 + lock_lvl * 6.0)
		draw_arc(center, radar_r + 7.0, ang - span, ang + span, 10, lcol, 2.8 if lock_lvl >= 0.95 else 1.8, true)

	if not bomb_warn_txt.is_empty():
		var bp_col := Color(1.0, 0.28, 0.16, 0.76 + 0.24 * sin(_hud_clock * 28.0))
		draw_string(_font, center + Vector2(-110.0, 114.0), bomb_warn_txt, HORIZONTAL_ALIGNMENT_CENTER, 220, 13, bp_col)
	elif sniper_locked or not laser_warn_txt.is_empty():
		var sp_col := Color(1.0, 0.24, 0.20, 0.72 + 0.28 * sin(_hud_clock * 26.0)) if sniper_locked else Color(1.0, 0.76, 0.22, 0.92)
		draw_string(_font, center + Vector2(-110.0, 114.0), laser_warn_txt if not laser_warn_txt.is_empty() else "LASER LOCK", HORIZONTAL_ALIGNMENT_CENTER, 220, 12, sp_col)
	elif ring_warn:
		var rw_col := Color(1.0, 0.72, 0.18, 0.72 + 0.28 * sin(_hud_clock * 20.0))
		draw_string(_font, center + Vector2(-80.0, 114.0), "JUMP SHOCKWAVE", HORIZONTAL_ALIGNMENT_CENTER, 160, 12, rw_col)
	elif near_mites_c > 0:
		var mdir_c := _relative_dir_tag(closest_mite_posc, cam_pos, cam_fwd, cam_right)
		draw_string(_font, center + Vector2(-100.0, 114.0), "SWARM x%d  %dM (%s)" % [near_mites_c, int(round(closest_mite_dc)), mdir_c], HORIZONTAL_ALIGNMENT_CENTER, 200, 12, Color(0.84, 0.74, 0.50, 0.94))


func _draw_damage_direction_indicators(center: Vector2) -> void:
	if _player.damage_indicators.is_empty() or _player.camera == null:
		return
	var cam_pos := _player.camera.global_position
	var cam_fwd := -_player.camera.global_basis.z
	cam_fwd.y = 0.0
	if cam_fwd.length_squared() < 0.0001:
		cam_fwd = Vector3.FORWARD
	else:
		cam_fwd = cam_fwd.normalized()
	var cam_right := Vector3(-cam_fwd.z, 0.0, cam_fwd.x).normalized()

	for item in _player.damage_indicators:
		var src_pos: Vector3 = item["pos"]
		var dmg_amt: float = float(item.get("amount", 0.0))
		var t: float = float(item["t"])
		var dur: float = maxf(float(item["dur"]), 0.05)
		var strength: float = float(item["strength"])
		var life_t := clampf(t / dur, 0.0, 1.0)
		var alpha := (1.0 - life_t * life_t) * clampf(0.68 + strength * 0.32, 0.0, 1.0)
		if alpha <= 0.01:
			continue

		var diff := src_pos - cam_pos
		var flat := Vector3(diff.x, 0.0, diff.z)
		var dx := 0.0
		var dy := -1.0
		if flat.length_squared() > 0.001:
			var fn := flat.normalized()
			dx = fn.dot(cam_right)
			dy = -fn.dot(cam_fwd)
		var ang := atan2(dy, dx)
		var kick := (1.0 - minf(life_t * 5.0, 1.0)) * 9.0
		var radius := 62.0 + kick
		var half_span := deg_to_rad(20.0 + strength * 10.0)

		var glow_col := Color(1.0, 0.22, 0.16, alpha * 0.55)
		var arc_col := Color(1.0, 0.14, 0.18, alpha)
		var core_col := Color(1.0, 0.86, 0.82, alpha * (1.0 - life_t * 0.6))
		draw_arc(center, radius, ang - half_span, ang + half_span, 20, glow_col, 11.0, true)
		draw_arc(center, radius, ang - half_span, ang + half_span, 20, arc_col, 4.4, true)
		draw_arc(center, radius, ang - half_span * 0.65, ang + half_span * 0.65, 14, core_col, 1.8, true)

		var tip_dir := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-tip_dir.y, tip_dir.x)
		var tip := center + tip_dir * (radius + 12.0)
		var b1 := center + tip_dir * (radius + 1.5) + perp * 7.5
		var b2 := center + tip_dir * (radius + 1.5) - perp * 7.5
		draw_colored_polygon(PackedVector2Array([tip, b1, b2]), arc_col)

		if dmg_amt >= 1.0 and life_t < 0.78:
			var txt_pos := center + tip_dir * (radius + 25.0) + Vector2(-18.0, 4.0 - life_t * 8.0)
			draw_string(_font, txt_pos, "-%d" % int(round(dmg_amt)), HORIZONTAL_ALIGNMENT_CENTER, 36, 12, Color(1.0, 0.34, 0.30, alpha))

	if _player.last_hit_timer > 0.0 and not _player.last_hit_source.is_empty():
		var ha := clampf(_player.last_hit_timer / 0.45, 0.0, 1.0)
		var hit_txt := "-%d  %s" % [int(round(_player.last_hit_amount)), _player.last_hit_source]
		draw_string(_font, center + Vector2(-120.0, -72.0), hit_txt, HORIZONTAL_ALIGNMENT_CENTER, 240, 13, Color(1.0, 0.42, 0.34, ha))


func _draw_crosshair_hp_indicator(center: Vector2) -> void:
	var hud_a := _player.hp_hud_alpha
	if hud_a <= 0.01:
		return

	var hp := _player.player_hp
	var max_hp := maxf(_player.player_max_hp, 1.0)
	var hp_t := clampf(hp / max_hp, 0.0, 1.0)
	var arc_radius := 42.0
	var start_a := deg_to_rad(212.0)
	var end_a := deg_to_rad(328.0)
	var ghost_t := clampf(_hp_ghost / max_hp, 0.0, 1.0)

	var col := Color(0.24, 0.98, 0.62, 0.90 * hud_a)
	if hp_t < 0.30:
		var pulse := 0.62 + 0.38 * sin(_hud_clock * 12.0)
		col = Color(1.0, 0.16, 0.20, 0.98 * pulse * hud_a)
	elif hp_t < 0.58:
		col = Color(1.0, 0.74, 0.18, 0.92 * hud_a)

	draw_arc(center, arc_radius, start_a, end_a, 32, Color(1, 1, 1, 0.14 * hud_a), 3.4, true)
	if ghost_t > hp_t + 0.005:
		var ghost_end := lerpf(start_a, end_a, ghost_t)
		draw_arc(center, arc_radius, start_a, ghost_end, 32, Color(1.0, 0.92, 0.92, 0.78 * hud_a), 4.0, true)
	if hp_t > 0.005:
		var fill_end := lerpf(start_a, end_a, hp_t)
		draw_arc(center, arc_radius, start_a, fill_end, 32, col, 4.2, true)

	var hp_lbl := "HP %d" % int(ceil(hp))
	draw_string(_font, center + Vector2(-42.0, -49.0), hp_lbl, HORIZONTAL_ALIGNMENT_CENTER, 84, 12, col)


func _draw_health_and_damage(sz: Vector2) -> void:
	var hud_a := _player.hp_hud_alpha
	if hud_a <= 0.01:
		return

	var w := 272.0
	var h := 50.0
	var pos := Vector2(20.0, sz.y - h - 20.0)
	var max_hp := maxf(_player.player_max_hp, 1.0)
	var hp_t := clampf(_player.player_hp / max_hp, 0.0, 1.0)
	var ghost_t := clampf(_hp_ghost / max_hp, 0.0, 1.0)
	var is_crit := hp_t < 0.30
	var is_low := hp_t < 0.58

	var hp_col := Color(0.24, 1.0, 0.62, hud_a)
	if is_crit:
		var p := 0.60 + 0.40 * sin(_hud_clock * 12.0)
		hp_col = Color(1.0, 0.18, 0.22, p * hud_a)
	elif is_low:
		hp_col = Color(1.0, 0.74, 0.18, hud_a)

	draw_rect(Rect2(pos, Vector2(w, h)), Color(0.05, 0.06, 0.09, 0.84 * hud_a), true)
	draw_rect(Rect2(pos.x, pos.y, 4.5, h), hp_col, true)
	if is_crit or _player.damage_flash > 0.05:
		var b_alpha := maxf(_player.damage_flash * 0.95, 0.72 if is_crit else 0.0) * hud_a
		draw_rect(Rect2(pos, Vector2(w, h)), Color(1.0, 0.18, 0.22, b_alpha), false, 2.0)
	elif _player.heal_flash > 0.05:
		draw_rect(Rect2(pos, Vector2(w, h)), Color(0.22, 1.0, 0.62, _player.heal_flash * 0.90 * hud_a), false, 1.8)

	var num_str := "%d" % int(ceil(_player.player_hp))
	draw_string(_font, pos + Vector2(12.0, 35.0), num_str, HORIZONTAL_ALIGNMENT_LEFT, 54, 24, hp_col)

	var bar_x := pos.x + 68.0
	var bar_y := pos.y + 26.0
	var bar_w := w - 80.0
	var bar_h := 13.0
	draw_rect(Rect2(bar_x, bar_y, bar_w, bar_h), Color(1, 1, 1, 0.12 * hud_a), true)
	if ghost_t > hp_t + 0.004:
		draw_rect(Rect2(bar_x, bar_y, bar_w * ghost_t, bar_h), Color(1.0, 0.94, 0.94, 0.82 * hud_a), true)
	draw_rect(Rect2(bar_x, bar_y, bar_w * hp_t, bar_h), hp_col, true)

	var seg_count := 10
	for s in range(1, seg_count):
		var sx := bar_x + (bar_w / float(seg_count)) * float(s)
		draw_line(Vector2(sx, bar_y), Vector2(sx, bar_y + bar_h), Color(0.05, 0.06, 0.09, 0.85 * hud_a), 1.5)

	var status_tag := "CRITICAL!" if is_crit else ("LOW INTEGRITY" if hp_t < 0.45 else "INTEGRITY")
	draw_string(_font, Vector2(bar_x, pos.y + 18.0), "%s  (%d%%)" % [status_tag, int(round(hp_t * 100.0))], HORIZONTAL_ALIGNMENT_LEFT, bar_w, 11, hp_col)


func _draw_top_left_info() -> void:
	var panel := Rect2(20, 18, 445, 170)
	draw_rect(panel, COL_BG, true)
	draw_line(Vector2(20, 18), Vector2(20, 188), COL_FLOW, 3.0)

	draw_string(_font, Vector2(34, 40), "BRUTAL VELOCITY  //  " + _player.current_zone, HORIZONTAL_ALIGNMENT_LEFT, 425, 14, COL_TEXT)
	draw_string(_font, Vector2(34, 62), "[WASD] Move  [SPACE] Jump/Wall-Kick  [CTRL/C] Slide/Slam", HORIZONTAL_ALIGNMENT_LEFT, 425, 12, COL_MUTED)
	var tether_hint := "  [RMB] Tether" if _player.grapple_unlocked else "  [RMB] Tether (LOCKED)"
	draw_string(_font, Vector2(34, 80), "[LMB] Gun  [SHIFT] Perk  [Q] Throw  [E] Switch  [X] Kick" + tether_hint, HORIZONTAL_ALIGNMENT_LEFT, 540, 12, COL_OVERDRIVE)
	draw_string(_font, Vector2(34, 98), "[1] Sandbox  [2] C1  [3] C2  [4] C3 (Combat)  [R] Respawn", HORIZONTAL_ALIGNMENT_LEFT, 425, 12, COL_FLOW)
	draw_string(_font, Vector2(34, 116), "[` / ~] Console   [F8] Hide HUD   [H] Smoke   [G] Cassette   [M] Mute", HORIZONTAL_ALIGNMENT_LEFT, 425, 12, COL_MUTED)
	var disp_peak := _player.course_peak_speed if _player.course_active else _player.peak_speed
	var disp_chain := _player.course_max_chain if _player.course_active else _player.max_bounce_chain
	draw_string(_font, Vector2(34, 144), "PEAK: %.1f m/s   |   MAX CHAIN: x%d" % [disp_peak, disp_chain], HORIZONTAL_ALIGNMENT_LEFT, 425, 12, COL_OVERDRIVE)
	if _player.horiz_speed > _player.max_hard_speed + 0.1:
		draw_string(_font, Vector2(34, 166), "OVERCAP ACTIVE: %.1f / 42.0 m/s" % _player.horiz_speed, HORIZONTAL_ALIGNMENT_LEFT, 425, 12, COL_OVERCAP)


func _draw_top_right_course(sz: Vector2) -> void:
	var w := 248.0
	var x := sz.x - w - 20.0
	var panel := Rect2(x, 18, w, 92)
	draw_rect(panel, COL_BG, true)
	draw_line(Vector2(x + w, 18), Vector2(x + w, 110), COL_OVERDRIVE if _player.course_active else COL_MUTED, 3.0)

	var time_str := _format_time(_player.course_timer) if _player.course_active and not _player.run_untimed else "--:--.--"
	draw_string(_font, Vector2(x + 14, 42), "COURSE TIME:  " + time_str, HORIZONTAL_ALIGNMENT_LEFT, w - 24, 15, COL_OVERDRIVE if _player.course_active else COL_TEXT)

	var cp_str := "[2] C1   [3] C2   [4] C3 COMBAT"
	if _player.course_active:
		if _player.total_checkpoints <= 0:
			cp_str = "IRONMAN  //  NO CHECKPOINTS"
		else:
			cp_str = "CHECKPOINT:  %d / %d" % [max(0, _player.current_checkpoint), _player.total_checkpoints]
	draw_string(_font, Vector2(x + 14, 66), cp_str, HORIZONTAL_ALIGNMENT_LEFT, w - 24, 12, COL_CAP_WARN if (_player.course_active and _player.total_checkpoints <= 0) else (COL_FLOW if _player.course_active else COL_MUTED))

	var best_str := "BEST:  " + (_format_time(_player.course_best_time) if _player.course_best_time > 0.0 else "--:--.--")
	draw_string(_font, Vector2(x + 14, 90), best_str, HORIZONTAL_ALIGNMENT_LEFT, w - 24, 12, COL_MUTED)


func _draw_speed_graph(sz: Vector2) -> void:
	var w := 240.0
	var h := 74.0
	var pos := Vector2(sz.x - w - 20.0, sz.y - h - 20.0)
	draw_rect(Rect2(pos, Vector2(w, h)), COL_BG, true)

	var max_v := _player.max_hard_speed
	var flow_y := pos.y + h - (_player.flow_threshold / max_v) * h
	var od_y := pos.y + h - (_player.overdrive_threshold / max_v) * h
	var cap_y := pos.y + h - (_player.wallrun_speed_cap / max_v) * h

	draw_line(Vector2(pos.x, flow_y), Vector2(pos.x + w, flow_y), Color(0.24, 0.86, 1.0, 0.25), 1.0)
	draw_line(Vector2(pos.x, od_y), Vector2(pos.x + w, od_y), Color(1.0, 0.82, 0.32, 0.28), 1.0)
	draw_line(Vector2(pos.x, cap_y), Vector2(pos.x + w, cap_y), Color(1.0, 0.34, 0.16, 0.22), 1.0)

	var hist := _player.speed_history
	if hist.size() >= 2:
		var step := w / float(hist.size() - 1)
		for i in range(hist.size() - 1):
			var v0 := clampf(hist[i] / max_v, 0.0, 1.0)
			var v1 := clampf(hist[i + 1] / max_v, 0.0, 1.0)
			var p0 := Vector2(pos.x + i * step, pos.y + h - v0 * h)
			var p1 := Vector2(pos.x + (i + 1) * step, pos.y + h - v1 * h)
			draw_line(p0, p1, _get_phase_color(hist[i + 1]), 2.0, true)

	draw_string(_font, pos + Vector2(6, 13), "VELOCITY TELEMETRY (m/s)", HORIZONTAL_ALIGNMENT_LEFT, w, 10, COL_MUTED)
	draw_string(_font, Vector2(pos.x + w - 58, od_y - 2), "OD 18", HORIZONTAL_ALIGNMENT_RIGHT, 52, 9, Color(1.0, 0.82, 0.32, 0.6))
	draw_string(_font, Vector2(pos.x + w - 58, flow_y - 2), "FLOW 9", HORIZONTAL_ALIGNMENT_RIGHT, 52, 9, Color(0.24, 0.86, 1.0, 0.6))


func _draw_finish_banner(center: Vector2) -> void:
	var box_h := 120.0 if _last_finish_unlocked_cassette else 96.0
	var box := Rect2(center.x - 210, center.y - 165, 420, box_h)
	draw_rect(box, Color(0.05, 0.06, 0.08, 0.90), true)
	draw_rect(box, COL_OVERDRIVE, false, 2.0)
	draw_string(_font, Vector2(box.position.x, box.position.y + 30), _player.current_zone + " COMPLETE", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 18, COL_OVERDRIVE)
	draw_string(_font, Vector2(box.position.x, box.position.y + 56), "TIME: %s   |   PEAK: %.1f m/s   |   CHAIN: x%d" % [_format_time(_last_finish_time), _last_finish_peak, _last_finish_chain], HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 14, COL_TEXT)
	draw_string(_font, Vector2(box.position.x, box.position.y + 80), "[2] C1  |  [3] C2  |  [4] C3 COMBAT  |  [1] SANDBOX", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 12, COL_FLOW)
	if _last_finish_unlocked_cassette:
		draw_string(_font, Vector2(box.position.x, box.position.y + 106), "CASSETTE PLAYER UNLOCKED IN SPEEDRUN MODE", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 12, COL_OVERDRIVE)


func _draw_mouse_paused_hint(center: Vector2) -> void:
	var box := Rect2(center.x - 165, center.y - 28, 330, 56)
	draw_rect(box, Color(0.05, 0.06, 0.08, 0.86), true)
	draw_rect(box, COL_FLOW, false, 1.5)
	draw_string(_font, Vector2(box.position.x, center.y + 6), "CURSOR RELEASED — CLICK TO RESUME", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 14, COL_TEXT)


func _format_time(t: float) -> String:
	var mins := int(t / 60.0)
	var secs := int(t) % 60
	var hundredths := int((t - floor(t)) * 100.0)
	return "%02d:%02d.%02d" % [mins, secs, hundredths]
