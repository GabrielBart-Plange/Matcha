extends Control
## Cozy, fast-loading Home Screen for Matcha with Settings (Sound + Reset Progress)
## and an Android Install QR Code panel.

const CafeBackdrop = preload("res://scripts/ui/cafe_backdrop.gd")

const CARD_BG := Color("FAF7EF")
const CARD_BORDER := Color("DCD4C0")
const INK_DARK := Color("2E3A2F")
const INK_MUTED := Color("627063")
const ACCENT_GREEN := Color("4C824B")
const ACCENT_AMBER := Color("C4831D")
const ACCENT_RED := Color("B84A4A")

const QR_IMAGE_PATH := "res://assets/qr/android_qr.png"
const QR_URL_PATH := "res://assets/qr/install_url.txt"

var _best_lbl: Label
var _settings_overlay: Control
var _settings_sound_btn: Button
var _reset_btn: Button
var _reset_confirm_box: Control
var _reset_feedback_lbl: Label
var _qr_overlay: Control


func _ready() -> void:
	_build_ui()
	AudioManager.mute_changed.connect(_on_mute_changed)
	PointsManager.economy_changed.connect(_on_economy_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if _qr_overlay != null and _qr_overlay.visible:
			_close_qr_overlay()
		elif _settings_overlay != null and _settings_overlay.visible:
			_close_settings_overlay()


func _build_ui() -> void:
	var backdrop := CafeBackdrop.new()
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 0)
	var st := StyleBoxFlat.new()
	st.bg_color = CARD_BG
	st.set_corner_radius_all(22)
	st.border_width_left = 2
	st.border_width_right = 2
	st.border_width_top = 2
	st.border_width_bottom = 4
	st.border_color = CARD_BORDER
	st.shadow_color = Color(0.18, 0.22, 0.16, 0.10)
	st.shadow_size = 16
	st.shadow_offset = Vector2(0, 8)
	st.content_margin_left = 40
	st.content_margin_right = 40
	st.content_margin_top = 36
	st.content_margin_bottom = 34
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	# Miniature hand-drawn Matcha Latte Cup emblem
	var emblem := Control.new()
	emblem.custom_minimum_size = Vector2(120, 96)
	emblem.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	emblem.draw.connect(_draw_latte_emblem.bind(emblem))
	vbox.add_child(emblem)

	var title := Label.new()
	title.text = "MATCHA"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", ACCENT_GREEN)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Endless Match-3 Café"
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", INK_MUTED)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(subtitle)

	# Personal Best badge
	var best_pill := PanelContainer.new()
	best_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var pill_st := StyleBoxFlat.new()
	pill_st.bg_color = Color("EFE9D8")
	pill_st.set_corner_radius_all(12)
	pill_st.content_margin_left = 18
	pill_st.content_margin_right = 18
	pill_st.content_margin_top = 6
	pill_st.content_margin_bottom = 6
	best_pill.add_theme_stylebox_override("panel", pill_st)
	vbox.add_child(best_pill)

	_best_lbl = Label.new()
	_best_lbl.text = "Best Score: %d" % PointsManager.best_score
	_best_lbl.add_theme_font_size_override("font_size", 16)
	_best_lbl.add_theme_color_override("font_color", ACCENT_AMBER)
	best_pill.add_child(_best_lbl)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(spacer)

	# Play button
	var play_btn := Button.new()
	play_btn.text = "Play"
	play_btn.custom_minimum_size = Vector2(220, 52)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play_btn.add_theme_font_size_override("font_size", 22)
	play_btn.pressed.connect(_on_play_pressed)
	_style_button(play_btn, ACCENT_GREEN, Color.WHITE)
	vbox.add_child(play_btn)

	# Secondary actions row: Settings + Android QR
	var secondary_row := HBoxContainer.new()
	secondary_row.alignment = BoxContainer.ALIGNMENT_CENTER
	secondary_row.add_theme_constant_override("separation", 10)
	vbox.add_child(secondary_row)

	var settings_btn := Button.new()
	settings_btn.text = "Settings"
	settings_btn.custom_minimum_size = Vector2(118, 38)
	settings_btn.add_theme_font_size_override("font_size", 14)
	settings_btn.pressed.connect(_open_settings_overlay)
	_style_button(settings_btn, Color("EAE4D4"), INK_DARK)
	secondary_row.add_child(settings_btn)

	var qr_btn := Button.new()
	qr_btn.text = "Android QR"
	qr_btn.custom_minimum_size = Vector2(118, 38)
	qr_btn.add_theme_font_size_override("font_size", 14)
	qr_btn.pressed.connect(_open_qr_overlay)
	_style_button(qr_btn, Color("EAE4D4"), INK_DARK)
	secondary_row.add_child(qr_btn)

	_build_settings_overlay()
	_build_qr_overlay()


func _build_settings_overlay() -> void:
	_settings_overlay = ColorRect.new()
	_settings_overlay.color = Color(0.16, 0.20, 0.16, 0.58)
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.visible = false
	add_child(_settings_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	var st := _make_modal_style()
	card.add_theme_stylebox_override("panel", st)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	var heading := Label.new()
	heading.text = "Settings"
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", INK_DARK)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(heading)

	_settings_sound_btn = Button.new()
	_settings_sound_btn.text = _sound_label()
	_settings_sound_btn.custom_minimum_size = Vector2(220, 42)
	_settings_sound_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_settings_sound_btn.pressed.connect(_on_sound_pressed)
	_style_button(_settings_sound_btn, Color("EAE4D4"), INK_DARK)
	vbox.add_child(_settings_sound_btn)

	# Reset Progress tucked neatly inside Settings with confirmation
	_reset_btn = Button.new()
	_reset_btn.text = "Reset Progress"
	_reset_btn.custom_minimum_size = Vector2(220, 40)
	_reset_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reset_btn.pressed.connect(_on_reset_requested)
	_style_button(_reset_btn, Color("F2DFDC"), ACCENT_RED)
	vbox.add_child(_reset_btn)

	_reset_confirm_box = VBoxContainer.new()
	_reset_confirm_box.add_theme_constant_override("separation", 8)
	_reset_confirm_box.visible = false
	vbox.add_child(_reset_confirm_box)

	var warn := Label.new()
	warn.text = "Clear your Best Score and saved points?"
	warn.add_theme_font_size_override("font_size", 13)
	warn.add_theme_color_override("font_color", ACCENT_RED)
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reset_confirm_box.add_child(warn)

	var confirm_row := HBoxContainer.new()
	confirm_row.alignment = BoxContainer.ALIGNMENT_CENTER
	confirm_row.add_theme_constant_override("separation", 10)
	_reset_confirm_box.add_child(confirm_row)

	var confirm_btn := Button.new()
	confirm_btn.text = "Yes, Reset"
	confirm_btn.custom_minimum_size = Vector2(106, 36)
	confirm_btn.pressed.connect(_on_reset_confirmed)
	_style_button(confirm_btn, ACCENT_RED, Color.WHITE)
	confirm_row.add_child(confirm_btn)

	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel"
	cancel_btn.custom_minimum_size = Vector2(106, 36)
	cancel_btn.pressed.connect(_on_reset_cancelled)
	_style_button(cancel_btn, Color("EAE4D4"), INK_DARK)
	confirm_row.add_child(cancel_btn)

	_reset_feedback_lbl = Label.new()
	_reset_feedback_lbl.text = ""
	_reset_feedback_lbl.add_theme_font_size_override("font_size", 13)
	_reset_feedback_lbl.add_theme_color_override("font_color", ACCENT_GREEN)
	_reset_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_reset_feedback_lbl)

	var close_btn := Button.new()
	close_btn.text = "Done"
	close_btn.custom_minimum_size = Vector2(140, 40)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(_close_settings_overlay)
	_style_button(close_btn, ACCENT_GREEN, Color.WHITE)
	vbox.add_child(close_btn)


func _build_qr_overlay() -> void:
	_qr_overlay = ColorRect.new()
	_qr_overlay.color = Color(0.16, 0.20, 0.16, 0.58)
	_qr_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_qr_overlay.visible = false
	add_child(_qr_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_qr_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	card.add_theme_stylebox_override("panel", _make_modal_style())
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	var heading := Label.new()
	heading.text = "Install on Android"
	heading.add_theme_font_size_override("font_size", 22)
	heading.add_theme_color_override("font_color", INK_DARK)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(heading)

	var qr_tex: Texture2D = _load_qr_texture()
	if qr_tex != null:
		var tex_rect := TextureRect.new()
		tex_rect.texture = qr_tex
		tex_rect.custom_minimum_size = Vector2(210, 210)
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		vbox.add_child(tex_rect)

		var url_text: String = _read_install_url()
		var caption := Label.new()
		caption.text = "Scan to download Matcha.apk" if url_text.is_empty() else "Scan to install:\n%s" % url_text
		caption.add_theme_font_size_override("font_size", 13)
		caption.add_theme_color_override("font_color", INK_MUTED)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(caption)
	else:
		var placeholder := PanelContainer.new()
		placeholder.custom_minimum_size = Vector2(210, 170)
		placeholder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var ph_st := StyleBoxFlat.new()
		ph_st.bg_color = Color("EFE9D8")
		ph_st.set_corner_radius_all(12)
		ph_st.border_width_left = 2
		ph_st.border_width_right = 2
		ph_st.border_width_top = 2
		ph_st.border_width_bottom = 2
		ph_st.border_color = CARD_BORDER
		ph_st.content_margin_left = 14
		ph_st.content_margin_right = 14
		placeholder.add_theme_stylebox_override("panel", ph_st)
		vbox.add_child(placeholder)

		var ph_lbl := Label.new()
		ph_lbl.text = "QR code not generated yet.\n\nHost Matcha.apk and save its QR as:\nassets/qr/android_qr.png"
		ph_lbl.add_theme_font_size_override("font_size", 13)
		ph_lbl.add_theme_color_override("font_color", INK_MUTED)
		ph_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ph_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ph_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		placeholder.add_child(ph_lbl)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(140, 40)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(_close_qr_overlay)
	_style_button(close_btn, ACCENT_GREEN, Color.WHITE)
	vbox.add_child(close_btn)


func _load_qr_texture() -> Texture2D:
	if ResourceLoader.exists(QR_IMAGE_PATH):
		var res: Resource = load(QR_IMAGE_PATH)
		if res is Texture2D:
			return res
	var abs_path: String = ProjectSettings.globalize_path(QR_IMAGE_PATH)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func _read_install_url() -> String:
	if FileAccess.file_exists(QR_URL_PATH):
		var f := FileAccess.open(QR_URL_PATH, FileAccess.READ)
		if f != null:
			return f.get_as_text().strip_edges()
	return ""


func _make_modal_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = CARD_BG
	st.set_corner_radius_all(18)
	st.border_width_left = 2
	st.border_width_right = 2
	st.border_width_top = 2
	st.border_width_bottom = 4
	st.border_color = CARD_BORDER
	st.shadow_color = Color(0.16, 0.20, 0.14, 0.16)
	st.shadow_size = 16
	st.shadow_offset = Vector2(0, 6)
	st.content_margin_left = 28
	st.content_margin_right = 28
	st.content_margin_top = 24
	st.content_margin_bottom = 24
	return st


func _draw_latte_emblem(node: Control) -> void:
	var c := Vector2(node.custom_minimum_size.x * 0.5, 58.0)

	# Saucer
	node.draw_circle(c + Vector2(0, 22), 26.0, Color(0, 0, 0, 0.06))
	node.draw_rect(Rect2(c.x - 40, c.y + 16, 80, 10), Color("DFD7C4"), true)
	node.draw_circle(Vector2(c.x - 40, c.y + 21), 5.0, Color("DFD7C4"))
	node.draw_circle(Vector2(c.x + 40, c.y + 21), 5.0, Color("DFD7C4"))

	# Handle
	node.draw_arc(Vector2(c.x + 28, c.y - 4), 11.0, -PI * 0.45, PI * 0.45, 16, Color("CFC6B2"), 5.5, true)

	# Ceramic cup body
	var cup := PackedVector2Array([
		Vector2(c.x - 30, c.y - 20),
		Vector2(c.x + 30, c.y - 20),
		Vector2(c.x + 22, c.y + 16),
		Vector2(c.x - 22, c.y + 16),
	])
	node.draw_colored_polygon(cup, Color("ECE6D8"))
	node.draw_polyline(cup + PackedVector2Array([cup[0]]), Color("C6BDA8"), 2.5, true)

	# Matcha foam top
	node.draw_rect(Rect2(c.x - 26, c.y - 22, 52, 10), Color("62A35C"), true)
	node.draw_circle(Vector2(c.x, c.y - 17), 6.0, Color("F6F3EA"))
	node.draw_circle(Vector2(c.x - 10, c.y - 17), 3.5, Color("A8D9A2"))

	# Gentle steam curls
	node.draw_arc(Vector2(c.x - 10, c.y - 38), 7.0, PI * 0.2, PI * 1.1, 10, Color(0.55, 0.65, 0.52, 0.45), 2.2, true)
	node.draw_arc(Vector2(c.x + 8, c.y - 42), 8.0, -PI * 0.1, PI * 0.85, 10, Color(0.55, 0.65, 0.52, 0.40), 2.2, true)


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

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_color_override("font_color", fg_col)
	btn.add_theme_color_override("font_hover_color", fg_col)
	btn.add_theme_color_override("font_pressed_color", fg_col)


func _on_play_pressed() -> void:
	AudioManager.play_button()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _open_settings_overlay() -> void:
	AudioManager.play_button()
	_reset_confirm_box.visible = false
	_reset_btn.visible = true
	_reset_feedback_lbl.text = ""
	_settings_overlay.visible = true


func _close_settings_overlay() -> void:
	AudioManager.play_button()
	_settings_overlay.visible = false


func _open_qr_overlay() -> void:
	AudioManager.play_button()
	_qr_overlay.visible = true


func _close_qr_overlay() -> void:
	AudioManager.play_button()
	_qr_overlay.visible = false


func _on_sound_pressed() -> void:
	AudioManager.toggle_mute()
	AudioManager.play_button()


func _on_reset_requested() -> void:
	AudioManager.play_button()
	_reset_feedback_lbl.text = ""
	_reset_btn.visible = false
	_reset_confirm_box.visible = true


func _on_reset_confirmed() -> void:
	PointsManager.reset_all_progress()
	AudioManager.play_button()
	_reset_confirm_box.visible = false
	_reset_btn.visible = true
	_reset_feedback_lbl.text = "Progress cleared."


func _on_reset_cancelled() -> void:
	AudioManager.play_button()
	_reset_confirm_box.visible = false
	_reset_btn.visible = true


func _on_mute_changed(_muted: bool) -> void:
	if _settings_sound_btn != null:
		_settings_sound_btn.text = _sound_label()


func _on_economy_changed(_s: int, _p: int, best: int, _ds: int, _dp: int) -> void:
	if _best_lbl != null:
		_best_lbl.text = "Best Score: %d" % best


func _sound_label() -> String:
	return "Sound: Off" if AudioManager.is_muted else "Sound: On"
