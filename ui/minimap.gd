extends Control

var position_metres := Vector3.ZERO
var heading := 0.0

func _draw() -> void:
	draw_style_box(get_theme_stylebox("panel", "Panel"), Rect2(Vector2.ZERO, size))
	var bounds := Rect2(Vector2(10, 23), size - Vector2(20, 33))
	draw_string(ThemeDB.fallback_font, Vector2(11, 17), "DISTRICT  /  N ↑", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#e9e2d0"))
	for i in range(5):
		var fraction := (i + .5) / 5
		var x := bounds.position.x + bounds.size.x * fraction
		var y := bounds.position.y + bounds.size.y * fraction
		draw_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y), Color("#67736f"), 2.5)
		draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), Color("#67736f"), 2.5)
	var location := bounds.position + (Vector2(position_metres.x, position_metres.z) / 500 + Vector2(.5,.5)) * bounds.size
	var nose := Vector2(-sin(heading), -cos(heading))
	draw_circle(location, 8, Color("#111a1b"))
	draw_colored_polygon(PackedVector2Array([location + nose * 8,
		location - nose * 5 + nose.orthogonal() * 5, location - nose * 5 - nose.orthogonal() * 5]), Color("#f2b66d"))
