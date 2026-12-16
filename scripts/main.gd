extends Node3D

enum GameMode {
	BUILD_RACE,
	RANDOM_CIRCUIT,
	QUICK_RACE,
	PARKING_CHAOS,
	TURBO_CUP,
	GTA_PARKOUR,
}

enum GameState {
	MENU,
	GARAGE,
	BUILD,
	BOT_BUILD,
	COUNTDOWN,
	RACE,
	ROUND_END,
	MATCH_END,
	PARKING_ACTIVE,
	PARKING_END,
	COLLAPSE_ACTIVE,
	COLLAPSE_END,
}

const CAR_SCENE: PackedScene = preload("res://scenes/car.tscn")
const MAX_ROUNDS := 5
const PARKING_START_TIME := 68.0
const PARKING_TIME_BASE := 70.0
const PARKING_TIME_PER_SPOT := 34.0
const PARKING_OWN_POINTS: Array[int] = [150, 100, 60, 30]
const PARKING_OWN_PARTIAL_PTS := 20 # por puesto, si se acaba el tiempo sin terminar
const FINISH_POINTS: Array[int] = [150, 100, 60, 30]

const RACER_COLORS: Array[Color] = [
	Color("#ff4d2e"), # Rojo (J1)
	Color("#38bdf8"), # Azul (J2 o Bot Azul)
	Color("#facc15"), # Amarillo (Bot Amarillo)
	Color("#a855f7"), # Morado (Bot Morado)
]

var active_mode: GameMode = GameMode.BUILD_RACE
var state: GameState = GameState.MENU
var human_player_count: int = 1
var current_round: int = 1
var active_max_rounds: int = 3
var endless_mode: bool = false
var race_elapsed: float = 0.0
var race_finish_grace: float = -1.0
var parking_time_left: float = PARKING_START_TIME

var racers: Array[CarController] = [] # solo los carros en juego (sin bots)
var all_cars: Array[CarController] = [] # los 4 carros (índice = puesto/slot)
var racer_appearances: Array[Dictionary] = [
	{"body": Color("#6d28d9"), "secondary": Color("#ff8a00"), "neon": Color("#4ade20"), "rim": Color("#ffd166"), "livery": 5, "finish": 1, "style": CarVisualBase.BodyStyle.MONSTER_3D, "wheels": CarVisualBase.WheelStyle.NEON_RING, "accessory": CarVisualBase.RoofAccessory.NONE},
	{"body": Color("#ff2d2d"), "secondary": Color("#f8fafc"), "neon": Color("#00f5d4"), "rim": Color("#e2e8f0"), "livery": 1, "style": CarVisualBase.BodyStyle.SPORT, "wheels": CarVisualBase.WheelStyle.SPORT, "accessory": CarVisualBase.RoofAccessory.NONE},
	{"body": Color("#ffd000"), "secondary": Color("#ff3d00"), "neon": Color("#00f5d4"), "rim": Color("#1e293b"), "livery": 7, "style": CarVisualBase.BodyStyle.FORMULA, "wheels": CarVisualBase.WheelStyle.SLICK_WIDE, "accessory": CarVisualBase.RoofAccessory.NONE},
	{"body": Color("#22c55e"), "secondary": Color("#0f172a"), "neon": Color("#ffd166"), "rim": Color("#ffd166"), "livery": 4, "style": CarVisualBase.BodyStyle.OFFROAD, "wheels": CarVisualBase.WheelStyle.MONSTER, "accessory": CarVisualBase.RoofAccessory.NONE},
	{"body": Color("#ff3ea5"), "secondary": Color("#0f172a"), "neon": Color("#38bdf8"), "rim": Color("#e2e8f0"), "livery": 1, "finish": 4, "style": CarVisualBase.BodyStyle.MUSCLE_V8, "wheels": CarVisualBase.WheelStyle.SPORT, "accessory": CarVisualBase.RoofAccessory.NONE},
	{"body": Color("#0ea5e9"), "secondary": Color("#f8fafc"), "neon": Color("#ff4d2e"), "rim": Color("#1e293b"), "livery": 2, "style": CarVisualBase.BodyStyle.SPORT, "wheels": CarVisualBase.WheelStyle.NEON_RING, "accessory": CarVisualBase.RoofAccessory.NONE},
	{"body": Color("#ff6a00"), "secondary": Color("#0f172a"), "neon": Color("#22c55e"), "rim": Color("#ffd166"), "livery": 9, "style": CarVisualBase.BodyStyle.MONSTER_3D, "wheels": CarVisualBase.WheelStyle.MONSTER, "accessory": CarVisualBase.RoofAccessory.NONE},
	{"body": Color("#f8fafc"), "secondary": Color("#e11d48"), "neon": Color("#a855f7"), "rim": Color("#e2e8f0"), "livery": 3, "style": CarVisualBase.BodyStyle.FORMULA, "wheels": CarVisualBase.WheelStyle.SLICK_WIDE, "accessory": CarVisualBase.RoofAccessory.NONE},
]
var scores: Dictionary = {} # CarController -> int
var round_finish_order: Array[CarController] = []
var build_queue: Array[CarController] = []
var active_builder: CarController = null
var build_pick_idx: int = 0
var build_pick_total: int = 2
var current_draft: Array[Dictionary] = []

var parking_arena: ParkingArena = null
var collapse_arena: CollapseArena = null
var _garage_turntable: Node3D = null
var start_menu: StartMenu = null
var _classic_menu := false # el jugador abrió el menú anterior ("Más modos")
var _garage_from_lobby := false
var _menu_return_lobby := false
# Fondo del garaje: la imagen del taller futurista de Edu detrás del carro.
const GARAGE_BACKDROP_TEX := "res://assets/ui/edu/taller_garaje.jpg"
var _garage_backdrop: CanvasLayer = null
var _garage_shadow: MeshInstance3D = null
var _garage_env_saved: Array = []
var _garage_spin := 0.0
var _scenic_islands: Array[Dictionary] = []
var _scenic_rock_mat: StandardMaterial3D = null
var _scenic_grass_mat: StandardMaterial3D = null
var _scenic_cloud_mat: StandardMaterial3D = null
var _scenic_ocean_mat: StandardMaterial3D = null
var _scenic_foliage_mat: StandardMaterial3D = null
var _scenic_clouds_root: Node3D = null
var _scenic_balloons_root: Node3D = null
var _space_decor_root: Node3D = null
var _scenic_ocean_mesh: MeshInstance3D = null
var _ocean_y := -48.0 # agua base: justo debajo de la pista más baja
var active_season: String = "cielo"
var sfx: SFXManager = null
var net: NetworkManager = null
var weather: WeatherDirector = null
var ghost: GhostRecorder = null
var progress: ProgressManager = null
var pause_menu: PauseMenu = null
var settings_panel: SettingsPanel = null
var _applying_net_event: bool = false
var bot_difficulty: String = "normal" # facil / normal / dificil
# Modo Carreras (pura conducción): usa GameMode.RANDOM_CIRCUIT con esta bandera
var driving_mode: bool = false
var driving_cfg: Dictionary = {"layout": "circuit", "length": 24, "laps": 3, "gearbox": "auto"}
var _lap_start_time: float = 0.0
var _best_lap_time: float = -1.0
const BOT_SKILLS := {
	"facil": [0.84, 0.81, 0.78],
	"normal": [0.96, 0.93, 0.90],
	"dificil": [1.01, 0.99, 0.97],
}
# Cuánto ajusta la IA su ritmo según la distancia al jugador (más alto = carreras más parejas)
const BOT_RUBBER := {"facil": 1.0, "normal": 0.8, "dificil": 0.45}
var _net_sync_accum: float = 0.0
var _online_client_pieces_received: int = 0
var last_random_config: Dictionary = {"length": 30, "style": "balanced", "seed": 0}
var current_random_seed: int = 0
var _local_finish_time: float = -1.0
var _last_record_line: String = ""
var cup_active: bool = false
var cup_act: int = 1
var parkour_total_checkpoints: int = 0
var _parkour_best_m := 0.0
var parking_count: int = 5 # cuántos puestos debe completar cada jugador (5 o 10)
var parking_finish_order: Array[CarController] = []
var parkour_route: String = "climb" # "climb" = Ascenso mortal · "marathon" = Maratón de 30 CP
var collapse_elapsed: float = 0.0
var collapse_elim_order: Array[CarController] = []

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var track_manager: TrackManager = $TrackManager
@onready var car_p1: CarController = $Car
@onready var cam: GameCamera = $GameCamera
@onready var hud: GameHUD = $GameHUD
var _parkour_loading := false


func _ready() -> void:
	_setup_input_map()
	sfx = SFXManager.new()
	sfx.name = "SFXManager"
	add_child(sfx)
	AudioSettings.setup()
	_setup_music()

	net = NetworkManager.new()
	net.name = "NetworkManager"
	add_child(net)
	net.room_state_changed.connect(_on_net_room_state_changed)
	net.connection_status_changed.connect(_on_net_connection_status_changed)
	net.remote_match_start_requested.connect(_on_net_match_start_requested)
	net.remote_car_state_received.connect(_on_net_car_state_received)
	net.remote_build_piece_committed.connect(_on_net_build_piece_committed)
	net.remote_race_event.connect(_on_net_race_event)

	weather = WeatherDirector.new()
	weather.name = "WeatherDirector"
	add_child(weather)
	weather.setup(world_env, sun_light, self)
	weather.weather_changed.connect(_on_weather_changed)
	weather.thunder_flash.connect(_on_thunder_flash)

	ghost = GhostRecorder.new()
	ghost.name = "GhostRecorder"
	add_child(ghost)
	ghost.setup_ghost_mesh(self)

	progress = ProgressManager.new()

	_spawn_scenic_backdrop()
	_init_racers()
	track_manager.track_updated.connect(_refresh_scenic_island_clearance)

	hud.player_count_changed.connect(_on_player_count_changed)
	hud.open_garage_pressed.connect(_open_garage)
	hud.close_garage_pressed.connect(_return_to_menu)
	hud.garage_slot_selected.connect(_on_garage_slot_selected)
	hud.garage_appearance_changed.connect(_on_garage_appearance_changed)
	hud.start_game_pressed.connect(_start_build_race_mode)
	hud.start_quick_race_pressed.connect(_start_quick_race_mode)
	hud.start_random_race_pressed.connect(_start_random_circuit_mode)
	hud.start_parking_pressed.connect(func(): _start_parking_chaos_mode(true))
	hud.start_cup_pressed.connect(_start_turbo_cup_mode)
	hud.next_cup_act_pressed.connect(_advance_cup_act)
	hud.season_changed.connect(_apply_season_theme)
	hud.start_selected_mode_pressed.connect(_launch_mode_from_config)
	hud.host_room_pressed.connect(_on_host_room_pressed)
	hud.join_room_pressed.connect(_on_join_room_pressed)
	hud.leave_room_pressed.connect(_on_leave_room_pressed)
	hud.toggle_ready_pressed.connect(func(): net.toggle_local_ready())
	hud.host_start_room_pressed.connect(func(): net.host_start_match())
	hud.room_config_changed.connect(func(cfg: Dictionary): net.update_room_config(cfg))
	hud.back_to_menu_pressed.connect(_leave_to_menu)
	hud.escape_pressed.connect(_on_escape_pressed)
	hud.bot_difficulty_changed.connect(func(level: String): bot_difficulty = level)

	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.resume_pressed.connect(_close_pause)
	pause_menu.respawn_pressed.connect(_on_pause_respawn)
	pause_menu.quit_to_menu_pressed.connect(_leave_to_menu)
	settings_panel = SettingsPanel.new()
	settings_panel.name = "SettingsPanel"
	add_child(settings_panel)
	pause_menu.settings_pressed.connect(func():
		pause_menu._root.visible = false
		settings_panel.open())
	settings_panel.closed.connect(func():
		if pause_menu.is_open:
			pause_menu._root.visible = true
			pause_menu._resume_btn.grab_focus())
	hud.open_settings_pressed.connect(func(): settings_panel.open())
	hud.option_hovered.connect(_on_option_hovered)
	hud.option_committed.connect(_on_option_committed)
	hud.next_round_pressed.connect(_advance_to_next_round)
	hud.next_series_track_pressed.connect(_advance_series_track)
	hud.next_parkour_world_pressed.connect(_start_next_parkour_world)
	hud.retry_round_pressed.connect(_start_race_countdown)
	hud.continue_endless_pressed.connect(_continue_endless)
	hud.new_match_pressed.connect(_start_build_race_mode)

	_setup_start_menu()
	hud.set_parkour_progress(progress.unlocked_worlds, progress.completed_worlds)
	hud.update_room_state(net.room_slots, net.room_config, net.is_host)
	_apply_season_theme("desierto")
	_return_to_menu()


# Menú de inicio y salas de espera con los diseños de Edu (scripts/start_menu.gd).
func _setup_start_menu() -> void:
	start_menu = StartMenu.new()
	start_menu.name = "StartMenu"
	start_menu.main_ref = self
	add_child(start_menu)
	start_menu.open_garage_pressed.connect(func():
		_garage_from_lobby = start_menu.is_in_lobby()
		start_menu.hide_all()
		_open_garage())
	start_menu.open_settings_pressed.connect(func(): settings_panel.open())
	start_menu.open_classic_pressed.connect(func():
		start_menu.hide_all()
		_classic_menu = true
		hud.show_title_screen())
	start_menu.launch_local.connect(func(cfg: Dictionary):
		_menu_return_lobby = true
		_launch_mode_from_config(cfg))
	start_menu.human_count_changed.connect(_on_player_count_changed)
	start_menu.car_style_changed.connect(func(st: int):
		racer_appearances[0]["style"] = st
		_apply_appearance_to_racer(0)
		_save_garage()
		net.update_local_appearance(racer_appearances[0]))
	start_menu.host_room.connect(func(p_name: String):
		net.host_room(p_name, racer_appearances[0]))
	start_menu.join_room.connect(func(ip: String, p_name: String):
		net.join_room(ip, p_name, racer_appearances[0]))
	start_menu.leave_room.connect(_on_leave_room_pressed)
	start_menu.toggle_ready.connect(func(): net.toggle_local_ready())
	start_menu.host_start.connect(func():
		_menu_return_lobby = true
		net.host_start_match())
	start_menu.room_config_changed.connect(func(cfg: Dictionary): net.update_room_config(cfg))


func _init_racers() -> void:
	racers.clear()
	racers.append(car_p1)
	for i in range(1, NetworkManager.MAX_PLAYERS):
		var extra_car := CAR_SCENE.instantiate() as CarController
		extra_car.name = "Racer_%d" % (i + 1)
		add_child(extra_car)
		racers.append(extra_car)
	all_cars = racers.duplicate()

	var lane_offsets := [0.0, -1.35, 1.35, 0.45, -0.45, 0.9, -0.9, 1.8]
	var skills := [1.0, 0.96, 0.92, 0.89, 0.87, 0.85, 0.83, 0.81]
	for i in range(racers.size()):
		var c := racers[i]
		_apply_appearance_to_racer(i)
		c.ai_lane_offset = lane_offsets[i]
		c.ai_skill = skills[i]
		c.rival_cars = racers
		c.finished_track.connect(_on_car_finished)
		c.fell_off.connect(_on_car_fell_off)
		c.boosted.connect(_on_car_boosted)
		c.bumped.connect(_on_car_bumped)
		c.drift_tier_reached.connect(_on_car_drift_tier)
		c.lap_completed.connect(_on_car_lap_completed)
		c.checkpoint_reached.connect(_on_car_checkpoint_reached)

	_load_garage()
	_configure_roster()


const GARAGE_SAVE_PATH := "user://garage.cfg"
const GARAGE_KEYS := ["body", "secondary", "neon", "rim", "style", "wheels", "accessory", "finish", "livery", "parts"]


# Guarda el diseño de los carros de los jugadores (P1 y P2) para que no se pierda al cerrar el juego.
func _save_garage() -> void:
	var cfg := ConfigFile.new()
	for i in range(mini(2, racer_appearances.size())):
		var app: Dictionary = racer_appearances[i]
		for k in GARAGE_KEYS:
			if app.has(k):
				cfg.set_value("slot_%d" % i, k, app[k])
	cfg.save(GARAGE_SAVE_PATH)


func _load_garage() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(GARAGE_SAVE_PATH) != OK:
		return
	for i in range(mini(2, racer_appearances.size())):
		var sec := "slot_%d" % i
		if not cfg.has_section(sec):
			continue
		var app: Dictionary = racer_appearances[i].duplicate()
		for k in GARAGE_KEYS:
			if cfg.has_section_key(sec, k):
				var v = cfg.get_value(sec, k)
				if k in ["body", "secondary", "neon", "rim"]:
					if v is Color:
						app[k] = v
				elif typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT:
					app[k] = int(v)
		racer_appearances[i] = app


func _apply_appearance_to_racer(idx: int) -> void:
	if idx < 0 or idx >= all_cars.size() or idx >= racer_appearances.size():
		return
	var app := racer_appearances[idx]
	all_cars[idx].apply_full_appearance(
		app["body"],
		app["secondary"],
		app["neon"],
		app["rim"],
		int(app.get("style", 0)) as CarVisualBase.BodyStyle,
		int(app.get("wheels", 0)) as CarVisualBase.WheelStyle,
		CarVisualBase.RoofAccessory.NONE, # accesorios de techo quitados (Edu)
		int(app.get("finish", 0)),
		int(app.get("livery", 0)),
		0 # piezas de tuneo quitadas (Edu): se ignoran aunque estén en un guardado viejo
	)


func _open_garage() -> void:
	if is_instance_valid(start_menu):
		start_menu.hide_all()
	state = GameState.GARAGE
	cup_active = false
	if weather:
		weather.stop_and_reset()
	if ghost:
		ghost.stop_all()
	_set_all_controls(false)
	_clear_parking_arena()
	_clear_collapse_arena()
	track_manager.reset_track()
	_show_garage_turntable(true)
	_on_garage_slot_selected(0)


func _show_garage_turntable(show: bool) -> void:
	if show and not is_instance_valid(_garage_turntable):
		_garage_turntable = Node3D.new()
		_garage_turntable.name = "GarageTurntable"
		_garage_turntable.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		# El disco mide 0.22 de alto: su cara de arriba queda en y = 0, donde se apoya el carro.
		_garage_turntable.position = Vector3(0.0, -0.11, -7.2)
		add_child(_garage_turntable)

		var base_mat := StandardMaterial3D.new()
		base_mat.albedo_color = Color("#1e293b")
		base_mat.metallic = 0.55
		base_mat.roughness = 0.28

		var disk := MeshInstance3D.new()
		var dc := CylinderMesh.new()
		dc.top_radius = 3.2
		dc.bottom_radius = 3.5
		dc.height = 0.22
		dc.radial_segments = 28
		disk.mesh = dc
		disk.material_override = base_mat
		_garage_turntable.add_child(disk)

		var holo_mat := VisualProps.make_emissive_mat(Color("#00f5d4"), 2.2, 0.15)
		for r in [2.35, 3.15]:
			var ring := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = r - 0.07
			tor.outer_radius = r
			tor.rings = 32
			tor.ring_segments = 8
			ring.mesh = tor
			ring.position.y = 0.14
			ring.material_override = holo_mat
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_garage_turntable.add_child(ring)

		# Vertical hologram projection ring around car (inspired by Image 2!)
		var v_ring := MeshInstance3D.new()
		var vt := TorusMesh.new()
		vt.inner_radius = 2.65
		vt.outer_radius = 2.72
		vt.rings = 32
		vt.ring_segments = 6
		v_ring.mesh = vt
		v_ring.position.y = 1.4
		v_ring.rotation_degrees = Vector3(90.0, 20.0, 0.0)
		var v_mat := StandardMaterial3D.new()
		v_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		v_mat.albedo_color = Color(0.0, 0.96, 0.83, 0.45)
		v_mat.emission_enabled = true
		v_mat.emission = Color("#00f5d4")
		v_mat.emission_energy_multiplier = 1.8
		v_ring.material_override = v_mat
		v_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_garage_turntable.add_child(v_ring)

		_build_garage_showroom(_garage_turntable)

	if is_instance_valid(_garage_turntable):
		_garage_turntable.visible = show
	_set_garage_backdrop(show)
	# Sala de exhibición limpia: se oculta la pista y el paisaje mientras estás en el garaje.
	var scenic := get_node_or_null("ScenicBackdrop") as Node3D
	if scenic:
		scenic.visible = not show
	if is_instance_valid(track_manager):
		track_manager.visible = not show


# Muestra la foto del taller como fondo: el 3D del showroom se oculta (menos las luces)
# y el carro se dibuja encima, apoyado sobre la plataforma circular de la imagen.
func _set_garage_backdrop(show: bool) -> void:
	if show and not is_instance_valid(_garage_backdrop):
		_garage_backdrop = CanvasLayer.new()
		_garage_backdrop.layer = -10
		var tr := TextureRect.new()
		tr.texture = load(GARAGE_BACKDROP_TEX)
		tr.set_anchors_preset(Control.PRESET_FULL_RECT)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_garage_backdrop.add_child(tr)
		add_child(_garage_backdrop)
		# Sombra suave bajo el carro para que no parezca flotando sobre la foto
		_garage_shadow = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(5.2, 5.2)
		_garage_shadow.mesh = pm
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.78))
		g.set_color(1, Color(0, 0, 0, 0.0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_texture = gt
		_garage_shadow.material_override = sm
		_garage_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_garage_shadow.position = Vector3(0.0, 0.01, -7.2)
		_garage_shadow.scale = Vector3(1.0, 1.0, 0.62)
		add_child(_garage_shadow)
	if is_instance_valid(_garage_backdrop):
		_garage_backdrop.visible = show
	if is_instance_valid(_garage_shadow):
		_garage_shadow.visible = show
	# Del showroom 3D solo quedan las luces: la foto ya trae piso, plataforma y paredes.
	if is_instance_valid(_garage_turntable):
		for ch in _garage_turntable.find_children("*", "GeometryInstance3D", true, false):
			(ch as GeometryInstance3D).visible = not show
	var env: Environment = weather._world_env.environment if weather and is_instance_valid(weather._world_env) else null
	if env:
		if show and _garage_env_saved.is_empty():
			_garage_env_saved = [env.background_mode, env.fog_enabled, env.volumetric_fog_enabled]
			env.background_mode = Environment.BG_CANVAS
			env.fog_enabled = false
			env.volumetric_fog_enabled = false
		elif not show and not _garage_env_saved.is_empty():
			env.background_mode = _garage_env_saved[0]
			env.fog_enabled = _garage_env_saved[1]
			env.volumetric_fog_enabled = _garage_env_saved[2]
			_garage_env_saved = []
	if weather:
		weather.set_post_fx_visible(not show)
	if not show:
		_garage_spin = 0.0
		for c in all_cars:
			if is_instance_valid(c) and is_instance_valid(c._visual_root):
				c._visual_root.rotation.y = 0.0


# Piso oscuro, paredes curvas y focos de estudio para que el carro luzca solo.
func _build_garage_showroom(root: Node3D) -> void:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#0b1220")
	floor_mat.metallic = 0.0
	floor_mat.roughness = 0.4
	var floor_mi := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 26.0
	fm.bottom_radius = 26.0
	fm.height = 0.1
	fm.radial_segments = 48
	floor_mi.mesh = fm
	floor_mi.position.y = -0.12
	floor_mi.material_override = floor_mat
	root.add_child(floor_mi)

	# Rayas del piso tipo taller
	var stripe_mat := VisualProps.make_emissive_mat(Color("#f59e0b"), 0.9, 0.4)
	for k in range(8):
		var a := TAU * float(k) / 8.0
		var st := MeshInstance3D.new()
		var sb := BoxMesh.new()
		sb.size = Vector3(0.22, 0.02, 6.0)
		st.mesh = sb
		st.position = Vector3(sin(a) * 8.0, -0.06, cos(a) * 8.0)
		st.rotation.y = a
		st.material_override = stripe_mat
		st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(st)

	# Pared cilíndrica oscura (se ve desde dentro)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color("#0a0f1c")
	wall_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 24.0
	wm.bottom_radius = 24.0
	wm.height = 30.0
	wm.radial_segments = 48
	wm.cap_top = false
	wm.cap_bottom = false
	wall.mesh = wm
	wall.position.y = 14.9
	wall.material_override = wall_mat
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wall)

	# Franjas de neón en la pared
	var neon_cols := [Color("#00f5d4"), Color("#f43f5e")]
	for j in range(2):
		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 23.7
		tm.outer_radius = 23.9
		tm.rings = 64
		tm.ring_segments = 4
		band.mesh = tm
		band.position.y = 2.2 + 3.2 * float(j)
		band.material_override = VisualProps.make_emissive_mat(neon_cols[j], 2.4, 0.2)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(band)

	# Focos de estudio
	for k in range(3):
		var a := TAU * float(k) / 3.0 + 0.4
		var spot := SpotLight3D.new()
		spot.position = Vector3(sin(a) * 6.5, 7.5, cos(a) * 6.5)
		root.add_child(spot)
		spot.look_at_from_position(spot.position + root.global_position, root.global_position + Vector3(0, 0.6, 0), Vector3.UP)
		spot.spot_range = 16.0
		spot.spot_angle = 28.0
		spot.light_energy = 2.6
		spot.light_color = Color(1.0, 0.96, 0.9)
		spot.shadow_enabled = k == 0


func _on_garage_slot_selected(slot_idx: int) -> void:
	var idx := clampi(slot_idx, 0, 1)
	for i in range(all_cars.size()):
		all_cars[i].visible = (i == idx)
	all_cars[idx].process_mode = Node.PROCESS_MODE_INHERIT
	all_cars[idx].reset_to_transform(Transform3D(Basis.IDENTITY, Vector3(0.0, 0.65, -7.2)))
	_apply_appearance_to_racer(idx)
	cam.garage_target = all_cars[idx]
	cam.mode = GameCamera.CamMode.GARAGE
	hud.show_garage(idx, racer_appearances[idx])


func _on_garage_appearance_changed(slot_idx: int, appearance: Dictionary) -> void:
	var idx := clampi(slot_idx, 0, 1)
	racer_appearances[idx] = appearance.duplicate()
	_apply_appearance_to_racer(idx)
	_save_garage()


func _on_player_count_changed(count: int) -> void:
	human_player_count = clampi(count, 1, 2)
	_configure_roster()


func _get_local_car() -> CarController:
	if net != null and net.is_online and net.my_slot_index >= 0 and net.my_slot_index < all_cars.size():
		return all_cars[net.my_slot_index]
	return car_p1


func _configure_roster() -> void:
	driving_mode = false
	_reset_driving_flags()
	if net != null and net.is_online:
		var my_idx := clampi(net.my_slot_index, 0, all_cars.size() - 1)
		var active_on: Array[CarController] = []
		for i in range(all_cars.size()):
			var c := all_cars[i]
			var s: Dictionary = net.room_slots[i] if i < net.room_slots.size() else {}
			c.player_name = str(s.get("name", "Piloto %d" % (i + 1)))
			var app_dict: Variant = s.get("appearance", {})
			if app_dict is Dictionary and not (app_dict as Dictionary).is_empty():
				racer_appearances[i] = (app_dict as Dictionary).duplicate()
				_apply_appearance_to_racer(i)

			var peer_id := int(s.get("peer_id", 0))
			if i == my_idx:
				c.control_type = CarController.ControlType.PLAYER_1
				c.solo_player_all_keys = true
				active_on.append(c)
			elif peer_id != 0:
				c.control_type = CarController.ControlType.REMOTE
				active_on.append(c)
			else:
				c.control_type = CarController.ControlType.BOT # puesto vacío: sin carro

		_set_active_cars(active_on)
		var my_car := all_cars[my_idx]
		for i in range(all_cars.size()):
			all_cars[i].set_engine_audio(i == my_idx)
		cam.race_target = my_car
		cam.race_targets = [my_car]
		_apply_bot_difficulty()
		return

	var names_1p := ["Jugador 1"]
	var names_2p := ["Jugador 1", "Jugador 2"]
	for k in range(1, all_cars.size()):
		names_1p.append("Piloto %d" % (k + 1))
		if k >= 2:
			names_2p.append("Piloto %d" % (k + 1))

	var human_targets: Array[CarController] = []
	for i in range(all_cars.size()):
		var c := all_cars[i]
		if i == 0:
			c.control_type = CarController.ControlType.PLAYER_1
			c.solo_player_all_keys = (human_player_count == 1)
			c.player_name = names_1p[0]
			human_targets.append(c)
		elif i == 1 and human_player_count == 2:
			c.control_type = CarController.ControlType.PLAYER_2
			c.player_name = names_2p[1]
			human_targets.append(c)
		else:
			c.control_type = CarController.ControlType.BOT
			c.player_name = names_1p[i] if human_player_count == 1 else names_2p[i]

	_set_active_cars(human_targets)
	for c in racers:
		c.set_engine_audio(c.is_human())
	cam.race_target = car_p1
	cam.race_targets = human_targets
	_apply_bot_difficulty()


# Sin bots: solo los carros de jugadores están en juego; los demás se apagan y se esconden.
func _set_active_cars(active: Array[CarController]) -> void:
	racers.clear()
	for c in all_cars:
		var on := active.has(c)
		c.visible = on
		c.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		if on:
			racers.append(c)
		else:
			c.global_position = Vector3(0.0, -900.0 - 10.0 * float(all_cars.find(c)), 0.0)
			c.set_engine_audio(false)
	for c in all_cars:
		c.rival_cars = racers


func _physics_process(delta: float) -> void:
	if state == GameState.RACE:
		# Lógica de carrera en el tick de física: tiempos y récords no dependen de los FPS.
		race_elapsed += delta
		_update_race_progress()
		if ghost:
			ghost.step(delta, _get_local_car())
		if race_finish_grace > 0.0:
			race_finish_grace -= delta
			if race_finish_grace <= 0.0:
				_conclude_race_round()
	_net_physics_sync(delta)


func _update_race_progress() -> void:
	for c in racers:
		if c.has_fallen:
			continue
		# Pieza segura para reaparecer (búsqueda acotada alrededor de la última).
		if not c.has_finished and c.is_on_floor():
			var p_idx := track_manager.get_nearest_piece_index_near(c.global_position, c.safe_piece_idx, 0, 2)
			if p_idx > c.safe_piece_idx:
				c.safe_piece_idx = p_idx
		if not c.has_finished:
			var wp := track_manager.get_progress_index(c.global_position, c.track_wp_idx)
			# Evita saltos grandes hacia atrás por tramos que se cruzan en altura.
			if wp >= c.track_wp_idx - 8:
				c.track_wp_idx = wp
			c.track_progress = track_manager.get_progress_ratio_for_index(c.track_wp_idx)

	# "Rubber band": los bots aceleran un poco si van muy atrás del jugador y aflojan si van muy adelante.
	var best_human_wp := -1
	for c in racers:
		if c.is_human() and not c.has_finished:
			best_human_wp = maxi(best_human_wp, c.lap * track_manager.all_world_waypoints.size() + c.track_wp_idx)
	var rubber_k: float = BOT_RUBBER.get(bot_difficulty, 0.8)
	for c in racers:
		if c.control_type != CarController.ControlType.BOT:
			continue
		var target := 1.0
		if best_human_wp >= 0:
			var gap := float(best_human_wp - (c.lap * track_manager.all_world_waypoints.size() + c.track_wp_idx))
			target = 1.0 + clampf(gap * 0.003, -0.08, 0.06) * rubber_k
		c.ai_rubber = lerpf(c.ai_rubber, target, 0.02)

	# Posición en vivo: primero los que ya cruzaron la meta, luego por avance en la pista.
	var order := racers.duplicate()
	order.sort_custom(func(a: CarController, b: CarController) -> bool:
		var fa := round_finish_order.find(a)
		var fb := round_finish_order.find(b)
		if fa >= 0 or fb >= 0:
			if fa < 0:
				return false
			if fb < 0:
				return true
			return fa < fb
		if a.lap != b.lap:
			return a.lap > b.lap
		if a.track_wp_idx != b.track_wp_idx:
			return a.track_wp_idx > b.track_wp_idx
		return a.safe_piece_idx > b.safe_piece_idx
	)
	for i in range(order.size()):
		(order[i] as CarController).race_position = i + 1


func _net_physics_sync(delta: float) -> void:
	if net == null or not net.is_online:
		return
	if state != GameState.RACE and state != GameState.PARKING_ACTIVE and state != GameState.COLLAPSE_ACTIVE:
		return
	_net_sync_accum += delta
	if _net_sync_accum < 0.04:
		return
	_net_sync_accum = 0.0

	var my_idx := clampi(net.my_slot_index, 0, all_cars.size() - 1)
	var my_car := all_cars[my_idx]
	net.broadcast_car_state(my_idx, my_car.global_position, my_car.rotation.y, my_car.velocity, my_car._steer_input, my_car.is_drifting, my_car.boost_timer > 0.0)



func _on_host_room_pressed(p_name: String, port: int) -> void:
	net.host_room(p_name, racer_appearances[0], port)


func _on_join_room_pressed(ip: String, p_name: String, port: int) -> void:
	net.join_room(ip, p_name, racer_appearances[0], port)


func _on_leave_room_pressed() -> void:
	net.leave_room()
	# Online la sala reemplaza tu diseño por el que tenía tu puesto: volvemos al guardado
	_load_garage()
	for i in range(2):
		_apply_appearance_to_racer(i)
	_configure_roster()


func _on_net_room_state_changed(slots: Array[Dictionary], cfg: Dictionary, is_host_flag: bool) -> void:
	hud.update_room_state(slots, cfg, is_host_flag)
	if is_instance_valid(start_menu):
		start_menu.update_room(slots, cfg, net.is_online, is_host_flag, net.my_slot_index)
	var room_season: String = str(cfg.get("season", active_season))
	if room_season != active_season:
		_apply_season_theme(room_season)


func _on_net_connection_status_changed(status_text: String, connected: bool, is_host_flag: bool) -> void:
	hud.update_room_status(status_text, connected, is_host_flag)
	if is_instance_valid(start_menu):
		start_menu.update_room(net.room_slots, net.room_config, connected, is_host_flag, net.my_slot_index)
		start_menu.show_connection_status(status_text, connected)
	if not connected and state != GameState.MENU and state != GameState.GARAGE:
		_return_to_menu()


func _on_net_match_start_requested(cfg: Dictionary) -> void:
	_launch_mode_from_config(cfg)


func _on_net_car_state_received(slot_idx: int, pos: Vector3, rot_y: float, vel: Vector3, steer: float, drifting: bool, boosting: bool) -> void:
	if slot_idx < 0 or slot_idx >= all_cars.size():
		return
	var c := all_cars[slot_idx]
	if c.control_type == CarController.ControlType.REMOTE:
		c.apply_remote_state(pos, rot_y, vel, steer, drifting, boosting)


func _is_net_client() -> bool:
	return net != null and net.is_online and not net.is_host


func _is_net_host() -> bool:
	return net != null and net.is_online and net.is_host


func _on_net_race_event(kind: String, slot_idx: int, value: float) -> void:
	if slot_idx >= all_cars.size():
		return
	var c: CarController = all_cars[slot_idx] if slot_idx >= 0 else null
	_applying_net_event = true
	match kind:
		"finish":
			if c and not round_finish_order.has(c):
				c.has_finished = true
				_on_car_finished(c)
		"fell":
			if c and c.control_type == CarController.ControlType.REMOTE and not c.has_fallen:
				c.has_fallen = true
				c.visible = false
				c.collision_layer = 0
				_on_car_fell_off(c)
		"round_over":
			_conclude_race_round()
	_applying_net_event = false


func _on_net_build_piece_committed(piece_id: String) -> void:
	if net == null or not net.is_online or net.is_host:
		return
	track_manager.commit_piece(piece_id)
	sfx.play("place")
	_online_client_pieces_received += 1
	if state == GameState.BOT_BUILD and _online_client_pieces_received >= build_pick_total:
		_start_race_countdown()


func _apply_bot_difficulty() -> void:
	var skills: Array = BOT_SKILLS.get(bot_difficulty, BOT_SKILLS["normal"])
	var k := 0
	for c in racers:
		c.ai_rubber = 1.0
		if c.control_type == CarController.ControlType.BOT:
			c.ai_skill = skills[mini(k, skills.size() - 1)]
			k += 1


func _launch_mode_from_config(cfg: Dictionary) -> void:
	if is_instance_valid(start_menu):
		start_menu.hide_all()
	bot_difficulty = str(cfg.get("difficulty", bot_difficulty))
	var sea: String = str(cfg.get("season", active_season))
	_apply_season_theme(sea)
	var mode_id: String = str(cfg.get("mode", "random_circuit"))
	match mode_id:
		"turbo_cup":
			_start_turbo_cup_mode(cfg)
		"random_circuit":
			cup_active = false
			_start_random_circuit_mode(cfg)
		"build_race":
			cup_active = false
			_start_build_race_mode()
		"mega_circuit":
			cup_active = false
			_start_quick_race_mode()
		"parking_chaos":
			cup_active = false
			parking_count = int(cfg.get("park_count", parking_count))
			_start_parking_chaos_mode(true)
		"gta_parkour":
			cup_active = false
			_start_gta_parkour_mode(cfg)
		_:
			cup_active = false
			_start_random_circuit_mode(cfg)


func _apply_season_theme(season_id: String) -> void:
	season_id = WeatherDirector.normalize_theme_id(season_id)
	active_season = season_id
	TrackPiece.set_theme_materials(season_id)
	if weather:
		weather.set_season(season_id, false)

	var rock_c := Color("#8c6d53")
	var grass_c := Color("#66cc44")
	var foliage_c := Color("#4eb832")
	var ocean_c := Color("#167fa8")
	var ocean_em := Color.BLACK
	var ocean_em_e := 0.0
	var cloud_c := Color("#ffffff")
	var cloud_em := Color("#ffeef4")
	var show_clouds := true
	var show_balloons := false
	var show_space := false

	match season_id:
		"hielo":
			rock_c = Color("#5b8fb9")
			grass_c = Color("#bae6fd")
			foliage_c = Color("#7dd3fc")
			ocean_c = Color("#0c4a6e")
			ocean_em = Color("#38bdf8")
			ocean_em_e = 0.20
			cloud_c = Color("#e0f2fe")
			cloud_em = Color("#bae6fd")
		"hierba":
			rock_c = Color("#7f6148")
			grass_c = Color("#5cd63c")
			foliage_c = Color("#38a828")
			ocean_c = Color("#1d8fb0")
			cloud_c = Color("#ffffff")
			cloud_em = Color("#e8ffe8")
			show_balloons = true
		"nieve":
			rock_c = Color("#64748b")
			grass_c = Color("#f1f5f9")
			foliage_c = Color("#dbeafe")
			ocean_c = Color("#5b9bc4")
			ocean_em = Color("#e0f2fe")
			ocean_em_e = 0.06
			cloud_c = Color("#f8fafc")
			cloud_em = Color("#e0f2fe")
		"forestal":
			rock_c = Color("#5c4738")
			grass_c = Color("#3b7a38")
			foliage_c = Color("#255c2e")
			ocean_c = Color("#1f6f8b")
			cloud_c = Color("#e2f0e0")
			cloud_em = Color("#c2dec0")
		"lava":
			rock_c = Color("#292524")
			grass_c = Color("#442929")
			foliage_c = Color("#b91c1c")
			ocean_c = Color("#ff4500")
			ocean_em = Color("#ff5500")
			ocean_em_e = 1.95
			cloud_c = Color("#3f2727")
			cloud_em = Color("#dc2626")
		"agua":
			rock_c = Color("#c8a97e")
			grass_c = Color("#34d399")
			foliage_c = Color("#10b981")
			ocean_c = Color("#06b6d4")
			ocean_em = Color("#22d3ee")
			ocean_em_e = 0.48
			cloud_c = Color("#ffffff")
			cloud_em = Color("#cffafe")
			show_balloons = true
		"cielo":
			rock_c = Color("#8c6d53")
			grass_c = Color("#74c947")
			foliage_c = Color("#4eb832")
			ocean_c = Color("#0284c7")
			cloud_c = Color("#ffffff")
			cloud_em = Color("#fff4d6")
			show_balloons = true
		"futurista":
			rock_c = Color("#1e1b4b")
			grass_c = Color("#312e81")
			foliage_c = Color("#00f5d4")
			ocean_c = Color("#0f172a")
			ocean_em = Color("#6366f1")
			ocean_em_e = 0.55
			cloud_c = Color("#312e81")
			cloud_em = Color("#ec4899")
			show_clouds = false
		"desierto":
			rock_c = Color("#b45309")
			grass_c = Color("#e8a85c")
			foliage_c = Color("#589c32")
			ocean_c = Color("#1aa3b8")
			ocean_em = Color("#ff8a5b")
			ocean_em_e = 0.05
			cloud_c = Color("#ffd4b8")
			cloud_em = Color("#ff7e6b")
		"espacio":
			rock_c = Color("#2e1065")
			grass_c = Color("#4c1d95")
			foliage_c = Color("#c084fc")
			ocean_c = Color("#050312")
			ocean_em = Color("#581c87")
			ocean_em_e = 0.35
			cloud_c = Color("#3b0764")
			cloud_em = Color("#a855f7")
			show_clouds = false
			show_space = true

	if _scenic_rock_mat:
		_scenic_rock_mat.albedo_color = rock_c
	if _scenic_grass_mat:
		_scenic_grass_mat.albedo_color = grass_c
	if _scenic_foliage_mat:
		_scenic_foliage_mat.albedo_color = foliage_c
	if _scenic_ocean_mat:
		_scenic_ocean_mat.albedo_color = ocean_c
		_scenic_ocean_mat.emission_enabled = ocean_em_e > 0.0
		_scenic_ocean_mat.emission = ocean_em
		_scenic_ocean_mat.emission_energy_multiplier = ocean_em_e
	if _scenic_cloud_mat:
		_scenic_cloud_mat.albedo_color = cloud_c
		_scenic_cloud_mat.emission = cloud_em
	if is_instance_valid(_scenic_clouds_root):
		_scenic_clouds_root.visible = show_clouds
	if is_instance_valid(_scenic_balloons_root):
		_scenic_balloons_root.visible = show_balloons
	if is_instance_valid(_space_decor_root):
		_space_decor_root.visible = show_space
	if is_instance_valid(track_manager) and not track_manager.placed_pieces.is_empty():
		track_manager.refresh_biome_scenery()


func _on_weather_changed(_w_state: WeatherDirector.WeatherState, label_text: String, accent: Color) -> void:
	hud.update_weather_badge(label_text, accent)
	if state == GameState.RACE or state == GameState.COLLAPSE_ACTIVE:
		hud.show_toast(label_text, accent)


func _on_thunder_flash() -> void:
	if state == GameState.RACE or state == GameState.COLLAPSE_ACTIVE:
		sfx.play("shockwave")
		cam.add_shake(0.28)


func _reset_scores() -> void:
	scores.clear()
	for c in racers:
		scores[c] = 0


func _process(delta: float) -> void:
	if state == GameState.GARAGE and is_instance_valid(cam.garage_target):
		# El carro gira despacio sobre la plataforma del taller (la cámara queda fija)
		_garage_spin = wrapf(_garage_spin + delta * 0.45, 0.0, TAU)
		cam.garage_target._visual_root.rotation.y = _garage_spin + 0.6
	if state == GameState.MENU and weather:
		weather.update_weather(delta, Vector3(0.0, 2.0, -8.0), [], null, false)
	if state in [GameState.RACE, GameState.PARKING_ACTIVE, GameState.COUNTDOWN] and is_instance_valid(_scenic_ocean_mesh) and is_instance_valid(_get_local_car()):
		var lc := _get_local_car().global_position
		# El agua sigue al carro; la textura de olas se queda fija en el mundo y se mueve sola
		_scenic_ocean_mesh.global_position = Vector3(snappedf(lc.x, 64.0), _ocean_y, snappedf(lc.z, 64.0))
		if _underwater and _bubbles:
			_bubbles.global_position = lc + Vector3(0.0, 4.0, 0.0)
			# El clima del mundo vuelve a animar luz y niebla: bajo el agua se mantiene azul oscuro
			if is_instance_valid(weather._world_env) and weather._world_env.environment.fog_light_color != Color("#06364d"):
				_set_underwater_fog(weather._world_env.environment)
		if _scenic_ocean_mat:
			_scenic_ocean_mat.uv1_offset += Vector3(delta * 0.004, delta * 0.0025, 0.0)
	if state == GameState.RACE:
		var local_car := _get_local_car()
		if is_instance_valid(_space_decor_root) and _space_decor_root.visible:
			_space_decor_root.global_position = Vector3(local_car.global_position.x * 0.88, 0.0, local_car.global_position.z * 0.88)
		if weather:
			weather.update_weather(delta, local_car.global_position, racers, track_manager, active_mode != GameMode.BUILD_RACE and active_mode != GameMode.GTA_PARKOUR and not driving_mode)
		var progress := local_car.track_progress
		if active_mode == GameMode.GTA_PARKOUR:
			# Barra de metros subidos (Edu): altura actual del carro contra la cima
			var top_y := maxf(1.0, track_manager.climb_top_y)
			if track_manager.climb_top_y <= 1.0:
				top_y = 0.0
			if top_y > 0.0:
				var cur_m := clampf(local_car.global_position.y, 0.0, top_y)
				_parkour_best_m = maxf(_parkour_best_m, cur_m)
				hud.update_parkour_stats(maxi(0, local_car.last_checkpoint_idx), parkour_total_checkpoints, local_car.parkour_falls, race_elapsed, cur_m / top_y, cur_m, top_y, _parkour_best_m)
			else:
				hud.update_parkour_stats(maxi(0, local_car.last_checkpoint_idx), parkour_total_checkpoints, local_car.parkour_falls, race_elapsed, progress)
		elif driving_mode:
			var lap_txt := "VUELTA %d / %d" % [mini(local_car.lap + 1, local_car.laps_total), local_car.laps_total] if local_car.lap_race else weather.get_season_badge_text()
			var info_txt := "CAJA %s" % ("MANUAL" if local_car.manual_gearbox else "AUTO")
			var lap_time := race_elapsed - _lap_start_time
			hud.update_driving_stats(lap_txt, info_txt, "VUELTA: %.1fs%s" % [lap_time, ("  ·  MEJOR: %.2fs" % _best_lap_time) if _best_lap_time > 0.0 else ""], race_elapsed, progress)
		else:
			hud.update_top_stats(current_round, active_max_rounds, endless_mode, track_manager.get_track_piece_count(), _get_lead_score(), race_elapsed, progress)
		hud.update_telemetry(local_car.current_speed_kmh, local_car.boost_timer > 0.0, local_car.is_drifting, local_car.drift_charge >= 0.55, local_car.is_on_ice, local_car.gear, local_car.manual_gearbox, local_car.drift_charge / 1.2)
		if active_mode == GameMode.GTA_PARKOUR:
			hud.update_live_position(0, 0)
		else:
			hud.update_live_position(local_car.race_position, racers.size())

		if Input.is_action_just_pressed("restart_round"):
			_respawn_local_car()

	elif state == GameState.PARKING_ACTIVE:
		parking_time_left = maxf(0.0, parking_time_left - delta)
		var claimed := parking_arena.get_claimed_count() if is_instance_valid(parking_arena) else 0
		var total_spots := parking_arena.spots.size() if is_instance_valid(parking_arena) else 8
		if is_instance_valid(parking_arena) and parking_arena.own_spots:
			# En "Mi puesto" el contador muestra la serie propia del jugador
			claimed = parking_arena.get_done_count(_get_local_car())
			total_spots = parking_arena.spots_per_player
		hud.update_parking_stats(claimed, total_spots, _get_lead_score(), parking_time_left, is_instance_valid(parking_arena) and parking_arena.own_spots)

		var local_car := _get_local_car()
		var is_local_2p := (human_player_count == 2 and (net == null or not net.is_online))
		var human_spot: ParkingSpot = null
		if is_instance_valid(parking_arena):
			human_spot = parking_arena.get_active_parking_spot_for(local_car)
			if human_spot == null and is_local_2p:
				human_spot = parking_arena.get_active_parking_spot_for(all_cars[1])
		hud.update_parking_lock(human_spot)
		hud.update_telemetry(local_car.current_speed_kmh, local_car.boost_timer > 0.0, local_car.is_drifting, local_car.drift_charge >= 0.55, local_car.is_on_ice, local_car.gear, local_car.manual_gearbox, local_car.drift_charge / 1.2)

		if Input.is_action_just_pressed("restart_round"):
			_respawn_local_car()

		if parking_time_left <= 0.0:
			_finish_parking_competition()

	elif state == GameState.COLLAPSE_ACTIVE:
		collapse_elapsed += delta
		var local_car := _get_local_car()
		var safe_pos := collapse_arena.get_safe_center_pos() if is_instance_valid(collapse_arena) else Vector3.ZERO
		var alive_cnt := 0
		for c in racers:
			if not c.has_fallen:
				alive_cnt += 1
				c.ai_collapse_safe_pos = safe_pos
		var tiles_left := collapse_arena.get_intact_count() if is_instance_valid(collapse_arena) else 0
		if weather:
			weather.update_weather(delta, local_car.global_position, racers, null, false)
		hud.update_collapse_stats(alive_cnt, tiles_left, _get_lead_score(), collapse_elapsed)
		hud.update_telemetry(local_car.current_speed_kmh, local_car.boost_timer > 0.0, local_car.is_drifting, local_car.drift_charge >= 0.55, local_car.is_on_ice, local_car.gear, local_car.manual_gearbox, local_car.drift_charge / 1.2)


func _respawn_local_car() -> void:
	# [R] o "Reaparecer" en el menú de pausa.
	var local_car := _get_local_car()
	if state == GameState.RACE:
		if active_mode == GameMode.GTA_PARKOUR:
			local_car.parkour_falls += 1
			local_car.safe_piece_idx = local_car.last_checkpoint_piece_idx
			var wp_cp := track_manager.get_waypoint_index_for_piece(local_car.last_checkpoint_piece_idx)
			local_car.respawn_on_track(local_car.last_checkpoint_transform, wp_cp)
			if local_car.has_checkpoint:
				hud.show_toast("🚩 Reapareciendo en Checkpoint %d / %d" % [local_car.last_checkpoint_idx, parkour_total_checkpoints], Color("#38bdf8"))
			else:
				hud.show_toast("🚩 Reapareciendo en la salida", Color("#38bdf8"))
		else:
			var t := track_manager.get_piece_respawn_transform(local_car.safe_piece_idx, 0.0)
			local_car.respawn_on_track(t, track_manager.get_waypoint_index_for_piece(local_car.safe_piece_idx))
	elif state == GameState.PARKING_ACTIVE and is_instance_valid(parking_arena):
		local_car.reset_to_transform(parking_arena.get_fall_respawn(local_car))
	else:
		return
	local_car.controls_enabled = true
	cam.snap_to_target(local_car.global_position)


# =========================================================================
# PAUSA
# =========================================================================

func _is_gameplay_state() -> bool:
	return state in [GameState.BUILD, GameState.BOT_BUILD, GameState.COUNTDOWN, GameState.RACE, GameState.PARKING_ACTIVE, GameState.COLLAPSE_ACTIVE]


func _on_escape_pressed() -> void:
	if is_instance_valid(settings_panel) and settings_panel.is_open:
		settings_panel.close()
		return
	if _is_gameplay_state():
		_open_pause()
	else:
		_leave_to_menu()


func _open_pause() -> void:
	if pause_menu.is_open:
		return
	var online := net != null and net.is_online
	var can_respawn := state == GameState.RACE or state == GameState.PARKING_ACTIVE
	pause_menu.open(online, can_respawn)
	if online:
		# No se puede pausar a los demás: solo bloqueamos los controles locales.
		_get_local_car().controls_enabled = false
	else:
		get_tree().paused = true


func _close_pause() -> void:
	if not pause_menu.is_open:
		return
	pause_menu.close()
	get_tree().paused = false
	if state == GameState.RACE or state == GameState.PARKING_ACTIVE or state == GameState.COLLAPSE_ACTIVE:
		var local_car := _get_local_car()
		if not local_car.has_finished and not local_car.has_fallen:
			local_car.controls_enabled = true


func _on_pause_respawn() -> void:
	_close_pause()
	_respawn_local_car()


func _leave_to_menu() -> void:
	if state == GameState.MENU and _classic_menu:
		_classic_menu = false
	elif state == GameState.MENU and is_instance_valid(start_menu) and start_menu.visible:
		return
	_menu_return_lobby = false if state == GameState.MENU else _menu_return_lobby
	pause_menu.close()
	get_tree().paused = false
	if net != null and net.is_online:
		net.leave_room()
	_return_to_menu()


func _return_to_menu() -> void:
	state = GameState.MENU
	driving_mode = false
	_reset_driving_flags()
	cup_active = false
	if weather:
		weather.stop_and_reset()
	if ghost:
		ghost.stop_all()
	_show_garage_turntable(false)
	_set_all_controls(false)
	_clear_parking_arena()
	_clear_collapse_arena()
	track_manager.reset_track()
	_place_racers_on_grid(track_manager.get_spawn_transforms())
	cam.mode = GameCamera.CamMode.TITLE
	hud.show_title_screen()
	if is_instance_valid(start_menu):
		if _classic_menu:
			start_menu.hide_all()
		else:
			hud._title_overlay.visible = false
			if _garage_from_lobby or (_menu_return_lobby and net.is_online):
				start_menu.show_lobby()
			elif _menu_return_lobby:
				start_menu.show_lobby()
			else:
				start_menu.show_home()
		_garage_from_lobby = false


# =========================================================================
# MODE 1: CONSTRUYE Y CORRE (4 AUTOS)
# =========================================================================

func _start_turbo_cup_mode(cfg: Dictionary = {}) -> void:
	cup_active = true
	cup_act = 1
	active_mode = GameMode.TURBO_CUP
	_show_garage_turntable(false)
	_configure_roster()
	_reset_scores()
	_clear_parking_arena()
	_clear_collapse_arena()
	current_round = 1
	endless_mode = false

	var seed_val := int(cfg.get("seed", 0))
	var sea: String = str(cfg.get("season", active_season))
	_apply_season_theme(sea)
	current_random_seed = track_manager.generate_random_circuit(24, "balanced", seed_val, active_season)
	hud.show_toast("👑 COPA TURBO CHAOS (%s) — ACTO 1/3 · Semilla #%d" % [weather.get_season_badge_text(), current_random_seed], Color("#ffd166"))
	_start_race_countdown()


func _advance_cup_act() -> void:
	if not cup_active:
		_return_to_menu()
		return
	if cup_act == 1:
		cup_act = 2
		_start_parking_chaos_mode(false)
	elif cup_act == 2:
		cup_act = 3
		_start_collapse_final_act()
	else:
		_start_turbo_cup_mode()


func _start_random_circuit_mode(cfg: Dictionary = {}) -> void:
	var style_req: String = str(cfg.get("style", ""))
	if style_req == "circuit" or style_req == "sprint":
		_start_driving_race(cfg)
		return
	driving_mode = false
	active_mode = GameMode.RANDOM_CIRCUIT
	_show_garage_turntable(false)
	_configure_roster()
	_reset_scores()
	_clear_parking_arena()
	_clear_collapse_arena()
	current_round = 1
	endless_mode = false

	var length_val := int(cfg.get("length", last_random_config.get("length", 24)))
	var tracks_val := clampi(int(cfg.get("tracks", last_random_config.get("tracks", 3))), 1, 10)
	var style_val: String = str(cfg.get("style", last_random_config.get("style", "balanced")))
	var sea: String = str(cfg.get("season", active_season))
	_apply_season_theme(sea)
	var seed_val := int(cfg.get("seed", 0))
	active_max_rounds = tracks_val
	last_random_config = {"length": length_val, "tracks": tracks_val, "style": style_val, "season": active_season, "seed": seed_val}

	current_random_seed = track_manager.generate_random_circuit(length_val, style_val, seed_val, active_season)
	hud.show_toast("🏁 PISTA %d / %d · %s · %d tramos" % [current_round, active_max_rounds, weather.get_season_badge_text(), track_manager.get_track_piece_count()], weather.get_season_accent_color())
	_start_race_countdown()


func _start_driving_race(cfg: Dictionary) -> void:
	# CARRERAS: pistas de curvas sin obstáculos, circuito con vueltas o tramo A → B,
	# caja automática o manual.
	active_mode = GameMode.RANDOM_CIRCUIT
	_show_garage_turntable(false)
	_configure_roster() # (reinicia driving_mode; se activa justo después)
	driving_mode = true
	_reset_scores()
	_clear_parking_arena()
	_clear_collapse_arena()
	current_round = 1
	endless_mode = false
	active_max_rounds = 1
	# El mundo sale al azar con la semilla (la misma semilla repite pista y mundo)
	var seed_in := int(cfg.get("seed", 0))
	if seed_in == 0:
		seed_in = randi_range(1000, 99999)
	var sea: String = str(cfg["force_season"]) if cfg.has("force_season") else WeatherDirector.VALID_THEMES[seed_in % WeatherDirector.VALID_THEMES.size()]
	_apply_season_theme(sea)
	var layout: String = "circuit" if str(cfg.get("style", "circuit")) == "circuit" else "sprint"
	var length_val := int(cfg.get("length", 24))
	var laps := clampi(int(cfg.get("tracks", 3)), 1, 9) if layout == "circuit" else 1
	var manual := str(cfg.get("gearbox", "auto")) == "manual"
	driving_cfg = {"layout": layout, "length": length_val, "laps": laps, "gearbox": "manual" if manual else "auto"}
	current_random_seed = track_manager.generate_driving_track(layout, length_val, seed_in, active_season)
	var wphys := _world_physics(sea)
	RaceTrackBuilder.wind_mult = float(wphys["wind"])
	for c in racers:
		c.lap_race = (layout == "circuit")
		c.laps_total = laps
		c.lap = 0
		# Aceleración más progresiva: aquí gana quien maneja mejor, no quien acelera más.
		c.accel_scale = 0.55
		c.speed_scale = 1.15 # más velocidad punta: las L y los saltos se sienten
		c.drift_grip = 1.6 # derrapes más largos (desliza más)
		c.manual_gearbox = manual and c.is_human()
		# Física propia del mundo (hielo resbala, bajo el agua y en el espacio se vuela distinto…)
		c.track_grip = float(wphys["grip"])
		c.gravity = float(wphys["grav"])
		c.speed_scale *= float(wphys["speed"])
	_apply_underwater(sea == "agua")
	var lay_txt := "CIRCUITO · %d VUELTA(S)" % laps if layout == "circuit" else weather.get_season_badge_text()
	hud.show_toast("🏁 %s · %s · Caja %s · Semilla #%d" % [lay_txt, wphys["note"], "MANUAL (E/Q)" if manual else "AUTOMÁTICA", current_random_seed], weather.get_season_accent_color())
	_start_race_countdown()


func _world_physics(sea: String) -> Dictionary:
	# Cada mundo de la Carrera cambia cómo se maneja la pista
	match sea:
		"hielo":
			return {"grip": 0.42, "grav": 30.0, "speed": 1.0, "wind": 1.0, "note": "Pista congelada: resbala"}
		"nieve":
			return {"grip": 0.66, "grav": 30.0, "speed": 0.97, "wind": 1.0, "note": "Nieve compacta: poco agarre"}
		"desierto":
			return {"grip": 0.85, "grav": 30.0, "speed": 1.0, "wind": 1.15, "note": "Arena en el asfalto"}
		"agua":
			return {"grip": 0.9, "grav": 23.0, "speed": 0.93, "wind": 0.8, "note": "Bajo el mar: saltos más flotantes"}
		"espacio":
			return {"grip": 1.0, "grav": 21.0, "speed": 1.0, "wind": 0.0, "note": "Baja gravedad"}
		"cielo":
			return {"grip": 1.0, "grav": 30.0, "speed": 1.0, "wind": 1.35, "note": "Viento fuerte en los saltos"}
		"futurista":
			return {"grip": 1.05, "grav": 30.0, "speed": 1.1, "wind": 1.0, "note": "Más velocidad"}
		"lava":
			return {"grip": 0.95, "grav": 30.0, "speed": 1.0, "wind": 1.0, "note": "Lava abajo: no te caigas"}
	return {"grip": 1.0, "grav": 30.0, "speed": 1.0, "wind": 1.0, "note": "Asfalto normal"}


# Mapa limpio: cielo, agua y nubes bajas; sin islas ni globos flotando de adorno
const CLEAN_WORLD := true
var _underwater: bool = false
var _bubbles: CPUParticles3D = null


func _set_underwater_fog(env: Environment) -> void:
	env.fog_enabled = true
	env.fog_density = 0.024
	env.fog_light_color = Color("#06364d")
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.0
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 1.0
	if is_instance_valid(weather._sun_light):
		weather._sun_light.light_energy = 0.55
		weather._sun_light.light_color = Color("#9fe7ff")


func _apply_underwater(on: bool) -> void:
	# Acuático: la pista corre bajo el mar (superficie arriba, niebla azul y burbujas)
	_underwater = on
	if _scenic_ocean_mat:
		_scenic_ocean_mat.cull_mode = BaseMaterial3D.CULL_DISABLED if on else BaseMaterial3D.CULL_BACK
	var env: Environment = weather._world_env.environment if weather and is_instance_valid(weather._world_env) else null
	if env:
		if on:
			if not has_meta("fog_saved"):
				set_meta("fog_saved", [env.fog_enabled, env.fog_density, env.fog_light_color, env.fog_light_energy, env.fog_sun_scatter, env.fog_aerial_perspective, env.fog_sky_affect])
			_set_underwater_fog(env)
			# El cambio de mundo anima la niebla ~1.6 s: volver a ponerla al terminar
			get_tree().create_timer(1.8).timeout.connect(func():
				if _underwater:
					_set_underwater_fog(env))
		elif has_meta("fog_saved"):
			var fs: Array = get_meta("fog_saved")
			env.fog_enabled = fs[0]
			env.fog_density = fs[1]
			env.fog_light_color = fs[2]
			env.fog_light_energy = fs[3]
			env.fog_sun_scatter = fs[4]
			env.fog_aerial_perspective = fs[5]
			env.fog_sky_affect = fs[6]
			weather.set_season(weather.current_season, true) # luz del sol normal otra vez
			remove_meta("fog_saved")
	if on and _bubbles == null:
		_bubbles = CPUParticles3D.new()
		_bubbles.amount = 120
		_bubbles.lifetime = 4.0
		_bubbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_bubbles.emission_box_extents = Vector3(30.0, 8.0, 30.0)
		_bubbles.direction = Vector3.UP
		_bubbles.spread = 10.0
		_bubbles.gravity = Vector3(0.0, 1.5, 0.0)
		_bubbles.initial_velocity_min = 1.0
		_bubbles.initial_velocity_max = 2.5
		var bm := SphereMesh.new()
		bm.radius = 0.12
		bm.height = 0.24
		bm.radial_segments = 8
		bm.rings = 4
		var bmat := StandardMaterial3D.new()
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color = Color(0.8, 0.95, 1.0, 0.45)
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bm.material = bmat
		_bubbles.mesh = bm
		add_child(_bubbles)
	if _bubbles:
		_bubbles.emitting = on
		_bubbles.visible = on
	_refresh_scenic_island_clearance()


func _reset_driving_flags() -> void:
	if _underwater:
		_apply_underwater(false)
	RaceTrackBuilder.wind_mult = 1.0
	for c in racers:
		c.lap_race = false
		c.laps_total = 1
		c.accel_scale = 1.0
		c.speed_scale = 1.0
		c.drift_grip = 2.2
		c.race_wind_on = false
		c.track_grip = 1.0
		c.gravity = 30.0
		c.manual_gearbox = false


func _advance_series_track() -> void:
	if active_mode != GameMode.RANDOM_CIRCUIT:
		_return_to_menu()
		return
	current_round += 1
	var length_val := int(last_random_config.get("length", 24))
	var style_val: String = str(last_random_config.get("style", "balanced"))
	var base_seed := int(last_random_config.get("seed", 0))
	var next_seed := (base_seed + current_round - 1) if base_seed != 0 else 0
	current_random_seed = track_manager.generate_random_circuit(length_val, style_val, next_seed, active_season)
	hud.show_toast("🏁 PISTA %d / %d · %s · Semilla #%d" % [current_round, active_max_rounds, weather.get_season_badge_text(), current_random_seed], weather.get_season_accent_color())
	_start_race_countdown()


func _start_quick_race_mode() -> void:
	active_mode = GameMode.QUICK_RACE
	_show_garage_turntable(false)
	_configure_roster()
	_reset_scores()
	_clear_parking_arena()
	current_round = 1
	endless_mode = false
	# 28-piece Grand Mega Stunt Circuit featuring 360° Loops, Elevated Spirals, Climbs/Drops, Long & L-Turns!
	var circuit: Array[String] = [
		"straight",
		"loop_360",
		"straight",
		"long_curve_right",
		"ramp_up",
		"crusher_zone",
		"ramp_down",
		"sharp_l_left",
		"split_jump",
		"chicane_slalom",
		"spiked_drum",
		"long_curve_left",
		"ice_zone",
		"spiral_climb_right",
		"piston_hazard",
		"ramp_down",
		"turn_right",
		"boost_strip",
		"stunt_steps",
		"sweeper_hazard",
		"sharp_l_right",
		"narrow_bridge",
		"loop_360",
		"split_jump",
		"turn_left",
		"pinball_alley",
		"turbine_launcher",
		"stunt_steps",
	]
	# Adapt signature sections of the Mega Circuit to the chosen Theme!
	match active_season:
		"hielo", "nieve":
			circuit[5] = "ice_zone"
			circuit[14] = "ice_zone"
			circuit[19] = "ice_zone"
		"espacio":
			circuit[8] = "space_portal_jump"
			circuit[18] = "space_portal_jump"
			circuit[25] = "space_portal_jump"
		"futurista":
			circuit[8] = "space_portal_jump"
			circuit[17] = "boost_strip"
			circuit[22] = "loop_360"
		"lava":
			circuit[5] = "spiked_drum"
			circuit[14] = "crusher_zone"
			circuit[22] = "loop_360"
		"agua":
			circuit[5] = "twin_bridge"
			circuit[12] = "boost_strip"
			circuit[21] = "twin_bridge"
	track_manager.build_preset_circuit(circuit)
	_start_race_countdown()


func _start_next_parkour_world(world_id: String) -> void:
	if world_id == "":
		_return_to_menu()
		return
	_start_gta_parkour_mode({"season": world_id})


func _start_gta_parkour_mode(cfg: Dictionary = {}) -> void:
	var sea: String = WeatherDirector.normalize_theme_id(str(cfg.get("season", active_season)))
	if progress and not progress.is_world_unlocked(sea):
		var req := progress.get_required_world_label(sea)
		hud.show_toast("🔒 Supera primero %s en equipo para desbloquear este mundo" % req, Color("#fb923c"))
		return
	active_mode = GameMode.GTA_PARKOUR
	_show_garage_turntable(false)
	_configure_roster()
	_reset_scores()
	_clear_parking_arena()
	_clear_collapse_arena()
	current_round = 1
	endless_mode = false
	_apply_season_theme(sea)
	parkour_route = str(cfg.get("route", parkour_route))
	if parkour_route == "climb":
		_parkour_best_m = 0.0
		if DisplayServer.get_name() != "headless":
			# Parte 46: la torre tarda en armarse; se genera en otro hilo con pantalla de carga
			if _parkour_loading:
				return
			_parkour_loading = true
			_set_all_controls(false)
			var ls := LoadingScreen.create("Armando el Parkour…")
			add_child(ls)
			var rng := TrackManager.climb_rng(active_season)
			var diff := ClimbRouteBuilder.difficulty_for_theme(active_season)
			ClimbRouteBuilder.gen_progress = 0.0
			var th := Thread.new()
			th.start(func() -> Dictionary: return ClimbRouteBuilder.generate(rng, diff))
			while th.is_alive():
				ls.set_progress(ClimbRouteBuilder.gen_progress * 0.85)
				await get_tree().process_frame
			var route: Dictionary = th.wait_to_finish()
			ls.set_title("Colocando obstáculos…")
			ls.set_progress(0.9)
			for _k in range(3):
				await get_tree().process_frame
			parkour_total_checkpoints = track_manager.build_extreme_climb(active_season, 0, route, rng)
			ls.set_progress(1.0)
			for _k in range(20):
				await get_tree().process_frame
			ls.queue_free()
			_parkour_loading = false
		else:
			parkour_total_checkpoints = track_manager.build_extreme_climb(active_season)
		hud.show_toast("🧗 ASCENSO MORTAL · %s · %d CP · Sin barandas: ¡no mires abajo!" % [weather.get_season_badge_text(), parkour_total_checkpoints], Color("#f472b6"))
	else:
		track_manager.climb_top_y = 0.0
		parkour_total_checkpoints = track_manager.build_gta_parkour_circuit(active_season)
		hud.show_toast("🎢 PARKOUR · %s · %d CP · [Shift/F] Salto · [R] Respawn" % [weather.get_season_badge_text(), parkour_total_checkpoints], Color("#f472b6"))
	_start_race_countdown()


func _start_build_race_mode() -> void:
	active_mode = GameMode.BUILD_RACE
	_show_garage_turntable(false)
	_configure_roster()
	_reset_scores()
	_clear_parking_arena()
	current_round = 1
	endless_mode = false
	race_elapsed = 0.0
	track_manager.reset_track()
	_place_racers_on_grid(track_manager.get_spawn_transforms())
	_set_all_controls(false)
	_refresh_leaderboard()
	_begin_build_phase()


func _begin_build_phase() -> void:
	state = GameState.BUILD
	_set_all_controls(false)
	_place_racers_on_grid(track_manager.get_spawn_transforms())
	cam.mode = GameCamera.CamMode.BUILD

	# Build turn order: all 4 racers add 1 piece per round (4 new pieces/round for long, thrilling tracks!)
	build_queue.clear()
	_online_client_pieces_received = 0
	if net != null and net.is_online and not net.is_host:
		state = GameState.BOT_BUILD
		build_pick_total = 4
		hud.hide_build_panel()
		cam.build_focus = track_manager.get_build_focus_position()
		hud.show_toast("🏗️ Esperando a que el Anfitrión construya los 4 tramos...", Color("#38bdf8"))
		return
	build_queue = racers.duplicate()

	build_pick_total = build_queue.size()
	build_pick_idx = 0
	_advance_build_queue()


func _advance_build_queue() -> void:
	if build_queue.is_empty():
		_start_race_countdown()
		return

	active_builder = build_queue.pop_front()
	build_pick_idx += 1

	if active_builder.is_human():
		state = GameState.BUILD
		current_draft = track_manager.get_draft_options(3)
		hud.update_top_stats(current_round, active_max_rounds, endless_mode, track_manager.get_track_piece_count(), _get_lead_score(), 0.0, 0.0)
		hud.show_build_phase(current_round, MAX_ROUNDS, endless_mode, active_builder.player_name, active_builder.car_color, build_pick_idx, build_pick_total, current_draft)
		cam.build_focus = track_manager.get_build_focus_position()
	else:
		state = GameState.BOT_BUILD
		hud.hide_build_panel()
		_run_bot_build_turn(active_builder)


func _run_bot_build_turn(bot: CarController) -> void:
	var options := track_manager.get_draft_options(4)
	var chosen_id := ""
	var chosen_name := ""
	for opt in options:
		if opt.get("valid", false):
			chosen_id = opt["id"]
			chosen_name = opt["name"]
			break

	if chosen_id != "":
		track_manager.show_ghost(chosen_id)
		cam.build_focus = track_manager.get_build_focus_position()
		hud.show_toast("🤖 %s está colocando: %s..." % [bot.player_name, chosen_name], bot.car_color.lightened(0.2))
		await get_tree().create_timer(0.75, false).timeout
		if state != GameState.BOT_BUILD:
			return
		track_manager.commit_piece(chosen_id)
		if net != null and net.is_online and net.is_host:
			net.broadcast_build_piece(chosen_id)
		sfx.play("place")
		await get_tree().create_timer(0.45, false).timeout
		if state != GameState.BOT_BUILD:
			return

	_advance_build_queue()


func _on_option_hovered(index: int) -> void:
	if state != GameState.BUILD:
		return
	if index < 0 or index >= current_draft.size():
		return
	var piece_id: String = current_draft[index]["id"]
	track_manager.show_ghost(piece_id)
	cam.build_focus = track_manager.get_build_focus_position()


func _on_option_committed(index: int) -> void:
	if state != GameState.BUILD:
		return
	if index < 0 or index >= current_draft.size():
		return
	var piece_id: String = current_draft[index]["id"]
	if not track_manager.commit_piece(piece_id):
		cam.add_shake(0.25)
		return
	if net != null and net.is_online and net.is_host:
		net.broadcast_build_piece(piece_id)
	sfx.play("place")
	_advance_build_queue()


func _start_race_countdown() -> void:
	state = GameState.COUNTDOWN
	track_manager.clear_ghost()
	race_elapsed = 0.0
	race_finish_grace = -1.0
	round_finish_order.clear()

	_place_racers_on_grid(track_manager.get_spawn_transforms())
	_set_all_controls(false)
	for c in racers:
		c.ai_mode = "race"
		c.ai_waypoints = track_manager.all_world_waypoints.duplicate()
		c.ai_lane_scales = track_manager.all_waypoint_lane_scales.duplicate()
		c.ai_hop_points = track_manager.all_hop_points.duplicate()
		c.ai_waypoint_idx = 0
		c.ai_jump_points.assign(RaceTrackBuilder.jump_points if driving_mode else [])
		c.race_wind_on = driving_mode

	var is_local_2p_cam := (human_player_count == 2 and (net == null or not net.is_online))
	cam.mode = GameCamera.CamMode.RACE if is_local_2p_cam else GameCamera.CamMode.PARKOUR_CHASE
	cam.snap_to_target(_get_local_car().global_position)
	hud.update_top_stats(current_round, active_max_rounds, endless_mode, track_manager.get_track_piece_count(), _get_lead_score(), 0.0, 0.0)
	hud.update_telemetry(0.0, false, false, false, false)
	_refresh_leaderboard()

	_run_countdown_sequence(GameState.RACE, "¡A CORRER!")


func _on_car_finished(c: CarController) -> void:
	if state != GameState.RACE or (active_mode != GameMode.BUILD_RACE and active_mode != GameMode.QUICK_RACE and active_mode != GameMode.RANDOM_CIRCUIT and active_mode != GameMode.TURBO_CUP and active_mode != GameMode.GTA_PARKOUR):
		return
	if round_finish_order.has(c):
		return
	if _is_net_client() and not _applying_net_event:
		# Online: el host decide el orden de llegada para que todos vean el mismo resultado.
		c.controls_enabled = false
		return

	if c == _get_local_car() and _local_finish_time < 0.0:
		_local_finish_time = race_elapsed
		if ghost and (active_mode == GameMode.RANDOM_CIRCUIT or active_mode == GameMode.QUICK_RACE or active_mode == GameMode.TURBO_CUP):
			var rec := ghost.finish_run(_local_finish_time)
			if bool(rec.get("is_new_record", false)):
				_last_record_line = "🔥 ¡NUEVO RÉCORD DE SEMILLA: %.2fs! (Fantasma guardado)" % _local_finish_time
				hud.show_toast("🔥 ¡NUEVO RÉCORD: %.2fs!" % _local_finish_time, Color("#00f5d4"))
			else:
				var best_t := float(rec.get("best_time", -1.0))
				_last_record_line = "⏱ Tu tiempo: %.2fs  •  👑 Récord: %.2fs" % [_local_finish_time, best_t] if best_t > 0.0 else "⏱ Tu tiempo: %.2fs" % _local_finish_time

	round_finish_order.append(c)
	var rank_idx := round_finish_order.size() - 1
	var pts := FINISH_POINTS[rank_idx] if rank_idx < FINISH_POINTS.size() else 20
	scores[c] = int(scores.get(c, 0)) + pts
	c.controls_enabled = false
	if _is_net_host():
		net.broadcast_race_event("finish", racers.find(c))

	sfx.play("win" if rank_idx == 0 else "park", 0.0)
	hud.show_toast("🏁 %d° %s  +%d pts!" % [rank_idx + 1, c.player_name, pts], c.car_color.lightened(0.2))
	_refresh_leaderboard()

	_check_race_round_over()


func _check_race_round_over() -> void:
	if state != GameState.RACE or _is_net_client():
		return

	if round_finish_order.size() >= racers.size():
		_conclude_race_round()
		return

	# Si ya llegaron N-1, el último puesto está decidido. Si el que falta es un bot se termina ya;
	# si es una persona, le damos unos segundos para que pueda cruzar la meta.
	if racers.size() >= 2 and round_finish_order.size() >= racers.size() - 1:
		var human_left := false
		for c in racers:
			if not round_finish_order.has(c) and c.is_human():
				human_left = true
		if not human_left:
			_conclude_race_round()
			return
		if race_finish_grace < 0.0:
			race_finish_grace = 12.0
			hud.show_toast("⏱ ¡12 segundos para cruzar la meta!", Color("#facc15"))
		return

	# If ALL human players have already finished, start a polite 7s timer so bots don't stall forever
	var humans_still_racing := 0
	for c in racers:
		if c.is_human() and not c.has_finished:
			humans_still_racing += 1
	if humans_still_racing == 0 and race_finish_grace < 0.0:
		race_finish_grace = 7.0


func _assign_remaining_finish_positions() -> void:
	var unfinished: Array[CarController] = []
	for c in racers:
		if is_instance_valid(c) and not round_finish_order.has(c):
			unfinished.append(c)
	if unfinished.is_empty():
		return
	unfinished.sort_custom(func(a: CarController, b: CarController) -> bool:
		if a.lap != b.lap:
			return a.lap > b.lap
		if a.track_wp_idx != b.track_wp_idx:
			return a.track_wp_idx > b.track_wp_idx
		return a.safe_piece_idx > b.safe_piece_idx
	)
	for c in unfinished:
		round_finish_order.append(c)
		var rank_idx := round_finish_order.size() - 1
		var pts := FINISH_POINTS[rank_idx] if rank_idx < FINISH_POINTS.size() else 20
		scores[c] = int(scores.get(c, 0)) + pts
		if _is_net_host():
			net.broadcast_race_event("finish", racers.find(c))


func _conclude_race_round() -> void:
	if state != GameState.RACE:
		return
	if _is_net_client() and not _applying_net_event:
		return
	_assign_remaining_finish_positions()
	if _is_net_host():
		net.broadcast_race_event("round_over", -1)
	state = GameState.ROUND_END
	if weather:
		weather.stop_and_reset()
	if ghost:
		ghost.stop_all()
	_set_all_controls(false)
	_refresh_leaderboard()

	var lines := PackedStringArray()
	if round_finish_order.is_empty():
		lines.append("¡Nadie llegó a la meta en esta ronda!")
	else:
		var medals := ["🥇 1°", "🥈 2°", "🥉 3°", "4°"]
		lines.append("--- PUNTOS DE ESTA CARRERA ---")
		for i in range(round_finish_order.size()):
			var c := round_finish_order[i]
			var pts := FINISH_POINTS[i] if i < FINISH_POINTS.size() else 20
			var total_pts := int(scores.get(c, 0))
			var m_lbl: String = medals[i] if i < medals.size() else ("%d°" % (i + 1))
			lines.append("%s %s   +%d pts   (Acumulado: %d pts)" % [m_lbl, c.player_name, pts, total_pts])

	lines.append("")
	lines.append("--- TABLA GENERAL ACUMULADA ---")
	lines.append(_format_podium_text())

	if cup_active and cup_act == 1:
		hud.show_cup_act_result(1, "🅿️ Acto 2: Parqueo Caótico (Arena)", "\n".join(lines))
	elif active_mode == GameMode.GTA_PARKOUR:
		var sorted := _get_sorted_racers()
		var local_c := _get_local_car()
		var team_finished := false
		for r in racers:
			if is_instance_valid(r) and r.is_human() and r.has_finished:
				team_finished = true
				break
		var unlock_line := ""
		var next_wid := ""
		var next_wlbl := ""
		if team_finished and progress:
			var newly_unlocked := progress.complete_world(active_season)
			hud.set_parkour_progress(progress.unlocked_worlds, progress.completed_worlds)
			next_wid = progress.get_next_world_id(active_season)
			if next_wid != "":
				next_wlbl = progress.get_world_title(next_wid)
			if newly_unlocked != "":
				unlock_line = "\n🔓 ¡MUNDO DESBLOQUEADO EN EQUIPO: %s!" % progress.get_world_title(newly_unlocked)
				hud.show_toast("🔓 ¡DESBLOQUEADO: %s!" % progress.get_world_title(newly_unlocked), Color("#4ade80"))
			elif progress.get_completed_campaign_count() >= ProgressManager.PARKOUR_CAMPAIGN.size():
				unlock_line = "\n👑 ¡CAMPAÑA PARKOUR COMPLETADA (6/6)! TODOS LOS MUNDOS LIBRES."
		var extra := "\n⏱ Tiempo: %.1fs  •  ✔ Checkpoints: %d/%d  •  💥 Caídas: %d%s" % [race_elapsed, maxi(0, local_c.last_checkpoint_idx), parkour_total_checkpoints, local_c.parkour_falls, unlock_line]
		hud.show_parkour_result(sorted[0].player_name, "\n".join(lines) + extra, next_wid, next_wlbl)
	elif active_mode == GameMode.QUICK_RACE:
		var sorted := _get_sorted_racers()
		hud.show_quick_race_result(sorted[0].player_name, "\n".join(lines))
	elif active_mode == GameMode.RANDOM_CIRCUIT:
		if current_round < active_max_rounds:
			hud.show_race_series_round_result(current_round, active_max_rounds, "\n".join(lines), current_random_seed, _last_record_line)
		else:
			var sorted := _get_sorted_racers()
			hud.show_random_race_result(sorted[0].player_name, "\n".join(lines), current_random_seed, _last_record_line, active_max_rounds)
	else:
		hud.show_competitive_round_result(current_round, "\n".join(lines))


func _advance_to_next_round() -> void:
	if not endless_mode and current_round >= MAX_ROUNDS:
		state = GameState.MATCH_END
		var sorted := _get_sorted_racers()
		hud.show_match_end(sorted[0].player_name, _format_podium_text(), track_manager.get_track_piece_count())
		return
	current_round += 1
	_begin_build_phase()


func _continue_endless() -> void:
	endless_mode = true
	current_round += 1
	_begin_build_phase()


# =========================================================================
# MODE 2: PARQUEO CAÓTICO — FASE 1 (4 AUTOS)
# =========================================================================

func _start_parking_chaos_mode(reset_scores_flag: bool = true) -> void:
	active_mode = GameMode.TURBO_CUP if cup_active else GameMode.PARKING_CHAOS
	_show_garage_turntable(false)
	_configure_roster()
	if reset_scores_flag:
		_reset_scores()
	track_manager.clear_all()
	_clear_parking_arena()
	_clear_collapse_arena()
	if weather:
		weather.stop_and_reset()
	if ghost:
		ghost.stop_all()

	parking_time_left = PARKING_START_TIME
	parking_finish_order.clear()

	parking_arena = ParkingArena.new()
	parking_arena.name = "ParkingArena"
	parking_arena.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # anima balizas/flecha en _process
	add_child(parking_arena)
	parking_arena.build_challenge_lot(racers, parking_count)
	parking_arena.set_viewer(_get_local_car())
	parking_time_left = PARKING_TIME_BASE + PARKING_TIME_PER_SPOT * float(parking_count)
	parking_arena.set_guide_target(_get_local_car())
	parking_arena.spot_claimed.connect(_on_parking_spot_claimed)
	hud.show_toast("🅿️ Retos al azar: %d puestos · Semilla #%d" % [parking_arena.spots.size(), ParkingChallengeBuilder.last_seed], Color("#38bdf8"))
	_refresh_scenic_island_clearance()

	state = GameState.COUNTDOWN
	_place_racers_on_grid(parking_arena.get_spawn_transforms())
	_set_all_controls(false)
	for c in racers:
		c.ai_mode = "parking"
		c.ai_parking_arena = parking_arena
		c.ai_hop_points = parking_arena._hop_points.duplicate()
		c.ai_target_spot = null

	var is_local_2p_cam := (human_player_count == 2 and (net == null or not net.is_online))
	cam.mode = GameCamera.CamMode.RACE if is_local_2p_cam else GameCamera.CamMode.PARKOUR_CHASE
	cam.snap_to_target(_get_local_car().global_position)
	hud.update_parking_stats(0, parking_arena.spots.size(), 0, parking_time_left)
	hud.update_parking_lock(null)
	hud.update_telemetry(0.0, false, false, false, false)
	_refresh_leaderboard()

	_run_countdown_sequence(GameState.PARKING_ACTIVE, "¡A PARQUEAR!")


func _on_parking_spot_claimed(spot: ParkingSpot, winner: CarController, claimed_count: int, total_spots: int) -> void:
	if state != GameState.PARKING_ACTIVE:
		return
	if is_instance_valid(parking_arena) and parking_arena.own_spots:
		_on_own_spot_parked(spot, winner)
		return

	scores[winner] = int(scores.get(winner, 0)) + spot.points_value
	sfx.play("park", 0.03)
	if winner.is_human():
		cam.add_shake(0.32)

	var prefix := "⭐ VIP " if spot.is_vip else "🅿️ "
	hud.show_toast("%s%s tomó %s (+%d pts)" % [prefix, winner.player_name, spot.spot_name, spot.points_value], winner.car_color.lightened(0.2))
	hud.update_parking_stats(claimed_count, total_spots, _get_lead_score(), parking_time_left)
	_refresh_leaderboard()

	if claimed_count >= total_spots:
		_finish_parking_competition()


func _on_own_spot_parked(spot: ParkingSpot, winner: CarController) -> void:
	# Modo "Mi puesto": nadie compite por el mismo puesto; los puntos dependen de en qué
	# posición termina cada uno su serie.
	var done := parking_arena.get_done_count(winner)
	var per := parking_arena.spots_per_player
	sfx.play("park", 0.03)
	if winner.is_human():
		cam.add_shake(0.32)
	if done < per:
		if winner.is_human():
			hud.show_toast("🅿️ ¡Bien estacionado en %s! Llevas %d de %d" % [spot.spot_name, done, per], winner.car_color.lightened(0.2))
	elif not parking_finish_order.has(winner):
		parking_finish_order.append(winner)
		var pos := parking_finish_order.size()
		var pts: int = PARKING_OWN_POINTS[mini(pos - 1, PARKING_OWN_POINTS.size() - 1)]
		scores[winner] = int(scores.get(winner, 0)) + pts
		hud.show_toast("🏁 %s completó sus %d puestos · %dº lugar (+%d pts)" % [winner.player_name, per, pos, pts], winner.car_color.lightened(0.2))
		winner.controls_enabled = false
	_refresh_leaderboard()
	if parking_finish_order.size() >= racers.size():
		_finish_parking_competition()


func _finish_parking_competition() -> void:
	if state != GameState.PARKING_ACTIVE:
		return
	if is_instance_valid(parking_arena) and parking_arena.own_spots:
		# Se acabó el tiempo: quien no terminó suma algo por cada puesto logrado
		for c in racers:
			if not parking_finish_order.has(c):
				scores[c] = int(scores.get(c, 0)) + parking_arena.get_done_count(c) * PARKING_OWN_PARTIAL_PTS
	state = GameState.PARKING_END
	_set_all_controls(false)
	_refresh_leaderboard()

	var claimed := parking_arena.get_claimed_count() if is_instance_valid(parking_arena) else 0
	var total := parking_arena.spots.size() if is_instance_valid(parking_arena) else 8
	if is_instance_valid(parking_arena) and parking_arena.own_spots:
		claimed = parking_arena.get_done_count(_get_local_car())
		total = parking_arena.spots_per_player
	var sorted := _get_sorted_racers()
	if cup_active and cup_act == 2:
		hud.show_cup_act_result(2, "💥 Acto 3 FINAL: Isla en Colapso (¡El último en pie!)", "Parqueos ocupados: %d / %d\n\n--- TABLA ACUMULADA ---\n%s" % [claimed, total, _format_podium_text()])
	else:
		hud.show_parking_competition_result(sorted[0].player_name, _format_podium_text(), claimed, total)


func _start_collapse_final_act() -> void:
	active_mode = GameMode.TURBO_CUP
	_show_garage_turntable(false)
	_configure_roster()
	track_manager.clear_all()
	_clear_parking_arena()
	_clear_collapse_arena()
	if ghost:
		ghost.stop_all()

	collapse_elapsed = 0.0
	collapse_elim_order.clear()

	collapse_arena = CollapseArena.new()
	collapse_arena.name = "CollapseArena"
	collapse_arena.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # baldosas animadas con tweens
	add_child(collapse_arena)
	collapse_arena.build_island()
	_refresh_scenic_island_clearance()

	state = GameState.COUNTDOWN
	_place_racers_on_grid(collapse_arena.get_spawn_transforms())
	_set_all_controls(false)
	for c in racers:
		c.ai_mode = "collapse"
		c.ai_collapse_safe_pos = Vector3.ZERO

	var is_local_2p_cam := (human_player_count == 2 and (net == null or not net.is_online))
	cam.mode = GameCamera.CamMode.RACE if is_local_2p_cam else GameCamera.CamMode.PARKOUR_CHASE
	cam.snap_to_target(_get_local_car().global_position)
	hud.update_collapse_stats(racers.size(), collapse_arena.get_intact_count(), _get_lead_score(), 0.0)
	hud.update_telemetry(0.0, false, false, false, false)
	_refresh_leaderboard()

	_run_countdown_sequence(GameState.COLLAPSE_ACTIVE, "¡SOBREVIVE!")


func _finish_collapse_act() -> void:
	if state != GameState.COLLAPSE_ACTIVE:
		return
	state = GameState.COLLAPSE_END
	if is_instance_valid(collapse_arena):
		collapse_arena.active = false
	if weather:
		weather.stop_and_reset()
	_set_all_controls(false)

	# Award winner points to the last standing survivor(s)
	for c in racers:
		if not c.has_fallen and not collapse_elim_order.has(c):
			scores[c] = int(scores.get(c, 0)) + 250
	_refresh_leaderboard()

	var sorted := _get_sorted_racers()
	sfx.play("win", 0.0)
	hud.show_cup_champion_result(sorted[0].player_name, _format_podium_text())


func _clear_collapse_arena() -> void:
	if is_instance_valid(collapse_arena):
		collapse_arena.queue_free()
		collapse_arena = null


func _clear_parking_arena() -> void:
	if is_instance_valid(parking_arena):
		parking_arena.queue_free()
		parking_arena = null


# =========================================================================
# SHARED FLOW & HELPERS
# =========================================================================

func _place_racers_on_grid(transforms: Array[Transform3D]) -> void:
	for i in range(racers.size()):
		var t := transforms[i % transforms.size()]
		if racers.size() == 1:
			# Jugando solo: sale centrado (en Parkour la pista se angosta a 3,8 m enseguida)
			t.origin.x = 0.0
		racers[i].reset_to_transform(t)


func _set_all_controls(enabled: bool) -> void:
	for c in racers:
		c.controls_enabled = enabled


func _run_countdown_sequence(target_state: GameState, go_text: String) -> void:
	var steps := [
		["3", Color("#ef4444")],
		["2", Color("#facc15")],
		["1", Color("#38bdf8")],
	]
	for s in steps:
		if state != GameState.COUNTDOWN:
			return
		hud.show_countdown(s[0], s[1])
		sfx.play("countdown", 0.0)
		await get_tree().create_timer(0.55, false).timeout

	if state != GameState.COUNTDOWN:
		return
	state = target_state
	_set_all_controls(true)
	if target_state == GameState.RACE:
		_local_finish_time = -1.0
		_last_record_line = ""
		_lap_start_time = 0.0
		_best_lap_time = -1.0
		if weather and (driving_mode or active_mode == GameMode.GTA_PARKOUR):
			# Parkour (Edu): sin el ciclo de noche neón; tampoco viento ni tormentas
			# En Carreras no hay viento, tormentas ni pista que se derrumba: pura conducción.
			weather.stop_and_reset()
		elif weather:
			weather.start_dynamic_race_weather()
		if ghost and (active_mode == GameMode.RANDOM_CIRCUIT or active_mode == GameMode.QUICK_RACE or active_mode == GameMode.TURBO_CUP):
			var key := "mega_28" if active_mode == GameMode.QUICK_RACE else "seed_%d" % current_random_seed
			if driving_mode:
				key = "drive_%s_%d_L%d_%d" % [driving_cfg["layout"], driving_cfg["length"], driving_cfg["laps"], current_random_seed]
			var best_t := ghost.begin_run(key)
			if best_t > 0.0:
				hud.show_toast("👻 Fantasma de Récord activo (%.2fs) — ¡Supéralo!" % best_t, Color("#00f5d4"))
	elif target_state == GameState.COLLAPSE_ACTIVE:
		if is_instance_valid(collapse_arena):
			collapse_arena.active = true
		if weather:
			weather.set_weather(WeatherDirector.WeatherState.NEON_STORM)
	sfx.play("go", 0.0)
	hud.show_countdown(go_text, Color("#2ec4b6"))
	hud.show_race_phase()
	await get_tree().create_timer(0.55, false).timeout
	if state == target_state:
		hud.hide_countdown()


func _on_car_fell_off(c: CarController) -> void:
	if net != null and net.is_online and not _applying_net_event:
		var slot := racers.find(c)
		if c == _get_local_car() or (net.is_host and c.control_type == CarController.ControlType.BOT):
			net.broadcast_race_event("fell", slot)
	if state == GameState.RACE and (active_mode == GameMode.BUILD_RACE or active_mode == GameMode.QUICK_RACE or active_mode == GameMode.RANDOM_CIRCUIT or active_mode == GameMode.TURBO_CUP or active_mode == GameMode.GTA_PARKOUR):
		if c.is_human():
			cam.add_shake(0.45)
			sfx.play("fall")
			if active_mode == GameMode.GTA_PARKOUR:
				if c.has_checkpoint:
					hud.show_toast("💥 ¡Caíste! Volviendo al Checkpoint %d / %d..." % [c.last_checkpoint_idx, parkour_total_checkpoints], Color("#facc15"))
				else:
					hud.show_toast("💥 ¡Caíste! Volviendo a la salida...", Color("#facc15"))
			else:
				hud.show_toast("💥 ¡%s cayó! Reapareciendo en pista..." % c.player_name, c.car_color.lightened(0.2))
		_respawn_racer_after_fall(c)

	elif state == GameState.PARKING_ACTIVE and (active_mode == GameMode.PARKING_CHAOS or active_mode == GameMode.TURBO_CUP):
		if c.is_human():
			cam.add_shake(0.5)
			sfx.play("fall")
			hud.show_toast("💥 ¡%s cayó! -25 pts · Reapareciendo..." % c.player_name, Color("#ef4444"))
		scores[c] = maxi(0, int(scores.get(c, 0)) - 25)
		_refresh_leaderboard()
		if is_instance_valid(parking_arena):
			c.reset_to_transform(parking_arena.get_fall_respawn(c))
			c.controls_enabled = true
			if not c.is_human():
				c.reset_parking_route()
			elif c == _get_local_car():
				cam.snap_to_target(c.global_position)

	elif state == GameState.COLLAPSE_ACTIVE:
		if not collapse_elim_order.has(c):
			collapse_elim_order.append(c)
			var elim_pts: Array[int] = [30, 80, 150, 250]
			var idx_e := mini(collapse_elim_order.size() - 1, elim_pts.size() - 1)
			scores[c] = int(scores.get(c, 0)) + elim_pts[idx_e]
			sfx.play("fall")
			if c.is_human():
				cam.add_shake(0.6)
			var alive := 0
			for r in racers:
				if not r.has_fallen:
					alive += 1
			hud.show_toast("💥 ¡%s cayó de la isla! (+%d pts · Quedan %d)" % [c.player_name, elim_pts[idx_e], alive], Color("#ef4444"))
			_refresh_leaderboard()
			if alive <= 1:
				_finish_collapse_act()


func _respawn_racer_after_fall(c: CarController) -> void:
	await get_tree().create_timer(0.6, false).timeout
	if state != GameState.RACE or not is_instance_valid(c) or c.has_finished:
		return
	c.parkour_falls += 1
	if active_mode == GameMode.GTA_PARKOUR:
		c.safe_piece_idx = c.last_checkpoint_piece_idx
		var wp_cp := track_manager.get_waypoint_index_for_piece(c.last_checkpoint_piece_idx)
		var cp_xf := c.last_checkpoint_transform
		if not c.is_human() and c.has_checkpoint:
			cp_xf = cp_xf * Transform3D(Basis.IDENTITY, Vector3(clampf(c.ai_lane_offset, -1.5, 1.5), 0.0, 0.0))
		c.respawn_on_track(cp_xf, wp_cp)
		c.controls_enabled = true
		if c == _get_local_car():
			cam.snap_to_target(c.global_position)
		return
	var respawn_t := track_manager.get_piece_respawn_transform(c.safe_piece_idx, c.ai_lane_offset * 0.6)
	var wp_idx := track_manager.get_waypoint_index_for_piece(c.safe_piece_idx)
	c.respawn_on_track(respawn_t, wp_idx)
	c.controls_enabled = true
	if c == _get_local_car():
		cam.snap_to_target(c.global_position)


func _on_car_checkpoint_reached(c: CarController, cp_index: int) -> void:
	if c.is_human():
		sfx.play("park", 0.0)
		hud.show_toast("✔ CHECKPOINT %d / %d GUARDADO!" % [cp_index, parkour_total_checkpoints], Color("#22c55e"))


func _on_car_boosted(c: CarController) -> void:
	if c.is_human():
		cam.add_shake(0.28)
		sfx.play("boost")


func _on_car_bumped(c: CarController, strength: float) -> void:
	if c.is_human():
		cam.add_shake(clampf(strength * 0.032, 0.25, 0.85))
		sfx.play("bump")


func _on_car_lap_completed(c: CarController, laps_done: int) -> void:
	if c == _get_local_car():
		var lt := race_elapsed - _lap_start_time
		_lap_start_time = race_elapsed
		if _best_lap_time < 0.0 or lt < _best_lap_time:
			_best_lap_time = lt
			hud.show_toast("⏱ ¡Mejor vuelta! %.2fs" % lt, Color("#00f5d4"))
	if c.is_human():
		var left := c.laps_total - laps_done
		var txt := "🏁 ¡ÚLTIMA VUELTA!" if left == 1 else "🔁 Vuelta %d / %d" % [laps_done + 1, c.laps_total]
		hud.show_toast("%s  (%s)" % [txt, c.player_name], Color("#38bdf8"))
		sfx.play("park", 0.0)


func _on_car_drift_tier(c: CarController, tier: int) -> void:
	if c.is_human():
		sfx.play("drift_tier2" if tier >= 2 else "drift_tier1", 0.0)


func _get_sorted_racers() -> Array[CarController]:
	var arr := racers.duplicate()
	arr.sort_custom(func(a: CarController, b: CarController) -> bool:
		return int(scores.get(a, 0)) > int(scores.get(b, 0))
	)
	return arr


func _get_lead_score() -> int:
	var best := 0
	for c in racers:
		best = maxi(best, int(scores.get(c, 0)))
	return best


func _refresh_leaderboard() -> void:
	var sorted := _get_sorted_racers()
	var entries: Array[Dictionary] = []
	for c in sorted:
		var st := ""
		if state == GameState.RACE:
			if c.has_finished:
				var f_idx := round_finish_order.find(c)
				st = "🏁%d°" % (f_idx + 1) if f_idx >= 0 else "🏁"
			elif c.has_fallen:
				st = "💀"
		entries.append({
			"name": c.player_name,
			"color": c.car_color,
			"score": int(scores.get(c, 0)),
			"status": st,
		})
	hud.update_leaderboard(entries)


func _format_podium_text() -> String:
	var sorted := _get_sorted_racers()
	var medals := ["🥇 1°", "🥈 2°", "🥉 3°", "4°"]
	var lines := PackedStringArray()
	for i in range(sorted.size()):
		var c := sorted[i]
		lines.append("%s  %s — %d pts" % [medals[i] if i < medals.size() else ("%d°" % (i + 1)), c.player_name, int(scores.get(c, 0))])
	return "\n".join(lines)


func _spawn_scenic_backdrop() -> void:
	var backdrop := Node3D.new()
	backdrop.name = "ScenicBackdrop"
	# Se mueve en _process (sigue al jugador): sin interpolación de física.
	backdrop.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(backdrop)

	var rock_mat := StandardMaterial3D.new()
	rock_mat.albedo_color = Color("#8c6d53")
	rock_mat.roughness = 0.92
	_scenic_rock_mat = rock_mat

	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color("#66cc44")
	grass_mat.roughness = 0.78
	_scenic_grass_mat = grass_mat

	_scenic_foliage_mat = StandardMaterial3D.new()
	_scenic_foliage_mat.albedo_color = Color("#4eb832")
	_scenic_foliage_mat.roughness = 0.72

	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color("#6b4423")
	trunk_mat.roughness = 0.9

	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.albedo_color = Color("#ffffff")
	cloud_mat.roughness = 0.96
	cloud_mat.emission_enabled = true
	cloud_mat.emission = Color("#ffeef4")
	cloud_mat.emission_energy_multiplier = 0.16
	_scenic_cloud_mat = cloud_mat

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	# 1. Lush Green Floating Sky Islands spread along long 30-checkpoint (~4.2 km) marathon tracks!
	_scenic_islands.clear()
	for i in range(0 if CLEAN_WORLD else 110):
		var ix := rng.randf_range(-520.0, 520.0)
		var iz := rng.randf_range(-4200.0, 120.0)
		if Vector2(ix, iz).length() < 26.0:
			ix += 34.0 if ix >= 0.0 else -34.0
		var iy := rng.randf_range(-11.5, -5.5)
		var r := rng.randf_range(5.2, 10.5)
		var rock_h := rng.randf_range(8.0, 15.0)

		var island := Node3D.new()
		island.position = Vector3(ix, iy, iz)
		backdrop.add_child(island)
		_scenic_islands.append({"node": island, "pos": Vector2(ix, iz), "radius": r})

		# Tapered rocky underside cone
		var rock := MeshInstance3D.new()
		var rcyl := CylinderMesh.new()
		rcyl.top_radius = r * 0.94
		rcyl.bottom_radius = r * 0.22
		rcyl.height = rock_h
		rcyl.radial_segments = 7
		rock.mesh = rcyl
		rock.material_override = rock_mat
		rock.position = Vector3(0.0, -rock_h * 0.5, 0.0)
		rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		island.add_child(rock)

		# Thick rounded vibrant green grass cap
		var cap := MeshInstance3D.new()
		var ccyl := CylinderMesh.new()
		ccyl.top_radius = r
		ccyl.bottom_radius = r * 0.97
		ccyl.height = 1.8
		ccyl.radial_segments = 9
		cap.mesh = ccyl
		cap.material_override = grass_mat
		cap.position = Vector3(0.0, 0.8, 0.0)
		cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		island.add_child(cap)

		# Pack 3 Blender Stylized Trees (Pine & Oak), Mossy Rocks, and Glowing Mushrooms!
		var tree_count := rng.randi_range(2, 3)
		for t_idx in range(tree_count):
			var ta := rng.randf_range(0.0, TAU)
			var td := rng.randf_range(0.0, r * 0.62)
			var tx := cos(ta) * td
			var tz := sin(ta) * td
			var t_scale := rng.randf_range(0.95, 1.45)
			var prop_name := "stylized_pine" if ((i + t_idx) % 2 == 0) else "stylized_oak"
			var placed := VisualProps.spawn_glb(island, prop_name, Vector3(tx, 1.65, tz), Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * t_scale)
			if placed != null:
				_bind_seasonal_foliage(placed)
			else:
				var trunk := MeshInstance3D.new()
				var tcyl := CylinderMesh.new()
				tcyl.top_radius = 0.28
				tcyl.bottom_radius = 0.42
				tcyl.height = 3.0
				tcyl.radial_segments = 6
				trunk.mesh = tcyl
				trunk.material_override = trunk_mat
				trunk.position = Vector3(tx, 3.2, tz)
				island.add_child(trunk)

		# Mossy rocks & glowing cyan magic mushrooms on each island
		for b_idx in range(2):
			var ba := rng.randf_range(0.0, TAU)
			var bd := rng.randf_range(r * 0.22, r * 0.68)
			VisualProps.spawn_glb(island, "mossy_rock", Vector3(cos(ba) * bd, 1.62, sin(ba) * bd), Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * rng.randf_range(0.85, 1.35))

		var ma := rng.randf_range(0.0, TAU)
		var md := rng.randf_range(r * 0.25, r * 0.65)
		VisualProps.spawn_glb(island, "glow_mushrooms", Vector3(cos(ma) * md, 1.68, sin(ma) * md), Vector3(0.0, rng.randf_range(0.0, 360.0), 0.0), Vector3.ONE * rng.randf_range(1.1, 1.6))

	# 2. Puffy Volumetric-Style Cloud Sea across the long 4.2 km horizon!
	_scenic_clouds_root = Node3D.new()
	_scenic_clouds_root.name = "ScenicClouds"
	backdrop.add_child(_scenic_clouds_root)
	for i in range(155):
		var is_high_cloud := (i >= 115)
		var cx := rng.randf_range(-540.0, 540.0)
		var cz := rng.randf_range(-4300.0, 150.0) if not is_high_cloud else rng.randf_range(-1600.0, -80.0)
		var cy := rng.randf_range(-24.0, -11.0) if not is_high_cloud else rng.randf_range(16.0, 42.0)
		var cluster := Node3D.new()
		cluster.position = Vector3(cx, cy, cz)
		_scenic_clouds_root.add_child(cluster)

		for puff in range(4):
			var p_mi := MeshInstance3D.new()
			var sph := SphereMesh.new()
			var rad := rng.randf_range(4.8, 9.2)
			sph.radius = rad
			sph.height = rad * 1.25
			sph.radial_segments = 12
			sph.rings = 7
			p_mi.mesh = sph
			p_mi.material_override = cloud_mat
			p_mi.position = Vector3(
				rng.randf_range(-7.5, 7.5),
				rng.randf_range(-1.5, 2.2),
				rng.randf_range(-6.0, 6.0)
			)
			p_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cluster.add_child(p_mi)

	# 3. Stylized infinite ocean / lava / desert / space sea below (follows car smoothly!)
	var ocean := MeshInstance3D.new()
	var o_mesh := PlaneMesh.new()
	o_mesh.size = Vector2(3600.0, 3600.0)
	var o_mat := StandardMaterial3D.new()
	o_mat.albedo_color = Color("#167fa8")
	o_mat.roughness = 0.12
	o_mat.metallic = 0.3
	# Olas: mapa de normales con ruido (se repite cada 64 m)
	var wn := NoiseTexture2D.new()
	wn.width = 256
	wn.height = 256
	wn.seamless = true
	wn.as_normal_map = true
	wn.bump_strength = 6.0
	var fnl := FastNoiseLite.new()
	fnl.frequency = 0.03
	fnl.fractal_octaves = 3
	wn.noise = fnl
	o_mat.normal_enabled = true
	o_mat.normal_texture = wn
	o_mat.normal_scale = 0.7
	o_mat.uv1_scale = Vector3(3600.0 / 32.0, 3600.0 / 32.0, 1.0)
	_scenic_ocean_mat = o_mat
	_scenic_ocean_mesh = ocean
	ocean.mesh = o_mesh
	ocean.material_override = o_mat
	ocean.position = Vector3(0.0, -48.0, -240.0)
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop.add_child(ocean)

	# 4. Colorful festival hot-air balloons in the distance
	_scenic_balloons_root = Node3D.new()
	_scenic_balloons_root.name = "ScenicBalloons"
	backdrop.add_child(_scenic_balloons_root)
	var balloon_colors: Array[Color] = [Color("#ff4d2e"), Color("#ffd166"), Color("#00f5d4"), Color("#ec4899"), Color("#a855f7")]
	for i in range(0 if CLEAN_WORLD else 10):
		var ang := (float(i) / 10.0) * TAU + 0.25
		var b_dist := rng.randf_range(68.0, 125.0)
		var b_pos := Vector3(cos(ang) * b_dist, rng.randf_range(8.0, 22.0), sin(ang) * b_dist - 40.0)
		var col: Color = balloon_colors[i % balloon_colors.size()]

		var balloon := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = rng.randf_range(3.2, 4.8)
		sph.height = sph.radius * 2.2
		sph.radial_segments = 12
		sph.rings = 8
		balloon.mesh = sph
		balloon.material_override = VisualProps.make_emissive_mat(col, 0.3, 0.45)
		balloon.position = b_pos
		balloon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_scenic_balloons_root.add_child(balloon)

		var basket := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4, 1.1, 1.4)
		basket.mesh = bm
		basket.material_override = rock_mat
		basket.position = b_pos + Vector3(0.0, -sph.radius * 1.45, 0.0)
		basket.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_scenic_balloons_root.add_child(basket)

	# 5. Cosmic Space Decor (ringed planets, starfield & giant dimensional portals for "espacio" theme!)
	_space_decor_root = Node3D.new()
	_space_decor_root.name = "SpaceDecor"
	_space_decor_root.visible = false
	backdrop.add_child(_space_decor_root)

	var planet_defs := [
		[Vector3(-115.0, 42.0, -160.0), 18.0, Color("#7c3aed"), Color("#38bdf8")],
		[Vector3(135.0, 56.0, -290.0), 24.0, Color("#ec4899"), Color("#facc15")],
		[Vector3(-90.0, 32.0, -420.0), 16.0, Color("#06b6d4"), Color("#a855f7")],
		[Vector3(95.0, 28.0, -70.0), 12.0, Color("#6366f1"), Color("#00f5d4")],
	]
	for pd in planet_defs:
		var p_root := Node3D.new()
		p_root.position = pd[0]
		_space_decor_root.add_child(p_root)
		var p_mi := MeshInstance3D.new()
		var psph := SphereMesh.new()
		psph.radius = pd[1]
		psph.height = float(pd[1]) * 2.0
		psph.radial_segments = 18
		psph.rings = 12
		p_mi.mesh = psph
		p_mi.material_override = VisualProps.make_emissive_mat(pd[2], 0.55, 0.5)
		p_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p_root.add_child(p_mi)

		var ring_mi := MeshInstance3D.new()
		var rtor := TorusMesh.new()
		rtor.inner_radius = float(pd[1]) * 1.32
		rtor.outer_radius = float(pd[1]) * 1.65
		rtor.rings = 28
		rtor.ring_segments = 8
		ring_mi.mesh = rtor
		ring_mi.rotation_degrees = Vector3(26.0, 0.0, 18.0)
		ring_mi.scale = Vector3(1.0, 0.14, 1.0)
		ring_mi.material_override = VisualProps.make_emissive_mat(pd[3], 1.4, 0.25)
		ring_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p_root.add_child(ring_mi)

	# Giant glowing cosmic portals flanking the sky horizon
	var portal_spots := [
		[Vector3(-68.0, 14.0, -90.0), 11.0, Color("#00f5d4"), Vector3(0.0, 25.0, 0.0)],
		[Vector3(74.0, 18.0, -210.0), 13.0, Color("#ec4899"), Vector3(0.0, -30.0, 0.0)],
		[Vector3(-78.0, 20.0, -340.0), 14.0, Color("#a855f7"), Vector3(0.0, 20.0, 0.0)],
	]
	for ps in portal_spots:
		VisualProps.add_stunt_ring(_space_decor_root, ps[0], ps[1], ps[2], ps[3])

	# Glowing distant stars
	var star_mat := VisualProps.make_emissive_mat(Color("#f8fafc"), 2.6, 0.1)
	for s_i in range(90):
		var smi := MeshInstance3D.new()
		var ssph := SphereMesh.new()
		var sr := rng.randf_range(0.55, 1.35)
		ssph.radius = sr
		ssph.height = sr * 2.0
		ssph.radial_segments = 6
		ssph.rings = 4
		smi.mesh = ssph
		smi.material_override = star_mat
		smi.position = Vector3(rng.randf_range(-280.0, 280.0), rng.randf_range(12.0, 120.0), rng.randf_range(-560.0, 140.0))
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_space_decor_root.add_child(smi)


func _bind_seasonal_foliage(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s_idx in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s_idx)
				var mname := orig.resource_name.to_lower() if orig else ""
				if not ("bark" in mname or "trunk" in mname or "wood" in mname):
					mi.set_surface_override_material(s_idx, _scenic_foliage_mat)
	for ch in node.get_children():
		_bind_seasonal_foliage(ch)


func _refresh_scenic_island_clearance() -> void:
	# Keep dynamic fall threshold safely below any downhill track pieces!
	var min_y := track_manager.get_min_track_y() if is_instance_valid(track_manager) else 0.0
	var safe_fall_y := minf(-8.5, min_y - 9.5)
	# Agua base de los 3 modos: un poco más abajo del punto donde se reaparece
	_ocean_y = -48.0 if active_season in ["espacio", "futurista"] else safe_fall_y - 9.0
	if _underwater:
		# Superficie del mar por encima de toda la pista
		var max_y := 0.0
		for wp in track_manager.all_world_waypoints:
			max_y = maxf(max_y, wp.y)
		_ocean_y = max_y + 26.0
	if is_instance_valid(_scenic_ocean_mesh):
		_scenic_ocean_mesh.global_position.y = _ocean_y
	for c in racers:
		if is_instance_valid(c):
			c.fall_y_threshold = safe_fall_y

	# Automatically hides any decorative sky island that overlaps the active track or parking arena!
	for item in _scenic_islands:
		var node: Node3D = item["node"]
		if not is_instance_valid(node):
			continue
		var ipos: Vector2 = item["pos"]
		var min_dist: float = float(item["radius"]) + 13.0
		# Parte 48 (Edu: "cosas divagando en el aire... vuélalos"): sin islas flotantes de adorno
		var blocked := CLEAN_WORLD

		if is_instance_valid(parking_arena):
			# Las pistas flotantes del parqueo llegan hasta ~150 m del centro
			if ipos.length() < 260.0:
				blocked = true
		elif is_instance_valid(collapse_arena):
			# Keep clear of the Final Collapse Island footprint
			if ipos.length() < 38.0:
				blocked = true
		else:
			for wp in track_manager.all_world_waypoints + track_manager.extra_clear_points:
				if ipos.distance_to(Vector2(wp.x, wp.z)) < min_dist:
					blocked = true
					break

		node.visible = not blocked

	# Nubes de adorno: ninguna puede tocar la carretera
	if is_instance_valid(_scenic_clouds_root) and is_instance_valid(track_manager):
		track_manager.hide_children_touching_track(_scenic_clouds_root, 2.0)
	if is_instance_valid(_space_decor_root) and is_instance_valid(track_manager):
		track_manager.hide_children_touching_track(_space_decor_root, 2.0)


var music: MusicDirector = null


func _setup_music() -> void:
	# Música por mundo + ambiente (scripts/music_director.gd); M pausa la música
	music = MusicDirector.new()
	music.name = "MusicDirector"
	music.main_ref = self
	add_child(music)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		if is_instance_valid(music):
			var off := music.toggle_pause()
			if is_instance_valid(hud):
				hud.show_toast("🎵 Música %s (M)" % ("apagada" if off else "encendida"), Color("#38bdf8"))


func _setup_input_map() -> void:
	# 1 jugador: todo el teclado (WASD o flechas) + cualquier mando
	_ensure_action("accelerate", [KEY_W, KEY_UP])
	_ensure_action("brake", [KEY_S, KEY_DOWN])
	_ensure_action("steer_left", [KEY_A, KEY_LEFT])
	_ensure_action("steer_right", [KEY_D, KEY_RIGHT])
	_ensure_action("drift", [KEY_SPACE])
	_ensure_action("hop", [KEY_SHIFT, KEY_F])
	_ensure_action("shift_up", [KEY_E])
	_ensure_action("shift_down", [KEY_Q])

	# Pantalla compartida J1 (WASD + Espacio + Shift/F salto + E/Q cambios)
	_ensure_action("p1_accelerate", [KEY_W])
	_ensure_action("p1_brake", [KEY_S])
	_ensure_action("p1_steer_left", [KEY_A])
	_ensure_action("p1_steer_right", [KEY_D])
	_ensure_action("p1_drift", [KEY_SPACE])
	_ensure_action("p1_hop", [KEY_SHIFT, KEY_F])
	_ensure_action("p1_shift_up", [KEY_E])
	_ensure_action("p1_shift_down", [KEY_Q])

	# Pantalla compartida J2 (Flechas + Enter/Ctrl/Num0 + M/Num1 salto + ./, cambios)
	_ensure_action("p2_accelerate", [KEY_UP])
	_ensure_action("p2_brake", [KEY_DOWN])
	_ensure_action("p2_steer_left", [KEY_LEFT])
	_ensure_action("p2_steer_right", [KEY_RIGHT])
	_ensure_action("p2_drift", [KEY_ENTER, KEY_CTRL, KEY_KP_0])
	_ensure_action("p2_hop", [KEY_M, KEY_KP_1])
	_ensure_action("p2_shift_up", [KEY_PERIOD, KEY_KP_3])
	_ensure_action("p2_shift_down", [KEY_COMMA, KEY_KP_2])

	_ensure_action("restart_round", [KEY_R])
	_ensure_action("pause_menu", [KEY_ESCAPE])
	_ensure_action("cam_left", [KEY_Q])
	_ensure_action("cam_right", [KEY_E])

	# Mandos: RT acelera, LT frena, stick izquierdo/cruceta gira, RB o B derrapa, A salta,
	# Y/X suben/bajan marcha, Select reaparece, Start pausa.
	# Sin prefijo: cualquier mando (-1). p1_: mando 0. p2_: mando 1.
	for entry in [["", -1], ["p1_", 0], ["p2_", 1]]:
		var pre: String = entry[0]
		var dev: int = entry[1]
		_ensure_joy_axis(pre + "accelerate", dev, JOY_AXIS_TRIGGER_RIGHT, 1.0)
		_ensure_joy_axis(pre + "brake", dev, JOY_AXIS_TRIGGER_LEFT, 1.0)
		_ensure_joy_axis(pre + "steer_left", dev, JOY_AXIS_LEFT_X, -1.0)
		_ensure_joy_axis(pre + "steer_right", dev, JOY_AXIS_LEFT_X, 1.0)
		_ensure_joy_buttons(pre + "steer_left", dev, [JOY_BUTTON_DPAD_LEFT])
		_ensure_joy_buttons(pre + "steer_right", dev, [JOY_BUTTON_DPAD_RIGHT])
		_ensure_joy_buttons(pre + "drift", dev, [JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_B])
		_ensure_joy_buttons(pre + "hop", dev, [JOY_BUTTON_A])
		_ensure_joy_buttons(pre + "shift_up", dev, [JOY_BUTTON_Y])
		_ensure_joy_buttons(pre + "shift_down", dev, [JOY_BUTTON_X])
		for act in ["steer_left", "steer_right", "accelerate", "brake"]:
			InputMap.action_set_deadzone(pre + act, 0.18)
	_ensure_joy_buttons("restart_round", -1, [JOY_BUTTON_BACK])
	_ensure_joy_buttons("pause_menu", -1, [JOY_BUTTON_START])


func _ensure_joy_axis(action_name: String, device: int, axis: JoyAxis, dir: float) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadMotion and ev.axis == axis and ev.device == device:
			return
	var jm := InputEventJoypadMotion.new()
	jm.device = device
	jm.axis = axis
	jm.axis_value = dir
	InputMap.action_add_event(action_name, jm)


func _ensure_joy_buttons(action_name: String, device: int, buttons: Array[JoyButton]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for b in buttons:
		var exists := false
		for ev in InputMap.action_get_events(action_name):
			if ev is InputEventJoypadButton and ev.button_index == b and ev.device == device:
				exists = true
		if not exists:
			var jb := InputEventJoypadButton.new()
			jb.device = device
			jb.button_index = b
			InputMap.action_add_event(action_name, jb)


func _ensure_action(action_name: String, keys: Array[Key]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	if InputMap.action_get_events(action_name).is_empty():
		for k in keys:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action_name, ev)
