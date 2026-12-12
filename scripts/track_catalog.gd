class_name TrackCatalog
extends RefCounted

const STANDARD_WIDTH := 9.2

const BUILDABLE_PIECES: Array[Dictionary] = [
	{
		"id": "straight",
		"name": "Recta ClÃ¡sica",
		"tag": "VELOCIDAD",
		"desc": "Tramo recto estable para ganar impulso antes de un salto.",
		"color": Color("#38bdf8"),
	},
	{
		"id": "turn_left",
		"name": "Curva Izquierda",
		"tag": "GIRO 90Â°",
		"desc": "Curva amplia a la izquierda, ideal para cargar mini-turbo.",
		"color": Color("#f97316"),
	},
	{
		"id": "turn_right",
		"name": "Curva Derecha",
		"tag": "GIRO 90Â°",
		"desc": "Curva amplia a la derecha, ideal para cargar mini-turbo.",
		"color": Color("#fb923c"),
	},
	{
		"id": "boost_strip",
		"name": "Recta Turbo",
		"tag": "TURBO",
		"desc": "Aceleradores neÃ³n sin barandas laterales.",
		"color": Color("#00f5d4"),
	},
	{
		"id": "jump_ramp",
		"name": "Salto TÃ©cnico",
		"tag": "SALTO",
		"desc": "Rampa estrecha y abismo largo. Â¡Necesitas velocidad y entrar recto!",
		"color": Color("#facc15"),
	},
	{
		"id": "split_jump",
		"name": "Doble Aro Salto",
		"tag": "SALTO",
		"desc": "Rampa completa sin hueco central, doble aro neón y aterrizaje limpio.",
		"color": Color("#f43f5e"),
	},
	{
		"id": "stunt_steps",
		"name": "Doble Salto",
		"tag": "ACROBÃTICO",
		"desc": "Dos saltos seguidos con isla intermedia corta. Â¡Cero errores!",
		"color": Color("#fbbf24"),
	},
	{
		"id": "chicane_slalom",
		"name": "Chicane TÃ©cnica",
		"tag": "CONTROL",
		"desc": "Barreras alternadas sin bordes exteriores. Frena y esquiva.",
		"color": Color("#22d3ee"),
	},
	{
		"id": "twin_bridge",
		"name": "Puente Doble",
		"tag": "PRECISIÃ“N",
		"desc": "Dos carriles estrechos con caÃ­da libre en el centro.",
		"color": Color("#a855f7"),
	},
	{
		"id": "narrow_bridge",
		"name": "Pasarela Estrecha",
		"tag": "RIESGO",
		"desc": "Camino delgado sin bordes. Â¡No te salgas!",
		"color": Color("#ef4444"),
	},
	{
		"id": "ice_zone",
		"name": "Pista de Hielo",
		"tag": "DERRAPE",
		"desc": "Superficie congelada con muy poco agarre.",
		"color": Color("#7bdff2"),
	},
	{
		"id": "sweeper_hazard",
		"name": "Barrera Giratoria",
		"tag": "TRAMPA",
		"desc": "Brazo giratorio que te empuja fuera de la pista.",
		"color": Color("#ffb703"),
	},
	{
		"id": "piston_hazard",
		"name": "Pistones Laterales",
		"tag": "TRAMPA",
		"desc": "Bloques mÃ³viles que barren la carretera.",
		"color": Color("#ec4899"),
	},
	{
		"id": "pinball_alley",
		"name": "Rebotadores Pinball",
		"tag": "CAOS",
		"desc": "Discos neÃ³n que te hacen rebotar si los tocas.",
		"color": Color("#00f5d4"),
	},
	{
		"id": "crusher_zone",
		"name": "Prensa Trituradora",
		"tag": "TRAMPA",
		"desc": "Martillo hidrÃ¡ulico que sube y baja. Â¡Mide el tiempo!",
		"color": Color("#facc15"),
	},
	{
		"id": "spiked_drum",
		"name": "Rodillos con PÃºas",
		"tag": "PELIGRO",
		"desc": "Tambores giratorios con pÃºas cromadas. Â¡EsquÃ­valos!",
		"color": Color("#ef4444"),
	},
	{
		"id": "turbine_launcher",
		"name": "Propulsor de Turbinas",
		"tag": "AERO-TURBO",
		"desc": "Portal de turbinas de plasma que te dispara al mega salto.",
		"color": Color("#00f5d4"),
	},
	{
		"id": "loop_360",
		"name": "Aro 360° Turbo",
		"tag": "ARO 360°",
		"desc": "Rizo vertical Hot-Wheels de 360° con turbo antigravedad y torres de acero.",
		"color": Color("#f97316"),
	},
	{
		"id": "long_curve_left",
		"name": "Curva Larga Izq.",
		"tag": "CURVA LARGA",
		"desc": "Curva amplia de alta velocidad a la izquierda para derrapes largos.",
		"color": Color("#38bdf8"),
	},
	{
		"id": "long_curve_right",
		"name": "Curva Larga Der.",
		"tag": "CURVA LARGA",
		"desc": "Curva amplia de alta velocidad a la derecha para derrapes largos.",
		"color": Color("#0ea5e9"),
	},
	{
		"id": "spiral_climb_right",
		"name": "Espiral Subida Der.",
		"tag": "ESPIRAL ↑",
		"desc": "Torre en espiral ascendente de 360° hacia la derecha.",
		"color": Color("#fb923c"),
	},
	{
		"id": "spiral_climb_left",
		"name": "Espiral Subida Izq.",
		"tag": "ESPIRAL ↑",
		"desc": "Torre en espiral ascendente de 360° hacia la izquierda.",
		"color": Color("#f97316"),
	},
	{
		"id": "spiral_drop_right",
		"name": "Espiral Bajada Der.",
		"tag": "ESPIRAL ↓",
		"desc": "Espiral vertiginosa de 360° en descenso a la derecha.",
		"color": Color("#06b6d4"),
	},
	{
		"id": "spiral_drop_left",
		"name": "Espiral Bajada Izq.",
		"tag": "ESPIRAL ↓",
		"desc": "Espiral vertiginosa de 360° en descenso a la izquierda.",
		"color": Color("#38bdf8"),
	},
	{
		"id": "diag_drop_right",
		"name": "Bajada Diagonal 45° Der.",
		"tag": "DIAG ↓",
		"desc": "Curva diagonal rápida de 45° en descenso hacia la derecha.",
		"color": Color("#22d3ee"),
	},
	{
		"id": "diag_drop_left",
		"name": "Bajada Diagonal 45° Izq.",
		"tag": "DIAG ↓",
		"desc": "Curva diagonal rápida de 45° en descenso hacia la izquierda.",
		"color": Color("#0ea5e9"),
	},
	{
		"id": "curve_drop_right",
		"name": "Curva Bajada 90° Der.",
		"tag": "CURVA ↓",
		"desc": "Curva abierta de 90° descendiendo a toda velocidad a la derecha.",
		"color": Color("#ec4899"),
	},
	{
		"id": "curve_drop_left",
		"name": "Curva Bajada 90° Izq.",
		"tag": "CURVA ↓",
		"desc": "Curva abierta de 90° descendiendo a toda velocidad a la izquierda.",
		"color": Color("#a855f7"),
	},
	{
		"id": "narrow_l_left",
		"name": "Curva L Angosta Izq.",
		"tag": "OJÍMETRO",
		"desc": "Carretera ultra angosta (3.4m) con giro cerrado en L sin barandas.",
		"color": Color("#f43f5e"),
	},
	{
		"id": "narrow_l_right",
		"name": "Curva L Angosta Der.",
		"tag": "OJÍMETRO",
		"desc": "Carretera ultra angosta (3.4m) con giro cerrado en L sin barandas.",
		"color": Color("#ef4444"),
	},
	{
		"id": "narrow_zigzag_climb",
		"name": "Escalada Zigzag",
		"tag": "ESCALADA ↑",
		"desc": "Subida técnica empinada en zigzag angosto con quiebres en L.",
		"color": Color("#f59e0b"),
	},
	{
		"id": "steep_climb_narrow",
		"name": "Subida Complicada",
		"tag": "ESCALADA ↑",
		"desc": "Pendiente dura y estrecha con obstáculos alternados en plena subida.",
		"color": Color("#ea580c"),
	},
	{
		"id": "danger_drop_l_right",
		"name": "Bajada Peligrosa L Der.",
		"tag": "PELIGRO ↓",
		"desc": "Bajada empinada directo a una curva en L angosta: ¡frena o caes!",
		"color": Color("#ec4899"),
	},
	{
		"id": "danger_drop_l_left",
		"name": "Bajada Peligrosa L Izq.",
		"tag": "PELIGRO ↓",
		"desc": "Bajada empinada directo a una curva en L angosta: ¡frena o caes!",
		"color": Color("#d946ef"),
	},
	{
		"id": "calibrated_speed_jump",
		"name": "Salto Calibrado 70 KM/H",
		"tag": "EXACTO 🎯",
		"desc": "Pégale entre 65 y 75 KM/H: muy lento caes corto, muy rápido te pasas.",
		"color": Color("#22c55e"),
	},
	{
		"id": "side_jump_right",
		"name": "Salto Lateral Der.",
		"tag": "LATERAL ↗",
		"desc": "Salta en diagonal hacia la pista flotante a la derecha.",
		"color": Color("#06b6d4"),
	},
	{
		"id": "side_jump_left",
		"name": "Salto Lateral Izq.",
		"tag": "LATERAL ↖",
		"desc": "Salta en diagonal hacia la pista flotante a la izquierda.",
		"color": Color("#38bdf8"),
	},
	{
		"id": "wall_bounce_drop",
		"name": "Muro de Rebote",
		"tag": "REBOTE ⚡",
		"desc": "Choca en el aire contra la pared neón para frenar y caer en la pista.",
		"color": Color("#ec4899"),
	},
	{
		"id": "wall_bounce_bank_right",
		"name": "Pared Rebote 90° Der.",
		"tag": "REBOTE 90°",
		"desc": "Rebota en la pared diagonal de 45° para girar en el aire y caer a la derecha.",
		"color": Color("#a855f7"),
	},
	{
		"id": "wall_bounce_bank_left",
		"name": "Pared Rebote 90° Izq.",
		"tag": "REBOTE 90°",
		"desc": "Rebota en la pared diagonal de 45° para girar en el aire y caer a la izquierda.",
		"color": Color("#c084fc"),
	},
	{
		"id": "parkour_log_bridge",
		"name": "Campo de Troncos",
		"tag": "TRONCOS 🪵",
		"desc": "Troncos de montaña fijos y móviles: mide el ritmo o usa [Shift/F] para saltar.",
		"color": Color("#b45309"),
	},
	{
		"id": "parkour_suspension_bridge",
		"name": "Puente Colgante",
		"tag": "PUENTE 🌉",
		"desc": "Puente colgante angosto (3.6m) con tablones rotos: cruza con impulso o [Shift/F].",
		"color": Color("#d97706"),
	},
	{
		"id": "parkour_seesaw_climb",
		"name": "Escalada Rocosa",
		"tag": "ESCALADA ⛰️",
		"desc": "Subida de montaña con deslizamiento de rocas en la cuesta.",
		"color": Color("#ea580c"),
	},
	{
		"id": "parkour_twin_rails",
		"name": "Rieles del Abismo",
		"tag": "EQUILIBRIO ⚖️",
		"desc": "Dos rieles paralelos justo al ancho de tus llantas: ¡cero margen de error!",
		"color": Color("#eab308"),
	},
	{
		"id": "ramp_up",
		"name": "Subida Elevada",
		"tag": "SUBIDA",
		"desc": "Ascenso progresivo con barandas naranjas/azules y torres de soporte.",
		"color": Color("#f59e0b"),
	},
	{
		"id": "ramp_down",
		"name": "Bajada Turbo",
		"tag": "BAJADA",
		"desc": "Descenso vertiginoso con acelerador neón al final de la pendiente.",
		"color": Color("#22d3ee"),
	},
	{
		"id": "sharp_l_left",
		"name": "Curva en L Izq.",
		"tag": "CURVA L",
		"desc": "Esquina cerrada de 90° en L a la izquierda con muro exterior de rebote.",
		"color": Color("#ef4444"),
	},
	{
		"id": "sharp_l_right",
		"name": "Curva en L Der.",
		"tag": "CURVA L",
		"desc": "Esquina cerrada de 90° en L a la derecha con muro exterior de rebote.",
		"color": Color("#f43f5e"),
	},
	{
		"id": "space_portal_jump",
		"name": "Portal Espacial",
		"tag": "PORTAL",
		"desc": "Entra al portal cian para teletransportarte al otro lado del abismo cósmico.",
		"color": Color("#a855f7"),
	},
	{
		"id": "parkour_containers",
		"name": "Contenedores GTA",
		"tag": "PARKOUR",
		"desc": "Contenedores flotantes de colores en zigzag suspendidos en el cielo.",
		"color": Color("#f97316"),
	},
	{
		"id": "parkour_rainbow_steps",
		"name": "Escalera Arcoíris",
		"tag": "PARKOUR",
		"desc": "Ascenso vibrante sobre bloques arcoíris estilo GTA V Parkour.",
		"color": Color("#ec4899"),
	},
	{
		"id": "parkour_beams",
		"name": "Vigas de Equilibrio",
		"tag": "PRECISIÓN",
		"desc": "Viga estrecha de acero en las alturas: ¡mantén las ruedas derechas!",
		"color": Color("#facc15"),
	},
	{
		"id": "parkour_windmill",
		"name": "Molino Gigante",
		"tag": "PARKOUR",
		"desc": "Aspas gigantes giratorias sobre la rampa: ¡mide el momento exacto!",
		"color": Color("#f43f5e"),
	},
	{
		"id": "parkour_tube",
		"name": "Tubo Acrobático",
		"tag": "STUNT",
		"desc": "Medio tubo rayado de alta velocidad estilo GTA V Stunt Race.",
		"color": Color("#22c55e"),
	},
	{
		"id": "parkour_wallride",
		"name": "Wall-Ride Neón",
		"tag": "PARKOUR",
		"desc": "Pared inclinada neón con turbo para cruzar inclinado sobre el vacío.",
		"color": Color("#d946ef"),
	},
	{
		"id": "parkour_megaramp",
		"name": "Mega Rampa GTA",
		"tag": "MEGA SALTO",
		"desc": "Bajada vertiginosa con turbo directo a un salto gigante sobre pista estrecha.",
		"color": Color("#06b6d4"),
	},
	{
		"id": "parkour_wrecking_balls",
		"name": "Bolas Demoledoras",
		"tag": "EXTREMO",
		"desc": "Pasarela estrecha sin bordes barrida por 3 esferas con púas. ¡Cero fallos!",
		"color": Color("#ef4444"),
	},
]


static func get_piece_info(piece_id: String) -> Dictionary:
	for info in BUILDABLE_PIECES:
		if info["id"] == piece_id:
			return info
	return {"id": piece_id, "name": piece_id, "tag": "PISTA", "desc": "", "color": Color.WHITE}


static func create_piece(piece_id: String) -> TrackPiece:
	var piece := TrackPiece.new()
	piece.piece_id = piece_id
	piece.display_name = get_piece_info(piece_id)["name"]

	match piece_id:
		"start":
			_build_start(piece)
		"finish":
			_build_finish(piece)
		"straight":
			_build_straight(piece)
		"turn_left":
			piece.add_curved_turn(13.0, STANDARD_WIDTH, false, 10)
		"turn_right":
			piece.add_curved_turn(13.0, STANDARD_WIDTH, true, 10)
		"boost_strip":
			_build_boost_strip(piece)
		"jump_ramp":
			_build_jump_ramp(piece)
		"split_jump":
			_build_split_jump(piece)
		"stunt_steps":
			_build_stunt_steps(piece)
		"chicane_slalom":
			_build_chicane_slalom(piece)
		"twin_bridge":
			_build_twin_bridge(piece)
		"narrow_bridge":
			_build_narrow_bridge(piece)
		"ice_zone":
			_build_ice_zone(piece)
		"sweeper_hazard":
			_build_sweeper_hazard(piece)
		"piston_hazard":
			_build_piston_hazard(piece)
		"pinball_alley":
			_build_pinball_alley(piece)
		"crusher_zone":
			_build_crusher_zone(piece)
		"spiked_drum":
			_build_spiked_drum(piece)
		"turbine_launcher":
			_build_turbine_launcher(piece)
		"loop_360":
			piece.add_loop_360(8.4, 7.6, 8.8, 36)
		"long_curve_left":
			piece.add_elevated_curve(21.0, STANDARD_WIDTH, PI * 0.5, 0.0, false, 16, true, true)
		"long_curve_right":
			piece.add_elevated_curve(21.0, STANDARD_WIDTH, PI * 0.5, 0.0, true, 16, true, true)
		"spiral_climb_right":
			piece.add_spiral_tower(12.5, 8.4, 6.6, true, 32)
		"spiral_climb_left":
			piece.add_spiral_tower(12.5, 8.4, 6.6, false, 32)
		"spiral_drop_right":
			piece.add_spiral_tower(12.5, 8.4, -6.6, true, 32)
		"spiral_drop_left":
			piece.add_spiral_tower(12.5, 8.4, -6.6, false, 32)
		"diag_drop_right":
			piece.add_elevated_curve(18.5, STANDARD_WIDTH, PI * 0.25, -4.2, true, 12, false, true)
		"diag_drop_left":
			piece.add_elevated_curve(18.5, STANDARD_WIDTH, PI * 0.25, -4.2, false, 12, false, true)
		"curve_drop_right":
			piece.add_elevated_curve(19.5, STANDARD_WIDTH, PI * 0.5, -5.2, true, 16, false, true)
		"curve_drop_left":
			piece.add_elevated_curve(19.5, STANDARD_WIDTH, PI * 0.5, -5.2, false, 16, false, true)
		"narrow_l_left":
			_build_narrow_l_turn(piece, false)
		"narrow_l_right":
			_build_narrow_l_turn(piece, true)
		"narrow_zigzag_climb":
			_build_narrow_zigzag_climb(piece)
		"steep_climb_narrow":
			_build_steep_climb_narrow(piece)
		"danger_drop_l_right":
			_build_danger_drop_l(piece, true)
		"danger_drop_l_left":
			_build_danger_drop_l(piece, false)
		"calibrated_speed_jump":
			_build_calibrated_speed_jump(piece)
		"side_jump_right":
			_build_side_jump(piece, true)
		"side_jump_left":
			_build_side_jump(piece, false)
		"wall_bounce_drop":
			_build_wall_bounce_drop(piece)
		"wall_bounce_bank_right":
			_build_wall_bounce_bank(piece, true)
		"wall_bounce_bank_left":
			_build_wall_bounce_bank(piece, false)
		"parkour_log_bridge":
			_build_parkour_log_bridge(piece)
		"parkour_suspension_bridge":
			_build_parkour_suspension_bridge(piece)
		"parkour_seesaw_climb":
			_build_parkour_seesaw_climb(piece)
		"parkour_twin_rails":
			_build_parkour_twin_rails(piece)
		"ramp_up":
			piece.add_slope_section(22.0, 4.5, STANDARD_WIDTH, Color("#f97316"))
		"ramp_down":
			piece.add_slope_section(22.0, -4.5, STANDARD_WIDTH, Color("#22d3ee"))
		"sharp_l_left":
			piece.add_elevated_curve(7.6, STANDARD_WIDTH, PI * 0.5, 0.0, false, 8, true, false)
		"sharp_l_right":
			piece.add_elevated_curve(7.6, STANDARD_WIDTH, PI * 0.5, 0.0, true, 8, true, false)
		"space_portal_jump":
			_build_space_portal(piece)
		"parkour_containers":
			_build_parkour_containers(piece)
		"parkour_rainbow_steps":
			_build_parkour_rainbow_steps(piece)
		"parkour_beams":
			_build_parkour_beams(piece)
		"parkour_windmill":
			_build_parkour_windmill(piece)
		"parkour_tube":
			_build_parkour_tube(piece)
		"parkour_wallride":
			_build_parkour_wallride(piece)
		"parkour_megaramp":
			_build_parkour_megaramp(piece)
		"parkour_wrecking_balls":
			_build_parkour_wrecking_balls(piece)
		_:
			_build_straight(piece)

	return piece


static func _build_start(p: TrackPiece) -> void:
	var length := 14.0
	var width := 9.2
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt())
	p.add_straight_curbs(length, width, 0.0, -length, true, true, 0.3)
	p.add_side_rails(width, 0.0, -length, Color("#2ec4b6"), 1.1)

	p.add_box(Vector3(0.0, 0.45, 0.35), Vector3(width + 0.8, 1.0, 0.7), TrackPiece.mat_curb_red(), Vector3.ZERO, true)

	var white_mat := TrackPiece.mat_curb_white()
	var dark_mat := TrackPiece.mat_hazard_dark()
	var cols := 8
	var tile_w := (width - 0.4) / float(cols)
	for c in range(cols):
		for r in range(2):
			var mat := white_mat if ((c + r) % 2 == 0) else dark_mat
			var x := -width * 0.5 + 0.2 + tile_w * (float(c) + 0.5)
			var z := -10.2 - float(r) * 0.7
			p.add_box(Vector3(x, 0.02, z), Vector3(tile_w, 0.04, 0.7), mat, Vector3.ZERO, false)

	# Biome-specific Monumental Start Arch for ALL worlds (Desert, Mountain, Ice, Lava, Water, Space!)
	VisualProps.add_canyon_start_arch(p, Vector3(0.0, 0.0, -10.5), width, "START / SALIDA", p, TrackPiece.current_theme_id)

	VisualProps.spawn_glb(p, "grandstand", Vector3(-8.4, -0.4, -6.5), Vector3(0.0, 90.0, 0.0), Vector3(0.95, 0.95, 0.95), p)
	VisualProps.spawn_glb(p, "grandstand", Vector3(8.4, -0.4, -6.5), Vector3(0.0, -90.0, 0.0), Vector3(0.95, 0.95, 0.95), p)
	VisualProps.spawn_glb(p, "tire_stack", Vector3(-width * 0.5 - 0.55, 0.0, -1.6), Vector3(0.0, 90.0, 0.0), Vector3(0.85, 0.85, 0.85), p)
	VisualProps.spawn_glb(p, "tire_stack", Vector3(width * 0.5 + 0.55, 0.0, -1.6), Vector3(0.0, -90.0, 0.0), Vector3(0.85, 0.85, 0.85), p)
	VisualProps.add_under_thruster(p, Vector3(0.0, -1.2, -7.0), 2.2, Color("#2ec4b6"), p)

	p.local_waypoints = [Vector3(0.0, 0.0, -4.0), Vector3(0.0, 0.0, -9.0), Vector3(0.0, 0.0, -14.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_finish(p: TrackPiece) -> void:
	var length := 12.0
	var width := 9.2
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt())
	p.add_straight_curbs(length, width, 0.0, -length, true, true, 0.35)
	p.add_side_rails(width, 0.0, -length, Color("#ffd166"), 1.3)

	var white_mat := TrackPiece.mat_curb_white()
	var dark_mat := TrackPiece.mat_hazard_dark()
	var gold_mat := TrackPiece.mat_finish_gold()
	var cols := 8
	var tile_w := (width - 0.4) / float(cols)
	for c in range(cols):
		for r in range(2):
			var mat := white_mat if ((c + r) % 2 == 0) else dark_mat
			var x := -width * 0.5 + 0.2 + tile_w * (float(c) + 0.5)
			var z := -4.0 - float(r) * 0.8
			p.add_box(Vector3(x, 0.02, z), Vector3(tile_w, 0.04, 0.8), mat, Vector3.ZERO, false)

	# Biome-specific Monumental Finish Arch for ALL worlds!
	VisualProps.add_canyon_start_arch(p, Vector3(0.0, 0.0, -4.4), width, "START / META", p, TrackPiece.current_theme_id)
	VisualProps.spawn_glb(p, "grandstand", Vector3(-8.5, -0.4, -6.5), Vector3(0.0, 90.0, 0.0), Vector3(0.9, 0.9, 0.9), p)
	VisualProps.spawn_glb(p, "grandstand", Vector3(8.5, -0.4, -6.5), Vector3(0.0, -90.0, 0.0), Vector3(0.9, 0.9, 0.9), p)
	VisualProps.spawn_glb(p, "tire_stack", Vector3(-width * 0.5 - 0.5, 0.0, -9.8), Vector3(0.0, 90.0, 0.0), Vector3(0.85, 0.85, 0.85), p)
	VisualProps.spawn_glb(p, "tire_stack", Vector3(width * 0.5 + 0.5, 0.0, -9.8), Vector3(0.0, -90.0, 0.0), Vector3(0.85, 0.85, 0.85), p)
	VisualProps.add_under_thruster(p, Vector3(0.0, -1.2, -6.0), 2.3, Color("#ffd166"), p)

	p.add_box(Vector3(0.0, 0.55, -length + 0.35), Vector3(width + 0.6, 1.1, 0.7), TrackPiece.mat_curb_red(), Vector3.ZERO, true)

	# Tall + wide aerial finish trigger (Y: -1m to +25m) so flying over the finish line ALWAYS counts!
	p.add_trigger_area(Vector3(0.0, 12.0, -4.8), Vector3(width + 8.0, 26.0, 5.2), "finish")

	p.local_waypoints = [Vector3(0.0, 0.0, -4.4), Vector3(0.0, 0.0, -9.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _add_solid_hazard_body(parent: Node3D, shape: Shape3D, pos: Vector3, p: TrackPiece, mover: HazardMover = null, is_moving: bool = false) -> PhysicsBody3D:
	var body: PhysicsBody3D
	if is_moving:
		var ab := AnimatableBody3D.new()
		ab.sync_to_physics = false
		body = ab
	else:
		body = StaticBody3D.new()
	body.position = pos
	body.collision_layer = 4 # Layer 3: Hazards (Car collision_mask = 7 includes bit 4!)
	body.collision_mask = 0
	if mover != null:
		body.set_meta("hazard_mover", mover)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	p.register_collider(body)
	return body


static func _build_straight(p: TrackPiece) -> void:
	var length := 16.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt())
	p.add_center_dashes(length)
	p.add_straight_curbs(length, width, 0.0, -length, true, true, 0.24)
	p.add_side_rails(width, 0.0, -length, Color("#38bdf8"), 0.85)
	VisualProps.add_light_post(p, Vector3(-width * 0.5 - 0.6, 0.0, -8.0), 0.0, Color("#38bdf8"), p)
	VisualProps.add_light_post(p, Vector3(width * 0.5 + 0.6, 0.0, -8.0), 180.0, Color("#38bdf8"), p)
	p.local_waypoints = [Vector3(0.0, 0.0, -4.0), Vector3(0.0, 0.0, -8.0), Vector3(0.0, 0.0, -12.0), Vector3(0.0, 0.0, -16.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_boost_strip(p: TrackPiece) -> void:
	var length := 18.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt_dark())
	p.add_side_rails(width, 0.0, -length, Color("#00f5d4"), 1.6)
	var neon := TrackPiece.mat_boost()
	p.add_box(Vector3(-width * 0.5 + 0.18, 0.02, -length * 0.5), Vector3(0.28, 0.05, length), neon, Vector3.ZERO, false)
	p.add_box(Vector3(width * 0.5 - 0.18, 0.02, -length * 0.5), Vector3(0.28, 0.05, length), neon, Vector3.ZERO, false)
	p.add_boost_pad(Vector3(0.0, 0.0, -9.0), 4.6, 4.8)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 2.7, -9.0), 4.8, Color("#00f5d4"), Vector3.ZERO, p)
	p.local_waypoints = [Vector3(0.0, 0.0, -4.5), Vector3(0.0, 0.0, -9.0), Vector3(0.0, 0.0, -13.5), Vector3(0.0, 0.0, -18.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_jump_ramp(p: TrackPiece) -> void:
	var length := 25.0
	var entry_w := STANDARD_WIDTH
	var ramp_w := 6.4
	var land_w := 7.2

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.6), Vector3(entry_w, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	p.add_side_rails(entry_w, 0.0, -3.2, Color("#facc15"), 1.1)

	p.add_wedge_ramp(-3.2, -9.2, 0.0, 2.1, ramp_w, TrackPiece.mat_ramp())
	p.add_box(Vector3(0.0, 2.12, -9.0), Vector3(ramp_w, 0.08, 0.5), VisualProps.make_emissive_mat(Color("#ffd166"), 1.9), Vector3.ZERO, false)
	VisualProps.add_traffic_cone(p, Vector3(-3.9, 0.0, -2.5), p)
	VisualProps.add_traffic_cone(p, Vector3(3.9, 0.0, -2.5), p)
	VisualProps.add_under_thruster(p, Vector3(0.0, -1.1, -7.2), 1.6, Color("#ff6b00"), p)

	# 7.4m Skill Gap (z: -9.2 -> -16.6)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 3.5, -12.9), 4.6, Color("#ff6b00"), Vector3.ZERO, p)

	p.add_wedge_ramp(-16.6, -20.0, 0.65, 0.0, land_w, TrackPiece.mat_asphalt_dark())
	p.add_box(Vector3(-land_w * 0.5 + 0.35, 1.15, -17.2), Vector3(0.55, 0.9, 0.55), TrackPiece.mat_curb_red(), Vector3.ZERO, true)
	p.add_box(Vector3(land_w * 0.5 - 0.35, 1.15, -17.2), Vector3(0.55, 0.9, 0.55), TrackPiece.mat_curb_red(), Vector3.ZERO, true)
	VisualProps.add_under_thruster(p, Vector3(0.0, -1.1, -19.5), 1.7, Color("#facc15"), p)

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -22.5), Vector3(entry_w, TrackPiece.ROAD_THICKNESS, 5.0), TrackPiece.mat_asphalt())
	p.add_straight_curbs(5.0, entry_w, -20.0, -25.0, true, true, 0.24)
	p.add_side_rails(entry_w, -20.0, -25.0, Color("#facc15"), 1.1)

	p.local_waypoints = [Vector3(0.0, 0.6, -6.0), Vector3(0.0, 2.2, -12.9), Vector3(0.0, 0.2, -19.5), Vector3(0.0, 0.0, -25.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_split_jump(p: TrackPiece) -> void:
	var length := 25.0
	var width := STANDARD_WIDTH
	var ring_x := 3.15

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.6), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	p.add_side_rails(width, 0.0, -3.2, Color("#f43f5e"), 1.2)

	# Full-width unified launch ramp (sin hueco en la mitad!) with glowing lip & cleanly separated twin stunt rings
	p.add_wedge_ramp(-3.2, -9.0, 0.0, 2.05, width, TrackPiece.mat_ramp())
	p.add_box(Vector3(0.0, 2.07, -8.8), Vector3(width, 0.07, 0.45), VisualProps.make_emissive_mat(Color("#ffd166"), 1.8), Vector3.ZERO, false)
	for side in [-1.0, 1.0]:
		var ring_col := Color("#ec4899") if side < 0.0 else Color("#00f5d4")
		VisualProps.add_stunt_ring(p, Vector3(side * ring_x, 3.0, -12.6), 2.15, ring_col, Vector3.ZERO, p)

	# 7.0m Clean Jump Gap (z: -9.0 -> -16.0), sin cubo bloqueando el aterrizaje!
	p.add_wedge_ramp(-16.0, -19.2, 0.55, 0.0, width, TrackPiece.mat_asphalt_dark())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -22.1), Vector3(width, TrackPiece.ROAD_THICKNESS, 5.8), TrackPiece.mat_asphalt())
	p.add_straight_curbs(5.8, width, -19.2, -25.0, true, true, 0.24)
	p.add_side_rails(width, -19.2, -25.0, Color("#f43f5e"), 1.2)

	p.local_waypoints = [Vector3(0.0, 0.6, -6.0), Vector3(0.0, 2.0, -12.5), Vector3(0.0, 0.2, -19.0), Vector3(0.0, 0.0, -25.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_stunt_steps(p: TrackPiece) -> void:
	var length := 30.0
	var width := STANDARD_WIDTH

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.2), Vector3(width, TrackPiece.ROAD_THICKNESS, 2.4), TrackPiece.mat_asphalt())
	p.add_side_rails(width, 0.0, -2.4, Color("#fbbf24"), 1.2)
	p.add_wedge_ramp(-2.4, -7.0, 0.0, 1.75, 6.6, TrackPiece.mat_ramp())
	VisualProps.add_stunt_ring(p, Vector3(0.0, 3.0, -9.8), 4.1, Color("#ffd166"), Vector3.ZERO, p)

	# Gap 1: 5.6m (-7.0 -> -12.6), mid island (-12.6 -> -16.6), Ramp 2 (-16.6 -> -21.0)
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5 + 0.30, -14.6), Vector3(6.8, TrackPiece.ROAD_THICKNESS, 4.0), TrackPiece.mat_asphalt_dark())
	VisualProps.add_under_thruster(p, Vector3(0.0, -0.9, -14.6), 1.9, Color("#00f5d4"), p)
	p.add_wedge_ramp(-16.6, -21.0, 0.30, 2.15, 6.0, TrackPiece.mat_ramp())
	p.add_box(Vector3(0.0, 2.18, -20.8), Vector3(6.0, 0.07, 0.45), VisualProps.make_emissive_mat(Color("#ff6b00"), 2.0), Vector3.ZERO, false)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 3.6, -23.8), 4.2, Color("#ff4d2e"), Vector3.ZERO, p)

	# Gap 2: 5.6m (-21.0 -> -26.6), exit (-26.6 -> -30.0)
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -28.3), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.4), TrackPiece.mat_asphalt())
	p.add_straight_curbs(3.4, width, -26.6, -30.0, true, true, 0.24)
	p.add_side_rails(width, -26.6, -30.0, Color("#fbbf24"), 1.2)

	p.local_waypoints = [Vector3(0.0, 0.9, -5.0), Vector3(0.0, 0.4, -14.6), Vector3(0.0, 1.7, -23.6), Vector3(0.0, 0.0, -30.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_chicane_slalom(p: TrackPiece) -> void:
	var length := 22.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt_dark())
	p.add_side_rails(width, 0.0, -length, Color("#22d3ee"), 1.2)

	var warn := VisualProps.make_emissive_mat(Color("#ffb703"), 1.3)
	var red := TrackPiece.mat_curb_red()
	p.add_box(Vector3(-width * 0.5 + 0.14, 0.02, -length * 0.5), Vector3(0.24, 0.04, length), warn, Vector3.ZERO, false)
	p.add_box(Vector3(width * 0.5 - 0.14, 0.02, -length * 0.5), Vector3(0.24, 0.04, length), warn, Vector3.ZERO, false)

	var barriers := [
		Vector3(-2.1, 0.65, -5.5),
		Vector3(2.1, 0.65, -11.0),
		Vector3(-2.1, 0.65, -16.5),
	]
	for bpos in barriers:
		p.add_box(bpos, Vector3(4.6, 1.3, 1.1), red, Vector3.ZERO, true)
		p.add_box(bpos + Vector3(0.0, 0.72, 0.0), Vector3(4.68, 0.18, 1.18), warn, Vector3.ZERO, false)
		VisualProps.add_traffic_cone(p, Vector3(-bpos.x * 1.4, 0.0, bpos.z), p)

	p.local_waypoints = [Vector3(2.2, 0.0, -5.5), Vector3(-2.2, 0.0, -11.0), Vector3(2.2, 0.0, -16.5), Vector3(0.0, 0.0, -22.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_twin_bridge(p: TrackPiece) -> void:
	var length := 18.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.75), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.5), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.75), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.5), TrackPiece.mat_asphalt())

	var bridge_len := length - 7.0
	var bridge_w := 3.1
	var bridge_x := width * 0.5 - bridge_w * 0.5
	var center_z := -length * 0.5
	p.add_box(Vector3(-bridge_x, -TrackPiece.ROAD_THICKNESS * 0.5, center_z), Vector3(bridge_w, TrackPiece.ROAD_THICKNESS, bridge_len), TrackPiece.mat_asphalt_dark())
	p.add_box(Vector3(bridge_x, -TrackPiece.ROAD_THICKNESS * 0.5, center_z), Vector3(bridge_w, TrackPiece.ROAD_THICKNESS, bridge_len), TrackPiece.mat_asphalt_dark())

	var warn := TrackPiece.mat_hazard_yellow()
	p.add_box(Vector3(-bridge_x + bridge_w * 0.5 - 0.12, 0.02, center_z), Vector3(0.24, 0.05, bridge_len), warn, Vector3.ZERO, false)
	p.add_box(Vector3(bridge_x - bridge_w * 0.5 + 0.12, 0.02, center_z), Vector3(0.24, 0.05, bridge_len), warn, Vector3.ZERO, false)
	p.add_side_rails(width, 0.0, -length, Color("#a855f7"), 1.2)
	VisualProps.add_under_thruster(p, Vector3(-bridge_x, -1.1, center_z), 1.2, Color("#a855f7"), p)
	VisualProps.add_under_thruster(p, Vector3(bridge_x, -1.1, center_z), 1.2, Color("#a855f7"), p)

	p.local_waypoints = [Vector3(0.0, 0.0, -4.5), Vector3(-bridge_x, 0.0, -9.0), Vector3(0.0, 0.0, -13.5), Vector3(0.0, 0.0, -18.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_narrow_bridge(p: TrackPiece) -> void:
	var length := 16.0
	var entry_w := STANDARD_WIDTH
	var narrow_w := 4.4
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.2), Vector3(entry_w, TrackPiece.ROAD_THICKNESS, 2.4), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.2), Vector3(entry_w, TrackPiece.ROAD_THICKNESS, 2.4), TrackPiece.mat_asphalt())
	var mid_len := length - 4.8
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(narrow_w, TrackPiece.ROAD_THICKNESS, mid_len), TrackPiece.mat_asphalt_dark())

	var warn := TrackPiece.mat_hazard_yellow()
	p.add_box(Vector3(-narrow_w * 0.5 + 0.15, 0.02, -length * 0.5), Vector3(0.28, 0.05, mid_len), warn, Vector3.ZERO, false)
	p.add_box(Vector3(narrow_w * 0.5 - 0.15, 0.02, -length * 0.5), Vector3(0.28, 0.05, mid_len), warn, Vector3.ZERO, false)
	p.add_side_rails(narrow_w, -2.4, -length + 2.4, Color("#ef4444"), 1.3)
	VisualProps.add_traffic_cone(p, Vector3(-3.3, 0.0, -1.8), p)
	VisualProps.add_traffic_cone(p, Vector3(3.3, 0.0, -1.8), p)

	p.local_waypoints = [Vector3(0.0, 0.0, -4.0), Vector3(0.0, 0.0, -8.0), Vector3(0.0, 0.0, -12.0), Vector3(0.0, 0.0, -16.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_ice_zone(p: TrackPiece) -> void:
	var length := 18.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.0), Vector3(width, TrackPiece.ROAD_THICKNESS, 2.0), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.0), Vector3(width, TrackPiece.ROAD_THICKNESS, 2.0), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length - 4.0), TrackPiece.mat_ice())
	p.add_side_rails(width, -2.0, -length + 2.0, Color("#7bdff2"), 1.4)
	p.add_trigger_area(Vector3(0.0, 0.7, -length * 0.5), Vector3(width, 1.8, length - 4.0), "ice")
	VisualProps.add_light_post(p, Vector3(-width * 0.5 - 0.6, 0.0, -9.0), 0.0, Color("#7bdff2"), p)
	VisualProps.add_light_post(p, Vector3(width * 0.5 + 0.6, 0.0, -9.0), 180.0, Color("#7bdff2"), p)

	p.local_waypoints = [Vector3(0.0, 0.0, -4.5), Vector3(0.0, 0.0, -9.0), Vector3(0.0, 0.0, -13.5), Vector3(0.0, 0.0, -18.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_sweeper_hazard(p: TrackPiece) -> void:
	var length := 18.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt())
	p.add_center_dashes(length)

	var pivot := HazardMover.new()
	pivot.position = Vector3(0.0, 0.0, -length * 0.5)
	pivot.motion_type = HazardMover.MotionType.ROTATE_Y
	pivot.speed = 2.05
	pivot.push_strength = 22.0
	p.add_child(pivot)
	p.register_hazard(pivot)

	var hub_mi := MeshInstance3D.new()
	var hub_mesh := CylinderMesh.new()
	hub_mesh.top_radius = 0.75
	hub_mesh.bottom_radius = 0.85
	hub_mesh.height = 1.3
	hub_mi.mesh = hub_mesh
	hub_mi.material_override = TrackPiece.mat_hazard_dark()
	hub_mi.position = Vector3(0.0, 0.65, 0.0)
	pivot.add_child(hub_mi)
	p.register_mesh(hub_mi)

	var hub_shape := CylinderShape3D.new()
	hub_shape.radius = 0.88
	hub_shape.height = 1.35
	_add_solid_hazard_body(p, hub_shape, Vector3(0.0, 0.65, -length * 0.5), p, pivot, false)

	var arm_mi := MeshInstance3D.new()
	var arm_mesh := BoxMesh.new()
	arm_mesh.size = Vector3(8.8, 0.75, 0.75)
	arm_mi.mesh = arm_mesh
	arm_mi.material_override = TrackPiece.mat_hazard_yellow()
	arm_mi.position = Vector3(0.0, 0.7, 0.0)
	pivot.add_child(arm_mi)
	p.register_mesh(arm_mi)

	var arm_solid := BoxShape3D.new()
	arm_solid.size = Vector3(8.8, 0.85, 0.82)
	_add_solid_hazard_body(pivot, arm_solid, Vector3(0.0, 0.7, 0.0), p, pivot, true)

	var area := Area3D.new()
	area.position = Vector3(0.0, 0.7, 0.0)
	area.collision_layer = 8
	area.collision_mask = 2
	area.set_meta("trigger_type", "hazard_push")
	area.set_meta("hazard_mover", pivot)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(9.1, 1.25, 1.15)
	col.shape = shape
	area.add_child(col)
	pivot.add_child(area)
	p.register_collider(area)

	p.local_waypoints = [Vector3(0.0, 0.0, -4.5), Vector3(0.0, 0.0, -9.0), Vector3(0.0, 0.0, -13.5), Vector3(0.0, 0.0, -18.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_piston_hazard(p: TrackPiece) -> void:
	var length := 18.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt())
	p.add_center_dashes(length)

	for idx in range(2):
		var z_pos := -6.0 if idx == 0 else -12.0
		var mover := HazardMover.new()
		mover.position = Vector3(0.0, 0.65, z_pos)
		mover.motion_type = HazardMover.MotionType.SLIDE_X
		mover.speed = 2.5
		mover.amplitude = 2.9
		mover.phase = 0.0 if idx == 0 else PI
		mover.push_strength = 19.0
		p.add_child(mover)
		p.register_hazard(mover)

		var mi := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(3.4, 1.1, 1.4)
		mi.mesh = mesh
		mi.material_override = TrackPiece.mat_curb_red() if idx == 0 else TrackPiece.mat_hazard_yellow()
		mover.add_child(mi)
		p.register_mesh(mi)

		var solid_sh := BoxShape3D.new()
		solid_sh.size = Vector3(3.4, 1.15, 1.45)
		_add_solid_hazard_body(mover, solid_sh, Vector3.ZERO, p, mover, true)

		var area := Area3D.new()
		area.collision_layer = 8
		area.collision_mask = 2
		area.set_meta("trigger_type", "hazard_push")
		area.set_meta("hazard_mover", mover)
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(3.75, 1.35, 1.75)
		col.shape = shape
		area.add_child(col)
		mover.add_child(area)
		p.register_collider(area)

	p.local_waypoints = [Vector3(0.0, 0.0, -4.5), Vector3(0.0, 0.0, -9.0), Vector3(0.0, 0.0, -13.5), Vector3(0.0, 0.0, -18.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_pinball_alley(p: TrackPiece) -> void:
	# Pack 1: 3 glowing Blender Pinball Bumpers that violently bounce cars on contact!
	var length := 20.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt_dark())
	p.add_side_rails(width, 0.0, -length, Color("#00f5d4"), 1.4)

	var positions := [
		Vector3(-2.1, 0.0, -5.5),
		Vector3(2.1, 0.0, -10.2),
		Vector3(-1.4, 0.0, -15.0),
	]
	for bpos in positions:
		var mover := HazardMover.new()
		mover.position = bpos
		mover.motion_type = HazardMover.MotionType.STATIC_BUMPER
		mover.push_strength = 26.0
		p.add_child(mover)
		p.register_hazard(mover)

		VisualProps.spawn_glb(mover, "pinball_bumper", Vector3.ZERO, Vector3.ZERO, Vector3(1.1, 1.1, 1.1), p)

		var core_sh := CylinderShape3D.new()
		core_sh.radius = 1.25
		core_sh.height = 1.25
		_add_solid_hazard_body(mover, core_sh, Vector3(0.0, 0.62, 0.0), p, mover, false)

		var area := Area3D.new()
		area.collision_layer = 8
		area.collision_mask = 2
		area.set_meta("trigger_type", "hazard_push")
		area.set_meta("hazard_mover", mover)
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 1.60
		shape.height = 1.45
		col.shape = shape
		col.position = Vector3(0.0, 0.65, 0.0)
		area.add_child(col)
		mover.add_child(area)
		p.register_collider(area)

	p.local_waypoints = [Vector3(2.0, 0.0, -5.5), Vector3(-2.0, 0.0, -10.2), Vector3(2.0, 0.0, -15.0), Vector3(0.0, 0.0, -20.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_crusher_zone(p: TrackPiece) -> void:
	# Pack 1: Industrial Hydraulic Press Gate (Hammer pounds up and down!)
	var length := 18.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt())
	p.add_side_rails(width, 0.0, -length, Color("#facc15"), 1.2)
	p.add_center_dashes(length)

	var gate := VisualProps.spawn_glb(p, "crusher_gate", Vector3(0.0, 0.0, -9.0), Vector3.ZERO, Vector3.ONE, p)
	if gate:
		# Solid colliders for the 2 steel gantry pillars so cars never pass through the frame!
		for px in [-4.4, 4.4]:
			var pil_sh := BoxShape3D.new()
			pil_sh.size = Vector3(1.35, 5.2, 2.2)
			_add_solid_hazard_body(gate, pil_sh, Vector3(px, 2.6, 0.0), p, null, false)

		var hammer := gate.find_child("Hammer", true, false) as Node3D
		if hammer:
			var h_pos := hammer.position
			hammer.owner = null
			hammer.get_parent().remove_child(hammer)
			var mover := HazardMover.new()
			mover.position = h_pos + Vector3(0.0, 0.45, 0.0)
			mover.motion_type = HazardMover.MotionType.SLIDE_Y
			mover.speed = 2.6
			mover.amplitude = 1.65
			mover.push_strength = 23.0
			gate.add_child(mover)
			p.register_hazard(mover)
			hammer.position = Vector3.ZERO
			mover.add_child(hammer)

			var h_solid := BoxShape3D.new()
			h_solid.size = Vector3(5.35, 1.55, 1.95)
			_add_solid_hazard_body(mover, h_solid, Vector3(0.0, -0.1, 0.0), p, mover, true)

			var area := Area3D.new()
			area.collision_layer = 8
			area.collision_mask = 2
			area.set_meta("trigger_type", "hazard_push")
			area.set_meta("hazard_mover", mover)
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(5.65, 1.75, 2.25)
			col.shape = shape
			col.position = Vector3(0.0, -0.1, 0.0)
			area.add_child(col)
			mover.add_child(area)
			p.register_collider(area)

	p.local_waypoints = [Vector3(0.0, 0.0, -4.5), Vector3(0.0, 0.0, -9.0), Vector3(0.0, 0.0, -13.5), Vector3(0.0, 0.0, -18.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_spiked_drum(p: TrackPiece) -> void:
	# Pack 1: Two staggered spinning Red & Chrome Spiked Rollers forcing an intense S-dodge!
	var length := 20.0
	var width := STANDARD_WIDTH
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length), TrackPiece.mat_asphalt_dark())
	p.add_side_rails(width, 0.0, -length, Color("#ef4444"), 1.35)

	var drum_configs := [
		[Vector3(-2.1, 0.0, -6.5), 4.2],
		[Vector3(2.1, 0.0, -13.5), -4.2],
	]
	for cfg in drum_configs:
		var dpos: Vector3 = cfg[0]
		var spd: float = cfg[1]
		var inst := VisualProps.spawn_glb(p, "spiked_roller", dpos, Vector3.ZERO, Vector3(0.56, 0.95, 0.95), p)
		if inst:
			# Solid colliders for the 2 steel side mounts
			for mx in [-4.3, 4.3]:
				var m_sh := BoxShape3D.new()
				m_sh.size = Vector3(1.1, 1.9, 2.1)
				_add_solid_hazard_body(inst, m_sh, Vector3(mx, 0.95, 0.0), p, null, false)

			var roller := inst.find_child("Roller", true, false) as Node3D
			if roller:
				var rpos := roller.position
				roller.owner = null
				roller.get_parent().remove_child(roller)
				var mover := HazardMover.new()
				mover.position = rpos
				mover.motion_type = HazardMover.MotionType.ROTATE_X
				mover.speed = spd
				mover.push_strength = 25.0
				inst.add_child(mover)
				p.register_hazard(mover)
				roller.position = Vector3.ZERO
				mover.add_child(roller)

				var r_solid := BoxShape3D.new()
				r_solid.size = Vector3(7.8, 1.75, 1.75)
				_add_solid_hazard_body(mover, r_solid, Vector3.ZERO, p, mover, true)

				var area := Area3D.new()
				area.collision_layer = 8
				area.collision_mask = 2
				area.set_meta("trigger_type", "hazard_push")
				area.set_meta("hazard_mover", mover)
				var col := CollisionShape3D.new()
				var shape := BoxShape3D.new()
				shape.size = Vector3(8.2, 2.15, 2.15)
				col.shape = shape
				area.add_child(col)
				mover.add_child(area)
				p.register_collider(area)

	p.local_waypoints = [Vector3(2.5, 0.0, -6.5), Vector3(-2.5, 0.0, -13.5), Vector3(0.0, 0.0, -20.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_turbine_launcher(p: TrackPiece) -> void:
	# Original Aero-Tech Sky Festival Twin-Turbine Plasma Accelerator firing you over a smooth 8.8m jump!
	var length := 29.0
	var width := STANDARD_WIDTH

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -3.5), Vector3(width, TrackPiece.ROAD_THICKNESS, 7.0), TrackPiece.mat_asphalt_dark())
	p.add_side_rails(width, 0.0, -7.0, Color("#00f5d4"), 1.6)
	p.add_boost_pad(Vector3(0.0, 0.0, -3.5), 4.6, 5.0)

	var launcher := VisualProps.spawn_glb(p, "turbine_launcher", Vector3(0.0, 0.0, -3.5), Vector3.ZERO, Vector3.ONE, p)
	if launcher:
		for rpair in [["Rotor_L", 16.0], ["Rotor_R", -16.0]]:
			var rn := launcher.find_child(rpair[0], true, false) as Node3D
			if rn:
				var rpos := rn.position
				rn.owner = null
				rn.get_parent().remove_child(rn)
				var mover := HazardMover.new()
				mover.position = rpos
				mover.motion_type = HazardMover.MotionType.ROTATE_Z
				mover.speed = rpair[1]
				launcher.add_child(mover)
				p.register_hazard(mover)
				rn.position = Vector3.ZERO
				mover.add_child(rn)

	# Sleek plasma-trimmed launch ramp (z: -7.0 -> -12.4, y: 0 -> 2.15)
	p.add_wedge_ramp(-7.0, -12.4, 0.0, 2.15, 6.6, TrackPiece.mat_asphalt_dark())
	p.add_box(Vector3(0.0, 2.17, -12.2), Vector3(6.6, 0.08, 0.45), VisualProps.make_emissive_mat(Color("#00f5d4"), 2.2), Vector3.ZERO, false)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 3.8, -16.8), 4.8, Color("#ec4899"), Vector3.ZERO, p)

	# 8.8m Mega Jump Gap (z: -12.4 -> -21.2)!

	p.add_wedge_ramp(-21.2, -24.4, 0.65, 0.0, width, TrackPiece.mat_asphalt_dark())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -26.7), Vector3(width, TrackPiece.ROAD_THICKNESS, 4.6), TrackPiece.mat_asphalt())
	p.add_side_rails(width, -24.4, -29.0, Color("#ec4899"), 1.4)

	p.local_waypoints = [Vector3(0.0, 0.4, -5.0), Vector3(0.0, 2.3, -16.8), Vector3(0.0, 0.2, -24.4), Vector3(0.0, 0.0, -29.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_space_portal(p: TrackPiece) -> void:
	# Cosmic Warp Portal Piece: drive into the glowing Cyan Portal -> warp instantly out of Magenta Portal!
	var length := 28.0
	var width := STANDARD_WIDTH

	# Entry platform (z: 0 -> -8.0)
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -4.0), Vector3(width, TrackPiece.ROAD_THICKNESS, 8.0), TrackPiece.mat_asphalt_dark())
	p.add_side_rails(width, 0.0, -8.0, Color("#38bdf8"), 1.8)
	p.add_boost_pad(Vector3(0.0, 0.0, -2.8), 4.6, 2.8)

	# Glowing Cyan Entry Portal Ring + swirling core at z = -6.8
	VisualProps.add_stunt_ring(p, Vector3(0.0, 2.8, -6.8), 4.2, Color("#00f5d4"), Vector3.ZERO, p)
	var disc_in := MeshInstance3D.new()
	var dm_in := CylinderMesh.new()
	dm_in.top_radius = 3.4
	dm_in.bottom_radius = 3.4
	dm_in.height = 0.14
	dm_in.radial_segments = 24
	disc_in.mesh = dm_in
	disc_in.position = Vector3(0.0, 2.8, -6.8)
	disc_in.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var mat_in := StandardMaterial3D.new()
	mat_in.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_in.albedo_color = Color(0.0, 0.96, 0.84, 0.42)
	mat_in.emission_enabled = true
	mat_in.emission = Color("#00f5d4")
	mat_in.emission_energy_multiplier = 2.6
	disc_in.material_override = mat_in
	disc_in.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(disc_in)
	p.register_mesh(disc_in)

	var warp_trig := p.add_trigger_area(Vector3(0.0, 1.8, -6.6), Vector3(width + 1.0, 3.8, 2.6), "portal_warp")
	warp_trig.set_meta("portal_piece", p)
	warp_trig.set_meta("portal_exit_local", Vector3(0.0, 0.85, -20.2))

	# Floating energy beacon rings across the cosmic void (z: -8.0 -> -18.5)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 3.1, -11.4), 2.8, Color("#8b5cf6"), Vector3(0.0, 0.0, 15.0), p)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 3.1, -15.0), 2.8, Color("#ec4899"), Vector3(0.0, 0.0, -15.0), p)

	# Exit platform (z: -18.5 -> -28.0) with Magenta Exit Portal Ring!
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -23.25), Vector3(width, TrackPiece.ROAD_THICKNESS, 9.5), TrackPiece.mat_asphalt_dark())
	p.add_side_rails(width, -18.5, -28.0, Color("#ec4899"), 1.8)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 2.8, -19.2), 4.2, Color("#ec4899"), Vector3.ZERO, p)
	var disc_out := MeshInstance3D.new()
	disc_out.mesh = dm_in
	disc_out.position = Vector3(0.0, 2.8, -19.2)
	disc_out.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var mat_out := StandardMaterial3D.new()
	mat_out.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_out.albedo_color = Color(0.93, 0.28, 0.60, 0.40)
	mat_out.emission_enabled = true
	mat_out.emission = Color("#ec4899")
	mat_out.emission_energy_multiplier = 2.6
	disc_out.material_override = mat_out
	disc_out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(disc_out)
	p.register_mesh(disc_out)
	p.add_boost_pad(Vector3(0.0, 0.0, -24.0), 4.6, 3.0)

	p.local_waypoints = [Vector3(0.0, 0.0, -4.0), Vector3(0.0, 0.5, -6.8), Vector3(0.0, 0.5, -20.5), Vector3(0.0, 0.0, -28.0)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_parkour_containers(p: TrackPiece) -> void:
	# Clean non-overlapping staggered shipping containers with perpendicular steel transfer bridges (ZERO z-fighting!)
	var length := 32.4
	var width := STANDARD_WIDTH

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.6), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.6), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())

	# 3 staggered containers strictly separated along Z (no overlapping faces with bridges!)
	p.add_shipping_container(Vector3(-2.2, -1.1, -6.4), Vector3(3.6, 2.2, 6.4), Color("#ea580c"))
	p.add_shipping_container(Vector3(2.2, -1.1, -16.2), Vector3(3.6, 2.2, 6.4), Color("#0284c7"))
	p.add_shipping_container(Vector3(-2.2, -1.1, -26.0), Vector3(3.6, 2.2, 6.4), Color("#db2777"))

	# Clean perpendicular steel dock bridges sitting strictly in the Z gaps (-9.6..-13.0 and -19.4..-22.8)
	var deck_mat := TrackPiece.mat_asphalt_dark()
	var warn_mat := TrackPiece.mat_hazard_yellow()
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -11.3), Vector3(8.0, TrackPiece.ROAD_THICKNESS, 3.4), deck_mat, Vector3.ZERO, true)
	p.add_box(Vector3(0.0, 0.02, -9.75), Vector3(7.6, 0.03, 0.24), warn_mat, Vector3.ZERO, false)
	p.add_box(Vector3(0.0, 0.02, -12.85), Vector3(7.6, 0.03, 0.24), warn_mat, Vector3.ZERO, false)

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -21.1), Vector3(8.0, TrackPiece.ROAD_THICKNESS, 3.4), deck_mat, Vector3.ZERO, true)
	p.add_box(Vector3(0.0, 0.02, -19.55), Vector3(7.6, 0.03, 0.24), warn_mat, Vector3.ZERO, false)
	p.add_box(Vector3(0.0, 0.02, -22.65), Vector3(7.6, 0.03, 0.24), warn_mat, Vector3.ZERO, false)

	# Sliding pusher block sweeping cleanly across Bridge #2!
	var mover := HazardMover.new()
	mover.position = Vector3(0.0, 0.70, -21.1)
	mover.motion_type = HazardMover.MotionType.SLIDE_X
	mover.speed = 2.8
	mover.amplitude = 2.4
	mover.push_strength = 22.0
	p.add_child(mover)
	p.register_hazard(mover)
	var b_mi := MeshInstance3D.new()
	var b_m := BoxMesh.new()
	b_m.size = Vector3(1.5, 1.1, 1.3)
	b_mi.mesh = b_m
	b_mi.material_override = TrackPiece.mat_curb_red()
	mover.add_child(b_mi)
	p.register_mesh(b_mi)
	var b_solid := BoxShape3D.new()
	b_solid.size = Vector3(1.5, 1.15, 1.35)
	_add_solid_hazard_body(mover, b_solid, Vector3.ZERO, p, mover, true)
	var b_area := Area3D.new()
	b_area.collision_layer = 8
	b_area.collision_mask = 2
	b_area.set_meta("trigger_type", "hazard_push")
	b_area.set_meta("hazard_mover", mover)
	var b_col := CollisionShape3D.new()
	var b_sh := BoxShape3D.new()
	b_sh.size = Vector3(1.85, 1.35, 1.65)
	b_col.shape = b_sh
	b_area.add_child(b_col)
	mover.add_child(b_area)
	p.register_collider(b_area)

	p.local_waypoints = [
		Vector3(-2.2, 0.0, -6.4),
		Vector3(0.0, 0.0, -11.3),
		Vector3(2.2, 0.0, -16.2),
		Vector3(0.0, 0.0, -21.1),
		Vector3(-2.2, 0.0, -26.0),
		Vector3(0.0, 0.0, -length),
	]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_parkour_rainbow_steps(p: TrackPiece) -> void:
	# Hardcore GTA V Rainbow Ascending Slalom (+4.4m elevation, narrow 5.4m deck + alternating pylons!)
	var length := 26.0
	var width := 5.4
	var total_y := 4.4
	var colors: Array[Color] = [
		Color("#ef4444"), Color("#f97316"), Color("#facc15"),
		Color("#22c55e"), Color("#06b6d4"), Color("#3b82f6"), Color("#a855f7"),
	]

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())

	var seg_len := 20.0 / float(colors.size())
	var pylon_mat := VisualProps.make_emissive_mat(Color("#f43f5e"), 1.6)
	for i in range(colors.size()):
		var z0 := -3.0 - float(i) * seg_len
		var z1 := z0 - seg_len
		var y0 := (float(i) / float(colors.size())) * total_y
		var y1 := (float(i + 1) / float(colors.size())) * total_y
		var mat := TrackPiece._make_mat(colors[i], 0.34, 0.12, colors[i], 0.24)
		p.add_wedge_ramp(z0, z1, y0, y1, width, mat)
		var ym := (y0 + y1) * 0.5
		var zm := (z0 + z1) * 0.5
		# Alternating slalom blocker pillars on steps 1, 3, 5 (no outer guardrails — stay crisp!)
		if i == 1 or i == 3 or i == 5:
			var side := -1.15 if (i % 4 == 1) else 1.15
			p.add_box(Vector3(side, ym + 0.75, zm), Vector3(1.65, 1.35, 1.0), pylon_mat, Vector3.ZERO, true)

	p.add_box(Vector3(0.0, total_y - TrackPiece.ROAD_THICKNESS * 0.5, -24.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	p.add_truss_tower(Vector3(0.0, total_y - TrackPiece.ROAD_THICKNESS, -24.2), total_y + 3.0, 5.2, Color("#a855f7"))

	p.local_waypoints = [
		Vector3(1.1, total_y * 0.22, -7.2),
		Vector3(-1.1, total_y * 0.52, -13.0),
		Vector3(1.1, total_y * 0.80, -18.8),
		Vector3(0.0, total_y, -length),
	]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, total_y, -length))


static func _build_parkour_beams(p: TrackPiece) -> void:
	# Hardcore GTA V razor-thin sky balance beams with mid-air S-shift!
	var length := 26.0
	var beam_w := 2.65

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())

	var beam_mat := TrackPiece._make_mat(Color("#facc15"), 0.36, 0.25, Color("#eab308"), 0.16)
	var trim_mat := TrackPiece.mat_hw_blue()
	# Beam 1 (slightly left), diagonal S-connector, Beam 2 (slightly right)
	p.add_box(Vector3(-0.9, -0.45, -7.5), Vector3(beam_w, 0.90, 9.2), beam_mat, Vector3.ZERO, true)
	p.add_box(Vector3(0.0, -0.45, -13.0), Vector3(beam_w + 0.35, 0.90, 4.2), trim_mat, Vector3(0.0, -24.0, 0.0), true)
	p.add_box(Vector3(0.9, -0.45, -18.5), Vector3(beam_w, 0.90, 9.2), beam_mat, Vector3.ZERO, true)

	VisualProps.add_traffic_cone(p, Vector3(-2.6, 0.0, -2.2), p)
	VisualProps.add_traffic_cone(p, Vector3(2.6, 0.0, -2.2), p)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 2.7, -length * 0.5), 3.2, Color("#facc15"), Vector3.ZERO, p)

	p.local_waypoints = [Vector3(-0.9, 0.0, -7.5), Vector3(0.0, 0.0, -13.0), Vector3(0.9, 0.0, -18.5), Vector3(0.0, 0.0, -length)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_parkour_windmill(p: TrackPiece) -> void:
	# Hardcore GTA V TWIN Counter-Rotating Giant Windmills over a narrow no-guardrail deck!
	var length := 26.0
	var width := 6.2
	var deck_mat := TrackPiece._make_mat(Color("#ec4899"), 0.38, 0.14, Color("#db2777"), 0.16)

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(width, TrackPiece.ROAD_THICKNESS, length - 6.0), deck_mat)
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())

	var pillar_mat := TrackPiece.mat_truss()
	var blade_cols: Array[Color] = [Color("#f97316"), Color("#06b6d4"), Color("#a855f7"), Color("#22c55e")]

	for cfg in [[-8.5, 1.85], [-17.5, -2.05]]:
		var wz: float = cfg[0]
		var wspd: float = cfg[1]
		var mover := HazardMover.new()
		mover.position = Vector3(0.0, 4.8, wz)
		mover.motion_type = HazardMover.MotionType.ROTATE_Z
		mover.speed = wspd
		mover.push_strength = 28.0
		p.add_child(mover)
		p.register_hazard(mover)

		var hub_mi := MeshInstance3D.new()
		var hcyl := CylinderMesh.new()
		hcyl.top_radius = 1.15
		hcyl.bottom_radius = 1.15
		hcyl.height = 0.85
		hub_mi.mesh = hcyl
		hub_mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		hub_mi.material_override = VisualProps.make_emissive_mat(Color("#facc15"), 1.4)
		mover.add_child(hub_mi)
		p.register_mesh(hub_mi)

		for i in range(4):
			var b_node := Node3D.new()
			b_node.rotation.z = float(i) * (PI * 0.5)
			mover.add_child(b_node)

			var bmi := MeshInstance3D.new()
			var bmesh := BoxMesh.new()
			bmesh.size = Vector3(1.15, 4.4, 0.55)
			bmi.mesh = bmesh
			bmi.position = Vector3(0.0, 2.55, 0.0)
			bmi.material_override = TrackPiece._make_mat(blade_cols[i], 0.35, 0.15, blade_cols[i], 0.42)
			b_node.add_child(bmi)
			p.register_mesh(bmi)

			var b_solid_sh := BoxShape3D.new()
			b_solid_sh.size = Vector3(1.15, 4.4, 0.65)
			_add_solid_hazard_body(b_node, b_solid_sh, Vector3(0.0, 2.55, 0.0), p, mover, true)

			var area := Area3D.new()
			area.position = Vector3(0.0, 2.55, 0.0)
			area.collision_layer = 8
			area.collision_mask = 2
			area.set_meta("trigger_type", "hazard_push")
			area.set_meta("hazard_mover", mover)
			var col := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(1.45, 4.5, 1.05)
			col.shape = shape
			area.add_child(col)
			b_node.add_child(area)
			p.register_collider(area)

		p.add_box(Vector3(-width * 0.5 - 0.5, 2.6, wz), Vector3(0.75, 5.8, 0.85), pillar_mat, Vector3.ZERO, true)
		p.add_box(Vector3(width * 0.5 + 0.5, 2.6, wz), Vector3(0.75, 5.8, 0.85), pillar_mat, Vector3.ZERO, true)
		p.add_box(Vector3(0.0, 5.4, wz), Vector3(width + 1.8, 0.70, 0.85), pillar_mat, Vector3.ZERO, false)

	p.local_waypoints = [Vector3(0.0, 0.0, -5.0), Vector3(0.0, 0.0, -13.0), Vector3(0.0, 0.0, -21.0), Vector3(0.0, 0.0, -length)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_parkour_tube(p: TrackPiece) -> void:
	# Smooth Striped Stunt Half-Pipe Tube (NO auto-boost at entry so car stays glued cleanly to the curved deck!)
	var length := 26.0
	var width := STANDARD_WIDTH

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())

	var tube := TrackPiece.new()
	tube.position = Vector3(0.0, 0.0, -3.0)
	p.add_child(tube)
	tube.add_stunt_halfpipe(20.0, 5.4, 10, 10)
	for m in tube._all_meshes:
		p.register_mesh(m)
	for c in tube._all_colliders:
		p.register_collider(c)

	# Two clean alternating slalom pylons guiding you smoothly up each curved wall!
	var pyl_mat := VisualProps.make_emissive_mat(Color("#f59e0b"), 1.3)
	p.add_box(Vector3(-1.35, 0.85, -9.5), Vector3(1.3, 1.4, 1.3), pyl_mat, Vector3.ZERO, true)
	p.add_box(Vector3(1.35, 0.85, -16.5), Vector3(1.3, 1.4, 1.3), pyl_mat, Vector3.ZERO, true)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 3.4, -13.0), 4.6, Color("#22c55e"), Vector3.ZERO, p)
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -24.5), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())

	p.local_waypoints = [Vector3(0.0, 0.0, -5.0), Vector3(1.9, 0.40, -9.5), Vector3(-1.9, 0.40, -16.5), Vector3(0.0, 0.0, -length)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_parkour_wallride(p: TrackPiece) -> void:
	# Smooth C1-banked 22° Wall-Ride (NO entry boost pad so the car rolls cleanly onto the bank without jumping!)
	var length := 28.0
	var width := STANDARD_WIDTH

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -2.5), Vector3(width, TrackPiece.ROAD_THICKNESS, 5.0), TrackPiece.mat_asphalt())
	p.add_twisted_wallride(-4.8, -23.2, 8.2, 22.0, 18)
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -25.5), Vector3(width, TrackPiece.ROAD_THICKNESS, 5.0), TrackPiece.mat_asphalt())

	p.local_waypoints = [Vector3(0.0, 0.0, -4.0), Vector3(0.0, 0.15, -14.0), Vector3(0.0, 0.0, -24.0), Vector3(0.0, 0.0, -length)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_parkour_megaramp(p: TrackPiece) -> void:
	# Ballistically verified Mega Sky-Drop Ramp:
	# Launch slope = 2.2m / 6.0m -> slope_fwd.y = 0.344 (> 0.28 threshold!) -> 17m-25m jump easily clears 11.5m gap!
	var length := 52.0
	var width := STANDARD_WIDTH

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.6), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	p.add_boost_pad(Vector3(0.0, 0.0, -1.6), 4.6, 2.6)

	p.add_wedge_ramp(-3.2, -12.2, 0.0, -4.5, width, TrackPiece.mat_hw_blue())
	p.add_box(Vector3(0.0, -4.5 - TrackPiece.ROAD_THICKNESS * 0.5, -14.2), Vector3(width, TrackPiece.ROAD_THICKNESS, 4.0), TrackPiece.mat_asphalt_dark())
	p.add_boost_pad(Vector3(0.0, -4.5, -14.2), 5.4, 3.4)
	# Steep 20.1° launch ramp (y: -4.5 -> -2.3 over 6.0m -> slope_fwd.y = 0.344, ALWAYS launches cleanly!)
	p.add_wedge_ramp(-16.2, -22.2, -4.5, -2.3, 7.6, TrackPiece.mat_hw_orange())
	p.add_box(Vector3(0.0, -2.26, -22.0), Vector3(7.6, 0.08, 0.5), VisualProps.make_emissive_mat(Color("#00f5d4"), 2.4), Vector3.ZERO, false)

	# 11.5m Mega Sky Gap (z: -22.2 -> -33.7)
	VisualProps.add_stunt_ring(p, Vector3(0.0, -0.2, -26.2), 4.9, Color("#00f5d4"), Vector3.ZERO, p)
	VisualProps.add_stunt_ring(p, Vector3(0.0, -0.8, -30.8), 4.9, Color("#ec4899"), Vector3.ZERO, p)

	# 7.2m wide x 15.5m long target landing runway (z: -33.7 -> -49.2) + flush 9.2m exit apron (-49.2 -> -52.0)!
	p.add_box(Vector3(0.0, -4.5 - TrackPiece.ROAD_THICKNESS * 0.5, -41.45), Vector3(7.2, TrackPiece.ROAD_THICKNESS, 15.5), TrackPiece.mat_asphalt())
	p.add_box(Vector3(-3.4, -4.46, -41.45), Vector3(0.32, 0.06, 15.3), VisualProps.make_emissive_mat(Color("#facc15"), 1.8), Vector3.ZERO, false)
	p.add_box(Vector3(3.4, -4.46, -41.45), Vector3(0.32, 0.06, 15.3), VisualProps.make_emissive_mat(Color("#facc15"), 1.8), Vector3.ZERO, false)
	p.add_box(Vector3(0.0, -4.5 - TrackPiece.ROAD_THICKNESS * 0.5, -50.6), Vector3(width, TrackPiece.ROAD_THICKNESS, 2.8), TrackPiece.mat_asphalt())

	p.local_waypoints = [
		Vector3(0.0, -2.0, -8.0),
		Vector3(0.0, -4.4, -14.5),
		Vector3(0.0, -2.2, -22.0),
		Vector3(0.0, -4.4, -39.0),
		Vector3(0.0, -4.5, -length),
	]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, -4.5, -length))


static func _build_parkour_wrecking_balls(p: TrackPiece) -> void:
	# Hardcore GTA V Narrow Sky Gauntlet swept by 3 giant spiked wrecking spheres!
	var length := 28.0
	var walk_w := 5.0

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(walk_w, TrackPiece.ROAD_THICKNESS, length - 6.0), TrackPiece._make_mat(Color("#38bdf8"), 0.35, 0.16, Color("#0284c7"), 0.14))
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())

	var ball_mat := TrackPiece._make_mat(Color("#1e293b"), 0.35, 0.72)
	var spike_mat := VisualProps.make_emissive_mat(Color("#ef4444"), 1.8)
	var z_list := [-7.5, -14.0, -20.5]
	for idx in range(z_list.size()):
		var mover := HazardMover.new()
		mover.position = Vector3(0.0, 1.35, z_list[idx])
		mover.motion_type = HazardMover.MotionType.SLIDE_X
		mover.speed = 2.6 + float(idx) * 0.45
		mover.amplitude = 2.6
		mover.phase = float(idx) * 2.1
		mover.push_strength = 29.0
		p.add_child(mover)
		p.register_hazard(mover)

		var sph_mi := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 1.25
		sph.height = 2.5
		sph_mi.mesh = sph
		sph_mi.material_override = ball_mat
		mover.add_child(sph_mi)
		p.register_mesh(sph_mi)

		# Glowing red ring spikes around the wrecking ball!
		for rot_a in [Vector3.ZERO, Vector3(90.0, 0.0, 0.0), Vector3(0.0, 0.0, 90.0)]:
			var sp := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(3.0, 0.28, 0.28)
			sp.mesh = sb
			sp.rotation_degrees = rot_a
			sp.material_override = spike_mat
			mover.add_child(sp)
			p.register_mesh(sp)

		var wb_solid := SphereShape3D.new()
		wb_solid.radius = 1.25
		_add_solid_hazard_body(mover, wb_solid, Vector3.ZERO, p, mover, true)

		var area := Area3D.new()
		area.collision_layer = 8
		area.collision_mask = 2
		area.set_meta("trigger_type", "hazard_push")
		area.set_meta("hazard_mover", mover)
		var col := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 1.55
		col.shape = shape
		area.add_child(col)
		mover.add_child(area)
		p.register_collider(area)

	p.local_waypoints = [Vector3(0.0, 0.0, -7.5), Vector3(0.0, 0.0, -14.0), Vector3(0.0, 0.0, -20.5), Vector3(0.0, 0.0, -length)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_narrow_l_turn(p: TrackPiece, turn_right: bool) -> void:
	# Ultra-narrow 3.5m open-edge 90° L-turn: pure "a ojímetro" precision driving!
	var narrow_w := 3.5
	var radius := 6.8
	var entry_z := -7.0
	var exit_len := 4.4

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -5.0), Vector3(narrow_w, TrackPiece.ROAD_THICKNESS, 4.0), TrackPiece.mat_asphalt_dark())
	var warn := TrackPiece.mat_hazard_yellow()
	p.add_box(Vector3(-narrow_w * 0.5 + 0.14, 0.02, -5.0), Vector3(0.24, 0.03, 4.0), warn, Vector3.ZERO, false)
	p.add_box(Vector3(narrow_w * 0.5 - 0.14, 0.02, -5.0), Vector3(0.24, 0.03, 4.0), warn, Vector3.ZERO, false)
	VisualProps.add_traffic_cone(p, Vector3(-2.8, 0.0, -2.5), p)
	VisualProps.add_traffic_cone(p, Vector3(2.8, 0.0, -2.5), p)

	var curve_holder := TrackPiece.new()
	curve_holder.position = Vector3(0.0, 0.0, entry_z)
	p.add_child(curve_holder)
	curve_holder.add_elevated_curve(radius, narrow_w, PI * 0.5, 0.0, turn_right, 10, false, false)
	for m in curve_holder._all_meshes:
		p.register_mesh(m)
	for c in curve_holder._all_colliders:
		p.register_collider(c)

	var curve_end_xf := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, entry_z)) * curve_holder.exit_transform
	var exit_holder := TrackPiece.new()
	exit_holder.transform = curve_end_xf
	p.add_child(exit_holder)
	exit_holder.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -exit_len * 0.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, exit_len), TrackPiece.mat_asphalt())
	exit_holder.add_straight_curbs(exit_len, STANDARD_WIDTH, 0.0, -exit_len, true, true, 0.24)
	for m in exit_holder._all_meshes:
		p.register_mesh(m)
	for c in exit_holder._all_colliders:
		p.register_collider(c)

	p.local_waypoints = [Vector3(0.0, 0.0, -3.5), Vector3(0.0, 0.0, entry_z)]
	for lp in curve_holder.local_waypoints:
		p.local_waypoints.append(lp + Vector3(0.0, 0.0, entry_z))
	p.exit_transform = curve_end_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -exit_len))
	p.local_waypoints.append(p.exit_transform.origin)


static func _build_narrow_zigzag_climb(p: TrackPiece) -> void:
	# Mountain-style steep +6.4m narrow zigzag climb with tight L-landings (ZERO overlapping surfaces!)
	var length := 34.6
	var lane_w := 3.6
	var warn := TrackPiece.mat_hazard_yellow()

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())

	# Ramp 1 (Left, z: -3.0..-11.0, y: 0.0 -> 2.2)
	var r1 := TrackPiece.new()
	r1.position = Vector3(-2.2, 0.0, 0.0)
	p.add_child(r1)
	r1.add_wedge_ramp(-3.0, -11.0, 0.0, 2.2, lane_w, TrackPiece.mat_asphalt_dark())
	for m in r1._all_meshes:
		p.register_mesh(m)
	for c in r1._all_colliders:
		p.register_collider(c)

	# Flat L-Landing 1 (z: -11.0..-14.6, y = 2.2)
	p.add_box(Vector3(0.0, 2.2 - TrackPiece.ROAD_THICKNESS * 0.5, -12.8), Vector3(8.0, TrackPiece.ROAD_THICKNESS, 3.6), TrackPiece.mat_asphalt(), Vector3.ZERO, true)
	p.add_box(Vector3(0.0, 2.22, -11.15), Vector3(7.6, 0.03, 0.24), warn, Vector3.ZERO, false)
	p.add_truss_tower(Vector3(0.0, 2.2 - TrackPiece.ROAD_THICKNESS, -12.8), 4.6, 4.4, Color("#1d4ed8"))

	# Ramp 2 (Right, z: -14.6..-22.6, y: 2.2 -> 4.4)
	var r2 := TrackPiece.new()
	r2.position = Vector3(2.2, 0.0, 0.0)
	p.add_child(r2)
	r2.add_wedge_ramp(-14.6, -22.6, 2.2, 4.4, lane_w, TrackPiece.mat_asphalt_dark())
	for m in r2._all_meshes:
		p.register_mesh(m)
	for c in r2._all_colliders:
		p.register_collider(c)

	# Flat L-Landing 2 (z: -22.6..-26.2, y = 4.4)
	p.add_box(Vector3(0.0, 4.4 - TrackPiece.ROAD_THICKNESS * 0.5, -24.4), Vector3(8.0, TrackPiece.ROAD_THICKNESS, 3.6), TrackPiece.mat_asphalt(), Vector3.ZERO, true)
	p.add_box(Vector3(0.0, 4.42, -22.75), Vector3(7.6, 0.03, 0.24), warn, Vector3.ZERO, false)
	p.add_truss_tower(Vector3(0.0, 4.4 - TrackPiece.ROAD_THICKNESS, -24.4), 6.8, 4.4, Color("#1d4ed8"))

	# Ramp 3 (Left-center, z: -26.2..-31.4, y: 4.4 -> 6.4)
	var r3 := TrackPiece.new()
	r3.position = Vector3(-1.6, 0.0, 0.0)
	p.add_child(r3)
	r3.add_wedge_ramp(-26.2, -31.4, 4.4, 6.4, 3.8, TrackPiece.mat_asphalt_dark())
	for m in r3._all_meshes:
		p.register_mesh(m)
	for c in r3._all_colliders:
		p.register_collider(c)

	# Exit apron (z: -31.4..-34.6, y = 6.4)
	p.add_box(Vector3(0.0, 6.4 - TrackPiece.ROAD_THICKNESS * 0.5, -33.0), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt(), Vector3.ZERO, true)
	p.add_truss_tower(Vector3(0.0, 6.4 - TrackPiece.ROAD_THICKNESS, -33.0), 8.8, 5.2, Color("#1d4ed8"))

	p.local_waypoints = [
		Vector3(-2.2, 1.1, -7.0),
		Vector3(0.0, 2.2, -12.8),
		Vector3(2.2, 3.3, -18.6),
		Vector3(0.0, 4.4, -24.4),
		Vector3(-1.6, 5.4, -28.8),
		Vector3(0.0, 6.4, -length),
	]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 6.4, -length))


static func _build_steep_climb_narrow(p: TrackPiece) -> void:
	# Steep +6.6m narrow mountain climb with 3 staggered obstacle squeezes!
	var length := 28.4
	var climb_w := 5.0
	var total_y := 6.6

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.3), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 2.6), TrackPiece.mat_asphalt())
	p.add_wedge_ramp(-2.6, -25.4, 0.0, total_y, climb_w, TrackPiece.mat_asphalt_dark())

	var block_mat := TrackPiece.mat_curb_red()
	var cap_mat := VisualProps.make_emissive_mat(Color("#facc15"), 1.3)
	var t_spots: Array[float] = [0.24, 0.52, 0.78]
	for idx in range(t_spots.size()):
		var t: float = t_spots[idx]
		var zb := lerpf(-2.6, -25.4, t)
		var yb := total_y * t
		var sx := -1.35 if (idx % 2 == 0) else 1.35
		p.add_box(Vector3(sx, yb + 0.72, zb), Vector3(2.1, 1.35, 1.25), block_mat, Vector3.ZERO, true)
		p.add_box(Vector3(sx, yb + 1.44, zb), Vector3(2.16, 0.14, 1.30), cap_mat, Vector3.ZERO, false)

	p.add_box(Vector3(0.0, total_y - TrackPiece.ROAD_THICKNESS * 0.5, -26.9), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	p.add_truss_tower(Vector3(0.0, total_y * 0.5 - TrackPiece.ROAD_THICKNESS, -14.0), total_y * 0.5 + 3.4, 3.6, Color("#1d4ed8"))
	p.add_truss_tower(Vector3(0.0, total_y - TrackPiece.ROAD_THICKNESS, -26.9), total_y + 3.4, 5.2, Color("#1d4ed8"))

	p.local_waypoints = [
		Vector3(1.25, total_y * 0.24, lerpf(-2.6, -25.4, 0.24)),
		Vector3(-1.25, total_y * 0.52, lerpf(-2.6, -25.4, 0.52)),
		Vector3(1.25, total_y * 0.78, lerpf(-2.6, -25.4, 0.78)),
		Vector3(0.0, total_y, -length),
	]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, total_y, -length))


static func _build_danger_drop_l(p: TrackPiece, turn_right: bool) -> void:
	# Steep -6.0m dangerous narrow drop straight into a tight open-edge 90° L-curve at the bottom!
	var drop_y := -6.0
	var drop_w := 5.4
	var curve_w := 4.2
	var radius := 7.4
	var z_bot := -16.5
	var exit_len := 4.6

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.25), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 2.5), TrackPiece.mat_asphalt())
	VisualProps.add_traffic_cone(p, Vector3(-3.0, 0.0, -1.8), p)
	VisualProps.add_traffic_cone(p, Vector3(3.0, 0.0, -1.8), p)

	# Steep narrow descent (z: -2.5..-16.5, y: 0 -> -6.0, NO auto-boost!)
	p.add_wedge_ramp(-2.5, z_bot, 0.0, drop_y, drop_w, TrackPiece.mat_asphalt_dark())
	p.add_truss_tower(Vector3(0.0, drop_y * 0.5 - TrackPiece.ROAD_THICKNESS, -9.5), 4.2, 3.6, Color("#1d4ed8"))

	# Tight open-edge 90° L-curve at bottom (y = -6.0, width = 4.2m) with glowing outer chevron signs!
	var curve_holder := TrackPiece.new()
	curve_holder.position = Vector3(0.0, drop_y, z_bot)
	p.add_child(curve_holder)
	curve_holder.add_elevated_curve(radius, curve_w, PI * 0.5, 0.0, turn_right, 10, false, false)
	for m in curve_holder._all_meshes:
		p.register_mesh(m)
	for c in curve_holder._all_colliders:
		p.register_collider(c)

	var curve_end_xf := Transform3D(Basis.IDENTITY, Vector3(0.0, drop_y, z_bot)) * curve_holder.exit_transform
	var exit_holder := TrackPiece.new()
	exit_holder.transform = curve_end_xf
	p.add_child(exit_holder)
	exit_holder.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -exit_len * 0.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, exit_len), TrackPiece.mat_asphalt())
	exit_holder.add_straight_curbs(exit_len, STANDARD_WIDTH, 0.0, -exit_len, true, true, 0.24)
	for m in exit_holder._all_meshes:
		p.register_mesh(m)
	for c in exit_holder._all_colliders:
		p.register_collider(c)

	p.local_waypoints = [Vector3(0.0, -2.0, -7.2), Vector3(0.0, -4.5, -13.0), Vector3(0.0, drop_y, z_bot)]
	for lp in curve_holder.local_waypoints:
		p.local_waypoints.append(lp + Vector3(0.0, drop_y, z_bot))
	p.exit_transform = curve_end_xf * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -exit_len))
	p.local_waypoints.append(p.exit_transform.origin)


static func _add_floating_hint_sign(p: TrackPiece, pos: Vector3, text: String, col: Color, yaw_deg: float = 0.0) -> void:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.font_size = 92
	lbl.pixel_size = 0.010
	lbl.modulate = col
	lbl.outline_modulate = Color("#0f172a")
	lbl.outline_size = 12
	lbl.shaded = false
	lbl.position = pos
	lbl.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	p.add_child(lbl)


static func _build_calibrated_speed_jump(p: TrackPiece) -> void:
	# Ballistically calibrated exact-speed jump: 65-75 KM/H lands dead center on the target island!
	# <55 KM/H falls short into gap 1; >88 KM/H overshoots past the island into gap 2!
	var length := 33.4
	var width := STANDARD_WIDTH

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -2.0), Vector3(width, TrackPiece.ROAD_THICKNESS, 4.0), TrackPiece.mat_asphalt())
	p.add_wedge_ramp(-4.0, -10.0, 0.0, 2.0, 6.8, TrackPiece.mat_ramp())
	p.add_box(Vector3(0.0, 2.03, -9.8), Vector3(6.8, 0.07, 0.45), VisualProps.make_emissive_mat(Color("#22c55e"), 2.0), Vector3.ZERO, false)
	_add_floating_hint_sign(p, Vector3(0.0, 4.6, -7.2), "🎯 65 - 75 KM/H", Color("#4ade80"))

	# Gap 1: z = -10.0..-17.2 (7.2m) -> short jumps fall!
	# Target Bullseye Island: z = -17.2..-23.4 (6.2m long, 7.6m wide)
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -20.3), Vector3(7.6, TrackPiece.ROAD_THICKNESS, 6.2), TrackPiece.mat_asphalt_dark())
	var bull_mat := VisualProps.make_emissive_mat(Color("#22c55e"), 1.9)
	var gold_mat := VisualProps.make_emissive_mat(Color("#facc15"), 1.8)
	p.add_box(Vector3(0.0, 0.025, -17.4), Vector3(7.4, 0.04, 0.35), bull_mat, Vector3.ZERO, false)
	p.add_box(Vector3(0.0, 0.025, -20.3), Vector3(4.6, 0.04, 0.45), gold_mat, Vector3.ZERO, false)
	p.add_box(Vector3(0.0, 0.025, -23.2), Vector3(7.4, 0.04, 0.35), bull_mat, Vector3.ZERO, false)
	VisualProps.add_under_thruster(p, Vector3(0.0, -1.1, -20.3), 1.9, Color("#22c55e"), p)

	# Overshoot pit behind center (-23.4..-29.4) + narrow right escape bridge (x = +2.3, width = 3.4m)
	p.add_box(Vector3(2.3, -TrackPiece.ROAD_THICKNESS * 0.5, -26.4), Vector3(3.4, TrackPiece.ROAD_THICKNESS, 6.0), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.72, 0.02, -26.4), Vector3(0.22, 0.03, 5.9), TrackPiece.mat_hazard_yellow(), Vector3.ZERO, false)
	p.add_box(Vector3(3.88, 0.02, -26.4), Vector3(0.22, 0.03, 5.9), TrackPiece.mat_hazard_yellow(), Vector3.ZERO, false)

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -31.4), Vector3(width, TrackPiece.ROAD_THICKNESS, 4.0), TrackPiece.mat_asphalt())
	p.add_straight_curbs(4.0, width, -29.4, -length, true, true, 0.24)

	p.local_waypoints = [
		Vector3(0.0, 0.7, -7.0),
		Vector3(0.0, 0.0, -20.3),
		Vector3(2.3, 0.0, -26.4),
		Vector3(0.0, 0.0, -length),
	]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_side_jump(p: TrackPiece, to_right: bool) -> void:
	# Diagonal Side-Jump onto a floating highway shifted sideways over the void!
	var length := 33.8
	var width := STANDARD_WIDTH
	var side_sign := 1.0 if to_right else -1.0
	var side_x := side_sign * 6.2
	var accent := Color("#06b6d4") if to_right else Color("#38bdf8")

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.8), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.6), TrackPiece.mat_asphalt())
	# Slightly angled launch ramp inviting a diagonal leap toward the side highway!
	p.add_wedge_ramp(-3.6, -9.6, 0.0, 2.0, width, TrackPiece.mat_ramp())
	p.add_box(Vector3(0.0, 2.03, -9.4), Vector3(width, 0.07, 0.45), VisualProps.make_emissive_mat(accent, 2.0), Vector3.ZERO, false)
	var hint_txt := "↗ SALTO LATERAL DER. ↗" if to_right else "↖ SALTO LATERAL IZQ. ↖"
	_add_floating_hint_sign(p, Vector3(side_sign * 1.4, 4.6, -7.6), hint_txt, accent)
	VisualProps.add_stunt_ring(p, Vector3(side_x * 0.52, 3.2, -13.0), 3.6, accent, Vector3(0.0, -side_sign * 28.0, 0.0), p)

	# Offset floating landing highway at x = ±6.2, z = -16.2..-25.4 (width = 5.8m)
	p.add_box(Vector3(side_x, -TrackPiece.ROAD_THICKNESS * 0.5, -20.8), Vector3(5.8, TrackPiece.ROAD_THICKNESS, 9.2), TrackPiece.mat_asphalt_dark())
	p.add_box(Vector3(side_x, 0.025, -16.4), Vector3(5.6, 0.04, 0.35), VisualProps.make_emissive_mat(accent, 1.9), Vector3.ZERO, false)
	VisualProps.add_under_thruster(p, Vector3(side_x, -1.1, -20.8), 1.8, accent, p)

	# Clean perpendicular return bridge at z = -25.4..-29.4 spanning cleanly from side_x back to center (ZERO overlap!)
	var bridge_w := absf(side_x) + 5.8
	p.add_box(Vector3(side_x * 0.5, -TrackPiece.ROAD_THICKNESS * 0.5, -27.4), Vector3(bridge_w, TrackPiece.ROAD_THICKNESS, 4.0), TrackPiece.mat_asphalt())
	p.add_box(Vector3(side_x * 0.5, 0.02, -25.55), Vector3(bridge_w - 0.3, 0.03, 0.24), TrackPiece.mat_hazard_yellow(), Vector3.ZERO, false)
	p.add_box(Vector3(side_x * 0.5, 0.02, -29.25), Vector3(bridge_w - 0.3, 0.03, 0.24), TrackPiece.mat_hazard_yellow(), Vector3.ZERO, false)

	# Exit straight apron at center (z = -29.4..-33.8)
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -31.6), Vector3(width, TrackPiece.ROAD_THICKNESS, 4.4), TrackPiece.mat_asphalt())
	p.add_straight_curbs(4.4, width, -29.4, -length, true, true, 0.24)

	p.local_waypoints = [
		Vector3(side_sign * 1.4, 0.7, -7.2),
		Vector3(side_x, 0.0, -20.8),
		Vector3(side_x * 0.5, 0.0, -27.4),
		Vector3(0.0, 0.0, -length),
	]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_wall_bounce_drop(p: TrackPiece) -> void:
	# Mid-air Front Bounce Wall: launch off high ramp -> smack the hanging neon wall -> drop onto the lower road & drive right under!
	var length := 28.5
	var width := STANDARD_WIDTH
	var drop_y := -4.2

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(width, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	p.add_wedge_ramp(-3.0, -9.0, 0.0, 2.0, 7.2, TrackPiece.mat_ramp())
	p.add_box(Vector3(0.0, 2.03, -8.8), Vector3(7.2, 0.07, 0.45), VisualProps.make_emissive_mat(Color("#ec4899"), 2.1), Vector3.ZERO, false)

	# Hanging Neon Bounce Wall at z = -18.2, bottom at Y = -0.8m (3.4m tunnel clearance above drop_y = -4.2m!)
	var wall_center := Vector3(0.0, 2.5, -18.2)
	var wall_size := Vector3(11.0, 6.6, 1.1)
	p.add_box(wall_center, wall_size, TrackPiece._make_mat(Color("#1e1b4b"), 0.35, 0.3), Vector3.ZERO, true)
	var neon_pink := VisualProps.make_emissive_mat(Color("#ec4899"), 2.4)
	var neon_cyan := VisualProps.make_emissive_mat(Color("#00f5d4"), 2.2)
	p.add_box(wall_center + Vector3(0.0, 2.7, 0.60), Vector3(10.4, 0.45, 0.14), neon_pink, Vector3.ZERO, false)
	p.add_box(wall_center + Vector3(0.0, 0.0, 0.60), Vector3(10.4, 0.55, 0.14), neon_cyan, Vector3.ZERO, false)
	p.add_box(wall_center + Vector3(0.0, -2.7, 0.60), Vector3(10.4, 0.45, 0.14), neon_pink, Vector3.ZERO, false)
	_add_floating_hint_sign(p, wall_center + Vector3(0.0, 1.35, 0.78), "⚡ REBOTE EN PARED ⚡", Color("#fde047"))

	# Side support legs holding the hanging bounce wall strictly OUTSIDE the lower road
	for sx: float in [-5.6, 5.6]:
		p.add_box(Vector3(sx, -0.5, -18.2), Vector3(0.9, 7.8, 1.2), TrackPiece.mat_truss(), Vector3.ZERO, true)

	# Bounce trigger covering front face of the wall
	var b_trig := p.add_trigger_area(wall_center + Vector3(0.0, 0.0, 0.85), Vector3(11.2, 6.8, 1.6), "bounce_wall")
	b_trig.set_meta("bounce_piece", p)
	b_trig.set_meta("bounce_local_dir", Vector3(0.0, 0.0, 1.0))
	b_trig.set_meta("bounce_speed", 4.6)
	b_trig.set_meta("bounce_up", 1.2)
	b_trig.set_meta("bounce_align", false)

	# Lower catch highway (y = -4.2, z = -11.5..-28.5) passing right under the hanging bounce wall!
	p.add_box(Vector3(0.0, drop_y - TrackPiece.ROAD_THICKNESS * 0.5, -20.0), Vector3(width, TrackPiece.ROAD_THICKNESS, 17.0), TrackPiece.mat_asphalt())
	p.add_straight_curbs(17.0, width, -11.5, -length, true, true, 0.24)
	p.add_box(Vector3(0.0, drop_y + 0.025, -15.5), Vector3(6.0, 0.04, 4.0), VisualProps.make_emissive_mat(Color("#00f5d4"), 1.4), Vector3.ZERO, false)

	p.local_waypoints = [
		Vector3(0.0, 0.8, -6.5),
		Vector3(0.0, drop_y, -15.5),
		Vector3(0.0, drop_y, -22.5),
		Vector3(0.0, drop_y, -length),
	]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, drop_y, -length))


static func _build_wall_bounce_bank(p: TrackPiece, to_right: bool) -> void:
	# Pinball-Style 45° Angled Mid-Air Bounce Wall: jump straight -> bounce 90° sideways -> land on perpendicular track!
	var drop_y := -2.2
	var side_sign := 1.0 if to_right else -1.0
	var wall_z := -18.5
	var accent := Color("#a855f7") if to_right else Color("#c084fc")

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	p.add_wedge_ramp(-3.0, -9.0, 0.0, 2.05, 7.6, TrackPiece.mat_ramp())
	p.add_box(Vector3(0.0, 2.08, -8.8), Vector3(7.6, 0.07, 0.45), VisualProps.make_emissive_mat(accent, 2.2), Vector3.ZERO, false)

	# Giant 45° angled neon deflector wall at (0, 2.4, -18.5)
	var wall_yaw := -45.0 if to_right else 45.0
	var wall_holder := Node3D.new()
	wall_holder.position = Vector3(0.0, 2.4, wall_z)
	wall_holder.rotation_degrees = Vector3(0.0, wall_yaw, 0.0)
	p.add_child(wall_holder)

	var wh_piece := TrackPiece.new()
	wall_holder.add_child(wh_piece)
	wh_piece.add_box(Vector3.ZERO, Vector3(13.0, 6.8, 1.1), TrackPiece._make_mat(Color("#1e1b4b"), 0.32, 0.35), Vector3.ZERO, true)
	var glow_a := VisualProps.make_emissive_mat(accent, 2.5)
	var glow_b := VisualProps.make_emissive_mat(Color("#00f5d4"), 2.3)
	wh_piece.add_box(Vector3(0.0, 2.6, 0.60), Vector3(12.2, 0.50, 0.14), glow_a, Vector3.ZERO, false)
	wh_piece.add_box(Vector3(0.0, 0.0, 0.60), Vector3(12.2, 0.65, 0.14), glow_b, Vector3.ZERO, false)
	wh_piece.add_box(Vector3(0.0, -2.6, 0.60), Vector3(12.2, 0.50, 0.14), glow_a, Vector3.ZERO, false)
	var sign_txt := "⚡ REBOTE 90° →" if to_right else "← REBOTE 90° ⚡"
	_add_floating_hint_sign(wh_piece, Vector3(0.0, 1.35, 0.80), sign_txt, Color("#fde047"))
	var b_trig := wh_piece.add_trigger_area(Vector3(0.0, 0.0, 0.95), Vector3(13.2, 7.0, 1.8), "bounce_wall")
	b_trig.set_meta("bounce_piece", p)
	b_trig.set_meta("bounce_local_dir", Vector3(side_sign, 0.0, 0.0))
	b_trig.set_meta("bounce_speed", 15.2)
	b_trig.set_meta("bounce_up", 3.4)
	b_trig.set_meta("bounce_align", true)
	for m in wh_piece._all_meshes:
		p.register_mesh(m)
	for c in wh_piece._all_colliders:
		p.register_collider(c)

	# Perpendicular landing highway extending sideways at y = -2.2, z = -18.5, x = ±4.0..±21.0
	var exit_yaw := -PI * 0.5 if to_right else PI * 0.5
	var land_holder := TrackPiece.new()
	land_holder.transform = Transform3D(Basis(Vector3.UP, exit_yaw), Vector3(side_sign * 4.0, drop_y, wall_z))
	p.add_child(land_holder)
	land_holder.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -8.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 17.0), TrackPiece.mat_asphalt())
	land_holder.add_straight_curbs(17.0, STANDARD_WIDTH, 0.0, -17.0, true, true, 0.24)
	land_holder.add_box(Vector3(0.0, 0.025, -6.5), Vector3(5.8, 0.04, 4.5), VisualProps.make_emissive_mat(accent, 1.4), Vector3.ZERO, false)
	for m in land_holder._all_meshes:
		p.register_mesh(m)
	for c in land_holder._all_colliders:
		p.register_collider(c)

	p.local_waypoints = [
		Vector3(0.0, 0.8, -6.5),
		Vector3(0.0, 2.0, wall_z + 1.2),
		Vector3(side_sign * 10.5, drop_y, wall_z),
		Vector3(side_sign * 21.0, drop_y, wall_z),
	]
	p.exit_transform = Transform3D(Basis(Vector3.UP, exit_yaw), Vector3(side_sign * 21.0, drop_y, wall_z))


static func _build_parkour_log_bridge(p: TrackPiece) -> void:
	# Drive-Up-Together inspired Mountain Log Field: narrow timber track + hoppable low logs + sliding rolling logs!
	var length := 28.0
	var deck_w := 5.4
	var wood_mat := TrackPiece._make_mat(Color("#7c4a26"), 0.86, 0.04)
	var bark_mat := TrackPiece._make_mat(Color("#5c3317"), 0.90, 0.02)
	var band_mat := TrackPiece._make_mat(Color("#334155"), 0.42, 0.70)

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.6), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length * 0.5), Vector3(deck_w, TrackPiece.ROAD_THICKNESS, length - 6.4), TrackPiece.mat_asphalt_dark())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.6), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	_add_floating_hint_sign(p, Vector3(0.0, 3.6, -3.5), "🪵 TRONCOS · [Shift/F] SALTO", Color("#fbbf24"))

	# 2 low transverse logs you can bunny-hop cleanly over with [Shift/F] (or squeeze around!)
	for z_low: float in [-7.5, -19.5]:
		p.add_box(Vector3(0.0, 0.34, z_low), Vector3(deck_w - 0.3, 0.58, 0.72), bark_mat, Vector3.ZERO, true)
		p.add_box(Vector3(-1.4, 0.36, z_low), Vector3(0.22, 0.62, 0.78), band_mat, Vector3.ZERO, false)
		p.add_box(Vector3(1.4, 0.36, z_low), Vector3(0.22, 0.62, 0.78), band_mat, Vector3.ZERO, false)

	# 2 giant sliding timber logs sweeping horizontally across the mountain trail!
	var slide_zs: Array[float] = [-12.0, -16.0]
	for idx in range(slide_zs.size()):
		var mover := HazardMover.new()
		mover.position = Vector3(0.0, 0.65, slide_zs[idx])
		mover.motion_type = HazardMover.MotionType.SLIDE_X
		mover.speed = 2.4 + float(idx) * 0.45
		mover.amplitude = 2.3
		mover.phase = float(idx) * PI
		mover.push_strength = 21.0
		p.add_child(mover)
		p.register_hazard(mover)

		var log_mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.58
		cyl.bottom_radius = 0.58
		cyl.height = 3.2
		cyl.radial_segments = 12
		log_mi.mesh = cyl
		log_mi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		log_mi.material_override = wood_mat
		mover.add_child(log_mi)
		p.register_mesh(log_mi)

		var log_solid := BoxShape3D.new()
		log_solid.size = Vector3(3.2, 1.1, 1.1)
		_add_solid_hazard_body(mover, log_solid, Vector3.ZERO, p, mover, true)

		var area := Area3D.new()
		area.collision_layer = 8
		area.collision_mask = 2
		area.set_meta("trigger_type", "hazard_push")
		area.set_meta("hazard_mover", mover)
		var col := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(3.45, 1.3, 1.35)
		col.shape = sh
		area.add_child(col)
		mover.add_child(area)
		p.register_collider(area)

	p.local_waypoints = [Vector3(0.0, 0.0, -7.5), Vector3(0.0, 0.0, -14.0), Vector3(0.0, 0.0, -21.0), Vector3(0.0, 0.0, -length)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_parkour_suspension_bridge(p: TrackPiece) -> void:
	# Drive-Up-Together inspired Narrow Broken Suspension Bridge (width = 3.6m) with 2 hoppable plank gaps!
	var length := 30.0
	var bridge_w := 3.6
	var plank_mat := TrackPiece._make_mat(Color("#8c5830"), 0.85, 0.04)
	var post_mat := TrackPiece._make_mat(Color("#4a2d1b"), 0.88, 0.04)
	var rope_mat := TrackPiece._make_mat(Color("#eab308"), 0.65, 0.15)

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.6), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.6), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	_add_floating_hint_sign(p, Vector3(0.0, 3.8, -3.2), "🌉 PUENTE ROTO · [Shift/F] SALTO", Color("#facc15"))

	# 3 narrow wooden deck sections separated by 2 crisp 3.0m broken gaps (-10.2..-13.2 and -18.8..-21.8)!
	var sections := [
		[-3.2, -10.2],
		[-13.2, -18.8],
		[-21.8, -26.8],
	]
	for sec in sections:
		var z0: float = sec[0]
		var z1: float = sec[1]
		var slen := absf(z1 - z0)
		var zc := (z0 + z1) * 0.5
		p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, zc), Vector3(bridge_w, TrackPiece.ROAD_THICKNESS, slen), plank_mat, Vector3.ZERO, true)
		p.add_box(Vector3(0.0, 0.02, z1 + 0.18), Vector3(bridge_w - 0.1, 0.03, 0.28), TrackPiece.mat_hazard_yellow(), Vector3.ZERO, false)

	# Wooden suspension towers & high cables strictly OUTSIDE the bridge so open-edge falls still happen!
	for tz: float in [-3.4, -26.6]:
		for sx: float in [-2.65, 2.65]:
			p.add_box(Vector3(sx, 2.2, tz), Vector3(0.42, 4.8, 0.42), post_mat, Vector3.ZERO, false)
	for sx: float in [-2.65, 2.65]:
		p.add_box(Vector3(sx, 3.9, -15.0), Vector3(0.10, 0.10, 23.2), rope_mat, Vector3.ZERO, false)

	p.local_waypoints = [Vector3(0.0, 0.0, -6.7), Vector3(0.0, 0.0, -16.0), Vector3(0.0, 0.0, -24.3), Vector3(0.0, 0.0, -length)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))


static func _build_parkour_seesaw_climb(p: TrackPiece) -> void:
	# Drive-Up-Together inspired Rocky Mountain Climb (+6.6m) with sliding boulders sweeping the narrow slope!
	var length := 32.0
	var climb_w := 4.8
	var total_y := 6.6
	var rock_mat := TrackPiece._make_mat(Color("#78523a"), 0.92, 0.05)

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.6), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	p.add_wedge_ramp(-3.2, -28.8, 0.0, total_y, climb_w, TrackPiece.mat_asphalt_dark())
	p.add_box(Vector3(0.0, total_y - TrackPiece.ROAD_THICKNESS * 0.5, -30.4), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.2), TrackPiece.mat_asphalt())
	p.add_truss_tower(Vector3(0.0, total_y * 0.5 - TrackPiece.ROAD_THICKNESS, -16.0), total_y * 0.5 + 3.4, 3.6, Color("#b45309"))
	p.add_truss_tower(Vector3(0.0, total_y - TrackPiece.ROAD_THICKNESS, -30.4), total_y + 3.4, 5.0, Color("#b45309"))
	_add_floating_hint_sign(p, Vector3(0.0, 4.2, -4.0), "⛰️ ESCALADA ROCOSA", Color("#fb923c"))

	# 2 sliding mountain boulders rolling laterally across the steep climb!
	var boulder_ts: Array[float] = [0.34, 0.70]
	for idx in range(boulder_ts.size()):
		var t: float = boulder_ts[idx]
		var zb := lerpf(-3.2, -28.8, t)
		var yb := total_y * t + 0.95
		var mover := HazardMover.new()
		mover.position = Vector3(0.0, yb, zb)
		mover.motion_type = HazardMover.MotionType.SLIDE_X
		mover.speed = 2.2 + float(idx) * 0.5
		mover.amplitude = 2.0
		mover.phase = float(idx) * PI
		mover.push_strength = 23.0
		p.add_child(mover)
		p.register_hazard(mover)

		var sph_mi := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.95
		sph.height = 1.9
		sph.radial_segments = 10
		sph.rings = 6
		sph_mi.mesh = sph
		sph_mi.material_override = rock_mat
		mover.add_child(sph_mi)
		p.register_mesh(sph_mi)

		var b_solid := SphereShape3D.new()
		b_solid.radius = 0.95
		_add_solid_hazard_body(mover, b_solid, Vector3.ZERO, p, mover, true)

		var area := Area3D.new()
		area.collision_layer = 8
		area.collision_mask = 2
		area.set_meta("trigger_type", "hazard_push")
		area.set_meta("hazard_mover", mover)
		var col := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = 1.18
		col.shape = sh
		area.add_child(col)
		mover.add_child(area)
		p.register_collider(area)

	p.local_waypoints = [
		Vector3(0.0, total_y * 0.34, lerpf(-3.2, -28.8, 0.34)),
		Vector3(0.0, total_y * 0.70, lerpf(-3.2, -28.8, 0.70)),
		Vector3(0.0, total_y, -length),
	]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, total_y, -length))


static func _build_parkour_twin_rails(p: TrackPiece) -> void:
	# Extreme Precision Twin Steel Wheel-Rails over the abyss (left wheels on left rail, right wheels on right rail!)
	var length := 26.0
	var rail_len := 20.0
	var rail_w := 1.05
	var rail_x := 0.88
	var rail_mat := TrackPiece._make_mat(Color("#eab308"), 0.38, 0.45)

	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	p.add_box(Vector3(0.0, -TrackPiece.ROAD_THICKNESS * 0.5, -length + 1.5), Vector3(STANDARD_WIDTH, TrackPiece.ROAD_THICKNESS, 3.0), TrackPiece.mat_asphalt())
	_add_floating_hint_sign(p, Vector3(0.0, 3.6, -2.8), "⚖️ RIELES DEL ABISMO", Color("#fde047"))

	# Parallel steel beams spaced to match car wheelbase width (gap in the center + abyss outside!)
	p.add_box(Vector3(-rail_x, -0.45, -13.0), Vector3(rail_w, 0.90, rail_len), rail_mat, Vector3.ZERO, true)
	p.add_box(Vector3(rail_x, -0.45, -13.0), Vector3(rail_w, 0.90, rail_len), rail_mat, Vector3.ZERO, true)
	VisualProps.add_stunt_ring(p, Vector3(0.0, 2.7, -13.0), 3.4, Color("#facc15"), Vector3.ZERO, p)

	p.local_waypoints = [Vector3(0.0, 0.0, -5.0), Vector3(0.0, 0.0, -13.0), Vector3(0.0, 0.0, -21.0), Vector3(0.0, 0.0, -length)]
	p.exit_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, -length))
