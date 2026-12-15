extends Control
class_name Speedometer
## Barra de velocidad del HUD (diseño propio, inspirado en la referencia de Edu):
## marco metálico inclinado, barra segmentada que crece de azul a cian, naranja y rojo,
## número grande en km/h, marcha y barra de NITRO / TURBO. Todo dibujado con _draw.

const MAX_KMH := 160.0
const SEGS := 30
const SLANT := 0.28          # inclinación (x por cada px de alto)

var speed := 0.0             # km/h mostrados (suavizados)
var target := 0.0
var gear_txt := "N"
var boost := false
var drift := false
var nitro := 0.0             # 0..1 (carga del mini-turbo; turbo activo = lleno)
var follow: CanvasItem       # se muestra solo cuando este panel está visible

var _font: Font
var _ital: Font
var _t := 0.0
var _nitro_shown := 0.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	_ital = GameHUD.hud_italic_font()
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(kmh: float, gear: String, is_boost: bool, is_drift: bool, charge: float = 0.0) -> void:
	target = maxf(kmh, 0.0)
	gear_txt = gear if gear != "" else "N"
	boost = is_boost
	drift = is_drift
	nitro = 1.0 if is_boost else clampf(charge, 0.0, 1.0)


func _process(delta: float) -> void:
	if follow != null:
		visible = follow.visible
	if not visible:
		return
	_t += delta
	speed = lerpf(speed, target, clampf(delta * 12.0, 0.0, 1.0))
	_nitro_shown = lerpf(_nitro_shown, nitro, clampf(delta * 8.0, 0.0, 1.0))
	queue_redraw()


static func seg_color(f: float) -> Color:
	if f < 0.5:
		return Color("#2563eb").lerp(Color("#22d3ee"), f / 0.5)
	if f < 0.62:
		return Color("#22d3ee").lerp(Color("#fbbf24"), (f - 0.5) / 0.12)
	if f < 0.8:
		return Color("#fbbf24").lerp(Color("#f97316"), (f - 0.62) / 0.18)
	return Color("#f97316").lerp(Color("#ef4444"), (f - 0.8) / 0.2)


func _skew(p: Vector2, base_y: float) -> Vector2:
	# Inclina hacia la derecha lo que está más arriba (look "aerodinámico")
	return Vector2(p.x + (base_y - p.y) * SLANT, p.y)


func _quad(x: float, y: float, w: float, h: float, base_y: float, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		_skew(Vector2(x, y + h), base_y), _skew(Vector2(x + w, y + h), base_y),
		_skew(Vector2(x + w, y), base_y), _skew(Vector2(x, y), base_y)]), col)


func _text(s: String, pos: Vector2, fs: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, outline := 0, fnt: Font = null) -> void:
	if fnt == null:
		fnt = _font
	var w := fnt.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var p := pos
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		p.x -= w * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		p.x -= w
	if outline > 0:
		draw_string_outline(fnt, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, outline, Color(0.0, 0.05, 0.12, 0.95))
	draw_string(fnt, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _draw() -> void:
	var w := size.x
	var h := size.y
	var frac := clampf(speed / MAX_KMH, 0.0, 1.0)
	var hot := frac > 0.8

	# ---- Marco: carcasa metálica con esquinas cortadas e inclinada ----
	var cut := 16.0
	var outer := PackedVector2Array([
		Vector2(cut + 30.0, 0), Vector2(w - cut, 0), Vector2(w, cut), Vector2(w - 26.0, h - cut),
		Vector2(w - 26.0 - cut, h), Vector2(cut, h), Vector2(0, h - cut), Vector2(30.0, cut)])
	draw_colored_polygon(outer, Color(0.23, 0.26, 0.31, 0.96))
	var inner := PackedVector2Array()
	var cx := w * 0.5
	var cy := h * 0.5
	for p in outer:
		inner.append(Vector2(cx, cy) + (p - Vector2(cx, cy)) * Vector2((w - 14.0) / w, (h - 12.0) / h))
	draw_colored_polygon(inner, Color(0.03, 0.06, 0.11, 0.97))
	var rim := outer.duplicate()
	rim.append(outer[0])
	draw_polyline(rim, Color(0.55, 0.6, 0.68, 0.9), 2.0, true)
	var rim2 := inner.duplicate()
	rim2.append(inner[0])
	var edge_col := Color("#ef4444") if hot else (Color("#00f5d4") if boost else Color("#22d3ee"))
	draw_polyline(rim2, Color(edge_col, 0.55 + 0.25 * sin(_t * 6.0) * float(hot or boost)), 1.5, true)
	# Tornillos y rejilla de ventilación
	for b in [Vector2(cut + 36.0, 7.0), Vector2(w - cut - 6.0, 7.0), Vector2(cut + 4.0, h - 7.0), Vector2(w - 40.0, h - 7.0)]:
		draw_circle(b, 2.6, Color(0.7, 0.74, 0.8))
		draw_circle(b, 1.1, Color(0.2, 0.22, 0.26))
	for k in range(4):
		draw_line(Vector2(10.0 + k * 3.0, h * 0.35 + k * 1.0), Vector2(18.0 + k * 3.0, h * 0.35 + k * 1.0 + 14.0), Color(0.5, 0.55, 0.62, 0.7), 2.0)

	# ---- Barra segmentada (crece en altura hacia la derecha) ----
	var bx0 := 44.0
	var bx1 := w - 40.0
	var base_y := h * 0.46
	var seg_w := (bx1 - bx0) / float(SEGS)
	var lit := frac * float(SEGS)
	for i in range(SEGS):
		var f := float(i) / float(SEGS - 1)
		var sh := lerpf(10.0, 40.0, pow(f, 1.3))
		var x := bx0 + seg_w * float(i)
		var col := seg_color(f)
		if float(i) < lit:
			var a := clampf(lit - float(i), 0.0, 1.0)
			if boost:
				col = col.lerp(Color("#a5f3fc"), 0.12 + 0.1 * sin(_t * 20.0 + float(i) * 0.5))
			_quad(x - 1.0, base_y - sh - 2.0, seg_w + 0.5, sh + 4.0, base_y, Color(col, 0.25 * a))
			_quad(x + 1.0, base_y - sh, seg_w - 3.0, sh, base_y, Color(col, a))
			_quad(x + 1.0, base_y - sh, seg_w - 3.0, 3.0, base_y, Color(1, 1, 1, 0.35 * a))
		else:
			_quad(x + 1.0, base_y - sh, seg_w - 3.0, sh, base_y, Color(col, 0.16))
	# Destello en la punta de la barra
	if lit > 0.5:
		var tipf := clampf(lit / float(SEGS), 0.0, 1.0)
		var tx := bx0 + seg_w * lit
		var th := lerpf(10.0, 40.0, pow(tipf, 1.3))
		var tp := _skew(Vector2(tx, base_y - th * 0.5), base_y)
		var fc := seg_color(tipf)
		draw_circle(tp, 9.0 + 3.0 * sin(_t * 14.0), Color(fc, 0.25))
		draw_circle(tp, 4.0, Color(1, 1, 1, 0.8))
		if hot:
			for k in range(5):
				var ang := _t * 3.0 + float(k) * TAU / 5.0
				draw_line(tp, tp + Vector2(cos(ang), sin(ang)) * (10.0 + 5.0 * sin(_t * 9.0 + k)), Color(1.0, 0.45, 0.3, 0.7), 1.5, true)
	# Escala bajo la barra
	for k in range(5):
		var v := k * 40
		var x2 := bx0 + (bx1 - bx0) * float(v) / MAX_KMH
		_text(str(v), Vector2(x2, base_y + 11.0), 9, Color(0.6, 0.7, 0.8, 0.8), HORIZONTAL_ALIGNMENT_CENTER)

	# ---- Zona inferior: MARCHA | VELOCIDAD | NITRO ----
	var row_y := h - 16.0
	# Marcha
	_text("MARCHA", Vector2(54.0, row_y - 28.0), 10, Color("#7dd3fc"))
	_text(gear_txt, Vector2(54.0, row_y), 30, Color("#fbbf24"), HORIZONTAL_ALIGNMENT_LEFT, 5, _ital)
	# Velocidad
	var num := "%d" % int(round(speed))
	var ncol := Color.WHITE if not hot else Color(1.0, 0.85, 0.8)
	_text(num, Vector2(w * 0.53, row_y + 2.0), 48, ncol, HORIZONTAL_ALIGNMENT_RIGHT, 7, _ital)
	_text("KM/H", Vector2(w * 0.53 + 8.0, row_y - 2.0), 16, Color("#7dd3fc"), HORIZONTAL_ALIGNMENT_LEFT, 0, _ital)
	# Nitro / turbo
	var nx := w * 0.70
	var nw := w - 70.0 - nx
	var label := "TURBO ACTIVO" if boost else ("MINI-TURBO" if drift else "NITRO / TURBO")
	var lcol := Color("#00f5d4") if boost else (Color("#fb923c") if drift else Color("#a78bfa"))
	_text(label, Vector2(nx, row_y - 18.0), 10, lcol)
	var nseg := 10
	for i in range(nseg):
		var sx := nx + nw * float(i) / float(nseg)
		var on := float(i) < _nitro_shown * float(nseg)
		var c2 := Color("#8b5cf6").lerp(Color("#22d3ee"), float(i) / float(nseg - 1))
		if boost:
			c2 = c2.lerp(Color.WHITE, 0.3 + 0.3 * sin(_t * 18.0 + i))
		_quad(sx, row_y - 10.0, nw / float(nseg) - 2.0, 9.0, row_y, Color(c2, 1.0 if on else 0.15))
