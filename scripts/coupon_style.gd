class_name CouponStyle
extends StyleBox


const DASH := 6.0
const GAP := 5.0
const LINE := 2.0

var fill := Color.TRANSPARENT
var ink := Color.BLACK
var is_cut := false
var lift := 0.0


static func make(paper: Color, line: Color, pad := Vector2(14.0, 8.0), raised := 0.0, cut := false) -> CouponStyle:
	var s := CouponStyle.new()
	s.fill = paper
	s.ink = line
	s.lift = raised
	s.is_cut = cut
	s.content_margin_left = pad.x
	s.content_margin_right = pad.x
	s.content_margin_top = pad.y - raised
	s.content_margin_bottom = pad.y + raised
	return s


func _draw(to: RID, rect: Rect2) -> void:
	var r := Rect2(rect.position.round() - Vector2(0.0, lift), rect.size.round())
	if lift > 0.0:
		RenderingServer.canvas_item_add_rect(to, Rect2(r.position + Vector2(3.0, lift + 3.0), r.size), Color(0.10, 0.07, 0.05, 0.30))
	if fill.a > 0.0:
		RenderingServer.canvas_item_add_rect(to, r, fill)
	if is_cut:
		_add_frame(to, r)
	else:
		_add_dashes(to, r)


func _add_frame(to: RID, r: Rect2) -> void:
	RenderingServer.canvas_item_add_rect(to, Rect2(r.position, Vector2(r.size.x, LINE)), ink)
	RenderingServer.canvas_item_add_rect(to, Rect2(r.position + Vector2(0.0, r.size.y - LINE), Vector2(r.size.x, LINE)), ink)
	RenderingServer.canvas_item_add_rect(to, Rect2(r.position, Vector2(LINE, r.size.y)), ink)
	RenderingServer.canvas_item_add_rect(to, Rect2(r.position + Vector2(r.size.x - LINE, 0.0), Vector2(LINE, r.size.y)), ink)


func _add_dashes(to: RID, r: Rect2) -> void:
	var across := maxi(1, roundi((r.size.x + GAP) / (DASH + GAP)))
	var step := (r.size.x - DASH) / maxf(float(across - 1), 1.0)
	for i in across:
		var x := roundf(r.position.x + step * float(i))
		RenderingServer.canvas_item_add_rect(to, Rect2(x, r.position.y, DASH, LINE), ink)
		RenderingServer.canvas_item_add_rect(to, Rect2(x, r.end.y - LINE, DASH, LINE), ink)
	var down := maxi(1, roundi((r.size.y + GAP) / (DASH + GAP)))
	step = (r.size.y - DASH) / maxf(float(down - 1), 1.0)
	for i in down:
		var y := roundf(r.position.y + step * float(i))
		RenderingServer.canvas_item_add_rect(to, Rect2(r.position.x, y, LINE, DASH), ink)
		RenderingServer.canvas_item_add_rect(to, Rect2(r.end.x - LINE, y, LINE, DASH), ink)
