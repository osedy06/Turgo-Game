class_name WeatherDirector
extends Node

enum WeatherState {
	SUNNY,
	CROSSWIND,
	NEON_STORM,
	COLLAPSE,
}

signal weather_changed(state: WeatherState, label_text: String, accent: Color)
signal thunder_flash

const VALID_THEMES: Array[String] = [
	"hielo", "hierba", "nieve", "forestal", "lava",
	"agua", "cielo", "futurista", "desierto", "espacio",
]

var current_weather: WeatherState = WeatherState.SUNNY
var current_season: String = "cielo" # 10 themed environments!
var season_grip_mult: float = 1.0
var active: bool = false
var _cycle_timer: float = 0.0
var _wind_phase: float = 0.0
var _lightning_timer: float = 0.0
var _collapse_timer: float = 0.0
var _next_collapse_idx: int = 0
var _collapse_triggered: bool = false

var _world_env: WorldEnvironment = null
var _sun_light: DirectionalLight3D = null
var _sky_mat: ProceduralSkyMaterial = null
var _rain_particles: CPUParticles3D = null
var _wind_particles: CPUParticles3D = null
var _season_particles: CPUParticles3D = null
var _season_particle_mat: StandardMaterial3D = null
var _fx_anchor: Node3D = null
var _env_tween: Tween = null
# Post-procesado liviano (modo Compatibilidad): viñeta en pantalla + ajuste de color
var _vignette_layer: CanvasLayer = null
var _vignette_mat: ShaderMaterial = null


func setup(world_env: WorldEnvironment, sun_light: DirectionalLight3D, parent_3d: Node3D) -> void:
	_world_env = world_env
	_sun_light = sun_light
	if _world_env and _world_env.environment and _world_env.environment.sky:
		_sky_mat = _world_env.environment.sky.sky_material as ProceduralSkyMaterial
		if _sky_mat:
			# Disco del sol pequeño: antes el halo de 16° deslumbraba y no se veía la pista
			_sky_mat.sun_angle_max = 5.0
			_sky_mat.sun_curve = 0.2
		_world_env.environment.glow_bloom = 0.02
		_world_env.environment.glow_hdr_threshold = 1.5

	_fx_anchor = Node3D.new()
	_fx_anchor.name = "WeatherFXAnchor"
	_fx_anchor.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF # sigue a la cámara en _process
	parent_3d.add_child(_fx_anchor)

	_setup_rain_fx()
	_setup_wind_fx()
	_setup_season_fx()
	_setup_post_fx()
	set_season("cielo", true)


static func normalize_theme_id(theme_id: String) -> String:
	match theme_id:
		"spring":
			return "hierba"
		"summer":
			return "cielo"
		"autumn":
			return "forestal"
		"winter":
			return "nieve"
		_:
			if theme_id in VALID_THEMES:
				return theme_id
			return "cielo"


func set_season(season_id: String, instant: bool = false) -> void:
	season_id = normalize_theme_id(season_id)
	current_season = season_id
	match season_id:
		"hielo":
			season_grip_mult = 0.80
		"nieve":
			season_grip_mult = 0.88
		"agua":
			season_grip_mult = 0.92
		"desierto":
			season_grip_mult = 0.95
		"hierba", "forestal":
			season_grip_mult = 1.02
		"futurista", "cielo":
			season_grip_mult = 1.05
		"lava":
			season_grip_mult = 1.00
		"espacio":
			season_grip_mult = 0.98
		_:
			season_grip_mult = 1.0

	_update_season_particles()
	if current_weather == WeatherState.SUNNY:
		_apply_lighting_preset(WeatherState.SUNNY, instant)
		weather_changed.emit(WeatherState.SUNNY, get_season_badge_text(), get_season_accent_color())


func get_season_badge_text() -> String:
	match current_season:
		"hielo":
			return "🧊 REINO DE HIELO"
		"hierba":
			return "🌿 PRADERA DE HIERBA"
		"nieve":
			return "❄️ CUMBRE NEVADA"
		"forestal":
			return "🌲 BOSQUE FORESTAL"
		"lava":
			return "🌋 LAVA VOLCÁNICA"
		"agua":
			return "🌊 PISTA DE AGUA"
		"cielo":
			return "☁️ CIELO HOT-WHEELS"
		"futurista":
			return "⚡ CIUDAD FUTURISTA"
		"desierto":
			return "🏜️ CAÑÓN DEL DESIERTO"
		"espacio":
			return "🌌 ESPACIO + PORTALES"
		_:
			return "☁️ CIELO HOT-WHEELS"


func get_season_accent_color() -> Color:
	match current_season:
		"hielo":
			return Color("#38bdf8")
		"hierba":
			return Color("#4ade80")
		"nieve":
			return Color("#bae6fd")
		"forestal":
			return Color("#22c55e")
		"lava":
			return Color("#f97316")
		"agua":
			return Color("#06b6d4")
		"cielo":
			return Color("#facc15")
		"futurista":
			return Color("#00f5d4")
		"desierto":
			return Color("#fb923c")
		"espacio":
			return Color("#c084fc")
		_:
			return Color("#facc15")


func start_dynamic_race_weather() -> void:
	active = true
	_cycle_timer = 13.0
	_wind_phase = 0.0
	_lightning_timer = 4.5
	_collapse_timer = 0.0
	_next_collapse_idx = 0
	_collapse_triggered = false
	set_weather(WeatherState.SUNNY)


func stop_and_reset() -> void:
	active = false
	_collapse_triggered = false
	reset_to_sunny(false)


func reset_to_sunny(instant: bool = false) -> void:
	current_weather = WeatherState.SUNNY
	if is_instance_valid(_rain_particles):
		_rain_particles.emitting = false
	if is_instance_valid(_wind_particles):
		_wind_particles.emitting = false
	_apply_lighting_preset(WeatherState.SUNNY, instant)
	weather_changed.emit(WeatherState.SUNNY, get_season_badge_text(), get_season_accent_color())


func set_weather(new_state: WeatherState) -> void:
	if current_weather == new_state and active:
		return
	current_weather = new_state

	if is_instance_valid(_rain_particles):
		_rain_particles.emitting = (new_state == WeatherState.NEON_STORM)
	if is_instance_valid(_wind_particles):
		_wind_particles.emitting = (new_state == WeatherState.CROSSWIND)

	_apply_lighting_preset(new_state, false)

	match new_state:
		WeatherState.SUNNY:
			weather_changed.emit(new_state, get_season_badge_text(), get_season_accent_color())
		WeatherState.CROSSWIND:
			weather_changed.emit(new_state, "💨 RÁFAGAS DE VIENTO CRUZADO", Color("#38bdf8"))
		WeatherState.NEON_STORM:
			weather_changed.emit(new_state, "⚡ TORMENTA NEÓN NOCTURNA", Color("#a855f7"))
		WeatherState.COLLAPSE:
			weather_changed.emit(new_state, "💥 ¡ALERTA DE COLAPSO ATRÁS!", Color("#ef4444"))


func update_weather(delta: float, follow_pos: Vector3, racers: Array[CarController], track_manager: TrackManager, allow_collapse: bool) -> void:
	if is_instance_valid(_fx_anchor):
		_fx_anchor.global_position = follow_pos + Vector3(0.0, 12.0, 0.0)

	if not active:
		for c in racers:
			if is_instance_valid(c):
				c.weather_wind_force = Vector3.ZERO
				# Sin clima dinámico se mantiene el agarre propio del mundo (hielo resbala, etc.)
				c.weather_grip_mult = season_grip_mult
		return

	# Check if lead racer reached 60% progress on a long track -> activate Collapse finale!
	if allow_collapse and not _collapse_triggered and is_instance_valid(track_manager) and track_manager.get_track_piece_count() >= 14:
		var max_prog := 0.0
		for c in racers:
			if is_instance_valid(c) and not c.has_fallen:
				max_prog = maxf(max_prog, c.track_progress)
		if max_prog >= 0.58:
			_collapse_triggered = true
			_next_collapse_idx = 0
			_collapse_timer = 0.8
			set_weather(WeatherState.COLLAPSE)

	if not _collapse_triggered:
		_cycle_timer -= delta
		if _cycle_timer <= 0.0:
			_cycle_timer = 15.0
			match current_weather:
				WeatherState.SUNNY:
					set_weather(WeatherState.CROSSWIND)
				WeatherState.CROSSWIND:
					set_weather(WeatherState.NEON_STORM)
				_:
					set_weather(WeatherState.SUNNY)

	# Apply active weather + seasonal physics to all racers
	var wind_vec := Vector3.ZERO
	var grip_mult := season_grip_mult

	if current_weather == WeatherState.SUNNY and current_season == "autumn":
		# Gentle autumn breeze sway
		_wind_phase += delta * 0.55
		wind_vec = Vector3(sin(_wind_phase) * 1.4, 0.0, 0.0)
	elif current_weather == WeatherState.CROSSWIND:
		_wind_phase += delta * 0.9
		var gust_dir := 1.0 if sin(_wind_phase) >= 0.0 else -1.0
		var gust_strength := 4.8 * (0.65 + 0.35 * absf(sin(_wind_phase * 2.1)))
		wind_vec = Vector3(gust_dir * gust_strength, 0.0, 0.0)
		if is_instance_valid(_wind_particles):
			_wind_particles.direction = Vector3(gust_dir, -0.08, 0.0)
	elif current_weather == WeatherState.NEON_STORM:
		grip_mult = season_grip_mult * 0.80
		_lightning_timer -= delta
		if _lightning_timer <= 0.0:
			_lightning_timer = randf_range(4.2, 8.5)
			_trigger_lightning_flash()
	elif current_weather == WeatherState.COLLAPSE and is_instance_valid(track_manager):
		_collapse_timer -= delta
		if _collapse_timer <= 0.0:
			_collapse_timer = 1.45
			var lead_piece := 0
			for c in racers:
				if is_instance_valid(c) and not c.has_fallen:
					lead_piece = maxi(lead_piece, c.safe_piece_idx)
			# Keep 4 pieces of safety buffer behind the leader so racers behind get adrenaline without unfair instant death
			var max_collapsible := lead_piece - 4
			if _next_collapse_idx <= max_collapsible:
				track_manager.collapse_piece_at(_next_collapse_idx)
				_next_collapse_idx += 1

	for c in racers:
		if is_instance_valid(c):
			c.weather_wind_force = wind_vec
			c.weather_grip_mult = grip_mult


func _trigger_lightning_flash() -> void:
	if not is_instance_valid(_sun_light):
		return
	thunder_flash.emit()
	var tw := create_tween()
	tw.tween_property(_sun_light, "light_energy", 2.2, 0.06)
	tw.tween_property(_sun_light, "light_energy", 0.30, 0.32)


func _apply_lighting_preset(w: WeatherState, instant: bool) -> void:
	if not is_instance_valid(_world_env) or _world_env.environment == null or not is_instance_valid(_sun_light):
		return
	var env := _world_env.environment
	var target_sun_e := 0.95
	var target_sun_c := Color(1.0, 0.96, 0.92)
	var target_amb_e := 0.34
	var target_top := Color(0.18, 0.54, 0.90)
	var target_hor := Color(0.95, 0.80, 0.82)
	var target_fog := Color(0.88, 0.85, 0.90)
	var target_glow := 0.50
	# Look por mundo: niebla de horizonte, saturación, contraste, exposición y viñeta
	var look: Dictionary = WORLD_LOOK.get(current_season, WORLD_LOOK["cielo"])
	var t_fog_d: float = look["fog"]
	var t_sat: float = look["sat"]
	var t_con: float = look["con"]
	var t_exp: float = look["exp"]
	var t_vig: float = look["vig"]
	var t_vig_c: Color = look["vig_c"]

	# Base themed sky & lighting palette for all 10 environments!
	match current_season:
		"hielo":
			target_sun_e = 0.92
			target_sun_c = Color(0.80, 0.95, 1.0)
			target_amb_e = 0.38
			target_top = Color(0.08, 0.34, 0.68)
			target_hor = Color(0.68, 0.92, 1.0)
			target_fog = Color(0.70, 0.90, 0.98)
			target_glow = 0.62
		"hierba":
			target_sun_e = 1.02
			target_sun_c = Color(1.0, 0.98, 0.88)
			target_amb_e = 0.38
			target_top = Color(0.14, 0.56, 0.94)
			target_hor = Color(0.84, 0.96, 0.84)
			target_fog = Color(0.82, 0.93, 0.86)
			target_glow = 0.48
		"nieve":
			target_sun_e = 0.86
			target_sun_c = Color(0.88, 0.94, 1.0)
			target_amb_e = 0.40
			target_top = Color(0.22, 0.38, 0.62)
			target_hor = Color(0.86, 0.93, 0.98)
			target_fog = Color(0.84, 0.91, 0.97)
			target_glow = 0.55
		"forestal":
			target_sun_e = 0.88
			target_sun_c = Color(0.95, 0.96, 0.80)
			target_amb_e = 0.32
			target_top = Color(0.10, 0.36, 0.38)
			target_hor = Color(0.64, 0.82, 0.64)
			target_fog = Color(0.56, 0.74, 0.60)
			target_glow = 0.52
		"lava":
			target_sun_e = 0.85
			target_sun_c = Color(1.0, 0.56, 0.28)
			target_amb_e = 0.24
			target_top = Color(0.14, 0.03, 0.05)
			target_hor = Color(0.86, 0.24, 0.08)
			target_fog = Color(0.42, 0.12, 0.08)
			target_glow = 0.6
		"agua":
			target_sun_e = 1.04
			target_sun_c = Color(0.92, 0.99, 1.0)
			target_amb_e = 0.40
			target_top = Color(0.02, 0.48, 0.78)
			target_hor = Color(0.52, 0.94, 0.98)
			target_fog = Color(0.55, 0.90, 0.96)
			target_glow = 0.60
		"cielo":
			target_sun_e = 1.02
			target_sun_c = Color(1.0, 0.96, 0.86)
			target_amb_e = 0.38
			target_top = Color(0.08, 0.48, 0.95)
			target_hor = Color(0.96, 0.88, 0.72)
			target_fog = Color(0.86, 0.91, 0.97)
			target_glow = 0.54
		"futurista":
			target_sun_e = 0.42
			target_sun_c = Color(0.60, 0.85, 1.0)
			target_amb_e = 0.20
			target_top = Color(0.04, 0.04, 0.16)
			target_hor = Color(0.24, 0.10, 0.44)
			target_fog = Color(0.10, 0.08, 0.26)
			target_glow = 1.05
		"desierto":
			target_sun_e = 1.0
			target_sun_c = Color(1.0, 0.78, 0.46)
			target_amb_e = 0.40
			target_top = Color(0.28, 0.34, 0.62)
			target_hor = Color(1.0, 0.56, 0.40)
			target_fog = Color(0.98, 0.66, 0.48)
			target_glow = 0.55
		"espacio":
			target_sun_e = 0.46
			target_sun_c = Color(0.82, 0.76, 1.0)
			target_amb_e = 0.18
			target_top = Color(0.01, 0.01, 0.05)
			target_hor = Color(0.14, 0.05, 0.28)
			target_fog = Color(0.05, 0.03, 0.14)
			target_glow = 1.12

	match w:
		WeatherState.CROSSWIND:
			target_sun_e = 0.84
			target_sun_c = Color(0.90, 0.96, 1.0)
			target_amb_e = 0.32
			target_top = Color(0.12, 0.38, 0.68)
			target_hor = Color(0.75, 0.86, 0.94)
			target_fog = Color(0.74, 0.84, 0.92)
			target_glow = 0.55
		WeatherState.NEON_STORM:
			target_sun_e = 0.28
			target_sun_c = Color(0.58, 0.68, 1.0)
			target_amb_e = 0.14
			target_top = Color(0.03, 0.05, 0.14)
			target_hor = Color(0.14, 0.10, 0.28)
			target_fog = Color(0.08, 0.09, 0.20)
			target_glow = 0.95
			t_fog_d *= 1.6
			t_vig += 0.1
		WeatherState.COLLAPSE:
			target_sun_e = 0.92
			target_sun_c = Color(1.0, 0.70, 0.52)
			target_amb_e = 0.28
			target_top = Color(0.28, 0.08, 0.22)
			target_hor = Color(0.95, 0.38, 0.22)
			target_fog = Color(0.55, 0.24, 0.26)
			target_glow = 0.78

	var target_sun_rot := Vector3(-30.0, 140.0, 0.0) if current_season == "desierto" else (Vector3(-28.0, 150.0, 0.0) if current_season == "lava" else Vector3(-42.0, -35.0, 0.0))

	if is_instance_valid(_env_tween):
		_env_tween.kill()

	if _vignette_mat:
		_vignette_mat.set_shader_parameter("tint", t_vig_c)
	env.adjustment_enabled = true
	env.fog_sun_scatter = look["scatter"]
	if instant:
		env.fog_density = t_fog_d
		env.adjustment_saturation = t_sat
		env.adjustment_contrast = t_con
		env.tonemap_exposure = t_exp
		if _vignette_mat:
			_vignette_mat.set_shader_parameter("strength", t_vig)
		_sun_light.light_energy = target_sun_e
		_sun_light.light_color = target_sun_c
		_sun_light.rotation_degrees = target_sun_rot
		env.ambient_light_energy = target_amb_e
		env.fog_light_color = target_fog
		env.glow_intensity = target_glow
		if _sky_mat:
			_sky_mat.sky_top_color = target_top
			_sky_mat.sky_horizon_color = target_hor
			_sky_mat.ground_horizon_color = target_hor
		return

	_env_tween = create_tween().set_parallel(true)
	_env_tween.tween_property(_sun_light, "light_energy", target_sun_e, 1.6)
	_env_tween.tween_property(_sun_light, "light_color", target_sun_c, 1.6)
	_env_tween.tween_property(_sun_light, "rotation_degrees", target_sun_rot, 1.6)
	_env_tween.tween_property(env, "ambient_light_energy", target_amb_e, 1.6)
	_env_tween.tween_property(env, "fog_light_color", target_fog, 1.6)
	_env_tween.tween_property(env, "glow_intensity", target_glow, 1.6)
	_env_tween.tween_property(env, "fog_density", t_fog_d, 1.6)
	_env_tween.tween_property(env, "adjustment_saturation", t_sat, 1.6)
	_env_tween.tween_property(env, "adjustment_contrast", t_con, 1.6)
	_env_tween.tween_property(env, "tonemap_exposure", t_exp, 1.6)
	if _vignette_mat:
		_env_tween.tween_property(_vignette_mat, "shader_parameter/strength", t_vig, 1.6)
	if _sky_mat:
		_env_tween.tween_property(_sky_mat, "sky_top_color", target_top, 1.6)
		_env_tween.tween_property(_sky_mat, "sky_horizon_color", target_hor, 1.6)
		_env_tween.tween_property(_sky_mat, "ground_horizon_color", target_hor, 1.6)


func _setup_rain_fx() -> void:
	_rain_particles = CPUParticles3D.new()
	_rain_particles.name = "NeonRainFX"
	_rain_particles.amount = 90
	_rain_particles.lifetime = 0.85
	_rain_particles.emitting = false
	_rain_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain_particles.emission_box_extents = Vector3(24.0, 2.0, 24.0)
	_rain_particles.direction = Vector3(-0.15, -1.0, 0.0)
	_rain_particles.spread = 4.0
	_rain_particles.initial_velocity_min = 28.0
	_rain_particles.initial_velocity_max = 36.0
	_rain_particles.gravity = Vector3.ZERO
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 1.25, 0.06)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#7dd3fc")
	mat.emission_enabled = true
	mat.emission = Color("#38bdf8")
	mat.emission_energy_multiplier = 1.8
	bm.material = mat
	_rain_particles.mesh = bm
	_rain_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_anchor.add_child(_rain_particles)


func _setup_wind_fx() -> void:
	_wind_particles = CPUParticles3D.new()
	_wind_particles.name = "CrosswindFX"
	_wind_particles.amount = 42
	_wind_particles.lifetime = 0.95
	_wind_particles.emitting = false
	_wind_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_wind_particles.emission_box_extents = Vector3(18.0, 5.0, 22.0)
	_wind_particles.direction = Vector3(1.0, -0.05, 0.0)
	_wind_particles.spread = 6.0
	_wind_particles.initial_velocity_min = 24.0
	_wind_particles.initial_velocity_max = 32.0
	_wind_particles.gravity = Vector3.ZERO
	var bm := BoxMesh.new()
	bm.size = Vector3(2.2, 0.08, 0.08)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.82, 0.95, 1.0, 0.72)
	mat.emission_enabled = true
	mat.emission = Color("#bae6fd")
	mat.emission_energy_multiplier = 1.4
	bm.material = mat
	_wind_particles.mesh = bm
	_wind_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_anchor.add_child(_wind_particles)


const WORLD_LOOK := {
	"cielo":     {"fog": 0.0011, "sat": 1.14, "con": 1.12, "exp": 0.76, "vig": 0.30, "vig_c": Color(0.02, 0.05, 0.14), "scatter": 0.25},
	"hielo":     {"fog": 0.0018, "sat": 1.12, "con": 1.14, "exp": 0.72, "vig": 0.34, "vig_c": Color(0.0, 0.08, 0.18), "scatter": 0.15},
	"hierba":    {"fog": 0.0014, "sat": 1.18, "con": 1.10, "exp": 0.88, "vig": 0.30, "vig_c": Color(0.02, 0.07, 0.03), "scatter": 0.3},
	"nieve":     {"fog": 0.0022, "sat": 1.04, "con": 1.12, "exp": 0.72, "vig": 0.32, "vig_c": Color(0.05, 0.08, 0.16), "scatter": 0.1},
	"forestal":  {"fog": 0.0019, "sat": 1.16, "con": 1.12, "exp": 0.88, "vig": 0.42, "vig_c": Color(0.0, 0.05, 0.02), "scatter": 0.35},
	"lava":      {"fog": 0.0026, "sat": 1.15, "con": 1.12, "exp": 0.82, "vig": 0.50, "vig_c": Color(0.18, 0.02, 0.0), "scatter": 0.6},
	"agua":      {"fog": 0.0016, "sat": 1.15, "con": 1.10, "exp": 0.88, "vig": 0.32, "vig_c": Color(0.0, 0.07, 0.14), "scatter": 0.2},
	"futurista": {"fog": 0.0022, "sat": 1.25, "con": 1.12, "exp": 1.05, "vig": 0.48, "vig_c": Color(0.06, 0.0, 0.14), "scatter": 0.1},
	"desierto":  {"fog": 0.0019, "sat": 1.12, "con": 1.12, "exp": 0.76, "vig": 0.38, "vig_c": Color(0.16, 0.06, 0.0), "scatter": 0.7},
	"espacio":   {"fog": 0.0012, "sat": 1.20, "con": 1.12, "exp": 1.05, "vig": 0.52, "vig_c": Color(0.02, 0.0, 0.08), "scatter": 0.0},
}

const VIGNETTE_SHADER := """
shader_type canvas_item;
uniform float strength = 0.35;
uniform vec4 tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);
void fragment() {
	vec2 uv = UV - vec2(0.5);
	uv.x *= 1.45;
	float d = length(uv);
	float v = smoothstep(0.32, 0.9, d) * strength;
	COLOR = vec4(tint.rgb, v);
}
"""


func _setup_post_fx() -> void:
	# Viñeta de color por mundo: oscurece suave las esquinas (barata, un solo rectángulo)
	_vignette_layer = CanvasLayer.new()
	_vignette_layer.name = "VignetteFX"
	_vignette_layer.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VIGNETTE_SHADER
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = sh
	rect.material = _vignette_mat
	_vignette_layer.add_child(rect)
	add_child(_vignette_layer)
	# Sombras del sol más suaves
	if is_instance_valid(_sun_light):
		_sun_light.shadow_blur = 1.5
		_sun_light.light_angular_distance = 0.6


func set_post_fx_visible(on: bool) -> void:
	if is_instance_valid(_vignette_layer):
		_vignette_layer.visible = on


func _setup_season_fx() -> void:
	_season_particles = CPUParticles3D.new()
	_season_particles.name = "SeasonAmbientFX"
	_season_particles.amount = 65
	_season_particles.lifetime = 3.2
	_season_particles.emitting = true
	_season_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_season_particles.emission_box_extents = Vector3(28.0, 4.0, 28.0)
	_season_particles.direction = Vector3(0.25, -1.0, 0.1)
	_season_particles.spread = 22.0
	_season_particles.initial_velocity_min = 3.5
	_season_particles.initial_velocity_max = 6.5
	_season_particles.gravity = Vector3(0.0, -0.6, 0.0)
	_season_particles.angular_velocity_min = -90.0
	_season_particles.angular_velocity_max = 90.0

	var bm := BoxMesh.new()
	bm.size = Vector3(0.24, 0.06, 0.18)
	_season_particle_mat = StandardMaterial3D.new()
	_season_particle_mat.albedo_color = Color("#f9a8d4")
	_season_particle_mat.emission_enabled = true
	_season_particle_mat.emission = Color("#f472b6")
	_season_particle_mat.emission_energy_multiplier = 0.65
	bm.material = _season_particle_mat
	_season_particles.mesh = bm
	_season_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx_anchor.add_child(_season_particles)


func _update_season_particles() -> void:
	if not is_instance_valid(_season_particles) or _season_particle_mat == null:
		return
	var bm := _season_particles.mesh as BoxMesh
	match current_season:
		"hielo":
			_season_particles.amount = 85
			_season_particles.direction = Vector3(0.18, -0.95, 0.08)
			_season_particles.initial_velocity_min = 4.0
			_season_particles.initial_velocity_max = 7.0
			if bm:
				bm.size = Vector3(0.20, 0.20, 0.20)
			_season_particle_mat.albedo_color = Color("#bae6fd")
			_season_particle_mat.emission = Color("#38bdf8")
			_season_particle_mat.emission_energy_multiplier = 1.6
		"hierba":
			_season_particles.amount = 52
			_season_particles.direction = Vector3(0.35, -0.75, 0.10)
			_season_particles.initial_velocity_min = 2.6
			_season_particles.initial_velocity_max = 4.8
			if bm:
				bm.size = Vector3(0.26, 0.05, 0.16)
			_season_particle_mat.albedo_color = Color("#86efac")
			_season_particle_mat.emission = Color("#4ade80")
			_season_particle_mat.emission_energy_multiplier = 0.85
		"nieve":
			_season_particles.amount = 115
			_season_particles.direction = Vector3(0.10, -1.0, 0.08)
			_season_particles.initial_velocity_min = 4.5
			_season_particles.initial_velocity_max = 7.8
			if bm:
				bm.size = Vector3(0.22, 0.22, 0.22)
			_season_particle_mat.albedo_color = Color("#ffffff")
			_season_particle_mat.emission = Color("#e0f2fe")
			_season_particle_mat.emission_energy_multiplier = 1.35
		"forestal":
			_season_particles.amount = 68
			_season_particles.direction = Vector3(0.45, -0.75, 0.15)
			_season_particles.initial_velocity_min = 3.2
			_season_particles.initial_velocity_max = 6.2
			if bm:
				bm.size = Vector3(0.30, 0.06, 0.20)
			_season_particle_mat.albedo_color = Color("#a3e635")
			_season_particle_mat.emission = Color("#65a30d")
			_season_particle_mat.emission_energy_multiplier = 0.75
		"lava":
			_season_particles.amount = 95
			_season_particles.direction = Vector3(0.15, 1.0, 0.10)
			_season_particles.initial_velocity_min = 4.0
			_season_particles.initial_velocity_max = 8.5
			if bm:
				bm.size = Vector3(0.18, 0.18, 0.18)
			_season_particle_mat.albedo_color = Color("#fed7aa")
			_season_particle_mat.emission = Color("#ff4500")
			_season_particle_mat.emission_energy_multiplier = 2.6
		"agua":
			_season_particles.amount = 80
			_season_particles.direction = Vector3(0.10, 0.35, 0.05)
			_season_particles.initial_velocity_min = 2.0
			_season_particles.initial_velocity_max = 4.5
			if bm:
				bm.size = Vector3(0.18, 0.18, 0.18)
			_season_particle_mat.albedo_color = Color("#a5f3fc")
			_season_particle_mat.emission = Color("#06b6d4")
			_season_particle_mat.emission_energy_multiplier = 1.8
		"cielo":
			_season_particles.amount = 42
			_season_particles.direction = Vector3(0.20, 0.20, 0.0)
			_season_particles.initial_velocity_min = 1.5
			_season_particles.initial_velocity_max = 3.4
			if bm:
				bm.size = Vector3(0.16, 0.16, 0.16)
			_season_particle_mat.albedo_color = Color("#fef08a")
			_season_particle_mat.emission = Color("#facc15")
			_season_particle_mat.emission_energy_multiplier = 1.4
		"futurista":
			_season_particles.amount = 85
			_season_particles.direction = Vector3(0.0, 1.0, 0.0)
			_season_particles.initial_velocity_min = 5.0
			_season_particles.initial_velocity_max = 10.0
			if bm:
				bm.size = Vector3(0.08, 0.85, 0.08)
			_season_particle_mat.albedo_color = Color("#67e8f9")
			_season_particle_mat.emission = Color("#00f5d4")
			_season_particle_mat.emission_energy_multiplier = 2.5
		"desierto":
			_season_particles.amount = 85
			_season_particles.direction = Vector3(0.95, -0.18, 0.15)
			_season_particles.initial_velocity_min = 6.5
			_season_particles.initial_velocity_max = 11.5
			if bm:
				bm.size = Vector3(0.32, 0.08, 0.08)
			_season_particle_mat.albedo_color = Color("#fde68a")
			_season_particle_mat.emission = Color("#f59e0b")
			_season_particle_mat.emission_energy_multiplier = 0.9
		"espacio":
			_season_particles.amount = 110
			_season_particles.direction = Vector3(0.0, 0.05, 0.2)
			_season_particles.initial_velocity_min = 0.8
			_season_particles.initial_velocity_max = 2.4
			if bm:
				bm.size = Vector3(0.20, 0.20, 0.20)
			_season_particle_mat.albedo_color = Color("#f5d0fe")
			_season_particle_mat.emission = Color("#c084fc")
			_season_particle_mat.emission_energy_multiplier = 2.8
