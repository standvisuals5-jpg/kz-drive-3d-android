extends Control
class_name UIIcon

# Crisp resolution-independent vector icons (never breaks into emoji squares on Android!).
@export var icon_name: String = "phone"
@export var icon_color: Color = Color.WHITE

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var s: Vector2 = size
	var c: Vector2 = s * 0.5
	var r: float = min(s.x, s.y) * 0.36
	var col: Color = icon_color
	var lw: float = max(1.8, r * 0.19)

	match icon_name:
		"phone":
			var rect := Rect2(c.x - r * 0.58, c.y - r * 0.92, r * 1.16, r * 1.84)
			draw_rect(rect, col, false, lw)
			draw_line(Vector2(c.x - r * 0.22, c.y - r * 0.65), Vector2(c.x + r * 0.22, c.y - r * 0.65), col, lw * 0.85)
			draw_circle(Vector2(c.x, c.y + r * 0.62), lw * 0.72, col)
		"bag":
			var body := Rect2(c.x - r * 0.76, c.y - r * 0.42, r * 1.52, r * 1.24)
			draw_rect(body, col, false, lw)
			draw_arc(Vector2(c.x, c.y - r * 0.42), r * 0.42, PI, TAU, 16, col, lw)
			draw_line(Vector2(c.x - r * 0.72, c.y + r * 0.08), Vector2(c.x + r * 0.72, c.y + r * 0.08), col, lw * 0.85)
			draw_rect(Rect2(c.x - r * 0.18, c.y - r * 0.08, r * 0.36, r * 0.30), col, true)
		"pause":
			draw_rect(Rect2(c.x - r * 0.52, c.y - r * 0.68, r * 0.34, r * 1.36), col, true)
			draw_rect(Rect2(c.x + r * 0.18, c.y - r * 0.68, r * 0.34, r * 1.36), col, true)
		"gps":
			draw_circle(Vector2(c.x, c.y - r * 0.22), r * 0.56, col)
			draw_circle(Vector2(c.x, c.y - r * 0.22), r * 0.22, Color(0.06, 0.10, 0.18))
			draw_colored_polygon(PackedVector2Array([
				Vector2(c.x - r * 0.42, c.y + r * 0.08),
				Vector2(c.x + r * 0.42, c.y + r * 0.08),
				Vector2(c.x, c.y + r * 0.90)
			]), col)
		"camera":
			draw_rect(Rect2(c.x - r * 0.84, c.y - r * 0.48, r * 1.68, r * 1.12), col, false, lw)
			draw_rect(Rect2(c.x - r * 0.30, c.y - r * 0.76, r * 0.60, r * 0.28), col, true)
			draw_circle(Vector2(c.x, c.y + r * 0.08), r * 0.34, col)
		"code":
			draw_polyline(PackedVector2Array([Vector2(c.x - r * 0.36, c.y - r * 0.46), Vector2(c.x - r * 0.82, c.y), Vector2(c.x - r * 0.36, c.y + r * 0.46)]), col, lw)
			draw_polyline(PackedVector2Array([Vector2(c.x + r * 0.36, c.y - r * 0.46), Vector2(c.x + r * 0.82, c.y), Vector2(c.x + r * 0.36, c.y + r * 0.46)]), col, lw)
			draw_line(Vector2(c.x + r * 0.16, c.y - r * 0.62), Vector2(c.x - r * 0.16, c.y + r * 0.62), col, lw)
		"sms":
			draw_rect(Rect2(c.x - r * 0.82, c.y - r * 0.58, r * 1.64, r * 1.06), col, false, lw)
			draw_colored_polygon(PackedVector2Array([
				Vector2(c.x - r * 0.38, c.y + r * 0.48),
				Vector2(c.x - r * 0.08, c.y + r * 0.48),
				Vector2(c.x - r * 0.48, c.y + r * 0.88)
			]), col)
			draw_line(Vector2(c.x - r * 0.46, c.y - r * 0.18), Vector2(c.x + r * 0.46, c.y - r * 0.18), col, lw * 0.8)
			draw_line(Vector2(c.x - r * 0.46, c.y + r * 0.14), Vector2(c.x + r * 0.22, c.y + r * 0.14), col, lw * 0.8)
		"bank":
			draw_colored_polygon(PackedVector2Array([
				Vector2(c.x, c.y - r * 0.82),
				Vector2(c.x - r * 0.88, c.y - r * 0.24),
				Vector2(c.x + r * 0.88, c.y - r * 0.24)
			]), col)
			for bx in [-0.52, 0.0, 0.52]:
				draw_rect(Rect2(c.x + r * bx - r * 0.12, c.y - r * 0.14, r * 0.24, r * 0.72), col, true)
			draw_rect(Rect2(c.x - r * 0.86, c.y + r * 0.58, r * 1.72, r * 0.22), col, true)
		"car":
			draw_rect(Rect2(c.x - r * 0.86, c.y - r * 0.12, r * 1.72, r * 0.58), col, true)
			draw_colored_polygon(PackedVector2Array([
				Vector2(c.x - r * 0.62, c.y - r * 0.12),
				Vector2(c.x - r * 0.36, c.y - r * 0.66),
				Vector2(c.x + r * 0.36, c.y - r * 0.66),
				Vector2(c.x + r * 0.62, c.y - r * 0.12)
			]), col)
			draw_circle(Vector2(c.x - r * 0.50, c.y + r * 0.50), r * 0.26, Color(0.06, 0.10, 0.18))
			draw_circle(Vector2(c.x + r * 0.50, c.y + r * 0.50), r * 0.26, Color(0.06, 0.10, 0.18))
			draw_circle(Vector2(c.x - r * 0.50, c.y + r * 0.50), r * 0.14, col)
			draw_circle(Vector2(c.x + r * 0.50, c.y + r * 0.50), r * 0.14, col)
		"save":
			draw_rect(Rect2(c.x - r * 0.72, c.y - r * 0.72, r * 1.44, r * 1.44), col, false, lw)
			draw_rect(Rect2(c.x - r * 0.42, c.y - r * 0.72, r * 0.84, r * 0.52), col, true)
			draw_rect(Rect2(c.x - r * 0.44, c.y + r * 0.14, r * 0.88, r * 0.56), col, false, lw * 0.85)
		"bolt":
			draw_colored_polygon(PackedVector2Array([
				Vector2(c.x + r * 0.16, c.y - r * 0.86),
				Vector2(c.x - r * 0.56, c.y + r * 0.08),
				Vector2(c.x + r * 0.02, c.y + r * 0.08),
				Vector2(c.x - r * 0.22, c.y + r * 0.88),
				Vector2(c.x + r * 0.58, c.y - r * 0.12),
				Vector2(c.x - r * 0.02, c.y - r * 0.12),
			]), col)
		"wrench":
			draw_line(Vector2(c.x - r * 0.58, c.y + r * 0.58), Vector2(c.x + r * 0.42, c.y - r * 0.42), col, lw * 1.4)
			draw_circle(Vector2(c.x + r * 0.46, c.y - r * 0.46), r * 0.34, col)
			draw_circle(Vector2(c.x + r * 0.58, c.y - r * 0.58), r * 0.18, Color(0.06, 0.10, 0.18))
		"food":
			draw_circle(c, r * 0.68, col)
			draw_circle(c, r * 0.42, Color(0.08, 0.12, 0.20))
			draw_circle(c, r * 0.22, col)
		"card":
			draw_rect(Rect2(c.x - r * 0.86, c.y - r * 0.54, r * 1.72, r * 1.08), col, false, lw)
			draw_rect(Rect2(c.x - r * 0.86, c.y - r * 0.24, r * 1.72, r * 0.26), col, true)
		"map":
			var pts := PackedVector2Array([
				Vector2(c.x - r * 0.80, c.y - r * 0.52),
				Vector2(c.x - r * 0.26, c.y - r * 0.72),
				Vector2(c.x + r * 0.26, c.y - r * 0.48),
				Vector2(c.x + r * 0.80, c.y - r * 0.70),
				Vector2(c.x + r * 0.80, c.y + r * 0.52),
				Vector2(c.x + r * 0.26, c.y + r * 0.72),
				Vector2(c.x - r * 0.26, c.y + r * 0.48),
				Vector2(c.x - r * 0.80, c.y + r * 0.70),
			])
			draw_polyline(pts, col, lw)
			draw_line(pts[0], pts[7], col, lw)
			draw_line(pts[1], pts[6], col, lw * 0.8)
			draw_line(pts[2], pts[5], col, lw * 0.8)
		"key":
			draw_circle(Vector2(c.x - r * 0.42, c.y), r * 0.36, col)
			draw_circle(Vector2(c.x - r * 0.42, c.y), r * 0.16, Color(0.06, 0.10, 0.18))
			draw_line(Vector2(c.x - r * 0.08, c.y), Vector2(c.x + r * 0.82, c.y), col, lw)
			draw_line(Vector2(c.x + r * 0.46, c.y), Vector2(c.x + r * 0.46, c.y + r * 0.32), col, lw)
			draw_line(Vector2(c.x + r * 0.74, c.y), Vector2(c.x + r * 0.74, c.y + r * 0.26), col, lw)
		_:
			draw_circle(c, r * 0.65, col)

static func make(name_str: String, col: Color = Color.WHITE, sz: Vector2 = Vector2(26, 26)) -> Control:
	var ic := UIIcon.new()
	ic.icon_name = name_str
	ic.icon_color = col
	ic.custom_minimum_size = sz
	ic.size = sz
	return ic
