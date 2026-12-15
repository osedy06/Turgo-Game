class_name LoadingScreen
extends CanvasLayer

## Parte 46 (Edu: "se demora en cargar… una pantalla de carga con un progreso"):
## pantalla de carga con fondo, logo, barra de progreso y consejos que van cambiando.

const TIPS := [
	"Mini-salto: Shift o F. Úsalo justo en la punta del trampolín.",
	"En las paredes a 90° no sueltes el acelerador y sube con el volante.",
	"Las rejillas y los cristales se caen medio segundo después de pisarlos: ¡no frenes encima!",
	"Los mega saltos solo se pasan pisando el turbo de la entrada.",
	"El salto en diagonal pide entre 70 y 90 km/h: más rápido te pasas.",
	"En el hielo frena antes de la curva, no adentro.",
	"R te devuelve al último checkpoint.",
	"En el bucle hay que entrar rápido y corregir con el volante.",
]

var _bar: ProgressBar
var _label: Label
var _pct: Label
var _tip: Label
var _tip_t := 0.0
var _tip_i := 0
var _shown := 0.0
var target := 0.0


static func create(title: String, bg_path: String = "res://assets/ui/edu/lobby_parkour.jpg") -> LoadingScreen:
	var ls := LoadingScreen.new()
	ls.layer = 120
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	ls.add_child(root)
	var tex := load(bg_path) as Texture2D
	if tex:
		var bg := TextureRect.new()
		bg.texture = tex
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		root.add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.04, 0.09, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.custom_minimum_size = Vector2(640, 0)
	box.position = Vector2(-320, -150)
	box.add_theme_constant_override("separation", 18)
	root.add_child(box)
	var logo_tex := load("res://assets/ui/edu/logo.png") as Texture2D
	if logo_tex:
		var logo := TextureRect.new()
		logo.texture = logo_tex
		logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo.custom_minimum_size = Vector2(640, 150)
		box.add_child(logo)
	ls._label = Label.new()
	ls._label.text = title
	ls._label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ls._label.add_theme_font_size_override("font_size", 30)
	ls._label.add_theme_color_override("font_color", Color("#f8fafc"))
	ls._label.add_theme_constant_override("outline_size", 6)
	ls._label.add_theme_color_override("font_outline_color", Color("#0a1628"))
	box.add_child(ls._label)
	ls._bar = ProgressBar.new()
	ls._bar.custom_minimum_size = Vector2(640, 26)
	ls._bar.show_percentage = false
	ls._bar.max_value = 1.0
	ls._bar.step = 0.0
	var sb_bg := StyleBoxFlat.new()
	sb_bg.bg_color = Color("#0f1d33")
	sb_bg.border_color = Color("#00f5d4")
	sb_bg.set_border_width_all(2)
	sb_bg.set_corner_radius_all(13)
	var sb_fill := StyleBoxFlat.new()
	sb_fill.bg_color = Color("#00f5d4")
	sb_fill.set_corner_radius_all(13)
	ls._bar.add_theme_stylebox_override("background", sb_bg)
	ls._bar.add_theme_stylebox_override("fill", sb_fill)
	box.add_child(ls._bar)
	ls._pct = Label.new()
	ls._pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ls._pct.add_theme_font_size_override("font_size", 22)
	ls._pct.add_theme_color_override("font_color", Color("#00f5d4"))
	box.add_child(ls._pct)
	ls._tip = Label.new()
	ls._tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ls._tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ls._tip.custom_minimum_size = Vector2(640, 60)
	ls._tip.add_theme_font_size_override("font_size", 20)
	ls._tip.add_theme_color_override("font_color", Color("#facc15"))
	box.add_child(ls._tip)
	ls._tip_i = randi() % TIPS.size()
	ls._tip.text = "💡 " + TIPS[ls._tip_i]
	ls.set_progress(0.0)
	return ls


func set_title(t: String) -> void:
	_label.text = t


func set_progress(p: float) -> void:
	target = clampf(p, 0.0, 1.0)


func _process(delta: float) -> void:
	# La barra avanza suave hacia el valor real (nunca retrocede)
	_shown = maxf(_shown, move_toward(_shown, target, delta * 0.8))
	_bar.value = _shown
	_pct.text = "%d %%" % int(round(_shown * 100.0))
	_tip_t += delta
	if _tip_t > 4.5:
		_tip_t = 0.0
		_tip_i = (_tip_i + 1) % TIPS.size()
		_tip.text = "💡 " + TIPS[_tip_i]
