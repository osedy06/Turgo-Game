class_name SettingsPanel
extends CanvasLayer

## Pantalla de Configuración: barras de volumen por canal. Se abre desde el menú principal y la pausa.

signal closed

var is_open: bool = false
var _root: Control
var _sliders: Dictionary = {}
var _pct_labels: Dictionary = {}
var _close_btn: Button
var _test_t: float = 0.0


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_root.visible = false


func open() -> void:
	is_open = true
	for b in AudioSettings.BUSES:
		(_sliders[b] as HSlider).set_value_no_signal(AudioSettings.get_volume(b))
		(_pct_labels[b] as Label).text = "%d %%" % AudioSettings.get_volume(b)
	_root.visible = true
	(_sliders["Master"] as HSlider).grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if is_open and event.is_action_pressed("pause_menu"):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	_test_t = maxf(0.0, _test_t - delta)


func _on_slider(v: float, bus: String) -> void:
	AudioSettings.set_volume(bus, int(v))
	(_pct_labels[bus] as Label).text = "%d %%" % int(v)
	# Al mover Efectos suena un ejemplo para escuchar el nivel
	if bus == "Efectos" and _test_t <= 0.0:
		_test_t = 0.25
		var sfx = get_tree().root.find_child("SFXManager", true, false)
		if sfx and sfx.has_method("play"):
			sfx.play("pickup", 0.0)


func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.07, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.16, 0.97)
	sb.border_color = Color("#ffd166")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 36
	sb.content_margin_right = 36
	sb.content_margin_top = 26
	sb.content_margin_bottom = 26
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 16)
	vb.custom_minimum_size = Vector2(480, 0)
	panel.add_child(vb)
	var title := Label.new()
	title.text = "⚙  CONFIGURACIÓN"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color("#f8fafc"))
	vb.add_child(title)
	var sub := Label.new()
	sub.text = "SONIDO"
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color("#ffd166"))
	vb.add_child(sub)
	for b in AudioSettings.BUSES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		vb.add_child(row)
		var lbl := Label.new()
		lbl.text = AudioSettings.LABELS[b]
		lbl.custom_minimum_size = Vector2(190, 0)
		lbl.add_theme_font_size_override("font_size", 18)
		lbl.add_theme_color_override("font_color", Color("#e2e8f0"))
		row.add_child(lbl)
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 100
		sl.step = 5
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		sl.custom_minimum_size = Vector2(200, 28)
		var grab := StyleBoxFlat.new()
		grab.bg_color = Color("#ffd166")
		grab.content_margin_top = 4
		grab.content_margin_bottom = 4
		var track := StyleBoxFlat.new()
		track.bg_color = Color("#334155")
		track.set_corner_radius_all(4)
		track.content_margin_top = 4
		track.content_margin_bottom = 4
		sl.add_theme_stylebox_override("slider", track)
		sl.add_theme_stylebox_override("grabber_area", grab)
		sl.add_theme_stylebox_override("grabber_area_highlight", grab)
		sl.value_changed.connect(_on_slider.bind(b))
		row.add_child(sl)
		_sliders[b] = sl
		var pct := Label.new()
		pct.custom_minimum_size = Vector2(60, 0)
		pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		pct.add_theme_font_size_override("font_size", 18)
		pct.add_theme_color_override("font_color", Color("#ffd166"))
		row.add_child(pct)
		_pct_labels[b] = pct
	var hint := Label.new()
	hint.text = "Se guarda solo. M apaga o prende la música en cualquier momento."
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color("#94a3b8"))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(hint)
	_close_btn = Button.new()
	_close_btn.text = "✔  Listo"
	_close_btn.custom_minimum_size = Vector2(0, 46)
	_close_btn.add_theme_font_size_override("font_size", 18)
	_close_btn.add_theme_color_override("font_color", Color("#0f172a"))
	_close_btn.add_theme_color_override("font_hover_color", Color("#0f172a"))
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = Color("#ffd166")
	bsb.set_corner_radius_all(10)
	var bsh := bsb.duplicate()
	bsh.bg_color = Color("#ffe08a")
	_close_btn.add_theme_stylebox_override("normal", bsb)
	_close_btn.add_theme_stylebox_override("hover", bsh)
	_close_btn.add_theme_stylebox_override("pressed", bsb)
	_close_btn.add_theme_stylebox_override("focus", bsh)
	_close_btn.pressed.connect(close)
	vb.add_child(_close_btn)
