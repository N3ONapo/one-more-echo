extends Control
## Ahe lifts the folded playbill into the edge of the first-person view.
const Face := preload("res://art/teahouse/ui_font/pixel_chinese.tres")
const Book := preload("res://scenes/campaign/troupe_achievements.gd")
const PAPER := Color("#ecd89c")
const LINING := Color("#c7aa76")
const INK := Color("#393d49")
const CARMINE := Color("#aa4851")
const COVER := Color("#468183")
var stamp: StringName
var elapsed := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= 1.5:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	var zoom := clampf(floorf(size.y/300.0),1,3)
	var lift := smoothstep(0.0,0.30,elapsed) * (1.0 - smoothstep(1.04,1.5,elapsed))
	var at := Vector2(size.x*0.31, size.y - 7 - 53*zoom*lift).round()
	draw_set_transform(at, 0, Vector2.ONE*zoom)
	var fold := roundf(5 + 39*smoothstep(0.14,0.48,elapsed))
	# Bound spine, cloth covers, golden paper, then the thumb holding the bottom edge.
	draw_rect(Rect2(-fold-2,0,fold+49,48),INK)
	draw_rect(Rect2(-fold,1,fold+45,45),COVER)
	draw_rect(Rect2(-fold+2,3,fold-2,39),LINING)
	draw_rect(Rect2(1,2,42,40),PAPER)
	draw_rect(Rect2(-1,2,2,42),Color("#846644"))
	for y in [9,16,23,30]:
		draw_rect(Rect2(-fold+5,y,maxf(0,fold-11),1),Color("#977f60"))
	if elapsed >= 0.40:
		var seal_y := roundf(5 + 3*(1.0-smoothstep(0.4,0.57,elapsed)))
		draw_rect(Rect2(6,seal_y,30,32),CARMINE)
		draw_rect(Rect2(8,seal_y+2,26,28),PAPER)
		var title: String = Book.TITLES.get(stamp,"")
		draw_string(Face,Vector2(9,seal_y+14),title.left(2),HORIZONTAL_ALIGNMENT_LEFT,-1,12,CARMINE)
		draw_string(Face,Vector2(9,seal_y+27),title.right(2),HORIZONTAL_ALIGNMENT_LEFT,-1,12,CARMINE)
	draw_rect(Rect2(-fold+2,34,12,9),Color("#daa575"))
	draw_rect(Rect2(-fold-3,40,16,10),Color("#b77e63"))
	draw_rect(Rect2(-fold-8,47,22,8),COVER)
