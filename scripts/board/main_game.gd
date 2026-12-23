extends Control
## Matcha - Endless Match-3 playable scene controller.
## Connects BoardModel (logic), TileView (procedural café art), PointsManager (economy),
## and AudioManager (lightweight procedural chimes).

enum State { IDLE, SWAPPING, RESOLVING, SHUFFLING, GAME_OVER }

const BoardModel = preload("res://scripts/board/board_model.gd")
const TileView = preload("res://scripts/board/tile_view.gd")
const CafeBackdrop = preload("res://scripts/ui/cafe_backdrop.gd")

const PANEL_COLOR := Color("FAF7EF")
const BOARD_FRAME_COLOR := Color("DFD7C2")
const BOARD_BORDER_COLOR := Color("BFB49B")
const CELL_LIGHT := Color("FCF9F2")
const CELL_DARK := Color("F1EBDD")
const INK_DARK := Color("2E3A2F")
const INK_MUTED := Color("5D695E")
const ACCENT_GREEN := Color("4C824B")
const ACCENT_AMBER := Color("C4831D")

const TILE_SIZE: float = 64.0
const BOARD_PADDING: float = 12.0
const SWAP_DURATION: float = 0.14
const FLASH_DURATION: float = 0.08
const POP_DURATION: float = 0.15
const FALL_PER_ROW: float = 0.052
const HINT_DELAY: float = 5.0
const MAX_PARTICLES: int = 96

var model := BoardModel.new()
var state: State = State.IDLE
var tile_views: Dictionary = {} # Vector2i -> TileView

var selected_cell := Vector2i(-1, -1)
var hovered_cell := Vector2i(-1, -1)
var drag_start_cell := Vector2i(-1, -1)
var drag_start_pos := Vector2.ZERO
var is_dragging: bool = false

var active_power_up: String = ""
var idle_timer: float = 0.0
var hinted_cells: Array[Vector2i] = []
var preview_cells: Array[Vector2i] = []

# Lightweight pooled VFX (no GPUParticles2D so low-end GPUs stay smooth)
var _particles: Array[Dictionary] = []
var _beams: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _shake_time: float = 0.0
var _shake_strength: float = 0.0
var _board_base_pos := Vector2.ZERO

# UI References
var board_frame: Panel
var board_container: Control
var board_bg: Control
var tile_layer: Control
var fx_layer: Control
var score_label: Label
var points_label: Label
var best_label: Label
var status_label: Label
var cascade_label: Label
var sound_btn: Button
var power_up_buttons: Dictionary = {} # id -> Button
var game_over_overlay: Control
var game_over_score_label: Label


func _ready() -> void:
	_build_ui()
	PointsManager.economy_changed.connect(_on_economy_changed)
	AudioManager.mute_changed.connect(_on_mute_changed)
	_start_new_session()


func _process(delta: float) -> void:
	# Idle hint timer
	if state == State.IDLE and active_power_up.is_empty():
		idle_timer += delta
		if idle_timer >= HINT_DELAY and hinted_cells.is_empty():
			var move: Array[Vector2i] = model.find_first_valid_move()
			if move.size() == 2:
				hinted_cells = move
				for c in hinted_cells:
					if tile_views.has(c):
						tile_views[c].is_hinted = true

	# Selective micro-shake on heavy power-ups only
	if _shake_time > 0.0:
		_shake_time = maxf(0.0, _shake_time - delta)
		if _shake_time <= 0.0:
			board_container.position = _board_base_pos
		else:
			var offset := Vector2(
				randf_range(-_shake_strength, _shake_strength),
				randf_range(-_shake_strength, _shake_strength)
			) * (_shake_time / 0.18)
			board_container.position = _board_base_pos + offset

	# Update lightweight custom-drawn VFX
	var fx_dirty: bool = false
	for i in range(_particles.size() - 1, -1, -1):
		var p: Dictionary = _particles[i]
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["life"]):
			_particles.remove_at(i)
		else:
			var vel: Vector2 = p["vel"]
			vel.y += 280.0 * delta
			p["vel"] = vel
			p["pos"] = Vector2(p["pos"]) + vel * delta
		fx_dirty = true

	for i in range(_beams.size() - 1, -1, -1):
		var b: Dictionary = _beams[i]
		b["age"] = float(b["age"]) + delta
		if float(b["age"]) >= float(b["life"]):
			_beams.remove_at(i)
		fx_dirty = true

	for i in range(_rings.size() - 1, -1, -1):
		var r: Dictionary = _rings[i]
		r["age"] = float(r["age"]) + delta
		if float(r["age"]) >= float(r["life"]):
			_rings.remove_at(i)
		fx_dirty = true

	if fx_dirty:
		fx_layer.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not active_power_up.is_empty():
		_clear_active_power_up()
		AudioManager.play_button()
		_set_status("Power-up cancelled.")


func _build_ui() -> void:
	var backdrop := CafeBackdrop.new()
	add_child(backdrop)

	var root_margin := MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 24)
	root_margin.add_theme_constant_override("margin_right", 24)
	root_margin.add_theme_constant_override("margin_top", 14)
	root_margin.add_theme_constant_override("margin_bottom", 14)
	add_child(root_margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_margin.add_child(vbox)

	# --- TOP HUD ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	top_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(top_bar)

	var home_btn := Button.new()
	home_btn.text = "Home"
	home_btn.custom_minimum_size = Vector2(74, 42)
	home_btn.pressed.connect(_on_home_pressed)
	_style_button(home_btn, PANEL_COLOR, INK_DARK)
	top_bar.add_child(home_btn)

	var title := Label.new()
	title.text = "MATCHA"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", ACCENT_GREEN)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(title)

	score_label = _make_stat_card(top_bar, "SESSION SCORE", "0", INK_DARK)
	points_label = _make_stat_card(top_bar, "POINTS", "0", ACCENT_GREEN)
	best_label = _make_stat_card(top_bar, "BEST SCORE", "0", ACCENT_AMBER)

	sound_btn = Button.new()
	sound_btn.text = "Mute" if AudioManager.is_muted else "Sound"
	sound_btn.custom_minimum_size = Vector2(74, 42)
	sound_btn.pressed.connect(_on_sound_pressed)
	_style_button(sound_btn, PANEL_COLOR, INK_DARK)
	top_bar.add_child(sound_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Restart"
	restart_btn.custom_minimum_size = Vector2(84, 42)
	restart_btn.pressed.connect(_on_restart_pressed)
	_style_button(restart_btn, Color("E5DEC9"), INK_DARK)
	top_bar.add_child(restart_btn)

	# --- STATUS & CASCADE STRIP ---
	var status_row := HBoxContainer.new()
	status_row.alignment = BoxContainer.ALIGNMENT_CENTER
	status_row.add_theme_constant_override("separation", 16)
	vbox.add_child(status_row)

	status_label = Label.new()
	status_label.text = "Swap two adjacent tiles to match 3 or more."
	status_label.add_theme_font_size_override("font_size", 15)
	status_label.add_theme_color_override("font_color", INK_MUTED)
	status_row.add_child(status_label)

	cascade_label = Label.new()
	cascade_label.text = ""
	cascade_label.add_theme_font_size_override("font_size", 17)
	cascade_label.add_theme_color_override("font_color", ACCENT_AMBER)
	status_row.add_child(cascade_label)

	# --- CENTERED BOARD ---
	var board_center := CenterContainer.new()
	board_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(board_center)

	var board_px: float = BoardModel.COLS * TILE_SIZE
	var frame_px: float = board_px + BOARD_PADDING * 2.0

	board_frame = Panel.new()
	board_frame.custom_minimum_size = Vector2(frame_px, frame_px)
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = BOARD_FRAME_COLOR
	frame_style.set_corner_radius_all(18)
	frame_style.border_width_left = 2
	frame_style.border_width_right = 2
	frame_style.border_width_top = 2
	frame_style.border_width_bottom = 5
	frame_style.border_color = BOARD_BORDER_COLOR
	frame_style.shadow_color = Color(0.18, 0.20, 0.14, 0.12)
	frame_style.shadow_size = 12
	frame_style.shadow_offset = Vector2(0, 6)
	board_frame.add_theme_stylebox_override("panel", frame_style)
	board_center.add_child(board_frame)

	_board_base_pos = Vector2(BOARD_PADDING, BOARD_PADDING)
	board_container = Control.new()
	board_container.position = _board_base_pos
	board_container.size = Vector2(board_px, board_px)
	board_container.clip_contents = true
	board_container.mouse_filter = Control.MOUSE_FILTER_STOP
	board_container.gui_input.connect(_on_board_gui_input)
	board_container.mouse_exited.connect(_on_board_mouse_exited)
	board_frame.add_child(board_container)

	board_bg = Control.new()
	board_bg.size = Vector2(board_px, board_px)
	board_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_bg.draw.connect(_draw_board_grid)
	board_container.add_child(board_bg)

	tile_layer = Control.new()
	tile_layer.size = Vector2(board_px, board_px)
	tile_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_container.add_child(tile_layer)

	fx_layer = Control.new()
	fx_layer.size = Vector2(board_px, board_px)
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.draw.connect(_draw_fx_layer)
	board_container.add_child(fx_layer)

	# --- POWER-UP BAR ---
	var power_bar := HBoxContainer.new()
	power_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	power_bar.add_theme_constant_override("separation", 10)
	vbox.add_child(power_bar)

	var order: Array[String] = ["hammer", "row", "col", "bomb", "rainbow", "shuffle"]
	for pid in order:
		var info: Dictionary = BoardModel.POWER_UPS[pid]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(126, 52)
		btn.text = "%s\n%d pts" % [info["name"], int(info["cost"])]
		btn.pressed.connect(_on_power_up_pressed.bind(pid))
		_style_button(btn, PANEL_COLOR, INK_DARK)
		power_bar.add_child(btn)
		power_up_buttons[pid] = btn

	_build_game_over_overlay()


func _make_stat_card(parent: Control, label_text: String, initial_value: String, val_color: Color) -> Label:
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PANEL_COLOR
	st.set_corner_radius_all(12)
	st.border_width_bottom = 2
	st.border_color = BOARD_BORDER_COLOR
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", st)
	parent.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	panel.add_child(box)

	var cap := Label.new()
	cap.text = label_text
	cap.add_theme_font_size_override("font_size", 11)
	cap.add_theme_color_override("font_color", INK_MUTED)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(cap)

	var val := Label.new()
	val.text = initial_value
	val.add_theme_font_size_override("font_size", 20)
	val.add_theme_color_override("font_color", val_color)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(val)
	return val


func _style_button(btn: Button, bg_col: Color, fg_col: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg_col
	normal.set_corner_radius_all(12)
	normal.border_width_bottom = 3
	normal.border_color = bg_col.darkened(0.20)

	var hover := normal.duplicate()
	hover.bg_color = bg_col.lightened(0.06)

	var pressed := normal.duplicate()
	pressed.bg_color = bg_col.darkened(0.08)

	var disabled := normal.duplicate()
	disabled.bg_color = bg_col.darkened(0.04)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", fg_col)
	btn.add_theme_color_override("font_hover_color", fg_col)
	btn.add_theme_color_override("font_pressed_color", fg_col)
	btn.add_theme_color_override("font_disabled_color", INK_MUTED.lightened(0.28))


func _build_game_over_overlay() -> void:
	game_over_overlay = ColorRect.new()
	game_over_overlay.color = Color(0.18, 0.22, 0.18, 0.62)
	game_over_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	game_over_overlay.visible = false
	add_child(game_over_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	game_over_overlay.add_child(center)

	var card := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = PANEL_COLOR
	st.set_corner_radius_all(18)
	st.border_width_bottom = 4
	st.border_color = BOARD_BORDER_COLOR
	st.content_margin_left = 36
	st.content_margin_right = 36
	st.content_margin_top = 28
	st.content_margin_bottom = 28
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(box)

	var heading := Label.new()
	heading.text = "No Playable Moves Left"
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", INK_DARK)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(heading)

	game_over_score_label = Label.new()
	game_over_score_label.text = "Session Score: 0"
	game_over_score_label.add_theme_font_size_override("font_size", 18)
	game_over_score_label.add_theme_color_override("font_color", ACCENT_GREEN)
	game_over_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(game_over_score_label)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	box.add_child(btn_row)

	var home_btn := Button.new()
	home_btn.text = "Home"
	home_btn.custom_minimum_size = Vector2(110, 44)
	home_btn.pressed.connect(_on_home_pressed)
	_style_button(home_btn, Color("E5DEC9"), INK_DARK)
	btn_row.add_child(home_btn)

	var btn := Button.new()
	btn.text = "Start New Session"
	btn.custom_minimum_size = Vector2(180, 44)
	btn.pressed.connect(_start_new_session)
	_style_button(btn, ACCENT_GREEN, Color.WHITE)
	btn_row.add_child(btn)


func _draw_board_grid() -> void:
	for r in range(BoardModel.ROWS):
		for c in range(BoardModel.COLS):
			var rect := Rect2(c * TILE_SIZE + 1.0, r * TILE_SIZE + 1.0, TILE_SIZE - 2.0, TILE_SIZE - 2.0)
			var col: Color = CELL_LIGHT if (r + c) % 2 == 0 else CELL_DARK
			board_bg.draw_rect(rect, col, true)


func _draw_fx_layer() -> void:
	# Sweep beams (Row/Column Sweeper)
	for b in _beams:
		var u: float = clampf(float(b["age"]) / float(b["life"]), 0.0, 1.0)
		var alpha: float = (1.0 - u) * 0.65
		var col: Color = b["color"]
		col.a = alpha
		fx_layer.draw_rect(b["rect"], col, true)

	# Shockwave / impact rings (Bomb, Hammer, Rainbow)
	for r in _rings:
		var u: float = clampf(float(r["age"]) / float(r["life"]), 0.0, 1.0)
		var radius: float = lerpf(float(r["r_start"]), float(r["r_end"]), u)
		var col: Color = r["color"]
		col.a = (1.0 - u) * 0.85
		fx_layer.draw_arc(r["pos"], radius, 0.0, TAU, 32, col, lerpf(5.0, 1.5, u), true)

	# Lightweight burst particles
	for p in _particles:
		var u: float = clampf(float(p["age"]) / float(p["life"]), 0.0, 1.0)
		var col: Color = p["color"]
		col.a = 1.0 - u
		var rad: float = float(p["size"]) * (1.0 - 0.5 * u)
		fx_layer.draw_circle(p["pos"], maxf(1.2, rad), col)


func _start_new_session() -> void:
	_clear_active_power_up()
	_clear_selection()
	_clear_hints()
	_particles.clear()
	_beams.clear()
	_rings.clear()
	_shake_time = 0.0
	board_container.position = _board_base_pos
	idle_timer = 0.0
	game_over_overlay.visible = false
	PointsManager.reset_session()
	_update_hud_labels()

	var ok: bool = model.generate_playable_board()
	_rebuild_all_tile_views()
	cascade_label.text = ""

	if ok:
		state = State.IDLE
		_set_status("Swap two adjacent tiles to match 3 or more.")
	else:
		_trigger_game_over()


func _rebuild_all_tile_views() -> void:
	for child in tile_layer.get_children():
		child.queue_free()
	tile_views.clear()

	for r in range(BoardModel.ROWS):
		for c in range(BoardModel.COLS):
			var t: int = model.grid[r][c]
			if t == BoardModel.EMPTY:
				continue
			var cell := Vector2i(c, r)
			var view := _create_tile_view(t, cell)
			tile_views[cell] = view


func _create_tile_view(tile_type: int, cell: Vector2i) -> TileView:
	var view := TileView.new()
	view.position = _cell_to_pos(cell)
	view.configure(tile_type, cell, TILE_SIZE)
	tile_layer.add_child(view)
	return view


func _cell_to_pos(cell: Vector2i) -> Vector2:
	return Vector2(cell.x * TILE_SIZE, cell.y * TILE_SIZE)


func _cell_center(cell: Vector2i) -> Vector2:
	return _cell_to_pos(cell) + Vector2(TILE_SIZE * 0.5, TILE_SIZE * 0.5)


func _pos_to_cell(local_pos: Vector2) -> Vector2i:
	var c := int(floor(local_pos.x / TILE_SIZE))
	var r := int(floor(local_pos.y / TILE_SIZE))
	return Vector2i(c, r)


func _on_board_gui_input(event: InputEvent) -> void:
	if state != State.IDLE:
		return

	if event is InputEventMouseMotion:
		var cell: Vector2i = _pos_to_cell(event.position)
		_set_hovered_cell(cell)
		if is_dragging and model.in_bounds(drag_start_cell):
			var delta_pos: Vector2 = event.position - drag_start_pos
			if delta_pos.length() >= TILE_SIZE * 0.35:
				is_dragging = false
				var dir := Vector2i.ZERO
				if abs(delta_pos.x) > abs(delta_pos.y):
					dir.x = 1 if delta_pos.x > 0 else -1
				else:
					dir.y = 1 if delta_pos.y > 0 else -1
				var target: Vector2i = drag_start_cell + dir
				if model.is_adjacent(drag_start_cell, target) and active_power_up.is_empty():
					_clear_selection()
					_attempt_swap(drag_start_cell, target)

	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var cell: Vector2i = _pos_to_cell(event.position)
		if event.pressed:
			if not model.in_bounds(cell):
				return
			_reset_idle_hint()

			if not active_power_up.is_empty():
				_execute_targeted_power_up(active_power_up, cell)
				return

			drag_start_cell = cell
			drag_start_pos = event.position
			is_dragging = true

			if selected_cell == Vector2i(-1, -1):
				_select_cell(cell)
				AudioManager.play_select()
			elif selected_cell == cell:
				_clear_selection()
				AudioManager.play_button()
			elif model.is_adjacent(selected_cell, cell):
				var from_cell := selected_cell
				_clear_selection()
				is_dragging = false
				_attempt_swap(from_cell, cell)
			else:
				_select_cell(cell)
				AudioManager.play_select()
		else:
			is_dragging = false


func _on_board_mouse_exited() -> void:
	_set_hovered_cell(Vector2i(-1, -1))
	is_dragging = false


func _set_hovered_cell(cell: Vector2i) -> void:
	if hovered_cell == cell:
		return
	if tile_views.has(hovered_cell):
		tile_views[hovered_cell].is_hovered = false
	hovered_cell = cell
	if model.in_bounds(hovered_cell) and tile_views.has(hovered_cell):
		tile_views[hovered_cell].is_hovered = true
	_refresh_power_up_preview()


func _refresh_power_up_preview() -> void:
	for c in preview_cells:
		if tile_views.has(c):
			tile_views[c].is_targeted_preview = false
	preview_cells.clear()

	if active_power_up.is_empty() or not model.in_bounds(hovered_cell):
		return

	var cells: Array[Vector2i] = model.get_power_up_cells(active_power_up, hovered_cell)
	preview_cells = cells
	for c in preview_cells:
		if tile_views.has(c):
			tile_views[c].is_targeted_preview = true


func _select_cell(cell: Vector2i) -> void:
	_clear_selection()
	if tile_views.has(cell):
		selected_cell = cell
		tile_views[cell].is_selected = true


func _clear_selection() -> void:
	if tile_views.has(selected_cell):
		tile_views[selected_cell].is_selected = false
	selected_cell = Vector2i(-1, -1)


func _reset_idle_hint() -> void:
	idle_timer = 0.0
	_clear_hints()


func _clear_hints() -> void:
	for c in hinted_cells:
		if tile_views.has(c):
			tile_views[c].is_hinted = false
	hinted_cells.clear()


func _attempt_swap(a: Vector2i, b: Vector2i) -> void:
	state = State.SWAPPING
	_reset_idle_hint()
	AudioManager.play_swap()

	model.swap_cells(a, b)
	await _animate_swap(a, b)

	var match_result: Dictionary = model.find_matches()
	if match_result["cells"].is_empty():
		AudioManager.play_invalid()
		model.swap_cells(a, b)
		await _animate_swap(b, a)
		_set_status("No match there - try another swap.")
		state = State.IDLE
		return

	state = State.RESOLVING
	await _resolve_cascades(match_result, 1)


func _animate_swap(a: Vector2i, b: Vector2i) -> void:
	var view_a: TileView = tile_views.get(a)
	var view_b: TileView = tile_views.get(b)
	if view_a == null or view_b == null:
		return

	tile_views[a] = view_b
	tile_views[b] = view_a
	view_a.grid_pos = b
	view_b.grid_pos = a

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(view_a, "position", _cell_to_pos(b), SWAP_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(view_b, "position", _cell_to_pos(a), SWAP_DURATION).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw.finished


func _resolve_cascades(initial_match: Dictionary, start_step: int) -> void:
	var current_match: Dictionary = initial_match
	var step: int = start_step

	while not current_match["cells"].is_empty():
		var cells: Array = current_match["cells"]
		var earned: int = BoardModel.calculate_match_points(current_match, step)
		PointsManager.earn(earned)
		AudioManager.play_match(step)

		if step > 1:
			cascade_label.text = "Cascade x%d!" % step
			_pop_cascade_label()
		else:
			cascade_label.text = ""

		_spawn_floating_points(_average_cell_pos(cells), "+%d" % earned, ACCENT_GREEN if step == 1 else ACCENT_AMBER)
		await _pop_and_clear_cells(cells, true)
		await _apply_gravity_and_animate()

		step += 1
		current_match = model.find_matches()

	await _post_settle_check()


func _pop_cascade_label() -> void:
	cascade_label.pivot_offset = cascade_label.size * 0.5
	cascade_label.scale = Vector2(1.3, 1.3)
	var tw := create_tween()
	tw.tween_property(cascade_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _pop_and_clear_cells(cells: Array, with_flash: bool = true) -> void:
	# Snapshot colours before clearing model so particle bursts match tile colours
	var colors_by_cell: Dictionary = {}
	for cell in cells:
		if tile_views.has(cell):
			var v: TileView = tile_views[cell]
			colors_by_cell[cell] = TileView.PALETTE[v.tile_type % TileView.PALETTE.size()]
			if with_flash:
				v.flash_amount = 0.85

	if with_flash and not cells.is_empty():
		await get_tree().create_timer(FLASH_DURATION).timeout

	model.clear_cells(cells)

	var tw := create_tween()
	tw.set_parallel(true)
	var to_free: Array[TileView] = []
	for cell in cells:
		if tile_views.has(cell):
			var v: TileView = tile_views[cell]
			tile_views.erase(cell)
			to_free.append(v)
			_spawn_pop_particles(_cell_center(cell), colors_by_cell.get(cell, ACCENT_GREEN), 5)
			tw.tween_property(v, "scale", Vector2(0.08, 0.08), POP_DURATION).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
			tw.tween_property(v, "modulate:a", 0.0, POP_DURATION)

	if not to_free.is_empty():
		await tw.finished
		for v in to_free:
			v.queue_free()


func _apply_gravity_and_animate() -> void:
	var moves: Array[Dictionary] = model.apply_gravity_and_refill()
	if moves.is_empty():
		return

	var tw := create_tween()
	tw.set_parallel(true)

	var moved_existing: Array[Dictionary] = []
	var landed_views: Array[TileView] = []

	for m in moves:
		if not m["is_new"]:
			var from_c: Vector2i = m["from"]
			if tile_views.has(from_c):
				moved_existing.append({ "view": tile_views[from_c], "to": m["to"], "from": from_c })
				tile_views.erase(from_c)

	for item in moved_existing:
		var v: TileView = item["view"]
		var to_c: Vector2i = item["to"]
		var from_c: Vector2i = item["from"]
		v.grid_pos = to_c
		tile_views[to_c] = v
		landed_views.append(v)
		var dist: float = maxf(1.0, float(to_c.y - from_c.y))
		tw.tween_property(v, "position", _cell_to_pos(to_c), 0.08 + dist * FALL_PER_ROW).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	for m in moves:
		if m["is_new"]:
			var from_c: Vector2i = m["from"]
			var to_c: Vector2i = m["to"]
			var v := _create_tile_view(int(m["type"]), from_c)
			v.grid_pos = to_c
			tile_views[to_c] = v
			landed_views.append(v)
			var dist: float = maxf(1.0, float(to_c.y - from_c.y))
			tw.tween_property(v, "position", _cell_to_pos(to_c), 0.10 + dist * FALL_PER_ROW).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	await tw.finished

	# Tactile squash-and-stretch landing bounce (Priority 2)
	if not landed_views.is_empty():
		AudioManager.play_land()
		for v in landed_views:
			if is_instance_valid(v):
				v.play_land_squash()
		await get_tree().create_timer(0.08).timeout


func _post_settle_check() -> void:
	if model.find_first_valid_move().size() == 2:
		state = State.IDLE
		_set_status("Swap two adjacent tiles to match 3 or more.")
		_update_power_up_buttons()
		return

	state = State.SHUFFLING
	_set_status("No valid moves - shuffling board...")
	AudioManager.play_shuffle()
	await get_tree().create_timer(0.32).timeout

	if model.try_shuffle_playable(12):
		_rebuild_all_tile_views()
		_reset_idle_hint()
		state = State.IDLE
		_set_status("Board shuffled! Keep matching.")
		_update_power_up_buttons()
	else:
		_trigger_game_over()


func _trigger_game_over() -> void:
	state = State.GAME_OVER
	_clear_active_power_up()
	game_over_score_label.text = "Session Score: %d  |  Best: %d" % [PointsManager.session_score, PointsManager.best_score]
	game_over_overlay.visible = true
	_set_status("Session ended: no playable board could be generated.")
	_update_power_up_buttons()


# --- POWER-UPS ---

func _on_power_up_pressed(pid: String) -> void:
	if state != State.IDLE:
		return
	var info: Dictionary = BoardModel.POWER_UPS[pid]
	var cost: int = int(info["cost"])

	if not PointsManager.can_afford(cost):
		AudioManager.play_invalid()
		_set_status("Need %d points for %s." % [cost, info["name"]])
		return

	AudioManager.play_button()

	if active_power_up == pid:
		_clear_active_power_up()
		_set_status("Swap two adjacent tiles to match 3 or more.")
		return

	_clear_selection()
	_reset_idle_hint()

	if not info["needs_target"]:
		_execute_shuffle_power_up(cost)
		return

	active_power_up = pid
	_set_status("%s armed: %s (Esc to cancel)" % [info["name"], info["hint"]])
	_update_power_up_buttons()
	_refresh_power_up_preview()


func _execute_shuffle_power_up(cost: int) -> void:
	state = State.SHUFFLING
	if model.try_shuffle_playable(12):
		PointsManager.spend(cost)
		AudioManager.play_shuffle()
		_rebuild_all_tile_views()
		_set_status("Board shuffled! (-%d pts)" % cost)
		state = State.IDLE
	else:
		_trigger_game_over()
	_update_power_up_buttons()


func _execute_targeted_power_up(pid: String, target: Vector2i) -> void:
	var info: Dictionary = BoardModel.POWER_UPS[pid]
	var cost: int = int(info["cost"])
	var cells: Array[Vector2i] = model.get_power_up_cells(pid, target)
	if cells.is_empty():
		return
	if not PointsManager.spend(cost):
		_clear_active_power_up()
		return

	_clear_active_power_up()
	state = State.RESOLVING
	AudioManager.play_power_up(pid)
	_trigger_power_up_vfx(pid, target, cells)

	var bonus_pts: int = cells.size() * BoardModel.POWER_UP_POINTS_PER_TILE
	if bonus_pts > 0:
		PointsManager.earn(bonus_pts)
		_spawn_floating_points(_cell_center(target) - Vector2(0, 12), "+%d" % bonus_pts, ACCENT_AMBER)

	await _pop_and_clear_cells(cells, true)
	await _apply_gravity_and_animate()

	var follow_up: Dictionary = model.find_matches()
	if not follow_up["cells"].is_empty():
		await _resolve_cascades(follow_up, 1)
	else:
		await _post_settle_check()


func _trigger_power_up_vfx(pid: String, target: Vector2i, cells: Array[Vector2i]) -> void:
	var board_px: float = BoardModel.COLS * TILE_SIZE
	var center: Vector2 = _cell_center(target)
	match pid:
		"hammer":
			_rings.append({ "pos": center, "r_start": 8.0, "r_end": 46.0, "color": Color("E5A93B"), "age": 0.0, "life": 0.24 })
		"row":
			_beams.append({ "rect": Rect2(0.0, target.y * TILE_SIZE + 8.0, board_px, TILE_SIZE - 16.0), "color": Color("F4C257"), "age": 0.0, "life": 0.28 })
			_trigger_shake(4.0, 0.14)
		"col":
			_beams.append({ "rect": Rect2(target.x * TILE_SIZE + 8.0, 0.0, TILE_SIZE - 16.0, board_px), "color": Color("F4C257"), "age": 0.0, "life": 0.28 })
			_trigger_shake(4.0, 0.14)
		"bomb":
			_rings.append({ "pos": center, "r_start": 16.0, "r_end": TILE_SIZE * 1.9, "color": Color("E88255"), "age": 0.0, "life": 0.30 })
			_trigger_shake(6.0, 0.18)
		"rainbow":
			for c in cells:
				_rings.append({ "pos": _cell_center(c), "r_start": 6.0, "r_end": 36.0, "color": Color("A7D8A2"), "age": 0.0, "life": 0.26 })
			_trigger_shake(5.0, 0.16)
	fx_layer.queue_redraw()


func _trigger_shake(strength: float, duration: float) -> void:
	_shake_strength = strength
	_shake_time = duration


func _spawn_pop_particles(origin: Vector2, color: Color, count: int) -> void:
	for _i in range(count):
		if _particles.size() >= MAX_PARTICLES:
			break
		var ang: float = randf_range(0.0, TAU)
		var spd: float = randf_range(65.0, 175.0)
		_particles.append({
			"pos": origin,
			"vel": Vector2(cos(ang), sin(ang)) * spd + Vector2(0, -45.0),
			"color": color.lightened(randf_range(0.0, 0.28)),
			"size": randf_range(3.5, 6.5),
			"age": 0.0,
			"life": randf_range(0.28, 0.46),
		})


func _clear_active_power_up() -> void:
	active_power_up = ""
	_refresh_power_up_preview()
	_update_power_up_buttons()


func _update_power_up_buttons() -> void:
	for pid in power_up_buttons.keys():
		var btn: Button = power_up_buttons[pid]
		var info: Dictionary = BoardModel.POWER_UPS[pid]
		var cost: int = int(info["cost"])
		var affordable: bool = PointsManager.can_afford(cost)
		btn.disabled = (state != State.IDLE) or (not affordable and active_power_up != pid)
		if active_power_up == pid:
			_style_button(btn, ACCENT_GREEN, Color.WHITE)
		else:
			_style_button(btn, PANEL_COLOR, INK_DARK)


func _on_home_pressed() -> void:
	AudioManager.play_button()
	get_tree().change_scene_to_file("res://scenes/home.tscn")


func _on_sound_pressed() -> void:
	AudioManager.toggle_mute()
	AudioManager.play_button()


func _on_restart_pressed() -> void:
	AudioManager.play_button()
	_start_new_session()


func _on_mute_changed(muted: bool) -> void:
	sound_btn.text = "Mute" if muted else "Sound"


func _on_economy_changed(_s: int, _p: int, _b: int, _ds: int, _dp: int) -> void:
	_update_hud_labels()
	_update_power_up_buttons()


func _update_hud_labels() -> void:
	score_label.text = str(PointsManager.session_score)
	points_label.text = str(PointsManager.spendable_points)
	best_label.text = str(PointsManager.best_score)


func _set_status(msg: String) -> void:
	status_label.text = msg


func _average_cell_pos(cells: Array) -> Vector2:
	if cells.is_empty():
		return Vector2(BOARD_PADDING, BOARD_PADDING)
	var sum := Vector2.ZERO
	for c in cells:
		sum += _cell_center(c)
	return sum / float(cells.size())


func _spawn_floating_points(pos: Vector2, text_val: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", 22)
	lbl.add_theme_color_override("font_color", color)
	lbl.position = pos - Vector2(24, 14)
	lbl.z_index = 10
	fx_layer.add_child(lbl)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y - 38.0, 0.70).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.70).set_delay(0.16)
	tw.chain().tween_callback(lbl.queue_free)
