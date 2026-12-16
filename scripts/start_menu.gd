extends CanvasLayer
class_name StartMenu

# Menú de inicio y salas de espera hechos con los diseños de Edu:
#  - Inicio: logo, 3 tarjetas de modo (Carrera, Parkour, Parqueo) y la vitrina "TU GARAJE · 5 CARROS".
#  - Sala de espera por modo: arte del modo + opciones, jugadores en sala (hasta 8) con código de sala,
#    "TU CARRO" con vista 3D sobre el taller futurista, y botones LISTO / INVITAR AMIGOS / SALIR.

signal open_garage_pressed
signal open_settings_pressed
signal open_classic_pressed
signal launch_local(cfg: Dictionary)
signal human_count_changed(count: int)
signal car_style_changed(style: int)
signal host_room(player_name: String)
signal join_room(ip: String, player_name: String)
signal leave_room
signal toggle_ready
signal host_start
signal room_config_changed(cfg: Dictionary)

const UI := "res://assets/ui/edu/"
const MAX_SLOTS := 8
const MODES := {
	"random_circuit": {"title": "CARRERA", "sub": "COMPITE • GANA • DOMINA", "art": "lobby_carrera.jpg", "card": "card_carrera.png", "accent": Color("#ff3d6e"), "num": "01"},
	"gta_parkour": {"title": "PARKOUR EXTREMO", "sub": "SALTA • GIRA • SOBREVIVE", "art": "lobby_parkour.jpg", "card": "card_parkour.png", "accent": Color("#38bdf8"), "num": "02"},
	"parking_chaos": {"title": "PARQUEO DE RETOS", "sub": "DERRAPA • AJUSTA • PERFECCIONA", "art": "lobby_parqueo.jpg", "card": "card_parqueo.png", "accent": Color("#fb923c"), "num": "03"},
}
const WORLD_SHORT := {"desierto": "☀ Desierto", "forestal": "⛰ Montaña", "hielo": "❄ Hielo", "lava": "🌋 Volcán", "agua": "🌊 Arrecife", "espacio": "🌌 Espacio"}
const MODE_ORDER := ["random_circuit", "gta_parkour", "parking_chaos"]
const CAR_NAMES := ["DEPORTIVO APEX GT", "MUSCLE V8", "FÓRMULA APEX", "4X4 BAJA", "MONSTER 3D"]
const CAR_PERKS := ["Derrape maestro", "Salida explosiva", "Velocidad punta", "Inmune al hielo", "Peso pesado"]
# [Velocidad, Aceleración, Manejo, Peso] (los mismos perfiles del garaje)
const CAR_STATS := [[84, 78, 96, 62], [78, 98, 72, 84], [100, 86, 94, 42], [72, 82, 76, 98], [74, 74, 68, 100]]
const STAT_NAMES := ["VELOCIDAD", "ACELERACIÓN", "MANEJO", "PESO"]
const STAT_COLORS := [Color("#38bdf8"), Color("#22c55e"), Color("#a78bfa"), Color("#fb923c")]

var main_ref: Node = null # main.gd (para leer apariencia, progreso y la sala)

var _home: Control
var _lobby: Control
var _join_dialog: Control
var _credits_dialog: Control
var _showcase_cars: Array[CarVisualBase] = []
var _showcase_vp: SubViewport

# Sala
var lobby_mode: String = "random_circuit"
var _gearbox := "auto"
var _park_count := 5
var _world := "desierto"
var _humans := 1
var _online := false
var _is_host := false
var _my_slot := 0
var _slots: Array = []

var _lobby_title: Label
var _lobby_mode_lbl: Label
var _lobby_art: TextureRect
var _lobby_art_title: Label
var _lobby_art_sub: Label
var _opts_box: VBoxContainer
var _players_count_lbl: Label
var _slot_rows: VBoxContainer
var _code_lbl: Label
var _code_note: Label
var _copy_btn: Button
var _ready_btn: Button
var _invite_btn: Button
var _status_lbl: Label
var _car_count_lbl: Label
var _car_name_lbl: Label
var _car_perk_lbl: Label
var _stat_bars: Array[ProgressBar] = []
var _thumb_btns: Array[Button] = []
var _preview_car: CarVisualBase
var _preview_pivot: Node3D
var _name_input: LineEdit
var _code_input: LineEdit
var _join_error: Label


func _ready() -> void:
	layer = 8
	_home = _build_home()
	add_child(_home)
	_lobby = _build_lobby()
	add_child(_lobby)
	_join_dialog = _build_join_dialog()
	add_child(_join_dialog)
	_credits_dialog = _build_credits_dialog()
	add_child(_credits_dialog)
	hide_all()


func _process(delta: float) -> void:
	if _lobby.visible and is_instance_valid(_preview_pivot):
		_preview_pivot.rotation.y += delta * 0.55
	if _home.visible:
		for i in range(_showcase_cars.size()):
			var c := _showcase_cars[i]
			if is_instance_valid(c):
				c.rotation.y = deg_to_rad(-35.0) + sin(Time.get_ticks_msec() * 0.0006 + i) * 0.12


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE:
		if _credits_dialog.visible:
			_credits_dialog.visible = false
		elif _join_dialog.visible:
			_join_dialog.visible = false
		elif _lobby.visible:
			_on_exit_pressed()
		get_viewport().set_input_as_handled()


func hide_all() -> void:
	visible = false
	_home.visible = false
	_lobby.visible = false
	_join_dialog.visible = false
	_credits_dialog.visible = false
	if _showcase_vp:
		_showcase_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED


func show_home() -> void:
	visible = true
	_lobby.visible = false
	_join_dialog.visible = false
	_home.visible = true
	_showcase_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	refresh_appearance()


func show_lobby(mode_id: String = "") -> void:
	if mode_id != "":
		lobby_mode = mode_id
	visible = true
	_home.visible = false
	_join_dialog.visible = false
	_lobby.visible = true
	_showcase_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if main_ref and main_ref.get("human_player_count") != null:
		_humans = int(main_ref.human_player_count)
	_refresh_lobby_header()
	_rebuild_options()
	_refresh_slots()
	refresh_appearance()


func is_in_lobby() -> bool:
	return visible and _lobby.visible


# ---------------------------------------------------------------- utilidades de UI

func _label(text: String, size: int, color: Color = Color.WHITE, bold: bool = true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	return l


func _panel_style(border: Color, bg: Color = Color(0.03, 0.06, 0.12, 0.86), radius: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(border.r, border.g, border.b, 0.25)
	sb.shadow_size = 8
	return sb


func _panel(border: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _panel_style(border))
	return p


func _btn(text: String, size: int, bg: Color, border: Color, min_size: Vector2 = Vector2.ZERO) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	var n := _panel_style(border, bg, 8)
	var h := _panel_style(border.lightened(0.3), bg.lightened(0.15), 8)
	var d := _panel_style(Color(0.3, 0.33, 0.4), Color(0.1, 0.12, 0.16, 0.8), 8)
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("disabled", d)
	b.mouse_entered.connect(func(): if not b.disabled: _sfx("ui_hover"))
	return b


func _toggle(text: String, active: bool, accent: Color) -> Button:
	var b := _btn(text, 14, accent.darkened(0.55) if active else Color(0.06, 0.09, 0.16, 0.9), accent if active else Color(0.25, 0.3, 0.4), Vector2(0, 34))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


func _sfx(id: String) -> void:
	if id == "ui_click" and main_ref and main_ref.get("sfx"):
		main_ref.sfx.play("place")


func _tex(name: String) -> Texture2D:
	return load(UI + name) as Texture2D


func _full_bg(tex_name: String, dim: float) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := TextureRect.new()
	bg.texture = _tex(tex_name)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.modulate = Color(dim, dim, dim)
	root.add_child(bg)
	return root


# ---------------------------------------------------------------- INICIO

func _build_home() -> Control:
	var root := _full_bg("bg_menu.jpg", 1.0)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(col)

	var logo := TextureRect.new()
	logo.texture = _tex("logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 200)
	col.add_child(logo)

	var cards := HBoxContainer.new()
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	cards.add_theme_constant_override("separation", 22)
	col.add_child(cards)
	for mode_id in MODE_ORDER:
		cards.add_child(_make_mode_card(mode_id))

	var g_title := _btn("🚗  TU GARAJE  ·  5 CARROS", 16, Color(0.05, 0.1, 0.2, 0.92), Color("#38bdf8"), Vector2(300, 34))
	g_title.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g_title.pressed.connect(func(): open_garage_pressed.emit())
	col.add_child(g_title)

	# Vitrina 3D con los 5 carros de Edu pintados como tu carro
	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.custom_minimum_size = Vector2(1040, 200)
	vpc.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vpc.mouse_filter = Control.MOUSE_FILTER_STOP
	vpc.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			open_garage_pressed.emit())
	vpc.tooltip_text = "Abrir el garaje"
	col.add_child(vpc)
	_showcase_vp = SubViewport.new()
	_showcase_vp.own_world_3d = true
	_showcase_vp.transparent_bg = true
	_showcase_vp.msaa_3d = Viewport.MSAA_2X
	vpc.add_child(_showcase_vp)
	_build_showcase_world(_showcase_vp)

	# Botones de arriba a la derecha
	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top.position = Vector2(-680, 14)
	top.size = Vector2(666, 36)
	top.alignment = BoxContainer.ALIGNMENT_END
	top.add_theme_constant_override("separation", 8)
	root.add_child(top)
	var join_b := _btn("🔑 Unirse con código", 14, Color(0.05, 0.1, 0.2, 0.9), Color("#38bdf8"), Vector2(0, 34))
	join_b.pressed.connect(_open_join_dialog)
	top.add_child(join_b)
	var cred_b := _btn("★ Créditos", 14, Color(0.05, 0.1, 0.2, 0.9), Color("#facc15"), Vector2(0, 34))
	cred_b.pressed.connect(func(): _credits_dialog.visible = true)
	top.add_child(cred_b)
	var cfg_b := _btn("⚙ Ajustes", 14, Color(0.05, 0.1, 0.2, 0.9), Color("#94a3b8"), Vector2(0, 34))
	cfg_b.pressed.connect(func(): open_settings_pressed.emit())
	top.add_child(cfg_b)
	var classic_b := _btn("☰ Más modos", 14, Color(0.05, 0.1, 0.2, 0.9), Color("#94a3b8"), Vector2(0, 34))
	classic_b.tooltip_text = "Menú anterior con todos los modos y opciones"
	classic_b.pressed.connect(func(): open_classic_pressed.emit())
	top.add_child(classic_b)
	return root


func _make_mode_card(mode_id: String) -> Control:
	var info: Dictionary = MODES[mode_id]
	var b := TextureButton.new()
	b.texture_normal = _tex(info["card"])
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = Vector2(300, 230)
	b.pivot_offset = Vector2(150, 115)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_entered.connect(func():
		_sfx("ui_hover")
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2(1.06, 1.06), 0.12)
		b.modulate = Color(1.15, 1.15, 1.15))
	b.mouse_exited.connect(func():
		var tw := b.create_tween()
		tw.tween_property(b, "scale", Vector2.ONE, 0.12)
		b.modulate = Color.WHITE)
	b.pressed.connect(func():
		_sfx("ui_click")
		show_lobby(mode_id))
	return b


func _build_showcase_world(vp: SubViewport) -> void:
	var w := Node3D.new()
	vp.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.7, 0.78, 0.95)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 30, 0)
	sun.light_energy = 1.3
	w.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 200, 0)
	rim.light_energy = 0.6
	rim.light_color = Color("#7dd3fc")
	w.add_child(rim)
	# Plataforma de exhibición con borde de neón
	var plat := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(17.5, 0.18, 3.4)
	plat.mesh = bm
	plat.position = Vector3(0, -0.09, 0)
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color("#0f172a")
	pm.metallic = 0.6
	pm.roughness = 0.3
	plat.material_override = pm
	w.add_child(plat)
	var edge := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(17.6, 0.05, 0.06)
	edge.mesh = em
	edge.position = Vector3(0, 0.0, 1.72)
	var emm := StandardMaterial3D.new()
	emm.albedo_color = Color("#38bdf8")
	emm.emission_enabled = true
	emm.emission = Color("#38bdf8")
	emm.emission_energy_multiplier = 2.5
	edge.material_override = emm
	w.add_child(edge)
	for i in range(5):
		var c := CarVisualBase.new()
		c.position = Vector3(-6.8 + i * 3.4, 0.0, 0.0)
		w.add_child(c)
		_showcase_cars.append(c)
	var cam := Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.fov = 46.0
	w.add_child(cam)
	cam.look_at_from_position(Vector3(0, 3.6, 19.5), Vector3(0, 0.35, 0))


# Pinta la vitrina y la vista de "TU CARRO" con el diseño guardado del jugador 1.
func refresh_appearance() -> void:
	var app := _p1_app()
	for i in range(_showcase_cars.size()):
		_apply_app(_showcase_cars[i], app, i)
	if is_instance_valid(_preview_car):
		_apply_app(_preview_car, app, int(app.get("style", 0)))
	_refresh_car_info()


func _p1_app() -> Dictionary:
	if main_ref and main_ref.get("racer_appearances") != null and main_ref.racer_appearances.size() > 0:
		return main_ref.racer_appearances[0]
	return {}


func _apply_app(v: CarVisualBase, app: Dictionary, style: int) -> void:
	if not is_instance_valid(v) or app.is_empty():
		return
	v.apply_palette(app.get("body", Color.RED), app.get("secondary", Color.WHITE), app.get("neon", Color.CYAN), app.get("rim", Color.GRAY),
		style, int(app.get("wheels", 0)), 0)
	v.paint_finish = int(app.get("finish", 0))
	v.livery = int(app.get("livery", 0))
	v.tuning_parts = 0


# ---------------------------------------------------------------- SALA DE ESPERA

func _build_lobby() -> Control:
	var root := _full_bg("bg_menu.jpg", 0.42)

	# Encabezado
	var logo := TextureRect.new()
	logo.texture = _tex("logo_small.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(22, 6)
	logo.size = Vector2(160, 88)
	root.add_child(logo)
	var head := HBoxContainer.new()
	head.position = Vector2(200, 22)
	head.add_theme_constant_override("separation", 14)
	root.add_child(head)
	_lobby_title = _label("CARRERA", 38, Color.WHITE)
	head.add_child(_lobby_title)
	var sala := _label("–  SALA DE ESPERA", 24, Color("#cbd5e1"))
	sala.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sala)
	_lobby_mode_lbl = _label("", 14, Color("#94a3b8"))
	_lobby_mode_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_lobby_mode_lbl.position = Vector2(-300, 34)
	_lobby_mode_lbl.size = Vector2(280, 24)
	_lobby_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(_lobby_mode_lbl)

	# Tres columnas
	var cols := HBoxContainer.new()
	cols.set_anchors_preset(Control.PRESET_FULL_RECT)
	cols.offset_left = 26
	cols.offset_right = -26
	cols.offset_top = 100
	cols.offset_bottom = -112
	cols.add_theme_constant_override("separation", 16)
	root.add_child(cols)
	cols.add_child(_build_mode_column())
	cols.add_child(_build_players_column())
	cols.add_child(_build_car_column())

	# Botones de abajo
	var bottom := HBoxContainer.new()
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -98
	bottom.offset_bottom = -36
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 22)
	root.add_child(bottom)
	_ready_btn = _btn("✔  LISTO", 26, Color("#15803d"), Color("#4ade80"), Vector2(260, 60))
	_ready_btn.pressed.connect(_on_ready_pressed)
	bottom.add_child(_ready_btn)
	_invite_btn = _btn("👥  INVITAR AMIGOS", 22, Color("#1e3a8a"), Color("#60a5fa"), Vector2(280, 60))
	_invite_btn.pressed.connect(_on_invite_pressed)
	bottom.add_child(_invite_btn)
	var exit_b := _btn("⏏  SALIR", 22, Color("#1f2937"), Color("#6b7280"), Vector2(220, 60))
	exit_b.pressed.connect(_on_exit_pressed)
	bottom.add_child(exit_b)

	_status_lbl = _label("", 14, Color("#fcd34d"))
	_status_lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_status_lbl.offset_top = -30
	_status_lbl.offset_bottom = -8
	_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(_status_lbl)
	return root


func _build_mode_column() -> Control:
	var p := _panel(Color("#38bdf8"))
	p.custom_minimum_size = Vector2(330, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	var art_box := Control.new()
	art_box.custom_minimum_size = Vector2(0, 250)
	art_box.clip_contents = true
	v.add_child(art_box)
	_lobby_art = TextureRect.new()
	_lobby_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lobby_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art_box.add_child(_lobby_art)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -78
	shade.color = Color(0, 0, 0, 0.55)
	art_box.add_child(shade)
	_lobby_art_title = _label("CARRERA", 28, Color.WHITE)
	_lobby_art_title.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_lobby_art_title.offset_top = -76
	_lobby_art_title.offset_bottom = -36
	_lobby_art_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_box.add_child(_lobby_art_title)
	_lobby_art_sub = _label("", 14, Color("#e2e8f0"))
	_lobby_art_sub.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_lobby_art_sub.offset_top = -34
	_lobby_art_sub.offset_bottom = -8
	_lobby_art_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	art_box.add_child(_lobby_art_sub)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_opts_box = VBoxContainer.new()
	_opts_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_opts_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_opts_box)
	return p


func _build_players_column() -> Control:
	var p := _panel(Color("#475569"))
	p.custom_minimum_size = Vector2(380, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := _label("👥 JUGADORES EN SALA", 17, Color.WHITE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	_players_count_lbl = _label("1 / 8", 16, Color("#94a3b8"))
	h.add_child(_players_count_lbl)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	_slot_rows = VBoxContainer.new()
	_slot_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slot_rows.add_theme_constant_override("separation", 4)
	scroll.add_child(_slot_rows)

	var code_p := PanelContainer.new()
	code_p.add_theme_stylebox_override("panel", _panel_style(Color("#334155"), Color(0.02, 0.04, 0.09, 0.95), 8))
	v.add_child(code_p)
	var cv := VBoxContainer.new()
	code_p.add_child(cv)
	cv.add_child(_label("CÓDIGO DE SALA", 12, Color("#94a3b8"), false))
	var ch := HBoxContainer.new()
	cv.add_child(ch)
	_code_lbl = _label("—", 30, Color.WHITE)
	_code_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ch.add_child(_code_lbl)
	_copy_btn = _btn("⧉ COPIAR", 15, Color("#0f172a"), Color("#38bdf8"), Vector2(110, 38))
	_copy_btn.pressed.connect(func():
		DisplayServer.clipboard_set(_code_lbl.text)
		_set_status("Código copiado: pásaselo a tus amigos para que se unan.", Color("#4ade80")))
	ch.add_child(_copy_btn)
	_code_note = _label("", 11, Color("#94a3b8"), false)
	_code_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cv.add_child(_code_note)
	return p


func _build_car_column() -> Control:
	var p := _panel(Color("#475569"))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := _label("🚗 TU CARRO", 17, Color.WHITE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	_car_count_lbl = _label("1 / 5", 16, Color("#94a3b8"))
	h.add_child(_car_count_lbl)
	var gar := _btn("🎨 GARAJE", 12, Color(0.05, 0.1, 0.2, 0.9), Color("#a78bfa"), Vector2(0, 26))
	gar.tooltip_text = "Colores, acabados, vinilos y piezas de tuneo"
	gar.pressed.connect(func(): open_garage_pressed.emit())
	h.add_child(gar)

	# Vista 3D del carro girando sobre la plataforma del taller futurista
	var view := Control.new()
	view.custom_minimum_size = Vector2(0, 196)
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.clip_contents = true
	v.add_child(view)
	var bg := TextureRect.new()
	bg.texture = _tex("taller.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	view.add_child(bg)
	var vpc := SubViewportContainer.new()
	vpc.stretch = true
	vpc.set_anchors_preset(Control.PRESET_FULL_RECT)
	vpc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.add_child(vpc)
	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_2X
	vpc.add_child(vp)
	_build_preview_world(vp)
	var left := _btn("❮", 24, Color(0, 0, 0, 0.5), Color("#64748b"), Vector2(44, 44))
	left.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	left.position = Vector2(8, -22)
	left.pressed.connect(func(): _cycle_car(-1))
	view.add_child(left)
	var right := _btn("❯", 24, Color(0, 0, 0, 0.5), Color("#64748b"), Vector2(44, 44))
	right.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	right.position = Vector2(-52, -22)
	right.pressed.connect(func(): _cycle_car(1))
	view.add_child(right)

	_car_name_lbl = _label("", 22, Color.WHITE)
	_car_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_car_name_lbl)
	_car_perk_lbl = _label("", 13, Color("#fcd34d"), false)
	_car_perk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_car_perk_lbl)
	var stats := GridContainer.new()
	stats.columns = 4
	stats.add_theme_constant_override("h_separation", 10)
	v.add_child(stats)
	for i in range(4):
		var sv := VBoxContainer.new()
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.add_theme_constant_override("separation", 1)
		sv.add_child(_label(STAT_NAMES[i], 10, Color("#cbd5e1"), false))
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 7)
		var fill := StyleBoxFlat.new()
		fill.bg_color = STAT_COLORS[i]
		fill.set_corner_radius_all(3)
		var back := StyleBoxFlat.new()
		back.bg_color = Color(1, 1, 1, 0.1)
		back.set_corner_radius_all(3)
		bar.add_theme_stylebox_override("fill", fill)
		bar.add_theme_stylebox_override("background", back)
		sv.add_child(bar)
		_stat_bars.append(bar)
		stats.add_child(sv)
	var thumbs := HBoxContainer.new()
	thumbs.add_theme_constant_override("separation", 6)
	v.add_child(thumbs)
	for i in range(5):
		var tb := Button.new()
		tb.icon = _tex("thumb_%d.jpg" % i)
		tb.expand_icon = true
		tb.custom_minimum_size = Vector2(0, 52)
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.focus_mode = Control.FOCUS_NONE
		tb.tooltip_text = CAR_NAMES[i]
		var idx := i
		tb.pressed.connect(func(): _select_car(idx))
		thumbs.add_child(tb)
		_thumb_btns.append(tb)
	return p


func _build_preview_world(vp: SubViewport) -> void:
	var w := Node3D.new()
	vp.add_child(w)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.82, 0.95)
	e.ambient_light_energy = 0.8
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 25, 0)
	sun.light_energy = 1.2
	w.add_child(sun)
	var beam := OmniLight3D.new()
	beam.position = Vector3(0, 4, 0)
	beam.light_color = Color("#7dd3fc")
	beam.light_energy = 1.4
	beam.omni_range = 8.0
	w.add_child(beam)
	_preview_pivot = Node3D.new()
	w.add_child(_preview_pivot)
	_preview_car = CarVisualBase.new()
	_preview_pivot.add_child(_preview_car)
	var cam := Camera3D.new()
	cam.fov = 34.0
	w.add_child(cam)
	# Mismo ángulo bajo de la foto del taller (la plataforma queda debajo del carro)
	cam.look_at_from_position(Vector3(0, 2.1, 6.4), Vector3(0, 0.48, 0))


func _refresh_lobby_header() -> void:
	var info: Dictionary = MODES.get(lobby_mode, MODES["random_circuit"])
	_lobby_title.text = str(info["title"])
	_lobby_title.add_theme_color_override("font_color", Color.WHITE)
	_lobby_title.add_theme_color_override("font_outline_color", Color(info["accent"]).darkened(0.3))
	_lobby_mode_lbl.text = "MODO  ·  %s" % info["title"]
	_lobby_art.texture = _tex(info["art"])
	_lobby_art_title.text = str(info["title"])
	_lobby_art_title.add_theme_color_override("font_color", Color(info["accent"]).lightened(0.35))
	_lobby_art_sub.text = str(info["sub"])


func _opt_title(text: String) -> void:
	_opts_box.add_child(_label(text, 13, Color("#94a3b8"), false))


func _opt_row(options: Array, current: String, on_pick: Callable, accent: Color, locked: Array = []) -> void:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	_opts_box.add_child(row)
	var editable := not _online or _is_host
	for o in options:
		var id: String = str(o[0])
		var b := _toggle(str(o[1]), id == current, accent)
		b.custom_minimum_size = Vector2(92, 34)
		b.disabled = not editable or locked.has(id)
		if locked.has(id):
			b.tooltip_text = "Bloqueado: completa el mundo anterior en Parkour"
		b.pressed.connect(func():
			_sfx("ui_click")
			on_pick.call(id)
			_rebuild_options()
			_push_room_config())
		row.add_child(b)


func _rebuild_options() -> void:
	for c in _opts_box.get_children():
		c.queue_free()
	var accent: Color = MODES[lobby_mode]["accent"]
	match lobby_mode:
		"random_circuit":
			_opt_title("CAJA DE CAMBIOS")
			_opt_row([["auto", "AUTOMÁTICA"], ["manual", "MANUAL"]], _gearbox, func(id): _gearbox = id, accent)
			var w := _label("🎲 Mundo al azar: cada carrera cambia pista y física (hielo, bajo el mar…)", 12, Color("#cbd5e1"), false)
			w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_opts_box.add_child(w)
		"gta_parkour":
			_opt_title("MUNDO")
			var opts: Array = []
			var locked: Array = []
			for wd in ProgressManager.PARKOUR_CAMPAIGN:
				var wid := str(wd["id"])
				opts.append([wid, WORLD_SHORT.get(wid, wid.capitalize())])
				if main_ref and main_ref.get("progress") and not main_ref.progress.is_world_unlocked(wid):
					locked.append(wid)
			if locked.has(_world):
				_world = "desierto"
			_opt_row(opts, _world, func(id): _world = id, accent, locked)
		"parking_chaos":
			_opt_title("RETOS POR JUGADOR")
			_opt_row([["5", "5 PUESTOS"], ["10", "10 PUESTOS"]], str(_park_count), func(id): _park_count = int(id), accent)
	if not _online:
		_opt_title("JUGADORES EN ESTE PC")
		_opt_row([["1", "1 JUGADOR"], ["2", "2 (PANTALLA DIVIDIDA)"]], str(_humans), func(id):
			_humans = int(id)
			human_count_changed.emit(_humans)
			_refresh_slots(), accent)


func get_launch_config() -> Dictionary:
	var cfg := {
		"mode": lobby_mode,
		"length": 24,
		"tracks": 3,
		"style": "sprint", # Carrera = solo punto A → B (INICIO y META), nunca circuito con vueltas
		"gearbox": _gearbox,
		"route": "climb",
		"park_count": _park_count,
		"seed": 0,
	}
	if lobby_mode == "gta_parkour":
		cfg["season"] = _world
	return cfg


func _push_room_config() -> void:
	if _online and _is_host:
		var cfg := get_launch_config()
		cfg["season"] = _world if lobby_mode == "gta_parkour" else "cielo"
		room_config_changed.emit(cfg)


# Llega cuando la sala online cambia (alguien entra, sale, se pone LISTO o el anfitrión cambia el modo).
func update_room(slots: Array, cfg: Dictionary, online: bool, is_host: bool, my_slot: int) -> void:
	_slots = slots
	_online = online
	_is_host = is_host
	_my_slot = my_slot
	if online and not is_host:
		var m := str(cfg.get("mode", lobby_mode))
		if MODES.has(m):
			lobby_mode = m
		_gearbox = str(cfg.get("gearbox", _gearbox))
		_park_count = int(cfg.get("park_count", _park_count))
		if m == "gta_parkour":
			_world = str(cfg.get("season", _world))
	if _lobby.visible:
		_refresh_lobby_header()
		_rebuild_options()
		_refresh_slots()


func _refresh_slots() -> void:
	for c in _slot_rows.get_children():
		c.queue_free()
	var n_in := 0
	for i in range(MAX_SLOTS):
		var name_txt := "ESPACIO VACÍO"
		var sub := ""
		var filled := false
		var ready := false
		var me := false
		if _online:
			var s: Dictionary = _slots[i] if i < _slots.size() else {}
			var pid := int(s.get("peer_id", 0))
			filled = pid != 0
			if filled:
				name_txt = str(s.get("name", "Piloto"))
				ready = bool(s.get("ready", false))
				me = i == _my_slot
				sub = "👑 ANFITRIÓN" if i == 0 else "INVITADO"
				var app: Variant = s.get("appearance", {})
				if app is Dictionary and (app as Dictionary).has("style"):
					sub += "  ·  " + CAR_NAMES[clampi(int(app["style"]), 0, 4)]
		else:
			if i == 0:
				filled = true
				me = true
				name_txt = "TÚ"
				sub = "JUGADOR 1  ·  " + CAR_NAMES[clampi(int(_p1_app().get("style", 0)), 0, 4)]
				ready = true
			elif i == 1 and _humans == 2:
				filled = true
				name_txt = "JUGADOR 2"
				sub = "MISMO PC (pantalla dividida)"
				ready = true
		if filled:
			n_in += 1
		_slot_rows.add_child(_make_slot_row(name_txt, sub, filled, ready, me))
	_players_count_lbl.text = "%d / %d" % [n_in, MAX_SLOTS]

	if _online:
		_code_lbl.text = main_ref.net.get_room_code() if _is_host and main_ref else (main_ref.net.get_meta("joined_code", "—") if main_ref else "—")
		_code_note.text = "Comparte este código para que tus amigos se unan (misma red o con el puerto 7777 abierto)."
		_copy_btn.disabled = false
		_invite_btn.disabled = not _is_host
		if _is_host:
			_ready_btn.text = "▶  INICIAR"
			var all_ready := true
			for i in range(1, MAX_SLOTS):
				var s: Dictionary = _slots[i] if i < _slots.size() else {}
				if int(s.get("peer_id", 0)) != 0 and not bool(s.get("ready", false)):
					all_ready = false
			_set_status("Todos listos: ¡puedes iniciar!" if all_ready and n_in > 1 else ("Esperando jugadores…" if n_in <= 1 else "Esperando que todos marquen LISTO…"), Color("#fcd34d"))
		else:
			var mine: Dictionary = _slots[_my_slot] if _my_slot < _slots.size() else {}
			_ready_btn.text = "✖  NO LISTO" if bool(mine.get("ready", false)) else "✔  LISTO"
			_set_status("Esperando que el anfitrión inicie la partida…", Color("#fcd34d"))
	else:
		_code_lbl.text = "TC-····-···"
		_code_note.text = "Pulsa INVITAR AMIGOS para abrir la sala online y obtener tu código (hasta 8 jugadores)."
		_copy_btn.disabled = true
		_invite_btn.disabled = false
		_ready_btn.text = "✔  LISTO"
		_set_status("", Color.WHITE)


func _make_slot_row(name_txt: String, sub: String, filled: bool, ready: bool, me: bool) -> Control:
	var p := PanelContainer.new()
	var border := Color("#38bdf8") if me else (Color("#334155") if filled else Color(0.2, 0.24, 0.3, 0.6))
	p.add_theme_stylebox_override("panel", _panel_style(border, Color(0.05, 0.08, 0.15, 0.92) if filled else Color(0.03, 0.05, 0.1, 0.6), 8))
	p.custom_minimum_size = Vector2(0, 44)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	p.add_child(h)
	var avatar := _label("🧑‍🚀" if filled else "👤", 20, Color.WHITE if filled else Color(1, 1, 1, 0.3), false)
	h.add_child(avatar)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -2)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(tv)
	tv.add_child(_label(name_txt, 15 if filled else 13, Color.WHITE if filled else Color(1, 1, 1, 0.35), filled))
	if sub != "":
		tv.add_child(_label(sub, 10, Color("#fcd34d") if sub.begins_with("👑") else Color("#94a3b8"), false))
	var right := _label(("● LISTO" if ready else "○ ESPERANDO") if filled else "+ INVITAR", 12, (Color("#4ade80") if ready else Color("#fb923c")) if filled else Color(1, 1, 1, 0.3), false)
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(right)
	return p


func _cycle_car(dir: int) -> void:
	_select_car(wrapi(int(_p1_app().get("style", 0)) + dir, 0, 5))


func _select_car(style: int) -> void:
	_sfx("ui_click")
	car_style_changed.emit(style)
	refresh_appearance()
	if _lobby.visible:
		_refresh_slots()


func _refresh_car_info() -> void:
	if not is_instance_valid(_car_name_lbl):
		return
	var st := clampi(int(_p1_app().get("style", 0)), 0, 4)
	_car_count_lbl.text = "%d / 5" % (st + 1)
	_car_name_lbl.text = CAR_NAMES[st]
	_car_perk_lbl.text = "★ " + CAR_PERKS[st]
	for i in range(4):
		_stat_bars[i].value = CAR_STATS[st][i]
	for i in range(_thumb_btns.size()):
		var sel := i == st
		_thumb_btns[i].add_theme_stylebox_override("normal", _panel_style(Color("#38bdf8") if sel else Color("#334155"), Color(0.05, 0.1, 0.2, 0.9), 6))
		_thumb_btns[i].add_theme_stylebox_override("hover", _panel_style(Color("#7dd3fc"), Color(0.08, 0.14, 0.25, 0.9), 6))
		_thumb_btns[i].modulate = Color.WHITE if sel else Color(0.75, 0.75, 0.75)


func _set_status(t: String, c: Color) -> void:
	_status_lbl.text = t
	_status_lbl.add_theme_color_override("font_color", c)


func _on_ready_pressed() -> void:
	_sfx("ui_click")
	if not _online:
		launch_local.emit(get_launch_config())
	elif _is_host:
		var waiting := false
		var others := 0
		for i in range(1, MAX_SLOTS):
			var s: Dictionary = _slots[i] if i < _slots.size() else {}
			if int(s.get("peer_id", 0)) != 0:
				others += 1
				if not bool(s.get("ready", false)):
					waiting = true
		if waiting:
			_set_status("Aún hay jugadores que no marcaron LISTO.", Color("#fb923c"))
			return
		_push_room_config()
		host_start.emit()
	else:
		toggle_ready.emit()


func _on_invite_pressed() -> void:
	_sfx("ui_click")
	if not _online:
		host_room.emit(_player_name())
		# Al abrir la sala se copia el código de una
		await get_tree().process_frame
		_push_room_config()
		if _online:
			DisplayServer.clipboard_set(_code_lbl.text)
			_set_status("Sala abierta. Código %s copiado: pásaselo a tus amigos." % _code_lbl.text, Color("#4ade80"))
	else:
		DisplayServer.clipboard_set(_code_lbl.text)
		_set_status("Código copiado.", Color("#4ade80"))


func _on_exit_pressed() -> void:
	_sfx("ui_click")
	if _online:
		leave_room.emit()
	show_home()


func _player_name() -> String:
	if is_instance_valid(_name_input) and _name_input.text.strip_edges() != "":
		return _name_input.text.strip_edges().substr(0, 16)
	return "Piloto"


# ---------------------------------------------------------------- Unirse con código

func _build_join_dialog() -> Control:
	var root := ColorRect.new()
	root.color = Color(0, 0, 0, 0.7)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var p := _panel(Color("#38bdf8"))
	p.custom_minimum_size = Vector2(440, 0)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	v.add_child(_label("🔑 UNIRSE A UNA SALA", 22, Color.WHITE))
	v.add_child(_label("Tu nombre", 13, Color("#94a3b8"), false))
	_name_input = LineEdit.new()
	_name_input.text = "Piloto"
	_name_input.max_length = 16
	v.add_child(_name_input)
	v.add_child(_label("Código de sala (te lo pasa el anfitrión)", 13, Color("#94a3b8"), false))
	_code_input = LineEdit.new()
	_code_input.placeholder_text = "TC-XXXX-XXX"
	_code_input.add_theme_font_size_override("font_size", 22)
	v.add_child(_code_input)
	_join_error = _label("", 12, Color("#f87171"), false)
	_join_error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_join_error)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	v.add_child(h)
	var ok := _btn("ENTRAR", 18, Color("#15803d"), Color("#4ade80"), Vector2(0, 44))
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(_on_join_confirm)
	h.add_child(ok)
	var cancel := _btn("CANCELAR", 18, Color("#1f2937"), Color("#6b7280"), Vector2(0, 44))
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.pressed.connect(func(): _join_dialog.visible = false)
	h.add_child(cancel)
	return root


func _build_credits_dialog() -> Control:
	# Créditos: autor del juego y avisos de licencia del motor (Godot y sus librerías, p. ej. Jolt)
	var root := ColorRect.new()
	root.color = Color(0, 0, 0, 0.78)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var p := _panel(Color("#facc15"))
	p.custom_minimum_size = Vector2(760, 560)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	p.add_child(v)
	v.add_child(_label("★ CRÉDITOS", 26, Color("#facc15")))
	v.add_child(_label("TURBO CHAOS 3D", 20, Color.WHITE))
	v.add_child(_label("Creado por Oscar Villabona (alias Osedy)", 16, Color("#e2e8f0"), false))
	v.add_child(_label("Modelos 3D, pistas y música: creación propia del proyecto.", 13, Color("#94a3b8"), false))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var txt := Label.new()
	txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	txt.custom_minimum_size = Vector2(720, 0)
	txt.add_theme_font_size_override("font_size", 11)
	txt.add_theme_color_override("font_color", Color("#cbd5e1"))
	var t := "Hecho con Godot Engine (godotengine.org), licencia MIT:\n\n" + Engine.get_license_text() + "\n\nComponentes de terceros incluidos en el motor (entre ellos Jolt Physics):\n"
	for info in Engine.get_copyright_info():
		var parts: Array = info.get("parts", [])
		var lic := ""
		var cr := ""
		if not parts.is_empty():
			lic = str(parts[0].get("license", ""))
			cr = ", ".join(PackedStringArray(parts[0].get("copyright", [])))
		t += "• " + str(info.get("name", "")) + " (" + lic + ") " + cr + "\n"
	t += "\nLicencias completas:\n"
	var lic_info := Engine.get_license_info()
	for k in lic_info.keys():
		t += "\n— " + str(k) + " —\n" + str(lic_info[k]) + "\n"
	txt.text = t
	sc.add_child(txt)
	var close := _btn("CERRAR", 18, Color("#1f2937"), Color("#6b7280"), Vector2(0, 44))
	close.pressed.connect(func(): _credits_dialog.visible = false)
	v.add_child(close)
	return root


func _open_join_dialog() -> void:
	_join_error.text = ""
	_join_dialog.visible = true
	_code_input.grab_focus()


func _on_join_confirm() -> void:
	var code := _code_input.text.strip_edges().to_upper()
	var ip := NetworkManager.room_code_to_ip(code)
	if ip == "":
		_join_error.text = "Ese código no es válido. Debe verse así: TC-XXXX-XXX"
		return
	_join_dialog.visible = false
	if main_ref:
		main_ref.net.set_meta("joined_code", NetworkManager.ip_to_room_code(ip))
	join_room.emit(ip, _player_name())
	show_lobby()
	_set_status("Conectando a la sala %s…" % code, Color("#fcd34d"))


func show_connection_status(text: String, ok: bool) -> void:
	if _lobby.visible:
		_set_status(text, Color("#4ade80") if ok else Color("#fb923c"))
