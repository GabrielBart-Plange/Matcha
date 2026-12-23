class_name TileView
extends Control
## Lightweight procedural café-treat tile artwork.
## Uses distinct silhouettes + cosy matcha-café colours for high readability and
## strong performance on low-end devices (no heavy shaders or large textures).

const PALETTE: Array[Color] = [
	Color("5E9E59"), # 0: Matcha Latte Leaf (jade green)
	Color("E6AC37"), # 1: Yuzu Tart (golden amber)
	Color("DE6E88"), # 2: Sakura Blossom (rose pink)
	Color("5C86C9"), # 3: Blueberry Mochi (periwinkle blue)
	Color("936EC2"), # 4: Ube Macaron (soft violet)
	Color("E88255"), # 5: Peach Star Cookie (warm coral)
]

const RIM_PALETTE: Array[Color] = [
	Color("3D6E39"),
	Color("B37D19"),
	Color("A6425B"),
	Color("3B5B91"),
	Color("64438F"),
	Color("B3532B"),
]

const HIGHLIGHT_PALETTE: Array[Color] = [
	Color("A7D8A2"),
	Color("FAE08F"),
	Color("F7BCC9"),
	Color("A8C4F0"),
	Color("CDB5EB"),
	Color("FAC2A7"),
]

var tile_type: int = 0
var grid_pos: Vector2i = Vector2i.ZERO
var is_selected: bool = false:
	set(v):
		if is_selected != v:
			is_selected = v
			queue_redraw()
var is_hinted: bool = false:
	set(v):
		if is_hinted != v:
			is_hinted = v
			queue_redraw()
var is_hovered: bool = false:
	set(v):
		if is_hovered != v:
			is_hovered = v
			queue_redraw()
var is_targeted_preview: bool = false:
	set(v):
		if is_targeted_preview != v:
			is_targeted_preview = v
			queue_redraw()
var flash_amount: float = 0.0:
	set(v):
		flash_amount = v
		queue_redraw()

var _pulse_time: float = 0.0
var _land_tween: Tween = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = size * 0.5


func configure(new_type: int, new_grid_pos: Vector2i, tile_size: float) -> void:
	tile_type = new_type
	grid_pos = new_grid_pos
	size = Vector2(tile_size, tile_size)
	pivot_offset = size * 0.5
	queue_redraw()


func play_land_squash() -> void:
	if _land_tween != null and _land_tween.is_valid():
		_land_tween.kill()
	scale = Vector2(1.15, 0.84)
	_land_tween = create_tween()
	_land_tween.tween_property(self, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _process(delta: float) -> void:
	if is_selected or is_hinted or is_targeted_preview:
		_pulse_time += delta * (6.0 if is_targeted_preview else 4.8)
		var amp: float = 0.065 if is_selected else (0.045 if is_hinted else 0.0)
		if amp > 0.0:
			var s: float = 1.0 + amp * sin(_pulse_time)
			scale = Vector2(s, s)
		queue_redraw()


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.36
	var idx: int = tile_type % PALETTE.size()
	var fill: Color = PALETTE[idx]
	var rim: Color = RIM_PALETTE[idx]
	var hi: Color = HIGHLIGHT_PALETTE[idx]

	# Power-up targeting preview overlay (Priority 3)
	if is_targeted_preview:
		var pa: float = 0.22 + 0.14 * (0.5 + 0.5 * sin(_pulse_time))
		var box := Rect2(Vector2(3, 3), size - Vector2(6, 6))
		draw_rect(box, Color(1.0, 0.84, 0.32, pa), true)
		draw_rect(box, Color("D97E1A"), false, 2.2)

	# Selection / hint / hover feedback
	if is_selected:
		draw_circle(c, r * 1.24, Color(0.26, 0.48, 0.26, 0.24))
		draw_arc(c, r * 1.18, 0.0, TAU, 32, Color("2E3A2F"), 2.4, true)
	elif is_hinted:
		var a: float = 0.30 + 0.28 * (0.5 + 0.5 * sin(_pulse_time))
		draw_arc(c, r * 1.18, 0.0, TAU, 28, Color(0.94, 0.74, 0.18, a), 3.0, true)
	elif is_hovered and not is_targeted_preview:
		draw_circle(c, r * 1.14, Color(0.20, 0.28, 0.20, 0.08))

	# Soft ceramic ground shadow
	draw_circle(c + Vector2(0, 3.5), r * 0.88, Color(0.18, 0.16, 0.12, 0.14))

	match idx:
		0: # Matcha Leaf Gem (pointed diamond leaf + central vein + cream dewdrop)
			var pts := PackedVector2Array([
				c + Vector2(0, -r * 1.06),
				c + Vector2(r * 0.88, -r * 0.10),
				c + Vector2(r * 0.62, r * 0.68),
				c + Vector2(0, r * 1.04),
				c + Vector2(-r * 0.62, r * 0.68),
				c + Vector2(-r * 0.88, -r * 0.10),
			])
			draw_colored_polygon(pts, fill)
			draw_polyline(pts + PackedVector2Array([pts[0]]), rim, 2.4, true)
			draw_line(c + Vector2(0, -r * 0.62), c + Vector2(0, r * 0.64), hi, 2.2, true)
			draw_line(c + Vector2(0, -r * 0.05), c + Vector2(r * 0.38, -r * 0.32), hi, 1.8, true)
			draw_line(c + Vector2(0, 0.18 * r), c + Vector2(-r * 0.34, -r * 0.08), hi, 1.8, true)
			draw_circle(c + Vector2(-r * 0.22, -r * 0.44), r * 0.14, Color(1, 1, 1, 0.55))

		1: # Yuzu Citrus Slice (bright round tart with radial segments)
			draw_circle(c, r * 0.98, rim)
			draw_circle(c, r * 0.88, fill)
			draw_circle(c, r * 0.72, hi)
			draw_circle(c, r * 0.62, fill.lightened(0.08))
			for i in range(6):
				var ang: float = deg_to_rad(i * 60.0 + 15.0)
				draw_line(c, c + Vector2(cos(ang), sin(ang)) * r * 0.64, hi, 1.8, true)
			draw_circle(c, r * 0.14, hi)
			draw_circle(c + Vector2(-r * 0.28, -r * 0.32), r * 0.13, Color(1, 1, 1, 0.6))

		2: # Sakura Blossom (5 soft rounded petals + warm golden centre)
			for i in range(5):
				var ang: float = deg_to_rad(i * 72.0 - 90.0)
				var pc: Vector2 = c + Vector2(cos(ang), sin(ang)) * r * 0.46
				draw_circle(pc, r * 0.47, rim)
			for i in range(5):
				var ang: float = deg_to_rad(i * 72.0 - 90.0)
				var pc: Vector2 = c + Vector2(cos(ang), sin(ang)) * r * 0.46
				draw_circle(pc, r * 0.40, fill)
				draw_circle(pc + Vector2(-r * 0.08, -r * 0.10), r * 0.14, hi)
			draw_circle(c, r * 0.26, Color("F6CE5B"))
			draw_circle(c, r * 0.15, Color("FFF4CC"))

		3: # Blueberry Mochi (plump rounded triangle dome with powdered sheen + tiny leaf)
			var pts := PackedVector2Array([
				c + Vector2(0, -r * 0.96),
				c + Vector2(r * 0.96, r * 0.66),
				c + Vector2(r * 0.62, r * 0.92),
				c + Vector2(-r * 0.62, r * 0.92),
				c + Vector2(-r * 0.96, r * 0.66),
			])
			draw_colored_polygon(pts, fill)
			draw_polyline(pts + PackedVector2Array([pts[0]]), rim, 2.4, true)
			draw_circle(c + Vector2(0, r * 0.22), r * 0.46, hi * Color(1, 1, 1, 0.45))
			draw_circle(c + Vector2(-r * 0.22, -r * 0.10), r * 0.18, Color(1, 1, 1, 0.52))
			draw_circle(c + Vector2(0, -r * 0.84), r * 0.16, Color("6B9E62"))

		4: # Ube Macaron (layered soft square biscuit with cream filling stripe)
			var outer := Rect2(c - Vector2(r * 0.88, r * 0.82), Vector2(r * 1.76, r * 1.64))
			draw_rect(outer, rim, true)
			var top_shell := Rect2(c - Vector2(r * 0.78, r * 0.72), Vector2(r * 1.56, r * 0.64))
			var filling := Rect2(c - Vector2(r * 0.80, r * 0.10), Vector2(r * 1.60, r * 0.24))
			var bot_shell := Rect2(c - Vector2(r * 0.78, -r * 0.14), Vector2(r * 1.56, r * 0.58))
			draw_rect(top_shell, fill, true)
			draw_rect(filling, Color("F9F3E6"), true)
			draw_rect(bot_shell, fill.darkened(0.08), true)
			draw_line(c + Vector2(-r * 0.52, -r * 0.46), c + Vector2(r * 0.30, -r * 0.46), hi, 2.4, true)
			draw_circle(c + Vector2(r * 0.48, -r * 0.46), r * 0.08, Color(1, 1, 1, 0.6))

		5: # Peach Star Cookie (plump 5-point biscuit with warm icing core)
			var pts := PackedVector2Array()
			for i in range(10):
				var ang: float = deg_to_rad(i * 36.0 - 90.0)
				var rad: float = r * (1.06 if i % 2 == 0 else 0.58)
				pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
			draw_colored_polygon(pts, fill)
			draw_polyline(pts + PackedVector2Array([pts[0]]), rim, 2.2, true)
			draw_circle(c, r * 0.34, hi)
			draw_circle(c + Vector2(-r * 0.10, -r * 0.10), r * 0.14, Color(1, 1, 1, 0.62))

	# Brief white-gold flash right before popping (Priority 2)
	if flash_amount > 0.01:
		draw_circle(c, r * 1.05, Color(1.0, 0.97, 0.86, clampf(flash_amount, 0.0, 0.9)))
