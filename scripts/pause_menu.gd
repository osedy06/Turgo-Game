class_name PauseMenu
extends CanvasLayer

## Menú de pausa: ESC durante una partida. Pausa el árbol en partidas locales;
## en partidas online solo muestra el menú (el resto de jugadores sigue corriendo).

signal resume_pressed
signal respawn_pressed
signal quit_to_menu_pressed
signal settings_pressed

var is_open: bool = false

var _root: Control
var _title: Label
var _hint: Label
var _respawn_btn: Button
var _resume_btn: Button
var _confirm_quit: bool = false
var _quit_btn: Button


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false


func open(online: bool, can_respawn: bool) -> void:
	is_open = true
	_confirm_quit = false
	_quit_btn.text = "🏠  Salir al menú"
	_respawn_btn.visible = can_respawn
	_hint.text = "Partida online: el juego sigue corriendo para los demás." if online else "ESC para continuar"
	_root.visible = true
	_resume_btn.grab_focus()


func close() -> void:
	is_open = false
	_root.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if not is_open or not _root.visible:
		return
	if event.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled()
		resume_pressed.emit()


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.07, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16, 0.96)
	sb.border_color = Color("#00f5d4")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	vb.custom_minimum_size = Vector2(340, 0)
	panel.add_child(vb)

	_title = Label.new()
	_title.text = "⏸  PAUSA"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 34)
	_title.add_theme_color_override("font_color", Color("#f8fafc"))
	vb.add_child(_title)

	_resume_btn = _make_button("▶  Continuar", Color("#00f5d4"))
	_resume_btn.pressed.connect(func(): resume_pressed.emit())
	vb.add_child(_resume_btn)

	_respawn_btn = _make_button("🚩  Reaparecer en pista", Color("#38bdf8"))
	_respawn_btn.pressed.connect(func(): respawn_pressed.emit())
	vb.add_child(_respawn_btn)

	var set_btn := _make_button("⚙  Configuración", Color("#ffd166"))
	set_btn.pressed.connect(func(): settings_pressed.emit())
	vb.add_child(set_btn)

	_quit_btn = _make_button("🏠  Salir al menú", Color("#f87171"))
	_quit_btn.pressed.connect(_on_quit)
	vb.add_child(_quit_btn)

	_hint = Label.new()
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color("#94a3b8"))
	vb.add_child(_hint)


func _on_quit() -> void:
	# Doble confirmación para no perder la carrera por un clic accidental.
	if not _confirm_quit:
		_confirm_quit = true
		_quit_btn.text = "¿Seguro? Se pierde la carrera (clic otra vez)"
		return
	quit_to_menu_pressed.emit()


func _make_button(text: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(0, 46)
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", Color("#0f172a"))
	btn.add_theme_color_override("font_hover_color", Color("#0f172a"))
	btn.add_theme_color_override("font_focus_color", Color("#0f172a"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	var sb_h := sb.duplicate()
	sb_h.bg_color = bg.lightened(0.18)
	var sb_f := sb_h.duplicate()
	sb_f.border_color = Color.WHITE
	sb_f.set_border_width_all(2)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("focus", sb_f)
	return btn
