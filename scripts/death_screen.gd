class_name DeathScreen
extends CanvasLayer


const PAUSE_SHADER: Shader = preload("res://shaders/pause_blur.gdshader")

var _player: PlayerController
var _is_open: bool = false
var _panel_shown: bool = false
var _open_ms: int = 0
var _reveal_delay: float = 0.0
var _pending_src: String = ""
var _pending_dmg: float = 0.0
var _blend: float = 0.0
var _backdrop: ColorRect
var _backdrop_mat: ShaderMaterial
var _tint_rect: ColorRect
var _root: Control
var _panel: RationCard
var _cause_label: Label
var _dmg_label: Label
var _tip_label: Label
var _timer_label: Label
var _tween: Tween


func _ready() -> void:
	layer = 9
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_backdrop.visible = false
	_tint_rect.visible = false
	_root.visible = false


func bind_player(p: PlayerController) -> void:
	_player = p
	if _player != null and not _player.player_died.is_connected(_on_player_died):
		_player.player_died.connect(_on_player_died)


func is_open() -> bool:
	return _is_open


func _exit_tree() -> void:
	if _is_open:
		get_tree().paused = false
		KineticAudio.set_pause_muffle(false)


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop_mat = ShaderMaterial.new()
	_backdrop_mat.shader = PAUSE_SHADER
	_backdrop_mat.set_shader_parameter(&"pause_amount", 0.0)
	_backdrop.material = _backdrop_mat
	add_child(_backdrop)

	_tint_rect = ColorRect.new()
	_tint_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tint_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint_rect.color = Color(0.18, 0.025, 0.025, 0.42)
	add_child(_tint_rect)

	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	_panel = RationCard.make(RationCard.RED, "0000013", 24.0)
	_panel.custom_minimum_size = Vector2(650.0, 0.0)
	_panel.add_note("skreślony z listy", Vector2(0.62, 0.475), 24, -0.05, RationCard.PEN_RED, RationCard.CLERK)
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override(&"separation", 12)
	_panel.add_child(vbox)

	vbox.add_child(RationCard.make_text("ELIMINATED", 32, RationCard.RED))
	vbox.add_child(RationCard.make_rule(RationCard.RED))

	var cause_box := PanelContainer.new()
	cause_box.add_theme_stylebox_override(&"panel", CouponStyle.make(Color(RationCard.RED, 0.10), RationCard.INK, Vector2(14.0, 12.0)))
	vbox.add_child(cause_box)

	var cause_v := VBoxContainer.new()
	cause_v.add_theme_constant_override(&"separation", 6)
	cause_box.add_child(cause_v)

	_cause_label = RationCard.make_text("KILLED BY: HOSTILE FIRE", 16)
	cause_v.add_child(_cause_label)
	_dmg_label = RationCard.make_text("FINAL BLOW: -30 HP", 12, RationCard.RED)
	cause_v.add_child(_dmg_label)

	vbox.add_child(RationCard.make_form_line("OKAZICIEL", RationCard.OWNER, true))

	_tip_label = RationCard.make_text("", 12, RationCard.INK, false)
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(_tip_label)

	_timer_label = RationCard.make_text("TIMER PAUSED", 12, RationCard.BLUE)
	vbox.add_child(_timer_label)
	vbox.add_child(RationCard.make_rule(Color(RationCard.INK, 0.5)))

	var btn_respawn := Button.new()
	btn_respawn.text = "RESPAWN  [R / SPACE]"
	btn_respawn.custom_minimum_size = Vector2(0.0, 44.0)
	GameSettings.style_pixel_button(btn_respawn, 16, RationCard.GREEN)
	btn_respawn.pressed.connect(_on_respawn_pressed)
	vbox.add_child(btn_respawn)

	var row_sub := HBoxContainer.new()
	row_sub.add_theme_constant_override(&"separation", 10)
	vbox.add_child(row_sub)

	var btn_restart := Button.new()
	btn_restart.text = "RESTART LEVEL"
	btn_restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_restart.custom_minimum_size = Vector2(0.0, 40.0)
	GameSettings.style_pixel_button(btn_restart, 13, RationCard.OCHRE)
	btn_restart.pressed.connect(_on_restart_pressed)
	row_sub.add_child(btn_restart)

	var btn_menu := Button.new()
	btn_menu.text = "MAIN MENU"
	btn_menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_menu.custom_minimum_size = Vector2(0.0, 40.0)
	GameSettings.style_pixel_button(btn_menu, 13, RationCard.INK)
	btn_menu.pressed.connect(_on_main_menu_pressed)
	row_sub.add_child(btn_menu)


func _get_tactical_tip(src: String) -> String:
	if src.contains("BOMB BLAST"):
		return "SHOOT FLOATING BOMBS BEFORE THEY FUSE TO CHAIN-BLAST NEARBY FOES, OR DASH OUT OF THE RED SPHERE."
	if src.contains("LASER"):
		return "STRAFE LATERALLY OR BREAK LINE OF SIGHT DURING THE CHARGE FLARE TO OUTRUN THE BEAM."
	if src.contains("SPUTNIK"):
		return "SWEEP SPUTNIKS WITH RAPID-FIRE WEAPONS AND DESTROY THE BOILER THAT LAUNCHES THEM."
	if src.contains("TRANSFORMER") or src.contains("SHOCKWAVE") or src.contains("RING"):
		return "JUMP OVER EXPANDING SHOCKWAVE RINGS AND DESTROY THE SHIELD TRANSFORMERS FIRST."
	if src.contains("ROVER"):
		return "WATCH THE RADAR ARC FOR CHARGING ROVERS AND SIDESTEP THEIR CHARGE LINE."
	if src == PlayerController.FALL_CAUSE:
		return "KEEP YOUR SPEED, AND SAVE THE SECOND JUMP FOR LATE IN THE FALL."
	if src == PlayerController.COLD_CAUSE:
		return "KEEP MOVING FROM ROOF TO ROOF. WALLS STOP THE WIND, BRAZIERS THAW YOU FASTEST."
	if src == LevelThreeDirector.EATEN:
		return "HOOK ITS MOUTH, THEN PRESS [%s] AGAIN BEFORE THE JAWS CLOSE. THE WRECKING BALL GOES THROUGH." % GameSettings.get_action_bind_label("activate_perk")
	if src.contains("VOID"):
		return "KEEP YOUR DOUBLE-JUMP OR TETHER GRAPPLE READY TO RECOVER OVER OPEN GAPS."
	return "STAY IN MOTION AND WEAVE LATERALLY THROUGH INCOMING PROJECTILE VOLLEYS."


func _on_player_died(cause_source: String, final_damage: float) -> void:
	if _is_open:
		return
	var src := cause_source.strip_edges().to_upper()
	if src.is_empty():
		src = "HOSTILE FIRE"

	_is_open = true
	_panel_shown = false
	_pending_src = src
	_pending_dmg = final_damage
	_reveal_delay = 0.54
	Engine.time_scale = 0.36


func _process(delta: float) -> void:
	if not _is_open or _panel_shown:
		return
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	_reveal_delay -= real_dt
	if _reveal_delay <= 0.0:
		_show_death_panel()


func _show_death_panel() -> void:
	if _panel_shown:
		return
	_panel_shown = true
	_open_ms = Time.get_ticks_msec()
	Engine.time_scale = 1.0
	get_tree().paused = true
	KineticAudio.set_pause_muffle(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	var fell := _pending_src == PlayerController.FALL_CAUSE
	var froze := _pending_src == PlayerController.COLD_CAUSE
	_cause_label.text = "YOU FELL" if fell else "YOU FROZE" if froze else "KILLED BY: " + _pending_src
	_dmg_label.text = "NOBODY SURVIVES THAT DROP" if fell else "THE STORM NEVER STOPS" if froze else "FINAL BLOW: -%d HP" % int(round(_pending_dmg))
	_tip_label.text = _get_tactical_tip(_pending_src)

	if _player != null and _player.active_course_id >= 1:
		var t_str := GameSettings.format_time(_player.course_timer) if (_player.course_active or _player.course_timer > 0.01) else "00:00.00"
		if _player.total_checkpoints > 0:
			_timer_label.text = "TIMER PAUSED  //  %s  (CP %d/%d)" % [t_str, maxi(0, _player.current_checkpoint), _player.total_checkpoints]
		else:
			_timer_label.text = "TIMER PAUSED  //  %s" % t_str
	else:
		_timer_label.text = "TIMER PAUSED  //  SANDBOX"

	_backdrop.visible = true
	_tint_rect.visible = true
	_root.visible = true
	_root.modulate.a = 0.0
	_tint_rect.modulate.a = 0.0
	_panel.deal()
	_panel.slam_stamp(RationCard.STAMP_VOID, Vector2(0.73, 0.20), -0.12, Color(RationCard.RED, 0.78), 0.26)

	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_tween.set_parallel(true)
	_tween.tween_method(_set_blur_amount, _blend, 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_tint_rect, "modulate:a", 1.0, 0.20)
	_tween.tween_property(_root, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _set_blur_amount(v: float) -> void:
	_blend = v
	if _backdrop_mat != null:
		_backdrop_mat.set_shader_parameter(&"pause_amount", v)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open or not _panel_shown:
		return
	if _player != null and _player.console_open:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			var elapsed := Time.get_ticks_msec() - _open_ms
			if elapsed >= 280 and (ke.keycode == KEY_R or ke.keycode == KEY_SPACE or ke.keycode == KEY_ENTER):
				_on_respawn_pressed()
				get_viewport().set_input_as_handled()


func _close_and_unpause() -> void:
	_is_open = false
	_panel_shown = false
	_reveal_delay = 0.0
	Engine.time_scale = 1.0
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_set_blur_amount(0.0)
	_backdrop.visible = false
	_tint_rect.visible = false
	_root.visible = false
	KineticAudio.set_pause_muffle(false)
	get_tree().paused = false


func _on_respawn_pressed() -> void:
	if not _is_open:
		return
	_close_and_unpause()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _player != null:
		_player.death_cause_timer = 0.0
		_player.respawn_at_active()
		_player.notify_mouse_recaptured()


func _on_restart_pressed() -> void:
	if not _is_open:
		return
	_close_and_unpause()
	GameSettings.restart_current_map()


func _on_main_menu_pressed() -> void:
	if not _is_open:
		return
	_close_and_unpause()
	GameSettings.return_to_main_menu()
