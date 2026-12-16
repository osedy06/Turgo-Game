class_name GameHUD
extends CanvasLayer

signal player_count_changed(human_count: int)
signal open_garage_pressed
signal close_garage_pressed
signal open_settings_pressed
signal garage_slot_selected(slot_index: int)
signal garage_appearance_changed(slot_index: int, appearance: Dictionary)
signal start_game_pressed
signal start_quick_race_pressed
signal start_random_race_pressed(config: Dictionary)
signal start_parking_pressed
signal start_cup_pressed
signal next_cup_act_pressed
signal season_changed(season_id: String)
signal start_selected_mode_pressed(config: Dictionary)
signal host_room_pressed(player_name: String, port: int)
signal join_room_pressed(ip: String, player_name: String, port: int)
signal leave_room_pressed
signal toggle_ready_pressed
signal host_start_room_pressed
signal room_config_changed(config: Dictionary)
signal back_to_menu_pressed
signal escape_pressed
signal bot_difficulty_changed(level: String)
signal option_hovered(index: int)
signal option_committed(index: int)
signal next_round_pressed
signal next_series_track_pressed
signal next_parkour_world_pressed(world_id: String)
signal retry_round_pressed
signal continue_endless_pressed
signal new_match_pressed

var _top_bar: MarginContainer
var _center_plate: PanelContainer
var _center_title: Label
static var _italic: FontVariation
var _round_label: Label
var _pieces_label: Label
var _weather_label: Label
var _timer_label: Label
var _score_label: Label
var _progress_bar: ProgressBar

var _leaderboard_panel: PanelContainer
var _leaderboard_vbox: VBoxContainer

var _title_overlay: Control
var _garage_panel: PanelContainer
var _garage_slot_btns: Array[Button] = []
var _garage_style_btns: Array[Button] = []
var _garage_wheel_btns: Array[Button] = []
var _garage_acc_btns: Array[Button] = []
var _garage_part_btns: Array = [] # piezas de tuneo (botones de encender/apagar)
var _garage_opt_btns: Dictionary = {} # "finish"/"livery" -> Array[Button]
var _garage_stat_bars: Array[ProgressBar] = []
var _garage_perk_lbl: Label
var _garage_active_slot: int = 0
var _garage_state: Dictionary = {
	"body": Color("#ff4d2e"),
	"secondary": Color("#f8fafc"),
	"neon": Color("#00f5d4"),
	"rim": Color("#e2e8f0"),
	"style": 0,
	"wheels": 0,
	"accessory": 0,
}
var _btn_1p: Button
var _btn_2p: Button
var _ctrl_lbl: Label
var _human_players: int = 1

# Hub navigation & mode selection state
var _hub_tab_modes_btn: Button
var _hub_tab_rooms_btn: Button
var _hub_modes_view: Control
var _hub_rooms_view: Control
var _hub_status_badge: Label

const THEME_DEFS: Array[Dictionary] = [
	{"id": "desierto", "label": "🏜️ Desierto", "col": Color("#fb923c")},
	{"id": "forestal", "label": "🏔️ Montaña", "col": Color("#22c55e")},
	{"id": "hielo", "label": "❄️ Hielo", "col": Color("#38bdf8")},
	{"id": "lava", "label": "🌋 Volcánica", "col": Color("#f97316")},
	{"id": "agua", "label": "🌊 Acuático", "col": Color("#06b6d4")},
	{"id": "espacio", "label": "🌌 Espacial", "col": Color("#c084fc")},
	{"id": "cielo", "label": "☁️ Cielo", "col": Color("#facc15")},
	{"id": "nieve", "label": "🌨️ Nieve", "col": Color("#bae6fd")},
	{"id": "hierba", "label": "🌿 Hierba", "col": Color("#4ade80")},
	{"id": "futurista", "label": "⚡ Futurista", "col": Color("#00f5d4")},
]

var _selected_mode: String = "random_circuit"
var _bot_difficulty: String = "normal"
var _diff_btns: Dictionary = {} # level -> Button
var _selected_season: String = "desierto"
var _parkour_unlocked: Array[String] = ["desierto"]
var _parkour_completed: Array[String] = []
var _next_parkour_world_id: String = ""
var _rand_length: int = 24
var _rand_tracks: int = 3
var _rand_style: String = "circuit"
var _rand_gearbox: String = "auto"
var _gear_btns: Dictionary = {}
var _park_count: int = 5 # puestos que cada jugador debe completar
var _park_btns: Dictionary = {}
var _parking_opts_box: PanelContainer
var _pk_route: String = "climb" # "climb" = Ascenso mortal · "marathon" = Maratón 30 CP
var _route_btns: Dictionary = {}
var _parkour_opts_box: PanelContainer
var _hub_theme_badge: Label
var _summary_world_lbl: Label
var _summary_mode_lbl: Label
var _season_btns: Dictionary = {} # season_id -> Button
var _room_season_btns: Dictionary = {} # season_id -> Button
var _mode_card_panels: Dictionary = {} # mode_id -> PanelContainer
var _mode_card_btns: Dictionary = {} # mode_id -> Button
var _mode_card_accents: Dictionary = {} # mode_id -> Color
var _random_opts_box: PanelContainer
var _mode_hint_lbl: Label
var _len_btns: Dictionary = {} # int -> Button
var _tracks_btns: Dictionary = {} # int -> Button
var _style_btns: Dictionary = {} # String -> Button
var _seed_input: LineEdit

# Multiplayer Room / Lobby UI
var _room_name_input: LineEdit
var _room_ip_input: LineEdit
var _room_port_input: LineEdit
var _room_host_btn: Button
var _room_join_btn: Button
var _room_leave_btn: Button
var _room_status_lbl: Label
var _room_slots_vbox: VBoxContainer
var _room_mode_btns: Dictionary = {}
var _room_rand_row: HBoxContainer
var _room_len_btns: Dictionary = {}
var _room_tracks_btns: Dictionary = {}
var _room_style_btns: Dictionary = {}
var _room_ready_btn: Button
var _room_start_btn: Button
var _room_connected: bool = false
var _room_is_host: bool = false
var _room_cfg: Dictionary = {"mode": "random_circuit", "length": 24, "tracks": 3, "style": "balanced", "season": "cielo", "seed": 0}

var _build_panel: PanelContainer
var _build_header: Label
var _cards_hbox: HBoxContainer
var _confirm_btn: Button
var _card_buttons: Array[Button] = []
var _current_options: Array[Dictionary] = []
var _selected_index: int = 0

var _countdown_label: Label
var _race_panel: PanelContainer
var _speed_label: Label
var _gauge: Speedometer
var _status_label: Label
var _item_panel: PanelContainer
var _item_label: Label

var _park_panel: PanelContainer
var _park_label: Label
var _park_bar: ProgressBar
var _toast_label: Label
var _toast_tween: Tween

var _modal_overlay: Control
var _modal_title: Label
var _modal_body: Label
var _modal_btn_primary: Button
var _modal_btn_secondary: Button
var _modal_mode: String = ""


func _ready() -> void:
	_build_ui()
	_set_human_players(1)
	show_title_screen()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	if event.keycode == KEY_ESCAPE:
		# main.gd decide: en partida abre la pausa, en menús vuelve al inicio.
		escape_pressed.emit()
		return

	if _build_panel.visible:
		if event.keycode == KEY_1 and _current_options.size() >= 1:
			_select_card(0)
		elif event.keycode == KEY_2 and _current_options.size() >= 2:
			_select_card(1)
		elif event.keycode == KEY_3 and _current_options.size() >= 3:
			_select_card(2)
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			if _selected_index >= 0 and _selected_index < _current_options.size() and _current_options[_selected_index].get("valid", false):
				option_committed.emit(_selected_index)
	elif _modal_overlay.visible and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		_on_modal_primary()


func show_title_screen() -> void:
	_top_bar.visible = false
	_leaderboard_panel.visible = false
	_build_panel.visible = false
	_countdown_label.visible = false
	_race_panel.visible = false
	_item_panel.visible = false
	_park_panel.visible = false
	_toast_label.visible = false
	_modal_overlay.visible = false
	_garage_panel.visible = false
	_title_overlay.visible = true


func show_garage(slot_index: int, current_appearance: Dictionary) -> void:
	_title_overlay.visible = false
	_top_bar.visible = false
	_leaderboard_panel.visible = false
	_build_panel.visible = false
	_countdown_label.visible = false
	_race_panel.visible = false
	_item_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = false
	_garage_panel.visible = true
	sync_garage_state(slot_index, current_appearance)


func sync_garage_state(slot_index: int, appearance: Dictionary) -> void:
	_garage_active_slot = slot_index
	_garage_state = appearance.duplicate()
	for i in range(_garage_slot_btns.size()):
		_garage_slot_btns[i].add_theme_stylebox_override("normal", _toggle_style(i == slot_index, Color("#ff4d2e") if i == 0 else Color("#38bdf8")))
	var st_idx: int = int(_garage_state.get("style", 0))
	for i in range(_garage_style_btns.size()):
		_garage_style_btns[i].add_theme_stylebox_override("normal", _toggle_style(i == st_idx, Color("#ffd166")))
	var wh_idx: int = int(_garage_state.get("wheels", 0))
	for i in range(_garage_wheel_btns.size()):
		_garage_wheel_btns[i].add_theme_stylebox_override("normal", _toggle_style(i == wh_idx, Color("#00f5d4")))
	var ac_idx: int = int(_garage_state.get("accessory", 0))
	for i in range(_garage_acc_btns.size()):
		_garage_acc_btns[i].add_theme_stylebox_override("normal", _toggle_style(i == ac_idx, Color("#ec4899")))
	for key in _garage_opt_btns.keys():
		var sel: int = int(_garage_state.get(key, 0))
		var btns: Array = _garage_opt_btns[key]
		for i in range(btns.size()):
			(btns[i] as Button).add_theme_stylebox_override("normal", _toggle_style(i == sel, Color("#a855f7")))
	var parts_mask: int = int(_garage_state.get("parts", 0))
	for i in range(_garage_part_btns.size()):
		(_garage_part_btns[i] as Button).add_theme_stylebox_override("normal", _toggle_style((parts_mask & (1 << i)) != 0, Color("#f97316")))
	_update_garage_class_card(st_idx)


func show_build_phase(round_num: int, max_rounds: int, endless: bool, builder_name: String, builder_color: Color, pick_num: int, picks_total: int, options: Array[Dictionary]) -> void:
	_title_overlay.visible = false
	_modal_overlay.visible = false
	_countdown_label.visible = false
	_race_panel.visible = false
	_item_panel.visible = false
	_park_panel.visible = false
	_top_bar.visible = true
	_leaderboard_panel.visible = true
	_build_panel.visible = true

	var round_txt := "RONDA %d (∞)" % round_num if endless else "RONDA %d / %d" % [round_num, max_rounds]
	_round_label.text = round_txt
	_build_header.text = "TURNO DE %s  •  Pieza %d/%d   (1/2/3 previsualizar · Clic/Enter colocar · Q/E rotar)" % [builder_name.to_upper(), pick_num, picks_total]
	_build_header.add_theme_color_override("font_color", builder_color.lightened(0.2))

	_current_options = options
	_rebuild_option_cards()

	var first_valid := 0
	for i in range(options.size()):
		if options[i].get("valid", false):
			first_valid = i
			break
	_select_card(first_valid)


func hide_build_panel() -> void:
	_build_panel.visible = false


func show_countdown(text: String, color: Color = Color("#ffd166")) -> void:
	_title_overlay.visible = false
	_build_panel.visible = false
	_modal_overlay.visible = false
	_top_bar.visible = true
	_leaderboard_panel.visible = true
	_race_panel.visible = true
	_item_panel.visible = false
	_countdown_label.visible = true
	_countdown_label.text = text
	_countdown_label.add_theme_color_override("font_color", color)

	_countdown_label.scale = Vector2(1.45, 1.45)
	_countdown_label.pivot_offset = _countdown_label.size * 0.5
	var tw := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(_countdown_label, "scale", Vector2.ONE, 0.28)


func hide_countdown() -> void:
	_countdown_label.visible = false


func show_race_phase() -> void:
	_title_overlay.visible = false
	_build_panel.visible = false
	_modal_overlay.visible = false
	_top_bar.visible = true
	_leaderboard_panel.visible = true
	_race_panel.visible = true
	_item_panel.visible = false


func show_toast(text: String, color: Color = Color("#00f5d4")) -> void:
	_toast_label.text = text
	_toast_label.add_theme_color_override("font_color", color)
	_toast_label.visible = true
	_toast_label.modulate = Color(1, 1, 1, 1)
	if is_instance_valid(_toast_tween):
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.65)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.45)
	_toast_tween.tween_callback(func(): _toast_label.visible = false)


func update_leaderboard(entries: Array[Dictionary]) -> void:
	for c in _leaderboard_vbox.get_children():
		c.queue_free()

	var header := _make_label("🏆 PUNTOS ACUMULADOS", 12, Color("#94a3b8"))
	_leaderboard_vbox.add_child(header)

	var medals := ["🥇", "🥈", "🥉", "4°"]
	for i in range(entries.size()):
		var e := entries[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_leaderboard_vbox.add_child(row)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(12, 16)
		swatch.color = e["color"]
		row.add_child(swatch)

		var badge: String = medals[i] if i < medals.size() else "%d°" % (i + 1)
		var state_suffix: String = e.get("status", "")
		var lbl := _make_label("%s %s %s" % [badge, e["name"], state_suffix], 14, Color.WHITE)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)

		var pts := _make_label("%d pts" % int(e["score"]), 14, Color("#ffd166"))
		row.add_child(pts)


func update_top_stats(round_num: int, max_rounds: int, endless: bool, piece_count: int, lead_score: int, elapsed: float, progress: float) -> void:
	_round_label.text = "PISTA %d (∞)" % round_num if endless else "PISTA %d / %d" % [round_num, max_rounds]
	_pieces_label.text = "TRAMOS: %d" % piece_count
	_score_label.text = "LÍDER: %d pts" % lead_score
	_timer_label.text = "%.1fs" % elapsed
	_timer_label.add_theme_color_override("font_color", Color.WHITE)
	_progress_bar.value = progress * 100.0
	_set_center_title("CARRERA", progress)


func update_driving_stats(lap_text: String, info_text: String, best_lap_text: String, elapsed: float, progress: float) -> void:
	_round_label.text = lap_text
	_pieces_label.text = info_text
	_score_label.text = best_lap_text
	_timer_label.text = "%.1fs" % elapsed
	_timer_label.add_theme_color_override("font_color", Color.WHITE)
	_progress_bar.value = progress * 100.0
	_set_center_title("CARRERA", progress)


func update_parkour_stats(cp_cur: int, cp_total: int, falls: int, elapsed: float, progress: float, cur_m: float = -1.0, top_m: float = 0.0, best_m: float = 0.0) -> void:
	_round_label.text = "🎢 PARKOUR EXTREMO"
	_pieces_label.text = "CP: %d / %d" % [cp_cur, cp_total]
	_score_label.text = "💥 %d · [R]" % falls
	if cur_m >= 0.0:
		# Barra de avance en metros subidos (Edu): en vez del tiempo
		_timer_label.text = "⛰ %d / %d m" % [int(cur_m), int(top_m)]
		_timer_label.tooltip_text = "Récord de esta partida: %d m" % int(best_m)
	else:
		_timer_label.text = "⏱ %.1fs" % elapsed
	_timer_label.add_theme_color_override("font_color", Color("#f9a8d4"))
	_progress_bar.value = progress * 100.0
	_set_center_title("PARKOUR", progress)


func update_weather_badge(text: String, accent: Color) -> void:
	if _weather_label:
		_weather_label.text = text
		_weather_label.add_theme_color_override("font_color", accent)


func update_collapse_stats(alive_count: int, tiles_left: int, lead_score: int, elapsed: float) -> void:
	_round_label.text = "👑 ACTO 3 FINAL: ISLA EN COLAPSO"
	_pieces_label.text = "VIVOS: %d · LOSAS: %d" % [alive_count, tiles_left]
	_score_label.text = "LÍDER: %d pts" % lead_score
	_timer_label.text = "%.1fs" % elapsed
	_timer_label.add_theme_color_override("font_color", Color("#ef4444"))
	_progress_bar.value = clampf((float(tiles_left) / 37.0) * 100.0, 0.0, 100.0)
	_set_center_title("COLAPSO", -1.0)


func update_parking_stats(claimed: int, total_spots: int, lead_score: int, time_left: float, own_mode: bool = false) -> void:
	_round_label.text = "🅿️ PARQUEO DE RETOS" if own_mode else "FASE 1: PARQUEO CAÓTICO (4 AUTOS)"
	_pieces_label.text = ("TUS PUESTOS: %d / %d" if own_mode else "OCUPADOS: %d / %d") % [claimed, total_spots]
	_score_label.text = "LÍDER: %d pts" % lead_score
	_timer_label.text = "⏱ %.1fs" % maxf(0.0, time_left)
	_timer_label.add_theme_color_override("font_color", Color("#ef4444") if time_left <= 15.0 else Color("#ffd166"))
	_progress_bar.value = clampf((float(claimed) / float(maxi(1, total_spots))) * 100.0, 0.0, 100.0)
	_set_center_title("PARQUEO", -1.0)


func update_parking_lock(active_spot: ParkingSpot) -> void:
	if not is_instance_valid(active_spot):
		_park_panel.visible = false
		return
	_park_panel.visible = true
	if active_spot.is_contested:
		_park_label.text = "⚔️ %s — ¡EN DISPUTA! ¡Empuja fuera al rival!" % active_spot.spot_name.to_upper()
		_park_label.add_theme_color_override("font_color", Color("#ef4444"))
		_park_bar.value = active_spot.park_progress * 100.0
	elif active_spot.is_misaligned:
		_park_label.text = "🅿️ %s — ¡MÉTETE DERECHO EN LA BAHÍA!" % active_spot.spot_name.to_upper()
		_park_label.add_theme_color_override("font_color", Color("#facc15"))
		_park_bar.value = active_spot.park_progress * 100.0
	elif active_spot.is_too_fast:
		_park_label.text = "🅿️ %s — ¡FRENA PARA ESTACIONAR!" % active_spot.spot_name.to_upper()
		_park_label.add_theme_color_override("font_color", Color("#fb923c"))
		_park_bar.value = active_spot.park_progress * 100.0
	else:
		var pct := int(round(active_spot.park_progress * 100.0))
		_park_label.text = "🅿️ %s — ASEGURANDO PARQUEO... %d%%" % [active_spot.spot_name.to_upper(), pct]
		_park_label.add_theme_color_override("font_color", Color("#00f5d4"))
		_park_bar.value = active_spot.park_progress * 100.0


func update_live_position(position: int, total: int) -> void:
	# Posición en vivo durante la carrera (1° … N°). position <= 0 oculta el panel.
	if position <= 0 or total <= 1:
		_item_panel.visible = false
		return
	_item_panel.visible = true
	_item_label.text = "POSICIÓN  %d° / %d" % [position, total]
	var col := Color("#ffd166") if position == 1 else (Color("#e2e8f0") if position <= 2 else Color("#94a3b8"))
	_item_label.add_theme_color_override("font_color", col)


func update_telemetry(speed_kmh: float, is_boost: bool, is_drift: bool, drift_ready: bool, is_ice: bool, gear: int = 0, manual: bool = false, nitro: float = 0.0) -> void:
	var gear_txt := ""
	if gear > 0:
		gear_txt = "   %s%d" % ["M" if manual else "A", gear]
	_speed_label.text = "%03d KM/H%s" % [int(round(speed_kmh)), gear_txt]
	if _gauge != null:
		_gauge.set_values(speed_kmh, ("%s%d" % ["M" if manual else "A", gear]) if gear > 0 else "", is_boost, is_drift, nitro)
	if is_boost:
		_status_label.text = "⚡ ¡TURBO ACTIVO!"
		_status_label.add_theme_color_override("font_color", Color("#00f5d4"))
	elif is_ice:
		_status_label.text = "❄ SUPERFICIE DE HIELO"
		_status_label.add_theme_color_override("font_color", Color("#7bdff2"))
	elif is_drift and drift_ready:
		_status_label.text = "🔥 MINI-TURBO LISTO (suelta Derrape)"
		_status_label.add_theme_color_override("font_color", Color("#ffd166"))
	elif is_drift:
		_status_label.text = "💨 DERRAPANDO..."
		_status_label.add_theme_color_override("font_color", Color("#fb923c"))
	else:
		if _human_players == 2:
			_status_label.text = "J1: WASD+Espacio · J2: Flechas+Ctrl/Enter · C: Zoom"
		else:
			_status_label.text = "WASD/Flechas · Espacio: Derrape · V: Vista · C/Rueda: Zoom · R: Reaparecer · M: Música · Esc: Pausa"
		_status_label.add_theme_color_override("font_color", Color("#cbd5e1"))


func show_competitive_round_result(round_num: int, summary_lines: String) -> void:
	_countdown_label.visible = false
	_build_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = true
	_modal_mode = "round_win"

	_modal_title.text = "🏁 FIN DE LA RONDA %d" % round_num
	_modal_title.add_theme_color_override("font_color", Color("#2ec4b6"))
	_modal_body.text = summary_lines
	_modal_btn_primary.text = "SIGUIENTE RONDA [Enter]"
	_modal_btn_secondary.text = "REPETIR ESTA PISTA"
	_modal_btn_secondary.visible = true


func show_match_end(winner_name: String, podium_text: String, piece_count: int) -> void:
	_countdown_label.visible = false
	_build_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = true
	_modal_mode = "match_end"

	_modal_title.text = "🏆 ¡GANÓ %s!" % winner_name.to_upper()
	_modal_title.add_theme_color_override("font_color", Color("#ffd166"))
	_modal_body.text = "%s\n\nPiezas totales en el circuito: %d" % [podium_text, piece_count]
	_modal_btn_primary.text = "SEGUIR EN MODO INFINITO"
	_modal_btn_secondary.text = "MENÚ DE MODOS"
	_modal_btn_secondary.visible = true


func show_quick_race_result(winner_name: String, podium_text: String) -> void:
	_countdown_label.visible = false
	_build_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = true
	_modal_mode = "quick_end"

	_modal_title.text = "🏁 ¡GANÓ %s!" % winner_name.to_upper()
	_modal_title.add_theme_color_override("font_color", Color("#ffd166"))
	_modal_body.text = "Mega Circuito completado:\n\n%s" % podium_text
	_modal_btn_primary.text = "CORRER OTRA VEZ [Enter]"
	_modal_btn_secondary.text = "VOLVER AL HUB"
	_modal_btn_secondary.visible = true


func show_parkour_result(winner_name: String, summary_text: String, next_world_id: String = "", next_world_label: String = "") -> void:
	_countdown_label.visible = false
	_build_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = true
	_next_parkour_world_id = next_world_id
	_modal_mode = "parkour_next" if next_world_id != "" else "parkour_end"

	_modal_title.text = "🎢 ¡PARKOUR COMPLETADO — %s!" % winner_name.to_upper()
	_modal_title.add_theme_color_override("font_color", Color("#f472b6"))
	_modal_body.text = summary_text
	if next_world_id != "":
		_modal_btn_primary.text = "🔓 SIGUIENTE: %s [Enter]" % next_world_label
	else:
		_modal_btn_primary.text = "🎢 REPETIR PARKOUR [Enter]"
	_modal_btn_secondary.text = "VOLVER AL HUB"
	_modal_btn_secondary.visible = true


func show_race_series_round_result(track_num: int, total_tracks: int, summary_lines: String, seed_val: int, record_line: String = "") -> void:
	_countdown_label.visible = false
	_build_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = true
	_modal_mode = "series_next"

	_modal_title.text = "🏁 FIN DE LA PISTA %d / %d" % [track_num, total_tracks]
	_modal_title.add_theme_color_override("font_color", Color("#38bdf8"))
	var rec_block := ("\n" + record_line) if not record_line.is_empty() else ""
	_modal_body.text = "Semilla #%d%s\n\n%s" % [seed_val, rec_block, summary_lines]
	_modal_btn_primary.text = "▶ SIGUIENTE PISTA (%d/%d) [Enter]" % [track_num + 1, total_tracks]
	_modal_btn_secondary.text = "VOLVER AL HUB"
	_modal_btn_secondary.visible = true


func show_random_race_result(winner_name: String, podium_text: String, seed_val: int, record_line: String = "", total_tracks: int = 1) -> void:
	_countdown_label.visible = false
	_build_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = true
	_modal_mode = "random_end"

	if total_tracks > 1:
		_modal_title.text = "🏆 ¡CAMPEÓN (%d PISTAS): %s!" % [total_tracks, winner_name.to_upper()]
		_modal_title.add_theme_color_override("font_color", Color("#ffd166"))
	else:
		_modal_title.text = "🏁 ¡GANÓ %s!" % winner_name.to_upper()
		_modal_title.add_theme_color_override("font_color", Color("#38bdf8"))
	var rec_block := ("\n" + record_line) if not record_line.is_empty() else ""
	_modal_body.text = "Carrera completada  (Semilla #%d)%s\n\n%s" % [seed_val, rec_block, podium_text]
	_modal_btn_primary.text = "🏁 NUEVA CARRERA [Enter]"
	_modal_btn_secondary.text = "VOLVER AL HUB"
	_modal_btn_secondary.visible = true


func show_cup_act_result(act_num: int, next_act_title: String, summary_text: String) -> void:
	_countdown_label.visible = false
	_build_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = true
	_modal_mode = "cup_next"

	_modal_title.text = "👑 COPA TURBO CHAOS — FIN ACTO %d / 3" % act_num
	_modal_title.add_theme_color_override("font_color", Color("#ffd166"))
	_modal_body.text = "%s\n\nSiguiente prueba: %s" % [summary_text, next_act_title]
	_modal_btn_primary.text = "▶ SIGUIENTE ACTO [Enter]"
	_modal_btn_secondary.text = "VOLVER AL HUB"
	_modal_btn_secondary.visible = true


func show_cup_champion_result(winner_name: String, podium_text: String) -> void:
	_countdown_label.visible = false
	_build_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = true
	_modal_mode = "cup_end"

	_modal_title.text = "🏆 ¡CAMPEÓN DE LA COPA: %s!" % winner_name.to_upper()
	_modal_title.add_theme_color_override("font_color", Color("#ffd166"))
	_modal_body.text = "Clasificación Final tras los 3 Actos:\n\n%s" % podium_text
	_modal_btn_primary.text = "👑 NUEVA COPA TURBO CHAOS [Enter]"
	_modal_btn_secondary.text = "VOLVER AL HUB"
	_modal_btn_secondary.visible = true


func show_parking_competition_result(winner_name: String, podium_text: String, claimed: int, total: int) -> void:
	_countdown_label.visible = false
	_build_panel.visible = false
	_park_panel.visible = false
	_modal_overlay.visible = true
	_modal_mode = "parking_end"

	_modal_title.text = "🅿️ ¡GANÓ %s!" % winner_name.to_upper()
	_modal_title.add_theme_color_override("font_color", Color("#ffd166"))
	_modal_body.text = "Parqueos ocupados: %d / %d\n\n%s" % [claimed, total, podium_text]
	_modal_btn_primary.text = "REVANCHA FASE 1 [Enter]"
	_modal_btn_secondary.text = "MENÚ DE MODOS"
	_modal_btn_secondary.visible = true


func _set_bot_difficulty(level: String) -> void:
	_bot_difficulty = level
	var cols := {"facil": Color("#4ade80"), "normal": Color("#38bdf8"), "dificil": Color("#f43f5e")}
	for k in _diff_btns.keys():
		(_diff_btns[k] as Button).add_theme_stylebox_override("normal", _toggle_style(str(k) == level, cols.get(k, Color.WHITE)))
	bot_difficulty_changed.emit(level)


func _set_human_players(count: int) -> void:
	_human_players = count
	if _btn_1p and _btn_2p:
		_btn_1p.add_theme_stylebox_override("normal", _toggle_style(count == 1, Color("#38bdf8")))
		_btn_2p.add_theme_stylebox_override("normal", _toggle_style(count == 2, Color("#f97316")))
	if _ctrl_lbl:
		if count == 2:
			_ctrl_lbl.text = "J1 (Rojo): WASD + Espacio (Derrape) o Mando 1   •   J2 (Azul): Flechas + Enter/Ctrl (Derrape) o Mando 2\nC / Rueda: Zoom   •   Esc / Start: Pausa"
		else:
			_ctrl_lbl.text = "J1 (Rojo): WASD o Flechas + Espacio (Derrape) o Mando (RT/LT, stick, RB derrape, A salto)\nC / Rueda: Zoom   •   R / Select: Reaparecer   •   Esc / Start: Pausa"
	player_count_changed.emit(count)


func _rebuild_option_cards() -> void:
	for c in _cards_hbox.get_children():
		c.queue_free()
	_card_buttons.clear()

	for i in range(_current_options.size()):
		var opt := _current_options[i]
		var valid: bool = opt.get("valid", true)
		var accent: Color = opt.get("color", Color("#38bdf8"))

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(280, 118)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.disabled = not valid
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

		var status_str := "" if valid else "\n[BLOQUEADA: choca con la pista]"
		btn.text = "[%d]  %s  (%s)\n%s%s" % [i + 1, opt["name"], opt["tag"], opt["desc"], status_str]
		btn.add_theme_font_size_override("font_size", 15)
		btn.add_theme_color_override("font_color", Color.WHITE if valid else Color("#94a3b8"))
		btn.add_theme_stylebox_override("normal", _card_style(accent, false, valid))
		btn.add_theme_stylebox_override("hover", _card_style(accent, true, valid))
		btn.add_theme_stylebox_override("pressed", _card_style(accent, true, valid))
		btn.add_theme_stylebox_override("disabled", _card_style(Color("#475569"), false, false))

		var idx := i
		btn.mouse_entered.connect(func(): _select_card(idx))
		btn.pressed.connect(func(): option_committed.emit(idx))

		_cards_hbox.add_child(btn)
		_card_buttons.append(btn)


func _select_card(index: int) -> void:
	if index < 0 or index >= _current_options.size():
		return
	_selected_index = index
	for i in range(_card_buttons.size()):
		var opt := _current_options[i]
		var valid: bool = opt.get("valid", true)
		var accent: Color = opt.get("color", Color("#38bdf8"))
		_card_buttons[i].add_theme_stylebox_override("normal", _card_style(accent, i == _selected_index, valid))
	_confirm_btn.disabled = not _current_options[index].get("valid", false)
	option_hovered.emit(index)


func _on_modal_primary() -> void:
	match _modal_mode:
		"round_win":
			next_round_pressed.emit()
		"match_end":
			continue_endless_pressed.emit()
		"parking_end":
			start_parking_pressed.emit()
		"quick_end":
			start_quick_race_pressed.emit()
		"series_next":
			next_series_track_pressed.emit()
		"random_end":
			start_random_race_pressed.emit({
				"mode": "random_circuit",
				"length": _rand_length,
				"tracks": _rand_tracks,
				"style": _rand_style,
				"gearbox": _rand_gearbox,
				"season": _selected_season,
				"seed": 0,
			})
		"cup_next":
			next_cup_act_pressed.emit()
		"cup_end":
			start_cup_pressed.emit()
		"parkour_next":
			next_parkour_world_pressed.emit(_next_parkour_world_id)
		"parkour_end":
			start_selected_mode_pressed.emit({"mode": "gta_parkour", "season": _selected_season, "route": _pk_route})


func _on_modal_secondary() -> void:
	match _modal_mode:
		"round_fail":
			next_round_pressed.emit()
		"round_win":
			retry_round_pressed.emit()
		"match_end", "parking_end", "quick_end", "random_end", "series_next", "cup_next", "cup_end", "parkour_end", "parkour_next":
			back_to_menu_pressed.emit()


func _build_ui() -> void:
	# 1. Top Stats Bar
	_top_bar = MarginContainer.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.add_theme_constant_override("margin_left", 18)
	_top_bar.add_theme_constant_override("margin_right", 18)
	_top_bar.add_theme_constant_override("margin_top", 14)
	add_child(_top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	_top_bar.add_child(top_hbox)

	var menu_btn := _make_action_button("≡  MENÚ", Color("#cbd5e1"))
	menu_btn.custom_minimum_size = Vector2(110, 44)
	_style_hud_button(menu_btn, Color("#38bdf8"))
	menu_btn.pressed.connect(func(): back_to_menu_pressed.emit())
	top_hbox.add_child(menu_btn)

	var left_pill := _make_hud_plate(Color(0.05, 0.08, 0.14, 0.88), Color("#f59e0b"), 2)
	top_hbox.add_child(left_pill)
	var left_row := HBoxContainer.new()
	left_row.add_theme_constant_override("separation", 16)
	left_pill.add_child(left_row)
	_round_label = _make_label("PISTA 1 / 3", 16, Color("#ffd166"))
	_pieces_label = _make_label("TRAMOS: 24", 15, Color("#e2e8f0"))
	left_row.add_child(_round_label)
	left_row.add_child(_pieces_label)

	# Espacio libre: el cartel central va aparte, anclado arriba al centro
	var mid_space := Control.new()
	mid_space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_hbox.add_child(mid_space)
	_center_plate = _make_hud_plate(Color(), Color("#22d3ee"), 2, true)
	_center_plate.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_center_plate.offset_left = -165
	_center_plate.offset_right = 165
	_center_plate.offset_top = 10
	_center_plate.offset_bottom = 10
	_center_plate.grow_vertical = Control.GROW_DIRECTION_END
	_center_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center_plate)
	var mid_row := VBoxContainer.new()
	mid_row.add_theme_constant_override("separation", 0)
	mid_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_center_plate.add_child(mid_row)
	_center_title = _make_label("INICIO", 34, Color("#f1f5f9"))
	_center_title.add_theme_font_override("font", hud_italic_font())
	_center_title.add_theme_constant_override("outline_size", 8)
	_center_title.add_theme_color_override("font_outline_color", Color("#0b1220"))
	_center_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid_row.add_child(_center_title)
	_progress_bar = ProgressBar.new()
	_progress_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_bar.custom_minimum_size = Vector2(150, 6)
	_progress_bar.max_value = 100.0
	_progress_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("#1e293b")
	bar_bg.set_corner_radius_all(3)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color("#00f5d4")
	bar_fill.set_corner_radius_all(3)
	_progress_bar.add_theme_stylebox_override("background", bar_bg)
	_progress_bar.add_theme_stylebox_override("fill", bar_fill)
	_timer_label = _make_label("0.0s", 18, Color.WHITE)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.add_theme_constant_override("outline_size", 5)
	_timer_label.add_theme_color_override("font_outline_color", Color("#0b1220"))
	mid_row.add_child(_timer_label)
	mid_row.add_child(_progress_bar)

	var weather_pill := _make_hud_plate(Color(0.05, 0.08, 0.14, 0.88), Color("#fb923c"), 2)
	top_hbox.add_child(weather_pill)
	_weather_label = _make_label("🏜️ CAÑÓN DEL DESIERTO", 13, Color("#ffd166"))
	weather_pill.add_child(_weather_label)

	var right_pill := _make_hud_plate(Color(0.05, 0.08, 0.14, 0.88), Color("#38bdf8"), 2)
	top_hbox.add_child(right_pill)
	_score_label = _make_label("LÍDER: 0 pts", 16, Color("#38bdf8"))
	right_pill.add_child(_score_label)

	# Live 4-Car Leaderboard (Top-Left below bar)
	_leaderboard_panel = _make_hud_plate(Color(0.06, 0.09, 0.16, 0.84), Color("#334155"), 1)
	_leaderboard_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_leaderboard_panel.offset_left = 18
	_leaderboard_panel.offset_right = 246
	_leaderboard_panel.offset_top = 74
	_leaderboard_panel.offset_bottom = 205
	add_child(_leaderboard_panel)

	_leaderboard_vbox = VBoxContainer.new()
	_leaderboard_vbox.add_theme_constant_override("separation", 5)
	_leaderboard_panel.add_child(_leaderboard_vbox)

	# Floating Toast Notification
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -380
	_toast_label.offset_right = 380
	_toast_label.offset_top = 124
	_toast_label.offset_bottom = 174
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 25)
	_toast_label.add_theme_constant_override("outline_size", 7)
	_toast_label.add_theme_color_override("font_outline_color", Color("#0f172a"))
	_toast_label.visible = false
	add_child(_toast_label)

	# 2. Countdown Center Label
	_countdown_label = Label.new()
	_countdown_label.set_anchors_preset(Control.PRESET_CENTER)
	_countdown_label.offset_left = -300
	_countdown_label.offset_right = 300
	_countdown_label.offset_top = -80
	_countdown_label.offset_bottom = 80
	_countdown_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_label.add_theme_font_size_override("font_size", 82)
	_countdown_label.add_theme_constant_override("outline_size", 12)
	_countdown_label.add_theme_color_override("font_outline_color", Color("#0f172a"))
	add_child(_countdown_label)

	# 3. Parking Lock-In Progress Panel (Bottom-Center)
	_park_panel = _make_hud_plate(Color(0.06, 0.09, 0.16, 0.92), Color("#00f5d4"), 2)
	_park_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_park_panel.offset_left = -260
	_park_panel.offset_right = 260
	_park_panel.offset_top = -124
	_park_panel.offset_bottom = -38
	_park_panel.visible = false
	add_child(_park_panel)

	var park_vbox := VBoxContainer.new()
	park_vbox.add_theme_constant_override("separation", 8)
	_park_panel.add_child(park_vbox)
	_park_label = _make_label("ESTACIONANDO...", 16, Color("#00f5d4"))
	_park_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	park_vbox.add_child(_park_label)

	_park_bar = ProgressBar.new()
	_park_bar.custom_minimum_size = Vector2(380, 20)
	_park_bar.max_value = 100.0
	_park_bar.show_percentage = false
	_park_bar.add_theme_stylebox_override("background", bar_bg)
	_park_bar.add_theme_stylebox_override("fill", bar_fill)
	park_vbox.add_child(_park_bar)

	# 4. Race Telemetry Bottom-Right (Cyber-Neon Speedometer!)
	_race_panel = _make_hud_plate(Color(0.04, 0.08, 0.15, 0.88), Color("#00f5d4"), 2)
	_race_panel.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_race_panel.offset_left = -470
	_race_panel.offset_right = -14
	_race_panel.offset_top = -212
	_race_panel.offset_bottom = -152
	add_child(_race_panel)

	var race_vbox := VBoxContainer.new()
	race_vbox.add_theme_constant_override("separation", 2)
	_race_panel.add_child(race_vbox)
	_speed_label = _make_label("000 KM/H", 38, Color("#22d3ee"))
	_speed_label.add_theme_constant_override("outline_size", 6)
	_speed_label.add_theme_color_override("font_outline_color", Color("#082f49"))
	_speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label = _make_label("WASD · Espacio: Derrape · Shift/F: Salto · V: Vista · C: Zoom · R: Reiniciar", 12, Color("#cbd5e1"))
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# Ajusta el texto de ayuda en varias líneas para que el panel no se salga de la pantalla.
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_race_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	race_vbox.add_child(_speed_label)
	race_vbox.add_child(_status_label)
	# El número de texto lo reemplaza el velocímetro neón de abajo a la derecha
	_speed_label.visible = false
	_gauge = Speedometer.new()
	_gauge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_gauge.offset_left = -470
	_gauge.offset_right = -14
	_gauge.offset_top = -144
	_gauge.offset_bottom = -14
	_gauge.follow = _race_panel
	add_child(_gauge)

	# 4B. Live race position pill (Bottom-Left)
	_item_panel = _make_hud_plate(Color(0.06, 0.09, 0.16, 0.88), Color("#a855f7"), 2)
	_item_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_item_panel.offset_left = 18
	_item_panel.offset_right = 270
	_item_panel.offset_top = -84
	_item_panel.offset_bottom = -18
	_item_panel.visible = false
	add_child(_item_panel)

	_item_label = _make_label("POSICIÓN  1° / 4", 22, Color("#ffd166"))
	_item_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_item_panel.add_child(_item_label)

	# 5. Build Phase Panel (Bottom)
	_build_panel = _make_hud_plate(Color(0.06, 0.09, 0.16, 0.90), Color("#38bdf8"), 2)
	_build_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_build_panel.offset_left = 24
	_build_panel.offset_right = -24
	_build_panel.offset_top = -226
	_build_panel.offset_bottom = -18
	add_child(_build_panel)

	var build_vbox := VBoxContainer.new()
	build_vbox.add_theme_constant_override("separation", 10)
	_build_panel.add_child(build_vbox)

	var header_row := HBoxContainer.new()
	build_vbox.add_child(header_row)
	_build_header = _make_label("FASE DE CONSTRUCCIÓN", 16, Color("#ffd166"))
	_build_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(_build_header)

	_confirm_btn = _make_action_button("COLOCAR PIEZA [Enter]", Color("#2ec4b6"))
	_confirm_btn.custom_minimum_size = Vector2(220, 38)
	_confirm_btn.pressed.connect(func(): option_committed.emit(_selected_index))
	header_row.add_child(_confirm_btn)

	_cards_hbox = HBoxContainer.new()
	_cards_hbox.add_theme_constant_override("separation", 14)
	build_vbox.add_child(_cards_hbox)

	# 6. Redesigned Arcade Selection Hub (Modalidades + Salas Online/LAN + Garaje)
	_build_selection_hub()

	# 6B. Interactive Garage Panel (Right Side over live 3D showroom)
	_build_garage_panel()

	# 7. Round / Match / Parking Modal Overlay
	_modal_overlay = ColorRect.new()
	_modal_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_overlay.color = Color(0.04, 0.07, 0.14, 0.65)
	add_child(_modal_overlay)

	var modal_card := _make_pill(Color(0.07, 0.10, 0.18, 0.96), Color("#ffd166"), 3)
	modal_card.set_anchors_preset(Control.PRESET_CENTER)
	modal_card.offset_left = -310
	modal_card.offset_right = 310
	modal_card.offset_top = -205
	modal_card.offset_bottom = 205
	_modal_overlay.add_child(modal_card)

	var mvbox := VBoxContainer.new()
	mvbox.add_theme_constant_override("separation", 16)
	mvbox.alignment = BoxContainer.ALIGNMENT_CENTER
	modal_card.add_child(mvbox)

	_modal_title = _make_label("RESULTADO", 32, Color("#ffd166"))
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mvbox.add_child(_modal_title)

	_modal_body = _make_label("", 17, Color("#f1f5f9"))
	_modal_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mvbox.add_child(_modal_body)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	mvbox.add_child(btn_row)

	_modal_btn_primary = _make_action_button("CONTINUAR", Color("#2ec4b6"))
	_modal_btn_primary.custom_minimum_size = Vector2(240, 48)
	_modal_btn_primary.pressed.connect(_on_modal_primary)
	btn_row.add_child(_modal_btn_primary)

	_modal_btn_secondary = _make_action_button("MENÚ DE MODOS", Color("#94a3b8"))
	_modal_btn_secondary.custom_minimum_size = Vector2(210, 48)
	_modal_btn_secondary.pressed.connect(_on_modal_secondary)
	btn_row.add_child(_modal_btn_secondary)


func _load_ui_texture(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var t := load(res_path)
		if t is Texture2D:
			return t
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.new()
		if img.load(abs_p) == OK:
			return ImageTexture.create_from_image(img)
	return null


func _build_selection_hub() -> void:
	_title_overlay = ColorRect.new()
	_title_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	# Subtle dark vignette so the live 3D car & canyon/biome shine right behind the Hub!
	_title_overlay.color = Color(0.03, 0.03, 0.08, 0.36)
	add_child(_title_overlay)

	# --- TOP FLOATING NEON-FIRE HEADER BAR ---
	var top_margin := MarginContainer.new()
	top_margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_margin.add_theme_constant_override("margin_left", 24)
	top_margin.add_theme_constant_override("margin_right", 24)
	top_margin.add_theme_constant_override("margin_top", 14)
	_title_overlay.add_child(top_margin)

	var top_shell := _make_pill(Color(0.06, 0.05, 0.13, 0.90), Color("#ff6b35"), 2)
	top_margin.add_child(top_shell)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 12)
	top_shell.add_child(top_row)

	var brand := _make_label("🔥 TURBO CHAOS 3D", 28, Color("#ffd166"))
	brand.add_theme_constant_override("outline_size", 6)
	brand.add_theme_color_override("font_outline_color", Color("#7c2d12"))
	top_row.add_child(brand)

	var theme_pill := _make_pill(Color(0.11, 0.08, 0.20, 0.92), Color("#fb923c"), 1)
	top_row.add_child(theme_pill)
	_hub_theme_badge = _make_label("🏜️ DESIERTO", 13, Color("#fb923c"))
	theme_pill.add_child(_hub_theme_badge)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(top_spacer)

	_hub_tab_modes_btn = Button.new()
	_hub_tab_modes_btn.text = "🏁  JUGAR"
	_hub_tab_modes_btn.custom_minimum_size = Vector2(138, 40)
	_hub_tab_modes_btn.add_theme_font_size_override("font_size", 15)
	_hub_tab_modes_btn.add_theme_color_override("font_color", Color.WHITE)
	_hub_tab_modes_btn.pressed.connect(func(): set_hub_tab("modes"))
	top_row.add_child(_hub_tab_modes_btn)

	_hub_tab_rooms_btn = Button.new()
	_hub_tab_rooms_btn.text = "🌐  SALAS ONLINE"
	_hub_tab_rooms_btn.custom_minimum_size = Vector2(170, 40)
	_hub_tab_rooms_btn.add_theme_font_size_override("font_size", 15)
	_hub_tab_rooms_btn.add_theme_color_override("font_color", Color.WHITE)
	_hub_tab_rooms_btn.pressed.connect(func(): set_hub_tab("rooms"))
	top_row.add_child(_hub_tab_rooms_btn)

	var tab_garage_btn := Button.new()
	tab_garage_btn.text = "🎨  GARAJE"
	tab_garage_btn.custom_minimum_size = Vector2(154, 40)
	tab_garage_btn.add_theme_font_size_override("font_size", 15)
	tab_garage_btn.add_theme_color_override("font_color", Color("#ffd166"))
	tab_garage_btn.add_theme_stylebox_override("normal", _toggle_style(false, Color("#ffd166")))
	tab_garage_btn.add_theme_stylebox_override("hover", _toggle_style(true, Color("#ffd166")))
	tab_garage_btn.pressed.connect(func(): open_garage_pressed.emit())
	top_row.add_child(tab_garage_btn)

	var tab_settings_btn := Button.new()
	tab_settings_btn.text = "⚙  AJUSTES"
	tab_settings_btn.custom_minimum_size = Vector2(140, 40)
	tab_settings_btn.add_theme_font_size_override("font_size", 15)
	tab_settings_btn.add_theme_color_override("font_color", Color("#e2e8f0"))
	tab_settings_btn.add_theme_stylebox_override("normal", _toggle_style(false, Color("#94a3b8")))
	tab_settings_btn.add_theme_stylebox_override("hover", _toggle_style(true, Color("#94a3b8")))
	tab_settings_btn.pressed.connect(func(): open_settings_pressed.emit())
	top_row.add_child(tab_settings_btn)

	var status_pill := _make_pill(Color(0.08, 0.11, 0.20, 0.90), Color("#334155"), 1)
	top_row.add_child(status_pill)
	_hub_status_badge = _make_label("● MODO LOCAL", 12, Color("#00f5d4"))
	status_pill.add_child(_hub_status_badge)

	# --- MAIN FLOATING HUB CONTAINER (Split Left Summary + Right Neon "ELIGE TU MODO" Deck!) ---
	var body_margin := MarginContainer.new()
	body_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	body_margin.add_theme_constant_override("margin_left", 24)
	body_margin.add_theme_constant_override("margin_right", 24)
	body_margin.add_theme_constant_override("margin_top", 84)
	body_margin.add_theme_constant_override("margin_bottom", 18)
	# Este contenedor cubre toda la pantalla: no debe tragarse los clics de los botones de arriba (Garaje).
	body_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_overlay.add_child(body_margin)

	var content_stack := Control.new()
	content_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_child(content_stack)

	_build_hub_modes_view(content_stack)
	_build_hub_rooms_view(content_stack)

	_select_local_mode("random_circuit")
	set_hub_tab("modes")


func _build_hub_modes_view(parent: Control) -> void:
	_hub_modes_view = HBoxContainer.new()
	_hub_modes_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	(_hub_modes_view as HBoxContainer).add_theme_constant_override("separation", 18)
	parent.add_child(_hub_modes_view)

	# === LEFT COLUMN: RESUMEN DE PARTIDA + 10-WORLD SELECTOR ===
	var left_panel := _make_pill(Color(0.06, 0.05, 0.13, 0.86), Color("#f59e0b"), 2)
	left_panel.custom_minimum_size = Vector2(310, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hub_modes_view.add_child(left_panel)

	var left_vb := VBoxContainer.new()
	left_vb.add_theme_constant_override("separation", 10)
	left_panel.add_child(left_vb)

	var sum_title := _make_label("RESUMEN DE PARTIDA", 16, Color("#38bdf8"))
	sum_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_vb.add_child(sum_title)

	var sum_box := _make_pill(Color(0.09, 0.08, 0.19, 0.92), Color("#475569"), 1)
	left_vb.add_child(sum_box)
	var sb_vb := VBoxContainer.new()
	sb_vb.add_theme_constant_override("separation", 6)
	sum_box.add_child(sb_vb)

	_summary_world_lbl = _make_label("🌍 MUNDO: CIELO", 14, Color("#ffd166"))
	_summary_mode_lbl = _make_label("🏁 MODO: CARRERA (3 PISTAS)", 13, Color("#00f5d4"))
	var rules_lbl := _make_label("🌪️ CLIMA: DINÁMICO POR BIOMA\n⚡ REGLAS: SIN BARANDAS · PURA HABILIDAD\n🏆 PUNTOS: 1° +150 · 2° +100 · 3° +60 · 4° +30", 12, Color("#cbd5e1"))
	rules_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sb_vb.add_child(_summary_world_lbl)
	sb_vb.add_child(_summary_mode_lbl)
	sb_vb.add_child(rules_lbl)

	var env_head := _make_label("🌍 ELIGE EL MUNDO (10 AMBIENTES)", 13, Color("#fb923c"))
	env_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_vb.add_child(env_head)

	var theme_grid := GridContainer.new()
	theme_grid.columns = 2
	theme_grid.add_theme_constant_override("h_separation", 7)
	theme_grid.add_theme_constant_override("v_separation", 7)
	theme_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_vb.add_child(theme_grid)

	_season_btns.clear()
	for td in THEME_DEFS:
		var sid: String = td["id"]
		var sb := Button.new()
		sb.text = td["label"]
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(0, 36)
		sb.add_theme_font_size_override("font_size", 13)
		sb.add_theme_color_override("font_color", Color.WHITE)
		sb.pressed.connect(func(): _set_selected_season(sid))
		theme_grid.add_child(sb)
		_season_btns[sid] = sb

	var left_tip := _make_label("💡 Gira el mundo en vivo detrás del menú\n🎨 Entra al GARAJE para elegir tu auto", 11, Color("#94a3b8"))
	for wl in [_summary_world_lbl, _summary_mode_lbl, rules_lbl, left_tip]:
		(wl as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		(wl as Label).custom_minimum_size.x = 120
	left_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	left_vb.add_child(left_tip)

	# === RIGHT COLUMN: HERO NEON-FIRE "ELIGE TU MODO" DECK ===
	var right_panel := _make_pill(Color(0.06, 0.04, 0.13, 0.88), Color("#f43f5e"), 3)
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_hub_modes_view.add_child(right_panel)

	var right_vb := VBoxContainer.new()
	right_vb.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_vb)

	var hero_title := _make_label("🔥  ELIGE TU MODO  🔥", 26, Color("#ffd166"))
	hero_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_title.add_theme_constant_override("outline_size", 6)
	hero_title.add_theme_color_override("font_outline_color", Color("#9d174d"))
	right_vb.add_child(hero_title)

	# 3 ILLUSTRATED HERO MODE CARDS (Parkour Extremo · Carrera · Parqueo Caótico)
	var cards_row := HBoxContainer.new()
	cards_row.add_theme_constant_override("separation", 14)
	cards_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vb.add_child(cards_row)

	var mode_defs: Array[Dictionary] = [
		{
			"id": "gta_parkour",
			"title": "PARKOUR\nEXTREMO",
			"sub": "Escalar • Saltos al vacío • Sin barandas",
			"img": "res://assets/ui/card_parkour.jpg",
			"color": Color("#f97316"),
		},
		{
			"id": "random_circuit",
			"title": "CARRERA",
			"sub": "De A a B • Curvas cerradas • Pura conducción",
			"img": "res://assets/ui/card_carrera.jpg",
			"color": Color("#ec4899"),
		},
		{
			"id": "parking_chaos",
			"title": "PARQUEO\nDE RETOS",
			"sub": "Al azar • Saltos • Precisión",
			"img": "res://assets/ui/card_parqueo.jpg",
			"color": Color("#fb7185"),
		},
	]

	_mode_card_panels.clear()
	_mode_card_btns.clear()
	_mode_card_accents.clear()
	for md in mode_defs:
		var mid: String = md["id"]
		var col: Color = md["color"]

		var card_panel := PanelContainer.new()
		card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_panel.custom_minimum_size = Vector2(215, 225)
		cards_row.add_child(card_panel)

		var card_stack := Control.new()
		card_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		card_panel.add_child(card_stack)

		var card_vb := VBoxContainer.new()
		card_vb.set_anchors_preset(Control.PRESET_FULL_RECT)
		card_vb.add_theme_constant_override("separation", 4)
		card_stack.add_child(card_vb)

		var tex_rect := TextureRect.new()
		tex_rect.texture = _load_ui_texture(md["img"])
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tex_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tex_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tex_rect.custom_minimum_size = Vector2(0, 108)
		card_vb.add_child(tex_rect)

		var title_lbl := _make_label(md["title"], 22, Color.WHITE)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.add_theme_constant_override("outline_size", 5)
		title_lbl.add_theme_color_override("font_outline_color", Color("#0f172a"))
		card_vb.add_child(title_lbl)

		var sub_lbl := _make_label(md["sub"], 12, col.lightened(0.32))
		sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		card_vb.add_child(sub_lbl)

		var hit_btn := Button.new()
		hit_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		hit_btn.flat = true
		hit_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var empty_sb := StyleBoxEmpty.new()
		hit_btn.add_theme_stylebox_override("normal", empty_sb)
		hit_btn.add_theme_stylebox_override("hover", _card_hover_tint(col))
		hit_btn.add_theme_stylebox_override("pressed", _card_hover_tint(col))
		hit_btn.add_theme_stylebox_override("focus", empty_sb)
		hit_btn.pressed.connect(func(): _select_local_mode(mid))
		card_stack.add_child(hit_btn)

		_mode_card_panels[mid] = card_panel
		_mode_card_btns[mid] = hit_btn
		_mode_card_accents[mid] = col

	# 3. Carrera Config Bar (Tramos · Pistas · Estilo + Semilla — Styled like Image 2!)
	_random_opts_box = _make_pill(Color(0.08, 0.06, 0.17, 0.94), Color("#ec4899"), 2)
	right_vb.add_child(_random_opts_box)

	var opt_grid := HBoxContainer.new()
	opt_grid.add_theme_constant_override("separation", 12)
	_random_opts_box.add_child(opt_grid)

	# Block A: Tramos
	var tr_vb := VBoxContainer.new()
	tr_vb.add_theme_constant_override("separation", 5)
	opt_grid.add_child(tr_vb)
	tr_vb.visible = false # el largo ya no se elige: las pistas son siempre largas
	tr_vb.add_child(_make_label("📏  Largo", 13, Color("#e2e8f0")))
	var tr_row := HBoxContainer.new()
	tr_row.add_theme_constant_override("separation", 6)
	tr_vb.add_child(tr_row)
	_len_btns.clear()
	for lv in [16, 24, 34]:
		var lb := Button.new()
		lb.text = {16: "Corta", 24: "Media", 34: "Larga"}[lv]
		lb.custom_minimum_size = Vector2(62, 34)
		lb.add_theme_font_size_override("font_size", 14)
		lb.add_theme_color_override("font_color", Color.WHITE)
		var l_val: int = lv
		lb.pressed.connect(func(): _set_random_length(l_val))
		tr_row.add_child(lb)
		_len_btns[lv] = lb

	# Block B: Pistas
	var pi_vb := VBoxContainer.new()
	pi_vb.add_theme_constant_override("separation", 5)
	pi_vb.visible = false # Carrera = solo de punto A a punto B (sin vueltas)
	opt_grid.add_child(pi_vb)
	pi_vb.add_child(_make_label("🔁  Vueltas", 13, Color("#ffd166")))
	var pi_row := HBoxContainer.new()
	pi_row.add_theme_constant_override("separation", 6)
	pi_vb.add_child(pi_row)
	_tracks_btns.clear()
	for tc in [1, 3, 5]:
		var tb := Button.new()
		tb.text = "%d" % tc
		tb.custom_minimum_size = Vector2(50, 34)
		tb.add_theme_font_size_override("font_size", 14)
		tb.add_theme_color_override("font_color", Color.WHITE)
		var t_val: int = tc
		tb.pressed.connect(func(): _set_random_tracks(t_val))
		pi_row.add_child(tb)
		_tracks_btns[tc] = tb

	# Block C: Estilo + Semilla
	var st_vb := VBoxContainer.new()
	st_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_vb.add_theme_constant_override("separation", 5)
	opt_grid.add_child(st_vb)
	var st_top := HBoxContainer.new()
	st_top.add_theme_constant_override("separation", 6)
	st_top.visible = false # un solo trazado: A → B
	st_vb.add_child(st_top)
	st_top.add_child(_make_label("🛣️ Trazado:", 13, Color("#e2e8f0")))
	_style_btns.clear()
	for st in [{"id": "circuit", "label": "Circuito"}, {"id": "sprint", "label": "A → B"}]:
		var sid: String = st["id"]
		var sb := Button.new()
		sb.text = st["label"]
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(68, 30)
		sb.add_theme_font_size_override("font_size", 13)
		sb.add_theme_color_override("font_color", Color.WHITE)
		sb.pressed.connect(func(): _set_random_style(sid))
		st_top.add_child(sb)
		_style_btns[sid] = sb

	var gear_row := HBoxContainer.new()
	gear_row.add_theme_constant_override("separation", 6)
	st_vb.add_child(gear_row)
	gear_row.add_child(_make_label("⚙️ Caja:", 13, Color("#e2e8f0")))
	_gear_btns.clear()
	for gb_def in [{"id": "auto", "label": "Automática"}, {"id": "manual", "label": "Manual (E/Q · Y/X)"}]:
		var gid: String = gb_def["id"]
		var gb := Button.new()
		gb.text = gb_def["label"]
		gb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gb.custom_minimum_size = Vector2(68, 30)
		gb.add_theme_font_size_override("font_size", 13)
		gb.add_theme_color_override("font_color", Color.WHITE)
		gb.pressed.connect(func(): _set_gearbox(gid))
		gear_row.add_child(gb)
		_gear_btns[gid] = gb

	var seed_row := HBoxContainer.new()
	seed_row.add_theme_constant_override("separation", 6)
	st_vb.add_child(seed_row)
	seed_row.add_child(_make_label("🎲 Semilla:", 12, Color("#94a3b8")))
	_seed_input = LineEdit.new()
	_seed_input.placeholder_text = "Aleatoria (o número)"
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.custom_minimum_size = Vector2(110, 28)
	_seed_input.add_theme_font_size_override("font_size", 12)
	seed_row.add_child(_seed_input)

	# 3B. Opciones de Parkour: tipo de ruta
	_parkour_opts_box = _make_pill(Color(0.10, 0.05, 0.10, 0.94), Color("#f97316"), 2)
	_parkour_opts_box.visible = false
	right_vb.add_child(_parkour_opts_box)
	var pk_row := HBoxContainer.new()
	pk_row.add_theme_constant_override("separation", 8)
	_parkour_opts_box.add_child(pk_row)
	pk_row.add_child(_make_label("🧗 Ruta:", 13, Color("#fed7aa")))
	_route_btns.clear()
	for rd in [{"id": "climb", "label": "Ascenso mortal (sube sin barandas)"}, {"id": "marathon", "label": "Maratón 30 CP"}]:
		var rid: String = rd["id"]
		var rb := Button.new()
		rb.text = rd["label"]
		rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rb.custom_minimum_size = Vector2(80, 32)
		rb.add_theme_font_size_override("font_size", 13)
		rb.add_theme_color_override("font_color", Color.WHITE)
		rb.pressed.connect(func(): _set_parkour_route(rid))
		pk_row.add_child(rb)
		_route_btns[rid] = rb

	# 3C. Opciones de Parqueo
	_parking_opts_box = _make_pill(Color(0.05, 0.08, 0.14, 0.94), Color("#22d3ee"), 2)
	_parking_opts_box.visible = false
	right_vb.add_child(_parking_opts_box)
	var pa_row := HBoxContainer.new()
	pa_row.add_theme_constant_override("separation", 8)
	_parking_opts_box.add_child(pa_row)
	pa_row.add_child(_make_label("🅿️ Puestos:", 13, Color("#a5f3fc")))
	_park_btns.clear()
	for pd in [{"id": 5, "label": "5 puestos"}, {"id": 10, "label": "10 puestos"}]:
		var pid: int = pd["id"]
		var pb := Button.new()
		pb.text = pd["label"]
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(80, 32)
		pb.add_theme_font_size_override("font_size", 13)
		pb.add_theme_color_override("font_color", Color.WHITE)
		pb.pressed.connect(func(): _set_parking_count(pid))
		pa_row.add_child(pb)
		_park_btns[pid] = pb

	_mode_hint_lbl = _make_label("", 13, Color("#f1f5f9"))
	_mode_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Con autowrap el texto largo ya no ensancha el panel (antes se salía de la ventana)
	_mode_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mode_hint_lbl.custom_minimum_size = Vector2(200, 0)
	_mode_hint_lbl.visible = false
	right_vb.add_child(_mode_hint_lbl)

	# 4. Players & Bots Toggle Row
	var p_hdr := _make_label("JUGADORES", 12, Color("#38bdf8"))
	right_vb.add_child(p_hdr)

	var players_row := HBoxContainer.new()
	players_row.add_theme_constant_override("separation", 12)
	right_vb.add_child(players_row)

	_btn_1p = Button.new()
	_btn_1p.text = "👤  1 JUGADOR"
	_btn_1p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_1p.custom_minimum_size = Vector2(0, 42)
	_btn_1p.add_theme_font_size_override("font_size", 15)
	_btn_1p.add_theme_color_override("font_color", Color.WHITE)
	_btn_1p.pressed.connect(func(): _set_human_players(1))
	players_row.add_child(_btn_1p)

	_btn_2p = Button.new()
	_btn_2p.text = "👥  2 JUGADORES (pantalla dividida)"
	_btn_2p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_2p.custom_minimum_size = Vector2(0, 42)
	_btn_2p.add_theme_font_size_override("font_size", 15)
	_btn_2p.add_theme_color_override("font_color", Color.WHITE)
	_btn_2p.pressed.connect(func(): _set_human_players(2))
	players_row.add_child(_btn_2p)

	# 4B. Dificultad de los bots
	var diff_row := HBoxContainer.new()
	diff_row.add_theme_constant_override("separation", 8)
	right_vb.add_child(diff_row)
	diff_row.visible = false # sin bots
	diff_row.add_child(_make_label("🤖 Bots:", 13, Color("#e2e8f0")))
	_diff_btns.clear()
	for d in [{"id": "facil", "label": "Fácil"}, {"id": "normal", "label": "Normal"}, {"id": "dificil", "label": "Difícil"}]:
		var did: String = d["id"]
		var db := Button.new()
		db.text = d["label"]
		db.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		db.custom_minimum_size = Vector2(0, 32)
		db.add_theme_font_size_override("font_size", 13)
		db.add_theme_color_override("font_color", Color.WHITE)
		db.pressed.connect(func(): _set_bot_difficulty(did))
		diff_row.add_child(db)
		_diff_btns[did] = db
	_set_bot_difficulty(_bot_difficulty)

	# 5. Fiery Giant Hero Launch CTA Button ("▶ ¡ARRANCAR!")
	var play_btn := Button.new()
	play_btn.text = "▶   ¡ARRANCAR!"
	play_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_btn.custom_minimum_size = Vector2(0, 50)
	play_btn.add_theme_font_size_override("font_size", 26)
	play_btn.add_theme_color_override("font_color", Color.WHITE)
	play_btn.add_theme_constant_override("outline_size", 5)
	play_btn.add_theme_color_override("font_outline_color", Color("#7c2d12"))
	var fire_norm := StyleBoxFlat.new()
	fire_norm.bg_color = Color("#f94144")
	fire_norm.border_color = Color("#fde047")
	fire_norm.set_border_width_all(3)
	fire_norm.set_corner_radius_all(12)
	fire_norm.shadow_color = Color(1.0, 0.42, 0.12, 0.55)
	fire_norm.shadow_size = 10
	var fire_hov := fire_norm.duplicate() as StyleBoxFlat
	fire_hov.bg_color = Color("#fb7185")
	fire_hov.border_color = Color.WHITE
	play_btn.add_theme_stylebox_override("normal", fire_norm)
	play_btn.add_theme_stylebox_override("hover", fire_hov)
	play_btn.add_theme_stylebox_override("pressed", fire_hov)
	play_btn.pressed.connect(_on_launch_local_pressed)
	right_vb.add_child(play_btn)

	_ctrl_lbl = _make_label("", 11, Color("#94a3b8"))
	_ctrl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right_vb.add_child(_ctrl_lbl)

	_set_random_length(34)
	_set_random_tracks(1)
	_set_random_style("sprint")
	_set_gearbox("auto")
	_set_parkour_route("climb")
	_set_parking_count(5)
	_set_selected_season("desierto")


func _build_hub_rooms_view(parent: Control) -> void:
	var rooms_panel := _make_pill(Color(0.05, 0.07, 0.15, 0.92), Color("#38bdf8"), 2)
	rooms_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	rooms_panel.visible = false
	parent.add_child(rooms_panel)
	_hub_rooms_view = rooms_panel

	var rooms_vb := VBoxContainer.new()
	rooms_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rooms_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rooms_vb.add_theme_constant_override("separation", 12)
	rooms_panel.add_child(rooms_vb)

	var header_row := HBoxContainer.new()
	rooms_vb.add_child(header_row)
	var r_title := _make_label("🌐 SALAS MULTIJUGADOR (LAN / RED)", 21, Color("#38bdf8"))
	r_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(r_title)

	_room_status_lbl = _make_label("Desconectado — Crea una sala o únete por IP", 13, Color("#94a3b8"))
	header_row.add_child(_room_status_lbl)

	# Connection Bar
	var conn_pill := _make_pill(Color(0.08, 0.12, 0.22, 0.92), Color("#334155"), 1)
	rooms_vb.add_child(conn_pill)

	var conn_row := HBoxContainer.new()
	conn_row.add_theme_constant_override("separation", 8)
	conn_pill.add_child(conn_row)

	conn_row.add_child(_make_label("Nombre:", 13, Color("#cbd5e1")))
	_room_name_input = LineEdit.new()
	_room_name_input.text = "Piloto 1"
	_room_name_input.custom_minimum_size = Vector2(125, 36)
	conn_row.add_child(_room_name_input)

	conn_row.add_child(_make_label("IP:", 13, Color("#cbd5e1")))
	_room_ip_input = LineEdit.new()
	_room_ip_input.text = "127.0.0.1"
	_room_ip_input.custom_minimum_size = Vector2(125, 36)
	conn_row.add_child(_room_ip_input)

	conn_row.add_child(_make_label("Puerto:", 13, Color("#cbd5e1")))
	_room_port_input = LineEdit.new()
	_room_port_input.text = "7777"
	_room_port_input.custom_minimum_size = Vector2(68, 36)
	conn_row.add_child(_room_port_input)

	_room_host_btn = _make_action_button("➕ CREAR SALA", Color("#22c55e"))
	_room_host_btn.custom_minimum_size = Vector2(138, 36)
	_room_host_btn.add_theme_font_size_override("font_size", 14)
	_room_host_btn.pressed.connect(func():
		var port := int(_room_port_input.text) if _room_port_input.text.is_valid_int() else 7777
		host_room_pressed.emit(_room_name_input.text, port)
	)
	conn_row.add_child(_room_host_btn)

	_room_join_btn = _make_action_button("🔗 UNIRSE", Color("#38bdf8"))
	_room_join_btn.custom_minimum_size = Vector2(105, 36)
	_room_join_btn.add_theme_font_size_override("font_size", 14)
	_room_join_btn.pressed.connect(func():
		var port := int(_room_port_input.text) if _room_port_input.text.is_valid_int() else 7777
		join_room_pressed.emit(_room_ip_input.text, _room_name_input.text, port)
	)
	conn_row.add_child(_room_join_btn)

	_room_leave_btn = _make_action_button("🚪 SALIR", Color("#f87171"))
	_room_leave_btn.custom_minimum_size = Vector2(90, 36)
	_room_leave_btn.add_theme_font_size_override("font_size", 14)
	_room_leave_btn.disabled = true
	_room_leave_btn.pressed.connect(func(): leave_room_pressed.emit())
	conn_row.add_child(_room_leave_btn)

	# Middle Split: 4-Slot Roster (Left) + Room Mode Selector (Right)
	var mid_split := HBoxContainer.new()
	mid_split.add_theme_constant_override("separation", 14)
	mid_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rooms_vb.add_child(mid_split)

	var roster_panel := _make_pill(Color(0.07, 0.11, 0.20, 0.92), Color("#334155"), 1)
	roster_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_split.add_child(roster_panel)

	var roster_outer := VBoxContainer.new()
	roster_outer.add_theme_constant_override("separation", 10)
	roster_panel.add_child(roster_outer)
	roster_outer.add_child(_make_label("JUGADORES EN SALA (4 PUESTOS)", 14, Color("#ffd166")))

	_room_slots_vbox = VBoxContainer.new()
	_room_slots_vbox.add_theme_constant_override("separation", 10)
	_room_slots_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	roster_outer.add_child(_room_slots_vbox)

	var tip_lbl := _make_label("Los puestos vacíos se completan automáticamente con Bots IA.", 12, Color("#94a3b8"))
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roster_outer.add_child(tip_lbl)

	# Right Column: Room Mode Picker
	var mode_panel := _make_pill(Color(0.07, 0.11, 0.20, 0.92), Color("#334155"), 1)
	mode_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid_split.add_child(mode_panel)

	var rm_vbox := VBoxContainer.new()
	rm_vbox.add_theme_constant_override("separation", 8)
	mode_panel.add_child(rm_vbox)
	rm_vbox.add_child(_make_label("MODALIDAD DE LA SALA (SOLO ANFITRIÓN)", 14, Color("#00f5d4")))

	_room_mode_btns.clear()
	var room_modes: Array[Dictionary] = [
		{"id": "gta_parkour", "label": "🎢 Parkour Extremo (30 Checkpoints)"},
		{"id": "random_circuit", "label": "🏁 Carrera (Tramos y Pistas)"},
		{"id": "parking_chaos", "label": "🅿️ Parqueo Caótico"},
	]
	for rm in room_modes:
		var rmid: String = rm["id"]
		var mb := Button.new()
		mb.text = rm["label"]
		mb.custom_minimum_size = Vector2(0, 36)
		mb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		mb.add_theme_font_size_override("font_size", 14)
		mb.add_theme_color_override("font_color", Color.WHITE)
		mb.pressed.connect(func():
			_room_cfg["mode"] = rmid
			_refresh_room_config_ui()
			room_config_changed.emit(_room_cfg)
		)
		rm_vbox.add_child(mb)
		_room_mode_btns[rmid] = mb

	_room_rand_row = HBoxContainer.new()
	_room_rand_row.add_theme_constant_override("separation", 5)
	rm_vbox.add_child(_room_rand_row)

	var room_theme_grid := GridContainer.new()
	room_theme_grid.columns = 5
	room_theme_grid.add_theme_constant_override("h_separation", 4)
	room_theme_grid.add_theme_constant_override("v_separation", 4)
	rm_vbox.add_child(room_theme_grid)
	_room_season_btns.clear()
	for td in THEME_DEFS:
		var sid: String = td["id"]
		var rsb := Button.new()
		rsb.text = td["label"]
		rsb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rsb.custom_minimum_size = Vector2(0, 26)
		rsb.add_theme_font_size_override("font_size", 11)
		rsb.add_theme_color_override("font_color", Color.WHITE)
		rsb.pressed.connect(func():
			_room_cfg["season"] = sid
			_refresh_room_config_ui()
			room_config_changed.emit(_room_cfg)
		)
		room_theme_grid.add_child(rsb)
		_room_season_btns[sid] = rsb

	var t_lbl := _make_label("T:", 12, Color("#cbd5e1"))
	t_lbl.visible = false
	_room_rand_row.add_child(t_lbl)
	_room_len_btns.clear()
	for lv in [16, 24, 34]:
		var lb := Button.new()
		lb.text = "%d" % lv
		lb.custom_minimum_size = Vector2(34, 30)
		lb.add_theme_font_size_override("font_size", 12)
		lb.add_theme_color_override("font_color", Color.WHITE)
		var l_val: int = lv
		lb.pressed.connect(func():
			_room_cfg["length"] = l_val
			_refresh_room_config_ui()
			room_config_changed.emit(_room_cfg)
		)
		lb.visible = false
		_room_rand_row.add_child(lb)
		_room_len_btns[lv] = lb

	_room_rand_row.add_child(_make_label("P:", 12, Color("#ffd166")))
	_room_tracks_btns.clear()
	for tc in [1, 3, 5]:
		var tb := Button.new()
		tb.text = "%d" % tc
		tb.custom_minimum_size = Vector2(30, 30)
		tb.add_theme_font_size_override("font_size", 12)
		tb.add_theme_color_override("font_color", Color.WHITE)
		var t_val: int = tc
		tb.pressed.connect(func():
			_room_cfg["tracks"] = t_val
			_refresh_room_config_ui()
			room_config_changed.emit(_room_cfg)
		)
		_room_rand_row.add_child(tb)
		_room_tracks_btns[tc] = tb

	_room_style_btns.clear()
	for st in [{"id": "balanced", "label": "Equil."}, {"id": "jumps", "label": "Saltos"}, {"id": "traps", "label": "Trampas"}]:
		var sid: String = st["id"]
		var sb := Button.new()
		sb.text = st["label"]
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(0, 32)
		sb.add_theme_font_size_override("font_size", 12)
		sb.add_theme_color_override("font_color", Color.WHITE)
		sb.pressed.connect(func():
			_room_cfg["style"] = sid
			_refresh_room_config_ui()
			room_config_changed.emit(_room_cfg)
		)
		_room_rand_row.add_child(sb)
		_room_style_btns[sid] = sb

	# Bottom Lobby Action Bar
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 12)
	rooms_vb.add_child(action_row)

	_room_ready_btn = _make_action_button("✔ ESTOY LISTO", Color("#ffd166"))
	_room_ready_btn.custom_minimum_size = Vector2(210, 48)
	_room_ready_btn.disabled = true
	_room_ready_btn.pressed.connect(func(): toggle_ready_pressed.emit())
	action_row.add_child(_room_ready_btn)

	_room_start_btn = _make_action_button("🚀  ¡INICIAR PARTIDA DE SALA!", Color("#22c55e"))
	_room_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_room_start_btn.custom_minimum_size = Vector2(280, 48)
	_room_start_btn.add_theme_font_size_override("font_size", 18)
	_room_start_btn.disabled = true
	_room_start_btn.pressed.connect(func(): host_start_room_pressed.emit())
	action_row.add_child(_room_start_btn)

	_refresh_room_config_ui()


func set_hub_tab(tab_name: String) -> void:
	var show_modes := (tab_name == "modes")
	if _hub_modes_view:
		_hub_modes_view.visible = show_modes
	if _hub_rooms_view:
		_hub_rooms_view.visible = not show_modes
	if _hub_tab_modes_btn:
		_hub_tab_modes_btn.add_theme_stylebox_override("normal", _toggle_style(show_modes, Color("#ff4d2e")))
	if _hub_tab_rooms_btn:
		_hub_tab_rooms_btn.add_theme_stylebox_override("normal", _toggle_style(not show_modes, Color("#38bdf8")))


func _card_hover_tint(accent: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r, accent.g, accent.b, 0.14)
	sb.set_corner_radius_all(12)
	return sb


func set_parkour_progress(unlocked: Array[String], completed: Array[String]) -> void:
	_parkour_unlocked.assign(unlocked)
	_parkour_completed.assign(completed)
	_refresh_season_buttons_ui()
	_refresh_summary_labels()


func _is_world_unlocked_in_parkour(sid: String) -> bool:
	if _parkour_unlocked.has(sid):
		return true
	var done_cnt := 0
	for w in ProgressManager.PARKOUR_CAMPAIGN:
		if _parkour_completed.has(str(w["id"])):
			done_cnt += 1
	if done_cnt >= ProgressManager.PARKOUR_CAMPAIGN.size():
		return true
	return false


func _refresh_season_buttons_ui() -> void:
	var is_pk := (_selected_mode == "gta_parkour")
	for td in THEME_DEFS:
		var ks: String = str(td["id"])
		if not _season_btns.has(ks):
			continue
		var btn: Button = _season_btns[ks]
		var base_lbl: String = str(td["label"])
		if is_pk:
			if _parkour_completed.has(ks):
				btn.text = "✅ " + base_lbl
				btn.add_theme_color_override("font_color", Color("#86efac"))
				btn.add_theme_stylebox_override("normal", _toggle_style(ks == _selected_season, _get_theme_color(ks)))
			elif _is_world_unlocked_in_parkour(ks):
				btn.text = "🔓 " + base_lbl
				btn.add_theme_color_override("font_color", Color.WHITE)
				btn.add_theme_stylebox_override("normal", _toggle_style(ks == _selected_season, _get_theme_color(ks)))
			else:
				btn.text = "🔒 " + base_lbl
				btn.add_theme_color_override("font_color", Color("#64748b"))
				var lock_sb := StyleBoxFlat.new()
				lock_sb.bg_color = Color(0.05, 0.06, 0.11, 0.72)
				lock_sb.border_color = Color("#334155")
				lock_sb.set_border_width_all(1)
				lock_sb.set_corner_radius_all(8)
				btn.add_theme_stylebox_override("normal", lock_sb)
		else:
			btn.text = base_lbl
			btn.add_theme_color_override("font_color", Color.WHITE)
			btn.add_theme_stylebox_override("normal", _toggle_style(ks == _selected_season, _get_theme_color(ks)))


func _refresh_summary_labels() -> void:
	if _summary_world_lbl:
		_summary_world_lbl.text = "🌍 MUNDO: %s" % _get_theme_label(_selected_season).to_upper()
		_summary_world_lbl.add_theme_color_override("font_color", _get_theme_color(_selected_season))
	if _summary_mode_lbl:
		match _selected_mode:
			"gta_parkour":
				var done_cnt := 0
				for w in ProgressManager.PARKOUR_CAMPAIGN:
					if _parkour_completed.has(str(w["id"])):
						done_cnt += 1
				var route_txt := "ASCENSO MULTIRRUTA"
				_summary_mode_lbl.text = "🎢 PARKOUR · %s · %d / %d MUNDOS" % [route_txt, done_cnt, ProgressManager.PARKOUR_CAMPAIGN.size()]
			"parking_chaos":
				_summary_mode_lbl.text = "🅿️ PARQUEO DE RETOS · %d PUESTOS POR JUGADOR" % _park_count
			_:
				_summary_mode_lbl.text = "🏁 CARRERA · 🎲 MUNDO AL AZAR · CAJA %s" % [_rand_gearbox.to_upper()]


func _select_local_mode(mode_id: String) -> void:
	_selected_mode = mode_id
	for mid_v in _mode_card_panels.keys():
		var mid: String = str(mid_v)
		var pnl: PanelContainer = _mode_card_panels[mid]
		var accent: Color = _mode_card_accents[mid]
		var active: bool = (mid == mode_id)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.14, 0.07, 0.22, 0.96) if active else Color(0.06, 0.06, 0.14, 0.88)
		sb.border_color = accent if active else Color(accent.r, accent.g, accent.b, 0.35)
		sb.set_border_width_all(3 if active else 1)
		sb.set_corner_radius_all(12)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		if active:
			sb.shadow_color = Color(accent.r, accent.g, accent.b, 0.55)
			sb.shadow_size = 10
		pnl.add_theme_stylebox_override("panel", sb)
	var is_rand := (mode_id == "random_circuit")
	if _random_opts_box:
		_random_opts_box.visible = is_rand
	if _parkour_opts_box:
		_parkour_opts_box.visible = false # Parkour es una sola modalidad (Ascenso con varias rutas)
	if _parking_opts_box:
		_parking_opts_box.visible = (mode_id == "parking_chaos")
	if _mode_hint_lbl:
		_mode_hint_lbl.visible = not is_rand
		match mode_id:
			"gta_parkour":
				_mode_hint_lbl.text = "🧗 Sube hasta la cima: en cada tramo eliges tu camino (principal, saltos o vigas). Todas las rutas llevan al mismo checkpoint · [Shift/F] Salto · [R] Checkpoint"
			"parking_chaos":
				_mode_hint_lbl.text = _parking_hint()
	# If entering Parkour while a locked world is selected, snap to highest unlocked campaign world!
	if mode_id == "gta_parkour" and not _is_world_unlocked_in_parkour(_selected_season):
		var best := "desierto"
		for w in ProgressManager.PARKOUR_CAMPAIGN:
			if _is_world_unlocked_in_parkour(str(w["id"])):
				best = str(w["id"])
		_set_selected_season(best)
	_refresh_season_buttons_ui()
	_refresh_summary_labels()


func _set_random_length(lv: int) -> void:
	_rand_length = lv
	for k in _len_btns.keys():
		(_len_btns[k] as Button).add_theme_stylebox_override("normal", _toggle_style(int(k) == lv, Color("#f97316")))
	_refresh_summary_labels()


func _set_random_tracks(tc: int) -> void:
	_rand_tracks = tc
	for k in _tracks_btns.keys():
		(_tracks_btns[k] as Button).add_theme_stylebox_override("normal", _toggle_style(int(k) == tc, Color("#ec4899")))
	_refresh_summary_labels()


func _set_random_style(sid: String) -> void:
	_rand_style = sid
	for k in _style_btns.keys():
		var col := Color("#22c55e") if str(k) == "circuit" else Color("#ec4899")
		(_style_btns[k] as Button).add_theme_stylebox_override("normal", _toggle_style(str(k) == sid, col))
	# Las vueltas solo aplican al circuito
	for k in _tracks_btns.keys():
		(_tracks_btns[k] as Button).disabled = (sid != "circuit")
	_refresh_summary_labels()


func _set_parking_count(pid: int) -> void:
	_park_count = pid
	for k in _park_btns.keys():
		(_park_btns[k] as Button).add_theme_stylebox_override("normal", _toggle_style(int(k) == pid, Color("#22d3ee")))
	if _mode_hint_lbl and _selected_mode == "parking_chaos":
		_mode_hint_lbl.text = _parking_hint()
	_refresh_summary_labels()


func _parking_hint() -> String:
	return "🅿️ Pistas flotantes que cambian en cada partida: retos al azar (doble salto, tablones en zigzag, isla, puente angosto, laberinto…). Estaciona en TODOS. Si caes, vuelves al anillo. Gana quien termine primero."


func _set_parkour_route(rid: String) -> void:
	_pk_route = rid
	for k in _route_btns.keys():
		(_route_btns[k] as Button).add_theme_stylebox_override("normal", _toggle_style(str(k) == rid, Color("#f97316")))
	_refresh_summary_labels()


func _set_gearbox(gid: String) -> void:
	_rand_gearbox = gid
	for k in _gear_btns.keys():
		(_gear_btns[k] as Button).add_theme_stylebox_override("normal", _toggle_style(str(k) == gid, Color("#facc15")))
	_refresh_summary_labels()


func _get_theme_color(sid: String) -> Color:
	for td in THEME_DEFS:
		if str(td["id"]) == sid:
			return td["col"]
	return Color("#38bdf8")


func _get_theme_label(sid: String) -> String:
	for td in THEME_DEFS:
		if str(td["id"]) == sid:
			return str(td["label"])
	return "☁️ Cielo"


func _set_selected_season(sid: String) -> void:
	sid = WeatherDirector.normalize_theme_id(sid)
	if _selected_mode == "gta_parkour" and not _is_world_unlocked_in_parkour(sid):
		var req := ""
		for i in range(ProgressManager.PARKOUR_CAMPAIGN.size()):
			if str(ProgressManager.PARKOUR_CAMPAIGN[i]["id"]) == sid and i > 0:
				req = str(ProgressManager.PARKOUR_CAMPAIGN[i - 1]["name"])
		if req == "":
			req = "🌌 6. Sector Espacial"
		show_toast("🔒 Bloqueado en Parkour: supera primero %s en equipo" % req, Color("#fb923c"))
		return
	_selected_season = sid
	_refresh_season_buttons_ui()
	if _hub_theme_badge:
		_hub_theme_badge.text = _get_theme_label(sid).to_upper()
		_hub_theme_badge.add_theme_color_override("font_color", _get_theme_color(sid))
	_refresh_summary_labels()
	season_changed.emit(sid)


func _on_launch_local_pressed() -> void:
	var seed_val := 0
	if _seed_input and _seed_input.text.strip_edges().is_valid_int():
		seed_val = int(_seed_input.text.strip_edges())
	var cfg := {
		"mode": _selected_mode,
		"length": _rand_length,
		"tracks": _rand_tracks,
		"style": _rand_style,
		"gearbox": _rand_gearbox,
		"route": _pk_route,
		"park_count": _park_count,
		"season": _selected_season,
		"seed": seed_val,
	}
	start_selected_mode_pressed.emit(cfg)


func update_room_status(status_text: String, connected: bool, is_host: bool) -> void:
	_room_connected = connected
	_room_is_host = is_host
	if _room_status_lbl:
		_room_status_lbl.text = status_text
		_room_status_lbl.add_theme_color_override("font_color", Color("#22c55e") if connected else Color("#fb923c"))
	if _hub_status_badge:
		if connected and is_host:
			_hub_status_badge.text = "● SALA ACTIVA (HOST)"
			_hub_status_badge.add_theme_color_override("font_color", Color("#22c55e"))
		elif connected:
			_hub_status_badge.text = "● EN SALA (INVITADO)"
			_hub_status_badge.add_theme_color_override("font_color", Color("#38bdf8"))
		else:
			_hub_status_badge.text = "● MODO LOCAL"
			_hub_status_badge.add_theme_color_override("font_color", Color("#00f5d4"))

	if _room_host_btn:
		_room_host_btn.disabled = connected
	if _room_join_btn:
		_room_join_btn.disabled = connected
	if _room_leave_btn:
		_room_leave_btn.disabled = not connected
	if _room_ready_btn:
		_room_ready_btn.disabled = not connected
	if _room_start_btn:
		_room_start_btn.disabled = not (connected and is_host)
	_refresh_room_config_ui()


func update_room_state(slots: Array[Dictionary], config: Dictionary, is_host: bool) -> void:
	_room_is_host = is_host
	_room_cfg = config.duplicate()
	if _room_slots_vbox:
		for c in _room_slots_vbox.get_children():
			c.queue_free()
		var slot_colors: Array[Color] = [Color("#ff4d2e"), Color("#38bdf8"), Color("#facc15"), Color("#a855f7")]
		for i in range(slots.size()):
			var s := slots[i]
			var peer_id := int(s.get("peer_id", 0))
			var p_name: String = str(s.get("name", "Bot"))
			var is_ready: bool = bool(s.get("ready", true))

			var row_pill := _make_pill(Color(0.10, 0.15, 0.26, 0.92), slot_colors[i % slot_colors.size()], 2 if peer_id != 0 else 1)
			_room_slots_vbox.add_child(row_pill)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 10)
			row_pill.add_child(row)

			var sw := ColorRect.new()
			sw.custom_minimum_size = Vector2(14, 24)
			sw.color = slot_colors[i % slot_colors.size()]
			row.add_child(sw)

			var role_tag := "👑 HOST" if peer_id == 1 else ("👤 JUGADOR" if peer_id > 1 else "— libre —")
			var name_lbl := _make_label("P%d  %s   (%s)" % [i + 1, p_name, role_tag], 14, Color.WHITE if peer_id != 0 else Color("#94a3b8"))
			name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(name_lbl)

			var ready_lbl := _make_label("✔ LISTO" if is_ready else "⏳ ESPERANDO", 13, Color("#22c55e") if is_ready else Color("#ffd166"))
			row.add_child(ready_lbl)

	_refresh_room_config_ui()


func _refresh_room_config_ui() -> void:
	var can_edit := _room_connected and _room_is_host
	var active_m: String = str(_room_cfg.get("mode", "random_circuit"))
	for mid in _room_mode_btns.keys():
		var btn: Button = _room_mode_btns[mid]
		btn.disabled = not can_edit
		btn.add_theme_stylebox_override("normal", _toggle_style(str(mid) == active_m, Color("#38bdf8")))
	if _room_rand_row:
		_room_rand_row.visible = (active_m == "random_circuit")
	var cur_len := int(_room_cfg.get("length", 24))
	for lv in _room_len_btns.keys():
		var lb: Button = _room_len_btns[lv]
		lb.disabled = not can_edit
		lb.add_theme_stylebox_override("normal", _toggle_style(int(lv) == cur_len, Color("#38bdf8")))
	var cur_tc := int(_room_cfg.get("tracks", 3))
	for tc in _room_tracks_btns.keys():
		var tb: Button = _room_tracks_btns[tc]
		tb.disabled = not can_edit
		tb.add_theme_stylebox_override("normal", _toggle_style(int(tc) == cur_tc, Color("#ffd166")))
	var cur_st: String = str(_room_cfg.get("style", "balanced"))
	for sid in _room_style_btns.keys():
		var sb: Button = _room_style_btns[sid]
		sb.disabled = not can_edit
		sb.add_theme_stylebox_override("normal", _toggle_style(str(sid) == cur_st, Color("#ffd166")))
	var cur_sea: String = WeatherDirector.normalize_theme_id(str(_room_cfg.get("season", "cielo")))
	for sk in _room_season_btns.keys():
		var rsb: Button = _room_season_btns[sk]
		rsb.disabled = not can_edit
		var sks: String = str(sk)
		rsb.add_theme_stylebox_override("normal", _toggle_style(sks == cur_sea, _get_theme_color(sks)))


func _build_garage_panel() -> void:
	_garage_panel = _make_pill(Color(0.06, 0.09, 0.16, 0.94), Color("#ffd166"), 3)
	_garage_panel.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_garage_panel.offset_left = -485
	_garage_panel.offset_right = -20
	_garage_panel.offset_top = -345
	_garage_panel.offset_bottom = 345
	_garage_panel.visible = false
	add_child(_garage_panel)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_garage_panel.add_child(scroll)

	var gv := VBoxContainer.new()
	gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gv.add_theme_constant_override("separation", 9)
	scroll.add_child(gv)

	var g_title := _make_label("🎨 GARAJE — PERSONALIZA TU AUTO", 20, Color("#ffd166"))
	g_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gv.add_child(g_title)

	# Slot tabs: J1 / J2
	var slot_row := HBoxContainer.new()
	slot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	slot_row.add_theme_constant_override("separation", 10)
	gv.add_child(slot_row)
	_garage_slot_btns.clear()
	var slot_labels := ["AUTO JUGADOR 1", "AUTO JUGADOR 2"]
	for i in range(2):
		var sb := Button.new()
		sb.text = slot_labels[i]
		sb.custom_minimum_size = Vector2(185, 34)
		sb.add_theme_font_size_override("font_size", 14)
		sb.add_theme_color_override("font_color", Color.WHITE)
		var idx := i
		sb.pressed.connect(func(): garage_slot_selected.emit(idx))
		slot_row.add_child(sb)
		_garage_slot_btns.append(sb)

	# Body style selector
	gv.add_child(_make_label("ESTILO DE CARROCERÍA", 12, Color("#94a3b8")))
	var style_row := HBoxContainer.new()
	style_row.add_theme_constant_override("separation", 7)
	gv.add_child(style_row)
	_garage_style_btns.clear()
	var style_names := ["Deportivo", "Muscle", "Fórmula", "4x4", "Monster 3D"]
	for i in range(style_names.size()):
		var b := Button.new()
		b.text = style_names[i]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 11)
		b.add_theme_color_override("font_color", Color.WHITE)
		var s_idx := i
		b.pressed.connect(func():
			_garage_state["style"] = s_idx
			sync_garage_state(_garage_active_slot, _garage_state)
			garage_appearance_changed.emit(_garage_active_slot, _garage_state)
		)
		style_row.add_child(b)
		_garage_style_btns.append(b)

	# Live Car Class Stats Card (Velocidad, Aceleración, Derrape/Giro, Peso/Hielo + Perk)
	var stats_box := _make_pill(Color(0.09, 0.13, 0.23, 0.94), Color("#38bdf8"), 1)
	gv.add_child(stats_box)
	var st_v := VBoxContainer.new()
	st_v.add_theme_constant_override("separation", 4)
	stats_box.add_child(st_v)

	_garage_perk_lbl = _make_label("⚡ Ventaja de clase", 13, Color("#ffd166"))
	_garage_perk_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	st_v.add_child(_garage_perk_lbl)

	_garage_stat_bars.clear()
	var stat_names: Array[String] = ["Velocidad", "Aceleración", "Derrape/Giro", "Peso/Hielo"]
	var stat_cols: Array[Color] = [Color("#38bdf8"), Color("#f97316"), Color("#00f5d4"), Color("#a855f7")]
	for i in range(stat_names.size()):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		st_v.add_child(row)
		var sl := _make_label(stat_names[i], 12, Color("#cbd5e1"))
		sl.custom_minimum_size = Vector2(92, 0)
		row.add_child(sl)
		var pb := ProgressBar.new()
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.custom_minimum_size = Vector2(0, 12)
		pb.max_value = 100.0
		pb.show_percentage = false
		var pbg := StyleBoxFlat.new()
		pbg.bg_color = Color("#1e293b")
		pbg.set_corner_radius_all(5)
		var pfill := StyleBoxFlat.new()
		pfill.bg_color = stat_cols[i]
		pfill.set_corner_radius_all(5)
		pb.add_theme_stylebox_override("background", pbg)
		pb.add_theme_stylebox_override("fill", pfill)
		row.add_child(pb)
		_garage_stat_bars.append(pb)

	# Wheel style selector
	gv.add_child(_make_label("TIPO DE RUEDAS", 12, Color("#94a3b8")))
	var wheel_row := HBoxContainer.new()
	wheel_row.add_theme_constant_override("separation", 7)
	gv.add_child(wheel_row)
	_garage_wheel_btns.clear()
	var wheel_names := ["Deportivas", "Monster", "Neón", "Slick Pro"]
	for i in range(wheel_names.size()):
		var wb := Button.new()
		wb.text = wheel_names[i]
		wb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		wb.custom_minimum_size = Vector2(0, 34)
		wb.add_theme_font_size_override("font_size", 13)
		wb.add_theme_color_override("font_color", Color.WHITE)
		var w_idx := i
		wb.pressed.connect(func():
			_garage_state["wheels"] = w_idx
			sync_garage_state(_garage_active_slot, _garage_state)
			garage_appearance_changed.emit(_garage_active_slot, _garage_state)
		)
		wheel_row.add_child(wb)
		_garage_wheel_btns.append(wb)

	# (Edu: sin accesorios de techo ni piezas de tuneo; en su lugar más pinturas y colores)
	# Tuneo de pintura: acabado y vinilo
	_add_garage_option_row(gv, "ACABADO DE PINTURA", "finish", ["✨ Brillante", "💎 Metálico", "🌑 Mate", "🪞 Cromo", "🫧 Perlado", "🎨 Satinado", "🦎 Camaleón", "💡 Neón"])
	_add_garage_option_row(gv, "VINILO / DISEÑO", "livery", ["Liso", "Doble franja", "Dos tonos", "Cuadros", "Rayo", "🔥 Llamas", "🪖 Camuflaje", "🌅 Degradado", "⬛ Carbono", "🐯 Tigre"])

	# Color swatch rows
	var body_palette: Array[Color] = [
		Color("#ff4d2e"), Color("#dc2626"), Color("#be123c"), Color("#7f1d1d"), Color("#ff6b00"), Color("#f59e0b"),
		Color("#facc15"), Color("#fde047"), Color("#84cc16"), Color("#22c55e"), Color("#15803d"), Color("#065f46"),
		Color("#14b8a6"), Color("#00f5d4"), Color("#0ea5e9"), Color("#38bdf8"), Color("#2563eb"), Color("#1e3a8a"),
		Color("#6366f1"), Color("#a855f7"), Color("#7e22ce"), Color("#ec4899"), Color("#f472b6"), Color("#fda4af"),
		Color("#d4af37"), Color("#b45309"), Color("#78350f"), Color("#a3a3a3"), Color("#64748b"), Color("#334155"),
		Color("#1e293b"), Color("#0a0a0a"), Color("#f8fafc"), Color("#e7e5e4"), Color("#c0c0c0"), Color("#556b2f"),
	]
	var stripe_palette: Array[Color] = [
		Color("#f8fafc"), Color("#0f172a"), Color("#0a0a0a"), Color("#ffd166"), Color("#facc15"), Color("#00f5d4"),
		Color("#38bdf8"), Color("#2563eb"), Color("#ff4d2e"), Color("#dc2626"), Color("#ff6b00"), Color("#ec4899"),
		Color("#a855f7"), Color("#22c55e"), Color("#84cc16"), Color("#d4af37"), Color("#c0c0c0"), Color("#64748b"),
	]
	var neon_palette: Array[Color] = [
		Color("#00f5d4"), Color("#ffd166"), Color("#ff4d2e"), Color("#ec4899"), Color("#38bdf8"), Color("#22c55e"),
		Color("#a855f7"), Color("#f8fafc"), Color("#ff6b00"), Color("#84cc16"), Color("#2563eb"), Color("#facc15"),
	]
	var rim_palette: Array[Color] = [
		Color("#e2e8f0"), Color("#c0c0c0"), Color("#ffd166"), Color("#d4af37"), Color("#1e293b"), Color("#0a0a0a"),
		Color("#00f5d4"), Color("#ff4d2e"), Color("#38bdf8"), Color("#ec4899"), Color("#22c55e"), Color("#a855f7"),
	]

	_add_swatch_section(gv, "COLOR PRINCIPAL (CARROCERÍA)", "body", body_palette)
	_add_swatch_section(gv, "FRANJA Y ALERÓN", "secondary", stripe_palette)
	_add_swatch_section(gv, "NEÓN INFERIOR Y AROS", "neon", neon_palette)
	_add_swatch_section(gv, "COLOR DE RINES", "rim", rim_palette)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	gv.add_child(actions)

	var rand_btn := _make_action_button("🎲 ALEATORIO", Color("#38bdf8"))
	rand_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rand_btn.custom_minimum_size = Vector2(0, 42)
	rand_btn.pressed.connect(func():
		_garage_state["body"] = body_palette[randi() % body_palette.size()]
		_garage_state["secondary"] = stripe_palette[randi() % stripe_palette.size()]
		_garage_state["neon"] = neon_palette[randi() % neon_palette.size()]
		_garage_state["rim"] = rim_palette[randi() % rim_palette.size()]
		_garage_state["style"] = randi() % 5
		_garage_state["wheels"] = randi() % 4
		_garage_state["accessory"] = 0
		_garage_state["finish"] = randi() % 8
		_garage_state["livery"] = randi() % 10
		_garage_state["parts"] = 0
		sync_garage_state(_garage_active_slot, _garage_state)
		garage_appearance_changed.emit(_garage_active_slot, _garage_state)
	)
	actions.add_child(rand_btn)

	var done_btn := _make_action_button("✔ GUARDAR Y VOLVER", Color("#2ec4b6"))
	done_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	done_btn.custom_minimum_size = Vector2(0, 42)
	done_btn.pressed.connect(func(): close_garage_pressed.emit())
	actions.add_child(done_btn)


func _add_garage_option_row(gv: VBoxContainer, title: String, key: String, names: Array) -> void:
	gv.add_child(_make_label(title, 12, Color("#94a3b8")))
	var row := GridContainer.new() # varias filas: hay muchos acabados y vinilos
	row.columns = 4 if names.size() % 4 == 0 else 5
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 6)
	gv.add_child(row)
	var btns: Array = []
	for i in range(names.size()):
		var b := Button.new()
		b.text = str(names[i])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_color_override("font_color", Color.WHITE)
		var v := i
		b.pressed.connect(func():
			_garage_state[key] = v
			sync_garage_state(_garage_active_slot, _garage_state)
			garage_appearance_changed.emit(_garage_active_slot, _garage_state)
		)
		row.add_child(b)
		btns.append(b)
	_garage_opt_btns[key] = btns


func _update_garage_class_card(style_idx: int) -> void:
	if _garage_stat_bars.size() < 4 or not is_instance_valid(_garage_perk_lbl):
		return
	# [Velocidad, Aceleración, Derrape/Giro, Peso/Hielo, Perk]
	var profiles: Array[Dictionary] = [
		{"vals": [84, 78, 96, 62], "perk": "⚡ Deportivo: Derrape Maestro (+38% carga de mini-turbo)"},
		{"vals": [78, 98, 72, 84], "perk": "🔥 Muscle V8: Salida Explosiva + Empuje en choques (+35%)"},
		{"vals": [100, 86, 94, 42], "perk": "🏁 Fórmula: Velocidad Punta Máxima y Giro de precisión quirúrgico"},
		{"vals": [72, 82, 76, 98], "perk": "❄️ 4x4 Baja: Inmune al Hielo y aterrizajes súper estables"},
		{"vals": [74, 74, 68, 100], "perk": "🛡️ Monster 3D: Peso Pesado (+55% resistencia a choques)"},
	]
	var p: Dictionary = profiles[clampi(style_idx, 0, profiles.size() - 1)]
	var vals: Array = p["vals"]
	for i in range(4):
		_garage_stat_bars[i].value = float(vals[i])
	_garage_perk_lbl.text = str(p["perk"])


func _add_swatch_section(parent: VBoxContainer, title: String, key: String, colors: Array[Color]) -> void:
	parent.add_child(_make_label(title, 13, Color("#94a3b8")))
	var row := HFlowContainer.new() # se acomoda en varias filas si hay muchos colores
	row.add_theme_constant_override("h_separation", 7)
	row.add_theme_constant_override("v_separation", 6)
	parent.add_child(row)
	for col in colors:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(38, 34)
		var sb := StyleBoxFlat.new()
		sb.bg_color = col
		sb.border_color = Color("#cbd5e1")
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(7)
		var sb_h := sb.duplicate()
		sb_h.border_color = Color.WHITE
		sb_h.set_border_width_all(3)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb_h)
		btn.add_theme_stylebox_override("pressed", sb_h)
		var chosen := col
		btn.pressed.connect(func():
			_garage_state[key] = chosen
			garage_appearance_changed.emit(_garage_active_slot, _garage_state)
		)
		row.add_child(btn)


func _make_pill(bg: Color = Color(0.06, 0.09, 0.16, 0.84), border: Color = Color("#334155"), border_w: int = 1) -> PanelContainer:
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override("panel", sb)
	return pc


func _set_center_title(mode_word: String, progress: float) -> void:
	# Cartel central: INICIO al arrancar, META al final, si no el nombre del modo
	if _center_title == null:
		return
	var t := mode_word
	if progress >= 0.0 and progress < 0.03:
		t = "INICIO"
	elif progress >= 0.97:
		t = "META"
	if _center_title.text != t:
		_center_title.text = t


static func hud_italic_font() -> FontVariation:
	# Letra cursiva y gruesa para títulos y velocidad (sin archivos de fuente extra)
	if _italic == null:
		_italic = FontVariation.new()
		_italic.base_font = ThemeDB.fallback_font
		_italic.variation_embolden = 0.9
		_italic.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.24, 1.0), Vector2.ZERO)
	return _italic


static func hud_plate_style(accent: Color, big := false) -> StyleBoxFlat:
	# Placa metálica biselada (esquinas cortadas, inclinada) con brillo del color de acento
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.09, 0.15, 0.90)
	sb.border_color = Color(0.62, 0.68, 0.76, 0.95)
	sb.set_border_width_all(3)
	sb.border_width_bottom = 4
	sb.set_corner_radius_all(14 if big else 10)
	sb.corner_detail = 1
	sb.skew = Vector2(0.14, 0.0)
	sb.shadow_color = Color(accent, 0.55)
	sb.shadow_size = 7
	sb.anti_aliasing = true
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 8 if big else 9
	sb.content_margin_bottom = 8 if big else 9
	return sb


func _make_hud_plate(_bg: Color, accent: Color, _w: int = 2, big := false) -> PanelContainer:
	var pc := PanelContainer.new()
	var acc := accent if accent.get_luminance() > 0.25 else Color("#38bdf8")
	pc.add_theme_stylebox_override("panel", hud_plate_style(acc, big))
	return pc


func _style_hud_button(btn: Button, accent: Color) -> void:
	var n := hud_plate_style(accent)
	n.content_margin_top = 6
	n.content_margin_bottom = 6
	var hv := n.duplicate() as StyleBoxFlat
	hv.bg_color = Color(0.09, 0.16, 0.26, 0.95)
	hv.shadow_size = 11
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	btn.add_theme_color_override("font_color", Color("#e2e8f0"))
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_font_size_override("font_size", 17)


func _make_label(text: String, size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _make_action_button(text: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color("#0f172a"))
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	var sb_h := sb.duplicate()
	sb_h.bg_color = bg.lightened(0.15)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb)
	return btn


func _toggle_style(active: bool, accent: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = accent.darkened(0.45) if active else Color(0.09, 0.13, 0.21, 0.85)
	sb.border_color = accent if active else Color("#334155")
	sb.set_border_width_all(3 if active else 1)
	sb.set_corner_radius_all(10)
	return sb


func _make_mode_button(title: String, desc: String, accent: Color) -> Button:
	var btn := Button.new()
	btn.custom_minimum_size = Vector2(340, 170)
	btn.text = "%s\n\n%s" % [title, desc]
	btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_color_override("font_color", Color.WHITE)

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.14, 0.24, 0.96)
	sb.border_color = accent
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14

	var sb_h := sb.duplicate()
	sb_h.bg_color = Color(0.14, 0.20, 0.34, 0.98)
	sb_h.border_color = accent.lightened(0.2)

	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("pressed", sb)
	return btn


func _card_style(accent: Color, selected: bool, valid: bool) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.16, 0.27, 0.96) if selected else Color(0.08, 0.12, 0.20, 0.90)
	if not valid:
		sb.bg_color = Color(0.15, 0.08, 0.10, 0.75)
	sb.border_color = accent if selected else (accent.darkened(0.35) if valid else Color("#ef4444"))
	sb.set_border_width_all(3 if selected else 2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb
