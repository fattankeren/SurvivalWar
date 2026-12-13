@tool
extends Control

## Hand-drawn line icon set for the menus (vector, crisp at any resolution). One stroke weight,
## one 24x24 grid, square caps - so every icon reads as part of the same family.
## Icons: home, hero, backpack, flag, cart, gear, coin, gem, bolt, play, star, star_outline, skull

@export var icon: String = "home":
	set(v):
		icon = v
		queue_redraw()
@export var color: Color = Color("efe6d4"):
	set(v):
		color = v
		queue_redraw()
@export var stroke: float = 2.0  # in grid units (24 = full size)

var _s: float = 1.0
var _o: Vector2 = Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _p(x: float, y: float) -> Vector2:
	return _o + Vector2(x, y) * _s

func _line(pts: Array, closed: bool = false) -> void:
	var arr := PackedVector2Array()
	for q in pts:
		arr.append(_p(q.x, q.y))
	if closed:
		arr.append(arr[0])
	draw_polyline(arr, color, stroke * _s, true)

func _fill(pts: Array, c: Color = color) -> void:
	var arr := PackedVector2Array()
	for q in pts:
		arr.append(_p(q.x, q.y))
	draw_colored_polygon(arr, c)

func _arc(cx: float, cy: float, r: float, a0: float, a1: float) -> void:
	draw_arc(_p(cx, cy), r * _s, a0, a1, 24, color, stroke * _s, true)

func _star_pts(cx: float, cy: float, r_out: float, r_in: float) -> Array:
	var pts := []
	for k in 10:
		var a := -PI / 2.0 + k * PI / 5.0
		var r := r_out if k % 2 == 0 else r_in
		pts.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
	return pts

func _draw() -> void:
	var side := minf(size.x, size.y)
	_s = side / 24.0
	_o = (size - Vector2(side, side)) * 0.5
	var V := func(x, y): return Vector2(x, y)
	match icon:
		"home":
			_line([V.call(3, 12), V.call(12, 4), V.call(21, 12)])
			_line([V.call(6, 10), V.call(6, 20), V.call(18, 20), V.call(18, 10)])
			_line([V.call(10, 20), V.call(10, 14), V.call(14, 14), V.call(14, 20)])
		"hero": # a soldier's shield with a rank chevron
			_line([V.call(12, 3), V.call(20, 6), V.call(20, 12), V.call(12, 21), V.call(4, 12), V.call(4, 6)], true)
			_line([V.call(8, 10), V.call(12, 13), V.call(16, 10)])
			_line([V.call(8, 14), V.call(12, 17), V.call(16, 14)])
		"backpack":
			_line([V.call(6, 9), V.call(18, 9), V.call(19, 21), V.call(5, 21)], true)
			_arc(12, 9, 3, PI, TAU)
			_line([V.call(8, 14), V.call(16, 14), V.call(16, 18), V.call(8, 18)], true)
		"flag":
			_line([V.call(6, 3), V.call(6, 21)])
			_line([V.call(6, 4), V.call(19, 4), V.call(16, 8.5), V.call(19, 13), V.call(6, 13)])
		"cart":
			_line([V.call(2, 4), V.call(5, 4), V.call(8, 15), V.call(19, 15), V.call(21, 7), V.call(6, 7)])
			draw_circle(_p(9, 19.5), 1.8 * _s, color)
			draw_circle(_p(17, 19.5), 1.8 * _s, color)
		"gear":
			_arc(12, 12, 5.5, 0, TAU)
			_arc(12, 12, 2, 0, TAU)
			for k in 8:
				var a := TAU * k / 8.0
				_line([Vector2(12 + cos(a) * 6.5, 12 + sin(a) * 6.5), Vector2(12 + cos(a) * 9.5, 12 + sin(a) * 9.5)])
		"coin":
			_arc(12, 12, 9, 0, TAU)
			_arc(12, 12, 5.5, 0.6, TAU - 0.6) # a "C" for credits stamped in the coin
		"gem":
			_line([V.call(5, 9), V.call(9, 4), V.call(15, 4), V.call(19, 9), V.call(12, 20)], true)
			_line([V.call(5, 9), V.call(19, 9)])
			_line([V.call(9, 4), V.call(12, 9), V.call(15, 4)])
			_line([V.call(12, 9), V.call(12, 20)])
		"bolt":
			_fill([V.call(14, 2), V.call(5, 14), V.call(11, 14), V.call(9, 22), V.call(19, 10), V.call(13, 10)])
		"play":
			_fill([V.call(7, 4), V.call(20, 12), V.call(7, 20)])
		"star":
			_fill(_star_pts(12, 12.5, 10, 4.2))
		"star_outline":
			_line(_star_pts(12, 12.5, 10, 4.2), true)
		"bp": # Battle Point: a service medal with a star
			_arc(12, 13, 8.5, 0, TAU)
			_line([V.call(8, 2), V.call(12, 4.5), V.call(16, 2)])
			_fill(_star_pts(12, 13.5, 5.2, 2.2))
		"check":
			_line([V.call(5, 12.5), V.call(10, 17.5), V.call(19, 7)])
		"close":
			_line([V.call(6, 6), V.call(18, 18)])
			_line([V.call(18, 6), V.call(6, 18)])
		"lock":
			_line([V.call(5, 11), V.call(19, 11), V.call(19, 21), V.call(5, 21)], true)
			_arc(12, 11, 4.5, PI, TAU)
			_line([V.call(7.5, 11), V.call(7.5, 8)])
			_line([V.call(16.5, 11), V.call(16.5, 8)])
			_line([V.call(12, 15), V.call(12, 17.5)])
		"chevron_left":
			_line([V.call(15, 5), V.call(8, 12), V.call(15, 19)])
		"chevron_right":
			_line([V.call(9, 5), V.call(16, 12), V.call(9, 19)])
		"city": # Level 1: broken skyline
			_line([V.call(2, 21), V.call(22, 21)])
			_line([V.call(4, 21), V.call(4, 10), V.call(9, 10), V.call(9, 21)])
			_line([V.call(9, 21), V.call(9, 5), V.call(13, 3), V.call(15, 6), V.call(15, 21)])
			_line([V.call(15, 21), V.call(15, 12), V.call(20, 12), V.call(20, 21)])
			_line([V.call(11, 9), V.call(13, 9)])
			_line([V.call(11, 13), V.call(13, 13)])
		"crane": # Level 2: tower crane
			_line([V.call(7, 21), V.call(7, 4)])
			_line([V.call(3, 21), V.call(11, 21)])
			_line([V.call(2, 6), V.call(22, 6)])
			_line([V.call(7, 4), V.call(3, 6)])
			_line([V.call(7, 4), V.call(18, 6)])
			_line([V.call(17, 6), V.call(17, 12)])
			_line([V.call(15, 12), V.call(19, 12), V.call(19, 15), V.call(15, 15)], true)
		"tree": # Level 3: dead tree in the wild
			_line([V.call(12, 21), V.call(12, 9)])
			_line([V.call(12, 14), V.call(7, 9), V.call(6, 5)])
			_line([V.call(12, 12), V.call(17, 7), V.call(18, 3)])
			_line([V.call(7, 9), V.call(4, 9)])
			_line([V.call(17, 7), V.call(20, 8)])
			_line([V.call(5, 21), V.call(19, 21)])
		"wheel": # Level 4: ferris wheel
			_arc(12, 10, 7.5, 0, TAU)
			for k in 4:
				var a := PI * k / 4.0
				_line([Vector2(12 + cos(a) * 7.5, 10 + sin(a) * 7.5), Vector2(12 - cos(a) * 7.5, 10 - sin(a) * 7.5)])
			_line([V.call(12, 10), V.call(7, 21)])
			_line([V.call(12, 10), V.call(17, 21)])
			_line([V.call(5, 21), V.call(19, 21)])
		"skull":
			_arc(12, 10, 7, PI * 0.85, TAU + PI * 0.15)
			_line([V.call(6, 14), V.call(8, 16), V.call(8, 20), V.call(16, 20), V.call(16, 16), V.call(18, 14)])
			draw_circle(_p(9, 11), 1.7 * _s, color)
			draw_circle(_p(15, 11), 1.7 * _s, color)
			_line([V.call(11, 20), V.call(11, 17)])
			_line([V.call(13, 20), V.call(13, 17)])
