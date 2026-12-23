class_name CafeBackdrop
extends Control
## Lightweight matcha-cream layered gradient backdrop with gentle drifting
## steam/leaf wisps. Uses simple _draw() calls for smooth low-end performance.

const TOP_COL := Color("DCE8D3") # soft matcha mist
const MID_COL := Color("F5F0E3") # warm oat milk
const BOT_COL := Color("F5E4E1") # faint sakura blush

var _wisps: Array[Dictionary] = []
var _last_size := Vector2.ZERO


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_init_wisps()


func _init_wisps() -> void:
	_wisps.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for i in range(8):
		_wisps.append({
			"nx": rng.randf_range(0.05, 0.95),
			"ny": rng.randf_range(0.05, 0.95),
			"speed": rng.randf_range(0.010, 0.022),
			"radius": rng.randf_range(10.0, 26.0),
			"phase": rng.randf_range(0.0, TAU),
			"is_leaf": (i % 2 == 0),
		})


func _process(delta: float) -> void:
	for w in _wisps:
		w["ny"] = float(w["ny"]) - float(w["speed"]) * delta
		w["phase"] = float(w["phase"]) + delta * 0.9
		if float(w["ny"]) < -0.08:
			w["ny"] = 1.08
	queue_redraw()


func _draw() -> void:
	var s: Vector2 = size
	if s.x <= 1.0 or s.y <= 1.0:
		return

	# Vertical gradient built from lightweight horizontal bands
	var bands: int = 24
	var band_h: float = s.y / float(bands) + 1.0
	for i in range(bands):
		var t: float = float(i) / float(bands - 1)
		var col: Color
		if t < 0.55:
			col = TOP_COL.lerp(MID_COL, t / 0.55)
		else:
			col = MID_COL.lerp(BOT_COL, (t - 0.55) / 0.45)
		draw_rect(Rect2(0.0, float(i) * (s.y / float(bands)), s.x, band_h), col, true)

	# Soft decorative corner circles (static tea-mat warmth)
	draw_circle(Vector2(s.x * 0.08, s.y * 0.14), minf(s.x, s.y) * 0.22, Color(0.55, 0.72, 0.50, 0.09))
	draw_circle(Vector2(s.x * 0.92, s.y * 0.86), minf(s.x, s.y) * 0.26, Color(0.86, 0.62, 0.66, 0.09))

	# Gentle drifting steam puffs and tea leaves
	for w in _wisps:
		var px: float = (float(w["nx"]) + sin(float(w["phase"])) * 0.018) * s.x
		var py: float = float(w["ny"]) * s.y
		var rad: float = float(w["radius"])
		var pos := Vector2(px, py)
		if bool(w["is_leaf"]):
			var ang: float = sin(float(w["phase"]) * 0.7) * 0.35
			var fwd := Vector2(cos(ang), sin(ang)) * rad
			var side := Vector2(-sin(ang), cos(ang)) * (rad * 0.48)
			var pts := PackedVector2Array([pos - fwd, pos + side, pos + fwd, pos - side])
			draw_colored_polygon(pts, Color(0.42, 0.64, 0.38, 0.12))
		else:
			draw_circle(pos, rad, Color(1.0, 1.0, 0.98, 0.22))
