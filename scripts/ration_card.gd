class_name RationCard
extends PanelContainer


const INK := Color(0.16, 0.13, 0.13)
const FADED := Color(0.30, 0.24, 0.19)
const RED := Color(0.66, 0.15, 0.11)
const BLUE := Color(0.15, 0.27, 0.45)
const GREEN := Color(0.16, 0.36, 0.23)
const OCHRE := Color(0.60, 0.34, 0.06)
const PAPER := Color(0.90, 0.86, 0.74)
const PEN := Color(0.11, 0.17, 0.47)
const PEN_RED := Color(0.62, 0.10, 0.12)
const PENCIL := Color(0.22, 0.21, 0.23)
const DIRT := Color(0.24, 0.16, 0.08)

const OWNER := "Jan Kowalski"
const OWNER_SIGN := "J. Kowalski"
const CLERK_SIGN := "Nowak"
const ADDRESS := "Blok 12 m. 408"

const HAND: FontFile = preload("res://assets/fonts/NothingYouCouldDo.ttf")
const CLERK: FontFile = preload("res://assets/fonts/BadScript-Regular.ttf")

const PAPER_TEX: Texture2D = preload("res://assets/sprites/ui/ration_paper.png")
const GUILLOCHE_TEX: Texture2D = preload("res://assets/sprites/ui/ration_guilloche.png")
const GRIME_TEX: Texture2D = preload("res://assets/sprites/ui/ration_grime.png")
const EDGE_TEX: Texture2D = preload("res://assets/sprites/ui/ration_edge.png")
const CREASE_TEX: Texture2D = preload("res://assets/sprites/ui/ration_crease.png")
const STAIN_RING: Texture2D = preload("res://assets/sprites/ui/stain_ring.png")
const STAIN_OIL: Texture2D = preload("res://assets/sprites/ui/stain_oil.png")
const STAIN_WATER: Texture2D = preload("res://assets/sprites/ui/stain_water.png")
const STAIN_PRINT: Texture2D = preload("res://assets/sprites/ui/stain_print.png")
const STAIN_CLIP: Texture2D = preload("res://assets/sprites/ui/stain_clip.png")
const TAPE: Texture2D = preload("res://assets/sprites/ui/card_tape.png")
const STAMP_ROUND: Texture2D = preload("res://assets/sprites/ui/stamp_round.png")
const STAMP_VOID: Texture2D = preload("res://assets/sprites/ui/stamp_void.png")
const STAMP_DONE: Texture2D = preload("res://assets/sprites/ui/stamp_done.png")

const TOOTH := 12.0
const NOTCH := 4.0
const FRAME := 12.0
const HEAD := 26.0
const STRIP_W := 104.0
const SMALL_PRINT := 8
const GOODS: Array[Array] = [
	["OLEJ", "1 L"],
	["CUKIER", "500 G"],
	["NABOJE", "6 SZT."],
	["SMAR", "200 G"],
	["KAWA", "100 G"],
	["BUTY", "1 PARA"],
	["KASETA", "1 SZT."],
	["DRUT", "5 M"],
	["BATERIE", "2 SZT."],
]

var tone := GREEN
var serial := "0021370"
var goods_count := 0
var goods_from := 0
var cut_out := 0
var pen_goods := {}
var fold_at := 0.52

var _stamps: Array[Dictionary] = []
var _notes: Array[Dictionary] = []
var _stains: Array[Dictionary] = []
var _stamp_layer: Control
var _font: Font
var _font_bold: Font


static func make(tint: Color, number: String, pad := 24.0, goods := 0, first := 0, missing := 0) -> RationCard:
	var card := RationCard.new()
	card.tone = tint
	card.serial = number
	card.goods_count = goods
	card.goods_from = first
	card.cut_out = missing
	var inner := StyleBoxEmpty.new()
	inner.content_margin_left = pad + FRAME
	inner.content_margin_right = pad + FRAME + (STRIP_W if goods > 0 else 0.0)
	inner.content_margin_top = pad * 0.6 + FRAME + HEAD
	inner.content_margin_bottom = pad * 0.8 + FRAME
	card.add_theme_stylebox_override(&"panel", inner)
	return card


static func make_text(text: String, size_px: int, tint := INK, bold := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", GameSettings.get_pixel_font(bold))
	l.add_theme_font_size_override(&"font_size", size_px)
	l.add_theme_color_override(&"font_color", tint)
	return l


static func make_pen(text: String, size_px: int, tint := PEN, font := HAND) -> Label:
	if HAND.get_fallbacks().is_empty():
		HAND.set_fallbacks([CLERK])
	var l := Label.new()
	l.text = text
	l.add_theme_font_override(&"font", font)
	l.add_theme_font_size_override(&"font_size", size_px)
	l.add_theme_color_override(&"font_color", tint)
	l.add_theme_constant_override(&"outline_size", 1)
	l.add_theme_color_override(&"font_outline_color", Color(tint, 0.35))
	return l


static func make_form_line(caption: String, entry: String, struck := false) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	var name_lbl := make_text(caption, 8, FADED)
	name_lbl.custom_minimum_size = Vector2(84.0, 0.0)
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_END
	row.add_child(name_lbl)
	var box := Control.new()
	box.custom_minimum_size = Vector2(0.0, 30.0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.draw.connect(func() -> void:
		var x := 0.0
		while x < box.size.x:
			box.draw_rect(Rect2(x, box.size.y - 2.0, 2.0, 2.0), Color(INK, 0.55))
			x += 5.0
		if struck:
			var far := HAND.get_string_size(entry, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 28).x + 22.0
			draw_pen(box, Vector2(2.0, 19.0), Vector2(far, 12.0), PEN_RED, 3)
			draw_pen(box, Vector2(far - 6.0, 17.0), Vector2(6.0, 23.0), PEN_RED, 8)
	)
	var pen := make_pen(entry, 28)
	pen.position = Vector2(12.0, -11.0)
	pen.rotation = -0.012
	pen.show_behind_parent = true
	box.add_child(pen)
	row.add_child(box)
	return row


static func draw_pen(on: CanvasItem, from: Vector2, to: Vector2, tint: Color, salt: int, bow := 2.0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = salt * 7919 + 17
	var side := (to - from).normalized().orthogonal()
	var line := PackedVector2Array()
	for i in 10:
		var t := float(i) / 9.0
		line.append(from.lerp(to, t) + side * (sin(t * PI) * bow + rng.randf_range(-0.7, 0.7)))
	on.draw_polyline(line, Color(tint, 0.88), 2.0)
	on.draw_polyline(line.slice(2, 7), Color(tint, 0.55), 3.0)


static func draw_ring(on: CanvasItem, mid: Vector2, half: Vector2, tint: Color, salt: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = salt * 5281 + 3
	var line := PackedVector2Array()
	var start := rng.randf_range(-2.6, -1.8)
	for i in 34:
		var a := start + TAU * 1.12 * float(i) / 33.0
		var grow := 1.0 + 0.10 * float(i) / 33.0 + rng.randf_range(-0.012, 0.012)
		line.append(mid + Vector2(cos(a) * half.x, sin(a) * half.y) * grow)
	on.draw_polyline(line, Color(tint, 0.88), 2.0)


static func make_rule(tint := INK, height := 2.0) -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(0.0, height)
	r.color = tint
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func style_button(btn: Button, font_px: int, tint := INK) -> void:
	btn.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	btn.add_theme_font_size_override(&"font_size", font_px)
	btn.add_theme_color_override(&"font_color", INK)
	btn.add_theme_color_override(&"font_focus_color", INK)
	btn.add_theme_color_override(&"font_hover_color", PAPER)
	btn.add_theme_color_override(&"font_pressed_color", PAPER)
	btn.add_theme_color_override(&"font_hover_pressed_color", PAPER)
	btn.add_theme_color_override(&"font_disabled_color", Color(FADED, 0.55))
	btn.add_theme_stylebox_override(&"normal", CouponStyle.make(Color(1.0, 0.98, 0.90, 0.34), Color(INK, 0.85)))
	btn.add_theme_stylebox_override(&"hover", CouponStyle.make(tint, tint.darkened(0.35), Vector2(14.0, 8.0), 3.0, true))
	btn.add_theme_stylebox_override(&"pressed", CouponStyle.make(tint.darkened(0.25), tint.darkened(0.45), Vector2(14.0, 8.0), 0.0, true))
	btn.add_theme_stylebox_override(&"disabled", CouponStyle.make(Color(0.0, 0.0, 0.0, 0.05), Color(FADED, 0.40)))
	btn.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if btn is OptionButton:
		_style_list((btn as OptionButton).get_popup(), font_px, tint)
		btn.add_theme_icon_override(&"arrow", _make_arrow(INK))


static func make_tag(tint := INK, pad := Vector2(10.0, 5.0)) -> CouponStyle:
	return CouponStyle.make(PAPER, tint, pad)


static func style_tag(label: Label, font_px: int, tint := INK) -> void:
	label.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	label.add_theme_font_size_override(&"font_size", font_px)
	label.add_theme_color_override(&"font_color", tint)
	label.add_theme_stylebox_override(&"normal", make_tag(tint))


static func style_ticket(btn: Button, font_px: int, tint := INK) -> void:
	style_button(btn, font_px, tint)
	btn.add_theme_color_override(&"font_color", tint)
	btn.add_theme_color_override(&"font_focus_color", tint)
	btn.add_theme_stylebox_override(&"normal", CouponStyle.make(PAPER, Color(tint, 0.85), Vector2(10.0, 5.0)))
	btn.add_theme_stylebox_override(&"hover", CouponStyle.make(tint, tint.darkened(0.35), Vector2(10.0, 5.0), 2.0, true))
	btn.add_theme_stylebox_override(&"pressed", CouponStyle.make(tint.darkened(0.25), tint.darkened(0.45), Vector2(10.0, 5.0), 0.0, true))


static func _style_list(list: PopupMenu, font_px: int, tint: Color) -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = PAPER.darkened(0.04)
	back.border_color = INK
	back.set_border_width_all(2)
	back.set_content_margin_all(6.0)
	back.anti_aliasing = false
	var mark := StyleBoxFlat.new()
	mark.bg_color = tint
	mark.anti_aliasing = false
	list.add_theme_stylebox_override(&"panel", back)
	list.add_theme_stylebox_override(&"hover", mark)
	list.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	list.add_theme_font_size_override(&"font_size", font_px)
	list.add_theme_color_override(&"font_color", INK)
	list.add_theme_color_override(&"font_hover_color", PAPER)
	list.add_theme_icon_override(&"radio_checked", _make_box(INK, true))
	list.add_theme_icon_override(&"radio_unchecked", _make_box(FADED, false))


static func style_check(box: CheckBox, font_px: int) -> void:
	box.add_theme_constant_override(&"h_separation", 10)
	box.add_theme_icon_override(&"checked", _make_box(INK, true))
	box.add_theme_icon_override(&"unchecked", _make_box(INK, false))
	box.add_theme_icon_override(&"checked_disabled", _make_box(Color(FADED, 0.5), true))
	box.add_theme_icon_override(&"unchecked_disabled", _make_box(Color(FADED, 0.5), false))
	box.add_theme_font_override(&"font", GameSettings.get_pixel_font(true))
	box.add_theme_font_size_override(&"font_size", font_px)
	for part: StringName in [&"font_color", &"font_focus_color"]:
		box.add_theme_color_override(part, INK)
	for part: StringName in [&"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		box.add_theme_color_override(part, RED)
	box.add_theme_color_override(&"font_disabled_color", Color(FADED, 0.6))
	for part: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled", &"focus"]:
		box.add_theme_stylebox_override(part, StyleBoxEmpty.new())


static func style_slider(slider: HSlider, tint := RED) -> void:
	slider.add_theme_stylebox_override(&"slider", _make_bar(Color(1.0, 0.98, 0.90, 0.45), INK))
	slider.add_theme_stylebox_override(&"grabber_area", _make_bar(tint, INK))
	slider.add_theme_stylebox_override(&"grabber_area_highlight", _make_bar(tint.lightened(0.12), INK))
	slider.add_theme_icon_override(&"grabber", _make_grip(INK))
	slider.add_theme_icon_override(&"grabber_highlight", _make_grip(tint))
	slider.add_theme_icon_override(&"grabber_disabled", _make_grip(FADED))


static func style_scroll(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(INK, 0.14)
	groove.content_margin_left = 5.0
	groove.content_margin_right = 5.0
	groove.anti_aliasing = false
	bar.add_theme_stylebox_override(&"scroll", groove)
	for part: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
		var grip := StyleBoxFlat.new()
		grip.bg_color = Color(INK, 0.75) if part == &"grabber" else RED
		grip.anti_aliasing = false
		bar.add_theme_stylebox_override(part, grip)


static func _make_bar(fill: Color, line: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = line
	s.set_border_width_all(2)
	s.content_margin_top = 6.0
	s.content_margin_bottom = 6.0
	s.anti_aliasing = false
	return s


static func _make_grip(tint: Color) -> ImageTexture:
	var img := Image.create(12, 22, false, Image.FORMAT_RGBA8)
	img.fill(tint)
	img.fill_rect(Rect2i(2, 2, 8, 18), PAPER)
	img.fill_rect(Rect2i(5, 5, 2, 12), tint)
	return ImageTexture.create_from_image(img)


static func _make_arrow(tint: Color) -> ImageTexture:
	var img := Image.create(12, 8, false, Image.FORMAT_RGBA8)
	for y in 3:
		img.fill_rect(Rect2i(y * 2, y * 2, 12 - y * 4, 2), tint)
	return ImageTexture.create_from_image(img)


static func _make_box(tint: Color, crossed: bool) -> ImageTexture:
	var img := Image.create(22, 22, false, Image.FORMAT_RGBA8)
	img.fill(tint)
	img.fill_rect(Rect2i(2, 2, 18, 18), PAPER)
	if crossed:
		for i in 7:
			img.fill_rect(Rect2i(4 + i * 2, 4 + i * 2, 2, 2), Color(RED, tint.a))
			img.fill_rect(Rect2i(16 - i * 2, 4 + i * 2, 2, 2), Color(RED, tint.a))
			img.fill_rect(Rect2i(mini(6 + i * 2, 16), 4 + i * 2, 2, 2), Color(RED, tint.a))
			img.fill_rect(Rect2i(maxi(14 - i * 2, 4), 4 + i * 2, 2, 2), Color(RED, tint.a))
	return ImageTexture.create_from_image(img)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_font = GameSettings.get_pixel_font(false)
	_font_bold = GameSettings.get_pixel_font(true)
	_stamp_layer = Control.new()
	_stamp_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp_layer.z_index = 1
	_stamp_layer.draw.connect(_draw_overlay)
	add_child(_stamp_layer, false, Node.INTERNAL_MODE_BACK)
	_scatter_stains()
	resized.connect(_stamp_layer.queue_redraw)


func set_stamps(stamps: Array[Dictionary]) -> void:
	_stamps = stamps
	if _stamp_layer != null:
		_stamp_layer.queue_redraw()


func add_note(text: String, spot: Vector2, size_px := 28, turn := -0.04, tint := PEN, font := HAND) -> void:
	_notes.append({"text": text, "spot": spot, "size": size_px, "turn": turn, "tint": tint, "font": font})


func add_sign(spot: Vector2, size_px: int, tint := PEN) -> void:
	add_note(CLERK_SIGN, spot, size_px, -0.17, tint)
	_notes.back()["flourish"] = HAND.get_string_size(CLERK_SIGN, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size_px).x


func add_stain(tex: Texture2D, spot: Vector2, turn: float, tint: Color, grow := 2.0) -> void:
	_stains.append({"tex": tex, "spot": spot, "turn": turn, "tint": tint, "grow": grow})


func _scatter_stains() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(serial) + goods_count
	var left := rng.randf() < 0.5 or cut_out > 0
	add_stain(STAIN_WATER, Vector2(rng.randf_range(0.25, 0.75), rng.randf_range(0.25, 0.80)), rng.randf_range(-3.0, 3.0), Color(0.44, 0.30, 0.14, 0.62), 2.4)
	add_stain(STAIN_RING, Vector2(0.09 if left else 0.88, rng.randf_range(0.78, 0.92)), rng.randf() * TAU, Color(0.33, 0.18, 0.07, 0.78))
	add_stain(STAIN_OIL, Vector2(0.97, rng.randf_range(0.02, 0.10)) if left else Vector2(0.03, rng.randf_range(0.93, 1.0)), rng.randf() * TAU, Color(0.17, 0.11, 0.05, 0.60))
	add_stain(STAIN_OIL, Vector2(rng.randf_range(0.3, 0.7), 1.0), rng.randf() * TAU, Color(0.17, 0.11, 0.05, 0.50), 1.0)
	for i in 3:
		add_stain(STAIN_PRINT, Vector2(0.975 - 0.012 * i, 0.30 + 0.12 * i + rng.randf_range(-0.03, 0.03)), rng.randf_range(-1.3, -0.6), Color(0.13, 0.09, 0.06, 0.56 - 0.10 * i))
	add_stain(STAIN_CLIP, Vector2(rng.randf_range(0.30, 0.55), 0.0), rng.randf_range(-0.1, 0.1), Color(0.34, 0.14, 0.05, 0.80))


func deal() -> void:
	pivot_offset = size * 0.5
	modulate.a = 0.0
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	tw.set_parallel(true)
	tw.tween_property(self, "modulate:a", 1.0, 0.12)
	tw.tween_property(self, "rotation", 0.0, 0.20).from(-0.035).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE, 0.20).from(Vector2(1.06, 1.06)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func slam_stamp(tex: Texture2D, spot: Vector2, turn: float, tint: Color, delay: float, silent := false) -> void:
	var entry := {"tex": tex, "spot": spot, "turn": turn, "tint": Color(tint, 0.0), "grow": 2.2}
	_stamps = [entry]
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_ignore_time_scale(true)
	tw.tween_interval(delay)
	tw.tween_method(_move_stamp.bind(entry, tint), 0.0, 1.0, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	if not silent:
		tw.tween_callback(GameSettings.play_ui_click.bind(0.52))


func _move_stamp(t: float, entry: Dictionary, tint: Color) -> void:
	entry["tint"] = Color(tint, tint.a * t)
	entry["grow"] = lerpf(2.2, 1.0, t)
	_stamp_layer.queue_redraw()


func _draw_overlay() -> void:
	var shift := -_stamp_layer.position
	var plain := _get_plain()
	_stamp_layer.draw_set_transform(shift)
	_lay_grime(_stamp_layer, plain, Color(DIRT, 0.22), 0.37)
	for n in _notes:
		var at: Vector2 = shift + size * (n["spot"] as Vector2)
		_stamp_layer.draw_set_transform(at, float(n["turn"]))
		_stamp_layer.draw_string_outline(n["font"], Vector2.ZERO, n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1.0, n["size"], 1, Color(n["tint"], 0.35))
		_stamp_layer.draw_string(n["font"], Vector2.ZERO, n["text"], HORIZONTAL_ALIGNMENT_LEFT, -1.0, n["size"], n["tint"])
		if n.has("flourish"):
			var far := float(n["flourish"])
			draw_pen(_stamp_layer, Vector2(far * 1.04, -3.0), Vector2(far * 0.16, 8.0), n["tint"], 5, 3.0)
			draw_pen(_stamp_layer, Vector2(far * 0.16, 8.0), Vector2(far * 1.30, 5.0), n["tint"], 6, -4.0)
	for s in _stamps:
		var tex: Texture2D = s["tex"]
		var spot: Vector2 = s["spot"]
		var grow := float(s.get("grow", 1.0)) * 2.0
		_stamp_layer.draw_set_transform(size * spot - _stamp_layer.position, float(s["turn"]), Vector2(grow, grow))
		_stamp_layer.draw_texture(tex, -tex.get_size() * 0.5, s["tint"])


func _add_side(line: PackedVector2Array, from: Vector2, to: Vector2, bitten: bool) -> void:
	var far := from.distance_to(to)
	var along := (to - from) / maxf(far, 0.001)
	var inward := Vector2(-along.y, along.x)
	line.append(from)
	if not bitten:
		return
	var count := floori((far - TOOTH) / TOOTH)
	var start := (far - float(count) * TOOTH) * 0.5
	for i in count:
		var a := roundf(start + TOOTH * float(i) + (TOOTH - NOTCH) * 0.5)
		line.append(from + along * a)
		line.append(from + along * a + inward * 3.0)
		line.append(from + along * (a + NOTCH) + inward * 3.0)
		line.append(from + along * (a + NOTCH))


func _get_strip_cell() -> float:
	return (size.y - FRAME * 2.0) / float(maxi(goods_count, 1))


func _get_gap_y() -> float:
	return roundf(size.y - FRAME - _get_strip_cell() * float(cut_out)) if goods_count > 0 and cut_out > 0 else size.y


func _get_plain() -> PackedVector2Array:
	var end := size.round() - Vector2(3.0, 3.0)
	if goods_count == 0 or cut_out == 0:
		return PackedVector2Array([Vector2(3.0, 3.0), Vector2(end.x, 3.0), end, Vector2(3.0, end.y)])
	var gap_y := _get_gap_y() - 2.0
	var gap_x := size.x - FRAME - STRIP_W - 2.0
	return PackedVector2Array([Vector2(3.0, 3.0), Vector2(end.x, 3.0), Vector2(end.x, gap_y), Vector2(gap_x, gap_y), Vector2(gap_x, end.y), Vector2(3.0, end.y)])


func _lay_grime(on: CanvasItem, shape: PackedVector2Array, tint: Color, shift: float) -> void:
	var uv := PackedVector2Array()
	var off := Vector2(shift + float(hash(serial) % 97) / 97.0, shift * 2.3)
	for p in shape:
		uv.append(p / (GRIME_TEX.get_size() * 2.0) + off)
	on.draw_colored_polygon(shape, tint, uv, GRIME_TEX)


func _lay_strip(on: CanvasItem, tex: Texture2D, from: Vector2, to: Vector2, drop: Vector2, tint: Color) -> void:
	var far := from.distance_to(to) / (tex.get_size().x * 2.0)
	var off := from.y * 0.0013 + from.x * 0.0021
	on.draw_colored_polygon(PackedVector2Array([from, to, to + drop, from + drop]), tint, PackedVector2Array([Vector2(off, 0.0), Vector2(off + far, 0.0), Vector2(off + far, 1.0), Vector2(off, 1.0)]), tex)


func _lay_stain(s: Dictionary, plain: PackedVector2Array) -> void:
	var tex: Texture2D = s["tex"]
	var half := tex.get_size() * float(s["grow"]) * 0.5
	var xf := Transform2D(float(s["turn"]), size * (s["spot"] as Vector2))
	var quad := xf * PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	var back := xf.affine_inverse()
	for piece in Geometry2D.intersect_polygons(quad, plain):
		if piece.size() < 3 or Geometry2D.is_polygon_clockwise(piece):
			continue
		var uv := PackedVector2Array()
		for p in piece:
			uv.append((back * p) / (half * 2.0) + Vector2(0.5, 0.5))
		draw_colored_polygon(piece, s["tint"], uv, tex)


func _get_outline() -> PackedVector2Array:
	var line := PackedVector2Array()
	var end := size.round()
	_add_side(line, Vector2.ZERO, Vector2(end.x, 0.0), true)
	if goods_count > 0 and cut_out > 0:
		var gap_y := roundf(end.y - FRAME - _get_strip_cell() * float(cut_out))
		var gap_x := end.x - FRAME - STRIP_W
		_add_side(line, Vector2(end.x, 0.0), Vector2(end.x, gap_y), true)
		line.append(Vector2(end.x, gap_y))
		line.append(Vector2(end.x - 38.0, gap_y + 2.0))
		line.append(Vector2(end.x - 71.0, gap_y - 1.0))
		line.append(Vector2(gap_x, gap_y + 1.0))
		line.append(Vector2(gap_x - 2.0, gap_y + 46.0))
		line.append(Vector2(gap_x + 1.0, end.y - 30.0))
		_add_side(line, Vector2(gap_x, end.y), Vector2(0.0, end.y), true)
	else:
		_add_side(line, Vector2(end.x, 0.0), end, true)
		_add_side(line, end, Vector2(0.0, end.y), true)
	_add_side(line, Vector2(0.0, end.y), Vector2.ZERO, true)
	return line


func _draw() -> void:
	var line := _get_outline()
	var shade := PackedVector2Array()
	var uv := PackedVector2Array()
	for p in line:
		shade.append(p + Vector2(9.0, 12.0))
		uv.append(p / (PAPER_TEX.get_size() * 2.0))
	draw_colored_polygon(shade, Color(0.0, 0.0, 0.0, 0.42))
	draw_colored_polygon(line, Color(0.60, 0.50, 0.37), uv, PAPER_TEX)
	var plain := _get_plain()
	var plain_uv := PackedVector2Array()
	for p in plain:
		plain_uv.append(p / (PAPER_TEX.get_size() * 2.0))
	draw_colored_polygon(plain, Color.WHITE, plain_uv, PAPER_TEX)
	_lay_grime(self, plain, Color(DIRT, 0.72), 0.0)
	var right := size.x - FRAME - (STRIP_W if goods_count > 0 else 0.0)
	var body := Rect2(FRAME, FRAME, right - FRAME, size.y - FRAME * 2.0)
	draw_set_transform(body.position, 0.0, Vector2(2.0, 2.0))
	draw_texture_rect(GUILLOCHE_TEX, Rect2(Vector2.ZERO, body.size * 0.5), true, Color(tone, 0.13))
	draw_set_transform(Vector2.ZERO)
	_draw_print(body)
	for s in _stains:
		_lay_stain(s, plain)
	if size.y > 180.0:
		_draw_folds()
	_draw_head(body)
	draw_rect(body.grow(-1.0), Color(tone, 0.85), false, 2.0)
	draw_rect(body.grow(-5.0), Color(tone, 0.40), false, 1.0)
	if goods_count > 0:
		_draw_goods(right)
	for i in plain.size():
		var from := plain[i]
		var to := plain[(i + 1) % plain.size()]
		var inward := (to - from).normalized().orthogonal() * -1.0
		_lay_strip(self, EDGE_TEX, from, to, inward * 56.0, Color(DIRT, 0.86))


func _draw_folds() -> void:
	var y := roundf(size.y * fold_at) - 10.0
	var x := roundf((size.x - (STRIP_W if goods_count > 0 else 0.0)) * (0.40 + 0.18 * float(hash(serial) % 7) / 6.0)) + 10.0
	var wide := size.x - 3.0 if y + 10.0 < _get_gap_y() else size.x - FRAME - STRIP_W - 2.0
	_lay_strip(self, CREASE_TEX, Vector2(3.0, y), Vector2(wide, y), Vector2(0.0, 20.0), Color(1.0, 1.0, 1.0, 0.85))
	_lay_strip(self, CREASE_TEX, Vector2(x, 3.0), Vector2(x, size.y - 3.0), Vector2(-20.0, 0.0), Color(1.0, 1.0, 1.0, 0.70))


func _draw_print(body: Rect2) -> void:
	var faint := Color(tone, 0.72)
	var base := body.end.y - 8.0
	draw_string(_font, Vector2(body.position.x + 10.0, base), "SERIA K   WZÓR 44/B   ROK 1983", HORIZONTAL_ALIGNMENT_LEFT, -1.0, SMALL_PRINT, faint)
	if body.size.x > 500.0:
		draw_string(_font, Vector2(body.position.x, base), "NIE PODLEGA WYMIANIE", HORIZONTAL_ALIGNMENT_RIGHT, body.size.x - 10.0, SMALL_PRINT, faint)
	if body.size.y > 200.0:
		draw_set_transform(Vector2(body.position.x + 15.0, body.end.y - 26.0), -PI * 0.5)
		draw_string(_font, Vector2.ZERO, "MINISTERSTWO ZAOPATRZENIA * KARTA IMIENNA * NR " + serial, HORIZONTAL_ALIGNMENT_LEFT, body.size.y - 60.0, SMALL_PRINT, faint)
		draw_set_transform(Vector2.ZERO)
	for k in 4:
		var c := Vector2(body.position.x + 9.0 if k % 2 == 0 else body.end.x - 9.0, body.position.y + HEAD + 10.0 if k < 2 else body.end.y - 18.0)
		draw_rect(Rect2(c - Vector2(4.0, 0.5), Vector2(9.0, 1.0)), faint)
		draw_rect(Rect2(c - Vector2(0.5, 4.0), Vector2(1.0, 9.0)), faint)


func _draw_head(body: Rect2) -> void:
	var band := Rect2(body.position + Vector2(5.0, 5.0), Vector2(body.size.x - 10.0, HEAD - 6.0))
	draw_rect(band, Color(tone, 0.90))
	var worn := PackedVector2Array([band.position, Vector2(band.end.x, band.position.y), band.end, Vector2(band.position.x, band.end.y)])
	_lay_grime(self, worn, Color(0.86, 0.79, 0.63, 0.85), 0.61)
	var base := band.position.y + 14.0
	draw_string(_font_bold, Vector2(band.position.x + 9.0, base), "KARTA ZAOPATRZENIA", HORIZONTAL_ALIGNMENT_LEFT, -1.0, SMALL_PRINT, PAPER)
	draw_string(_font, Vector2(band.position.x, base), "NR " + serial, HORIZONTAL_ALIGNMENT_RIGHT, band.size.x - 9.0, SMALL_PRINT, PAPER)


func _draw_goods(left: float) -> void:
	var cell := _get_strip_cell()
	for i in goods_count - cut_out:
		var r := Rect2(left + 4.0, FRAME + cell * float(i), STRIP_W - 4.0, cell).abs()
		var item := GOODS[(goods_from + i) % GOODS.size()]
		CouponStyle.make(Color(tone, 0.07), Color(INK, 0.70))._draw(get_canvas_item(), r.grow_individual(0.0, 0.0, 0.0, 2.0 if i < goods_count - 1 else 0.0))
		var mid := r.position.y + cell * 0.5
		draw_string(_font_bold, Vector2(r.position.x, mid - 2.0), String(item[0]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16 if String(item[0]).length() < 7 else 8, INK)
		draw_string(_font, Vector2(r.position.x, mid + 16.0), String(item[1]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 8, INK)
		draw_string(_font, r.position + Vector2(7.0, 13.0), "%d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8, Color(tone, 0.9))
		draw_string(_font, Vector2(r.position.x, r.position.y + 13.0), "K-%02d" % (goods_from + i * 7 + 11), HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 7.0, 8, Color(tone, 0.6))
		for k in 9:
			draw_rect(Rect2(r.position.x + 10.0 + float(k) * 9.5, r.end.y - 8.0, 5.0, 1.0), Color(tone, 0.5))
		var mark: StringName = pen_goods.get(i, &"")
		var room := r.grow(-9.0)
		if mark == &"cross":
			draw_pen(self, room.position + Vector2(4.0, 3.0), room.end - Vector2(2.0, 5.0), PEN, i * 2 + 1)
			draw_pen(self, Vector2(room.end.x - 5.0, room.position.y), Vector2(room.position.x + 1.0, room.end.y - 2.0), PEN, i * 2 + 2, -2.0)
		elif mark == &"ring":
			draw_ring(self, r.get_center() + Vector2(0.0, -4.0), Vector2(42.0, 19.0), PEN_RED, i + 1)
		elif mark == &"tick":
			draw_pen(self, Vector2(r.end.x - 30.0, mid + 10.0), Vector2(r.end.x - 23.0, mid + 19.0), PEN, i + 40, 0.0)
			draw_pen(self, Vector2(r.end.x - 23.0, mid + 19.0), Vector2(r.end.x - 6.0, mid - 6.0), PEN, i + 41, 2.0)
