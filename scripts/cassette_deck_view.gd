class_name CassetteDeckView
extends Control


signal door_moved(opening: bool)
signal tape_taken(item: int)
signal tape_ready(item: int)

enum Phase { IDLE, OPENING, SWAPPING, CLOSING }
enum Spot { GRIP, BAY, POCKET, TAPE }

const ART := "res://assets/sprites/items/cassette/%s.png"
const LOOKS := 6
const MIX_LOOK := 6
const NO_TAPE := 0
const MIX := 1
const ROWS := 6
const ROW_H := 34.0
const DECK := Vector2(300.0, 158.0)
const CASE_W := 132.0
const TAPE := Vector2(104.0, 66.0)
const TAPE_BAY := Vector2(73.0, 39.0)
const TAPE_POCKET_X := 14.0
const POCKET_SHOWS := 26.0
const RISE := 40.0
const FLIGHT_SEC := 0.28
const REACH_SEC := 0.10
const DECK_RIGHT := Vector2(246.0, 66.0)
const DECK_LEFT := Vector2(54.0, 66.0)
const TAPE_RIGHT := Vector2(103.0, 24.0)
const RIGHT_HOLD := Vector2(39.0, 42.0)
const LEFT_HOLD := Vector2(131.0, 42.0)
const LEAVES_POCKET := 0.24
const ENTERS_BAY := 0.80
const DOOR_SEC := 0.11
const KEY_EDGES: Array[float] = [0.0, 17.0, 33.0, 50.0, 67.0, 83.0, 100.0]
const KEY_EJECT := 0
const KEY_PLAY := 2
const INK := Color(0.14, 0.12, 0.15)
const PAPER := Color(0.84, 0.79, 0.65)
const BONE := Color(0.90, 0.91, 0.88)
const AMBER := Color(0.92, 0.68, 0.26)

var is_playing: bool = false
var progress: float = 0.0
var level: float = 0.0
var strip_text: String = ""
var hint: String = ""

var _items: Array[Dictionary] = []
var _cursor: int = 0
var _want: int = -1
var _in_deck: int = -1
var _phase: Phase = Phase.IDLE
var _door: float = 0.0
var _carried: int = -1
var _carry_t: float = 0.0
var _spot: Spot = Spot.GRIP
var _reach: float = 1.0
var _hand_at := Vector2.ZERO
var _hand_from := Vector2.ZERO
var _hand_turn: float = 0.0
var _hand_from_turn: float = 0.0
var _shown: float = 0.0
var _is_shown: bool = false
var _scroll: float = 0.0
var _key_hold: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
var _dip: float = 0.0
var _spin: float = 0.0
var _spin_speed: float = 0.0
var _clock: float = 0.0
var _notice: String = ""
var _notice_t: float = 0.0
var _k: float = 3.0
var _deck_xf := Transform2D.IDENTITY
var _case_xf := Transform2D.IDENTITY

var _body: Texture2D
var _door_tex: Texture2D
var _hand_left: Texture2D
var _hand_right: Texture2D
var _hand_open: Texture2D
var _keys: Texture2D
var _key_down: Texture2D
var _led: Texture2D
var _hub: Texture2D
var _tapes: Array[Texture2D] = []
var _case_top: Texture2D
var _case_back: Texture2D
var _case_strip: Texture2D
var _case_low: Texture2D
var _font: Font
var _font_bold: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_body = load(ART % "deck_body")
	_door_tex = load(ART % "deck_door")
	_hand_left = load(ART % "hand_left")
	_hand_right = load(ART % "hand_right")
	_hand_open = load(ART % "hand_open")
	_keys = load(ART % "deck_keys")
	_key_down = load(ART % "deck_key_down")
	_led = load(ART % "deck_led")
	_hub = load(ART % "tape_hub")
	for i in LOOKS + 1:
		_tapes.append(load(ART % ("tape_%d" % i)))
	_case_top = load(ART % "case_top")
	_case_back = load(ART % "case_back")
	_case_strip = load(ART % "case_strip")
	_case_low = load(ART % "case_low")
	_font = GameSettings.get_pixel_font(false)
	_font_bold = GameSettings.get_pixel_font(true)
	visible = false


func set_tapes(tracks: Array[Dictionary]) -> void:
	_items = [
		{"by": "", "name": "NO TAPE", "look": 0},
		{"by": "MIX TAPE", "name": "ALL TRACKS", "look": MIX_LOOK},
	]
	for i in tracks.size():
		_items.append({"by": String(tracks[i]["by"]), "name": String(tracks[i]["name"]), "look": i % LOOKS})


func show_deck(on: bool) -> void:
	_is_shown = on
	if on:
		_scroll = _get_scroll_goal()


func show_notice(text: String) -> void:
	_notice = text
	_notice_t = 2.6


func hide_notice() -> void:
	_notice_t = 0.0


func put_in(item: int) -> void:
	_cursor = item
	_want = item if item >= MIX else -1


func sit_in(item: int) -> void:
	_cursor = item
	_want = item
	_in_deck = item


func is_settled() -> bool:
	return _phase == Phase.IDLE and _want == _in_deck


func advance(dt: float) -> void:
	_clock += dt
	_shown = move_toward(_shown, 1.0 if _is_shown else 0.0, dt * (2.7 if _is_shown else 4.6))
	_notice_t = maxf(0.0, _notice_t - dt)
	_dip = maxf(0.0, _dip - dt * 6.0)
	for i in _key_hold.size():
		_key_hold[i] = maxf(0.0, _key_hold[i] - dt)
	_spin_speed = move_toward(_spin_speed, 3.4 if is_playing else 0.0, dt * 14.0)
	_spin += _spin_speed * dt
	_scroll = lerpf(_scroll, _get_scroll_goal(), 1.0 - exp(-14.0 * dt))
	_move_tapes(dt)
	visible = _shown > 0.002 or _notice_t > 0.0
	if visible:
		queue_redraw()


func _get_scroll_goal() -> float:
	return clampf(float(_cursor) - 3.0, 0.0, maxf(0.0, float(_items.size() - ROWS)))


func _press(key: int, sec: float) -> void:
	_key_hold[key] = sec
	_dip = 1.0


func _send_hand(spot: Spot) -> void:
	if _spot == spot:
		return
	_hand_from = _hand_at
	_hand_from_turn = _hand_turn
	_spot = spot
	_reach = 1.0 if spot == Spot.TAPE else 0.0


func _move_tapes(dt: float) -> void:
	_reach = minf(1.0, _reach + dt / REACH_SEC)
	match _phase:
		Phase.IDLE:
			if _want != _in_deck:
				_phase = Phase.OPENING
				_press(KEY_EJECT, 0.16)
				_send_hand(Spot.BAY if _in_deck >= 0 else Spot.POCKET)
				door_moved.emit(true)
		Phase.OPENING:
			_door = move_toward(_door, 1.0, dt / DOOR_SEC)
			if _door >= 1.0:
				_phase = Phase.SWAPPING
		Phase.SWAPPING:
			_swap_tapes(dt)
		Phase.CLOSING:
			if _want != _in_deck:
				_phase = Phase.OPENING
				return
			_door = move_toward(_door, 0.0, dt / DOOR_SEC)
			if _door <= 0.0:
				_phase = Phase.IDLE
				door_moved.emit(false)
				if _in_deck >= 0:
					_press(KEY_PLAY, 0.05)
					tape_ready.emit(_in_deck)


func _swap_tapes(dt: float) -> void:
	if _carried >= 0:
		_carry_t += dt / FLIGHT_SEC * (1.0 if _carried == _want else -1.0)
		if _carry_t >= 1.0:
			_in_deck = _carried
			_carried = -1
		elif _carry_t <= 0.0:
			_carried = -1
	elif _want == _in_deck:
		_phase = Phase.CLOSING
		_send_hand(Spot.GRIP)
	elif _in_deck >= 0:
		_send_hand(Spot.BAY)
		if _reach >= 1.0:
			_carried = _in_deck
			_carry_t = 1.0
			_in_deck = -1
			_send_hand(Spot.TAPE)
			tape_taken.emit(_carried)
	else:
		_send_hand(Spot.POCKET)
		if _reach >= 1.0:
			_carried = _want
			_carry_t = 0.0
			_send_hand(Spot.TAPE)


func _ease_out(t: float) -> float:
	var u := 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u * u


func _overshoot(t: float) -> float:
	var u := clampf(t, 0.0, 1.0) - 1.0
	return 1.0 + u * u * (2.3 * u + 1.3)


func _place_parts() -> void:
	var view := size
	_k = clampf(minf(roundf(view.y / 360.0), view.x / 470.0), 1.0, 6.0)
	var mid := view.x * 0.5
	var up := _overshoot(_shown * 1.12) if _is_shown else _ease_out(_shown)
	var side := _overshoot(_shown * 1.25 - 0.25) if _is_shown else _ease_out(_shown)
	var sway := Vector2(sin(_clock * 1.7) * 1.1, cos(_clock * 1.25) * 1.0)
	var thump := Vector2(0.0, _dip * 3.0 - level * 0.7)
	var deck_at := Vector2(mid - 80.0 * _k, view.y - (DECK.y * 0.5 - 6.0) * _k + (1.0 - up) * 190.0 * _k) + (sway + thump) * _k
	var deck_turn := lerpf(-0.20, 0.0, up) + sin(_clock * 1.1) * 0.008
	_deck_xf = Transform2D(deck_turn, Vector2(_k, _k), 0.0, deck_at) * Transform2D(0.0, -DECK * 0.5)
	var tall := 32.0 + ROW_H * float(mini(ROWS, _items.size()))
	var case_at := Vector2(mid + (92.0 + CASE_W * 0.5) * _k + (1.0 - side) * 190.0 * _k, view.y - (tall * 0.5 + 6.0) * _k)
	var case_turn := lerpf(0.16, 0.012, side) + sin(_clock * 0.9 + 1.0) * 0.003
	_case_xf = Transform2D(case_turn, Vector2(_k, _k), 0.0, case_at) * Transform2D(0.0, Vector2(-CASE_W, -tall) * 0.5)
	var goal := _get_hand_goal()
	var reach := smoothstep(0.0, 1.0, _reach)
	_hand_at = _hand_from.lerp(goal * (DECK_RIGHT if _spot == Spot.GRIP else TAPE_RIGHT), reach)
	_hand_turn = lerpf(_hand_from_turn, goal.get_rotation(), reach)


func _get_hand_goal() -> Transform2D:
	match _spot:
		Spot.BAY:
			return _deck_xf * Transform2D(0.0, TAPE_BAY)
		Spot.POCKET:
			return _case_xf * Transform2D(0.0, Vector2(TAPE_POCKET_X, _get_row_y(maxi(_want, MIX))))
		Spot.TAPE:
			return _get_carried_xf()
	return _deck_xf


func _get_carried_xf() -> Transform2D:
	var out := _case_xf * Transform2D(0.0, Vector2(TAPE_POCKET_X, _get_row_y(maxi(_carried, MIX)) - _get_lift()))
	if _carry_t <= LEAVES_POCKET:
		return out
	if _carry_t > ENTERS_BAY:
		var left := 1.0 - (_carry_t - ENTERS_BAY) / (1.0 - ENTERS_BAY)
		return _deck_xf * Transform2D(0.0, TAPE_BAY - Vector2(0.0, RISE * left * left))
	var u := smoothstep(LEAVES_POCKET, ENTERS_BAY, _carry_t)
	var above := _deck_xf * Transform2D(0.0, TAPE_BAY - Vector2(0.0, RISE))
	var arc := Vector2(0.0, -sin(u * PI) * 22.0 * _k)
	var turn := lerpf(out.get_rotation(), above.get_rotation(), u) - sin(u * PI) * 0.12
	return Transform2D(turn, Vector2(_k, _k), 0.0, out.origin.lerp(above.origin, u) + arc)


func _get_lift() -> float:
	return _ease_out(_carry_t / LEAVES_POCKET) * RISE


func _write(base: Transform2D, at: Vector2, width: float, text: String, tone: Color, px: float, centred: bool = false, bold: bool = false) -> void:
	var font := _font_bold if bold else _font
	var fs := maxi(6, roundi(px * _k))
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if wide > width * _k:
		fs = maxi(6, floori(float(fs) * width * _k / wide))
		wide = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var spot := at + (Vector2((width - wide / _k) * 0.5, 0.0) if centred else Vector2.ZERO)
	draw_set_transform_matrix(Transform2D(base.get_rotation(), base * spot))
	draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, tone)
	draw_set_transform_matrix(base)


func _draw_tape(base: Transform2D, item: int, height: float, turning: bool, tone: Color = Color.WHITE) -> void:
	var info := _items[item]
	draw_set_transform_matrix(base)
	draw_texture_rect_region(_tapes[int(info["look"])], Rect2(0.0, 0.0, TAPE.x, height), Rect2(0.0, 0.0, TAPE.x, height), tone)
	if height >= TAPE.y:
		var full := progress if turning else 0.04
		var spool := Color(0.24, 0.15, 0.12)
		draw_rect(Rect2(42.0, 28.0, roundf(lerpf(13.0, 3.0, full)), 13.0), spool * tone)
		var right := roundf(lerpf(3.0, 13.0, full))
		draw_rect(Rect2(62.0 - right, 28.0, right, 13.0), spool * tone)
		for x: float in [28.0, 75.0]:
			draw_set_transform_matrix(base * Transform2D(_spin if turning else x, Vector2(x + 0.5, 34.5)))
			draw_texture(_hub, Vector2(-11.5, -11.5), tone)
	draw_set_transform_matrix(base)
	if String(info["by"]).is_empty():
		_write(base, Vector2(20.0, 19.0), 72.0, String(info["name"]), INK * tone, 6.6, false, true)
	else:
		_write(base, Vector2(20.0, 13.2), 72.0, String(info["by"]), INK * tone, 5.4)
		_write(base, Vector2(20.0, 23.2), 72.0, String(info["name"]), INK * tone, 5.8, false, true)


func _get_row_y(item: int) -> float:
	return 16.0 + (float(item) - _scroll) * ROW_H


func _draw_case() -> void:
	var rows := mini(ROWS, _items.size())
	var tall := ROW_H * float(rows)
	draw_set_transform_matrix(_case_xf)
	draw_rect(Rect2(6.0, 8.0, CASE_W, tall + 28.0), Color(0.0, 0.0, 0.0, 0.34))
	for r in rows:
		draw_texture(_case_back, Vector2(0.0, 16.0 + ROW_H * float(r)))
	for i in _items.size():
		var y := _get_row_y(i)
		var seen := clampf(minf((y - 16.0) / 12.0 + 1.0, (16.0 + tall - y) / ROW_H), 0.0, 1.0)
		if seen < 0.35:
			continue
		var tone := Color(1.0, 1.0, 1.0, 1.0) if i == _cursor else Color(0.74, 0.74, 0.76, 1.0)
		var settle := _overshoot(_shown * 2.2 - 0.55 - 0.10 * (float(i) - _scroll)) if _is_shown else 1.0
		var drop := (1.0 - settle) * 16.0
		draw_set_transform_matrix(_case_xf)
		if i == NO_TAPE:
			var up := 4.0 if _cursor == NO_TAPE else 0.0
			draw_rect(Rect2(19.0, y + 6.0 - up + drop, 94.0, 26.0), PAPER * tone)
			draw_rect(Rect2(19.0, y + 6.0 - up + drop, 94.0, 1.0), Color(1.0, 0.98, 0.88) * tone)
			_write(_case_xf, Vector2(24.0, y + 19.0 - up + drop), 84.0, "NO TAPE", INK, 6.6, true, true)
		elif i == _in_deck or i == _carried:
			draw_rect(Rect2(19.0, y + 12.0, 94.0, 18.0), PAPER * Color(0.62, 0.60, 0.58))
			_write(_case_xf, Vector2(23.0, y + 21.6), 86.0, String(_items[i]["name"]), INK, 5.8, true)
		else:
			_draw_tape(_case_xf * Transform2D(0.0, Vector2(TAPE_POCKET_X, y + drop)), i, POCKET_SHOWS - drop, false, tone)
		draw_set_transform_matrix(_case_xf)
		draw_texture(_case_strip, Vector2(0.0, y + 26.0))
		if i == _cursor:
			var bob := roundf(sin(_clock * 6.0) * 0.9)
			draw_colored_polygon(PackedVector2Array([Vector2(-9.0 + bob, y + 9.0), Vector2(-1.0 + bob, y + 15.0), Vector2(-9.0 + bob, y + 21.0)]), AMBER)
	draw_set_transform_matrix(_case_xf)
	draw_texture(_case_top, Vector2.ZERO)
	draw_texture(_case_low, Vector2(0.0, 16.0 + tall))
	if not hint.is_empty():
		_write(_case_xf, Vector2(0.0, -6.0), CASE_W, hint, BONE, 6.0, true)


func _draw_deck() -> void:
	draw_set_transform_matrix(_deck_xf)
	draw_texture(_body, Vector2.ZERO)
	if _in_deck >= 0:
		_draw_tape(_deck_xf * Transform2D(0.0, TAPE_BAY), _in_deck, TAPE.y, true)
	if _carried >= 0 and _carry_t > ENTERS_BAY:
		_draw_carried()
	var fold := _ease_out(_door)
	var door_xf := _deck_xf * Transform2D(0.0, Vector2(lerpf(1.0, 1.07, fold), lerpf(1.0, 0.36, fold)), 0.0, Vector2(125.5, 108.0 + 3.0 * fold))
	draw_set_transform_matrix(door_xf)
	draw_texture(_door_tex, Vector2(-55.5, -72.0), Color.WHITE.lerp(Color(0.72, 0.72, 0.74), fold))
	draw_set_transform_matrix(_deck_xf)
	for i in 6:
		var wide := KEY_EDGES[i + 1] - KEY_EDGES[i]
		var spot := Rect2(74.0 + KEY_EDGES[i], 0.0, wide, 17.0)
		if _key_hold[i] > 0.0 or i == KEY_PLAY and is_playing:
			draw_texture_rect(_key_down, spot, false)
		else:
			draw_texture_rect_region(_keys, spot, Rect2(KEY_EDGES[i], 0.0, wide, 17.0))
	if is_playing:
		draw_texture(_led, Vector2(183.0, 19.0), Color(1.0, 1.0, 1.0, clampf(0.45 + level * 0.75, 0.0, 1.0)))
	var note := PackedVector2Array([Vector2(75, 22), Vector2(77, 21), Vector2(174, 22), Vector2(176, 24), Vector2(175, 28), Vector2(176, 32), Vector2(77, 33), Vector2(74, 31), Vector2(76, 27)])
	draw_colored_polygon(note, Color(0.80, 0.74, 0.58))
	draw_line(Vector2(77, 32), Vector2(175, 31), Color(0.60, 0.54, 0.40), 1.0)
	_write(_deck_xf, Vector2(79.0, 29.4), 93.0, strip_text, INK, 5.8, true, true)


func _draw_carried() -> void:
	var base := _get_carried_xf()
	draw_set_transform_matrix(base)
	if _carry_t > LEAVES_POCKET and _carry_t <= ENTERS_BAY:
		draw_rect(Rect2(Vector2(5.0, 7.0), TAPE), Color(0.0, 0.0, 0.0, 0.26))
	_draw_tape(base, _carried, minf(TAPE.y, POCKET_SHOWS + _get_lift()), false)
	_draw_right_hand(_hand_right)


func _draw_right_hand(hand: Texture2D) -> void:
	draw_set_transform_matrix(Transform2D(_hand_turn, Vector2(_k, _k), 0.0, _hand_at))
	draw_texture(hand, -RIGHT_HOLD)


func _draw_hands() -> void:
	draw_set_transform_matrix(_deck_xf)
	draw_texture(_hand_left, DECK_LEFT - LEFT_HOLD)
	if _carried < 0:
		_draw_right_hand(_hand_right if _spot == Spot.GRIP and _reach > 0.6 else _hand_open)
	elif _carry_t <= ENTERS_BAY:
		_draw_carried()


func _draw_notice() -> void:
	var in_t := clampf((2.6 - _notice_t) / 0.22, 0.0, 1.0)
	var out_t := clampf(_notice_t / 0.30, 0.0, 1.0)
	var fs := roundi(5.0 * _k)
	var wide := _font_bold.get_string_size(_notice, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x / _k + 26.0
	var base := Transform2D(-0.012, Vector2(_k, _k), 0.0, Vector2(size.x * 0.5, lerpf(size.y * 0.10, size.y * 0.20, _overshoot(in_t))))
	draw_set_transform_matrix(base)
	draw_rect(Rect2(-wide * 0.5 + 1.0, -7.0, wide, 17.0), Color(0.0, 0.0, 0.0, 0.35 * out_t))
	draw_rect(Rect2(-wide * 0.5, -8.0, wide, 16.0), Color(0.80, 0.74, 0.58, out_t))
	draw_rect(Rect2(-wide * 0.5, 6.0, wide, 2.0), Color(0.60, 0.54, 0.40, out_t))
	_write(base, Vector2(-wide * 0.5, 2.4), wide, _notice, Color(INK, out_t), 5.0, true, true)


func _draw() -> void:
	_place_parts()
	if _shown > 0.002 and _items.size() > 0:
		var dark := 0.62 * _shown
		var top := size.y * 0.30
		draw_set_transform_matrix(Transform2D.IDENTITY)
		draw_polygon(PackedVector2Array([Vector2(0.0, top), Vector2(size.x, top), size, Vector2(0.0, size.y)]), PackedColorArray([Color(0.02, 0.02, 0.02, 0.0), Color(0.02, 0.02, 0.02, 0.0), Color(0.02, 0.02, 0.02, dark), Color(0.02, 0.02, 0.02, dark)]))
		_draw_case()
		_draw_deck()
		_draw_hands()
	if _notice_t > 0.0:
		_draw_notice()
	draw_set_transform_matrix(Transform2D.IDENTITY)
