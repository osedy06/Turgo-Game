class_name CarController
extends CharacterBody3D

enum ControlType {
	PLAYER_1,
	PLAYER_2,
	BOT,
	REMOTE,
}

signal finished_track(car: CarController)
signal fell_off(car: CarController)
signal boosted(car: CarController)
signal bumped(car: CarController, strength: float)
signal drift_tier_reached(car: CarController, tier: int)
signal gear_shifted(car: CarController, new_gear: int)
signal lap_completed(car: CarController, laps_done: int)
signal checkpoint_reached(car: CarController, cp_index: int)

@export var control_type: ControlType = ControlType.PLAYER_1
@export var player_name: String = "Jugador 1"
@export var car_color: Color = Color("#ff4d2e")
@export var max_speed: float = 22.5
@export var boost_max_speed: float = 29.5
@export var reverse_max_speed: float = 10.5
@export var acceleration: float = 26.5
@export var brake_decel: float = 46.0
@export var coast_drag: float = 11.5
@export var turn_speed: float = 2.65
@export var drift_turn_speed: float = 3.45
@export var gravity: float = 30.0
@export var fall_y_threshold: float = -8.5

# Per-class physics identity (updated automatically by apply_class_stats)
var drift_charge_rate: float = 1.0
var ice_grip_mult: float = 1.0
var knockback_resist: float = 1.0
var bump_power: float = 1.0
var car_class_name: String = "Deportivo"
var car_class_perk: String = ""

# Dynamic weather modifiers driven by WeatherDirector
var weather_wind_force: Vector3 = Vector3.ZERO
var weather_grip_mult: float = 1.0
var ai_collapse_safe_pos: Vector3 = Vector3.ZERO

var solo_player_all_keys: bool = true
var controls_enabled: bool = false
var current_speed_kmh: float = 0.0
var boost_timer: float = 0.0
var drift_charge: float = 0.0
var is_drifting: bool = false
var is_on_ice: bool = false
var has_fallen: bool = false
var has_finished: bool = false
var safe_piece_idx: int = 0
var last_checkpoint_idx: int = -1
var last_checkpoint_piece_idx: int = 0
var last_checkpoint_transform: Transform3D = Transform3D.IDENTITY
var has_checkpoint: bool = false
var parkour_falls: int = 0
var last_grounded_y: float = 0.0
var rival_cars: Array[CarController] = []

# Vueltas (modo Carreras en circuito)
var lap_race: bool = false
var laps_total: int = 1
var lap: int = 0
var on_runoff: bool = false

# Avance en la pista (lo actualiza main.gd en el tick de física)
var track_wp_idx: int = 0
var track_progress: float = 0.0
var race_position: int = 1

# Sensación de manejo
const STEER_RAMP_UP := 7.5 # qué tan rápido entra la dirección con teclado (por segundo)
const STEER_RETURN := 11.0 # qué tan rápido vuelve al centro
const HIGH_SPEED_STEER_MULT := 0.66 # giro a velocidad máxima respecto a baja velocidad
var drift_dir: float = 0.0 # -1 / +1 fijado al iniciar el derrape

# Caja de cambios (automática por defecto; manual opcional en modo Carreras)
const GEAR_TOPS: Array[float] = [0.26, 0.44, 0.61, 0.79, 1.0] # fracción de la velocidad máxima
const GEAR_PULL: Array[float] = [1.45, 1.2, 1.02, 0.88, 0.76] # empuje relativo de cada marcha
const IDLE_RPM := 900.0
const REDLINE_RPM := 7800.0
var manual_gearbox: bool = false
var accel_scale: float = 1.0 # el modo Carreras baja la aceleración para que importe la técnica
var gear: int = 1
var rpm: float = IDLE_RPM
var throttle_input: float = 0.0
var _shift_timer: float = 0.0

# IA: multiplicador dinámico ("rubber band") que fija main.gd según la distancia al jugador
var ai_rubber: float = 1.0
var _drift_tier: int = 0

# Bot AI state
var ai_mode: String = "race" # "race" or "parking"
var ai_waypoints: Array[Vector3] = []
var ai_lane_scales: PackedFloat32Array = PackedFloat32Array() # por waypoint; vacío = sin límite
var ai_jump_points: Array[Vector3] = [] # rampas de salto de Carrera: llegar a fondo
var race_wind_on: bool = false # Carrera: saltos con viento cruzado (RaceTrackBuilder.wind_zones)
var speed_scale: float = 1.0 # Carrera: más velocidad punta
var track_grip: float = 1.0 # agarre de la pista según el mundo (hielo < 1)
var drift_grip: float = 2.2 # agarre lateral mientras derrapas (más bajo = derrapes más largos)
var _speed_lines: CPUParticles3D = null
var _drift_tight: float = 0.5 # 0 = derrape abierto (suelta la dirección), 1 = cerrado a fondo
var _drift_blend: float = 0.0 # 0 = agarre normal, 1 = derrape pleno (entra y sale suave)
var ai_hop_points: Array[Vector3] = [] # escalones: el bot usa el mini-salto al llegar
var ai_waypoint_idx: int = 0
var ai_parking_arena: ParkingArena = null
var ai_target_spot: ParkingSpot = null
# Modo "Mi puesto": salir hacia adelante del puesto anterior, luego punto de entrada, luego el puesto
var _ai_route: Array = [] # puntos {p, v} hasta el puesto (parqueo de retos)


func reset_parking_route() -> void:
	# Tras caer y reaparecer en el anillo: rehacer la ruta desde aquí.
	if is_instance_valid(ai_parking_arena) and is_instance_valid(ai_target_spot):
		_ai_route = ai_parking_arena.get_bot_route(self, null, ai_target_spot)
		_ai_route_idx = 0

var _ai_route_idx: int = 0
var _ai_park_wait: float = 0.0
var ai_lane_offset: float = 0.0
var ai_skill: float = 1.0
var _ai_stuck_timer: float = 0.0
var _ai_reverse_timer: float = 0.0

var _ice_overlap_count: int = 0
var _knockback_timer: float = 0.0
var _car_bump_cooldown: float = 0.0
var _last_ramp_vy: float = 0.0
var _was_on_ramp: bool = false
var _ramp_latch: float = 0.0
var _steer_input: float = 0.0
var _brake_active: bool = false
var _net_target_pos: Vector3 = Vector3.ZERO
var _net_target_rot_y: float = 0.0
var _net_active: bool = false

# 360-degree Loop & Space Portal state
var _loop_active: bool = false
var _loop_piece: TrackPiece = null
var _loop_angle: float = 0.0
var _loop_radius: float = 8.4
var _loop_z0: float = -6.5
var _loop_shift: float = 8.8
var _loop_lat: float = 0.0
var _loop_speed: float = 0.0
var _loop_cooldown: float = 0.0
var _loop_hard := false
# Volcar en el borde (Edu: "que se caiga de lado"): si el centro del carro queda sin piso
# (o las dos llantas de un lado), el carro se ladea hacia el vacío y se cae.
var _tip_dir := Vector3.ZERO
var _tip_timer := 0.0
var _tip_local := Vector3.ZERO
# Parte 44 (Edu: "medio pone la llanta afuera y ya se cae"): los puntos de prueba van por
# DENTRO de las llantas (no en su centro). Edu: 60 cm era mucho -> vuelca con ~30 cm del carro
# afuera (la llanta completa fuera del borde).
const TIP_PTS: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(-0.58, 0.0, -0.75), Vector3(0.58, 0.0, -0.75), Vector3(-0.58, 0.0, 0.75), Vector3(0.58, 0.0, 0.75)]
var _loop_half_w := 3.7
var _loop_drift_dir := 1.0
var _loop_lat_v := 0.0
# Pared a 90° (Parte 46): se maneja por una pared vertical en U
var _wall_active := false
var _wall_piece: TrackPiece = null
var _wall_phi := 0.0
var _wall_s := 0.0
var _wall_sv := 0.0
var _wall_speed := 0.0
var _wall_r := 12.0
var _wall_w := 6.0
var _wall_side := 1.0
var _wall_cool := 0.0
var _portal_cooldown: float = 0.0
var _bounce_wall_cooldown: float = 0.0
var _hop_cooldown: float = 0.0
var _coyote_timer: float = 0.0
var _respawn_grace_timer: float = 0.0

@onready var _visual_root: Node3D = $VisualRoot
@onready var car_visual: CarVisualBase = $VisualRoot/CarBase
@onready var _sensor: Area3D = $TriggerSensor

var _drift_particles: CPUParticles3D
var _drift_particle_mat: StandardMaterial3D
var _turbo_sparks: CPUParticles3D


func _ready() -> void:
	floor_max_angle = deg_to_rad(46.0)
	floor_snap_length = 0.45
	_setup_drift_particles()
	apply_car_color(car_color)
	if _sensor:
		_sensor.area_entered.connect(_on_trigger_area_entered)
		_sensor.area_exited.connect(_on_trigger_area_exited)


func apply_car_color(col: Color) -> void:
	car_color = col
	if is_instance_valid(car_visual):
		car_visual.body_color = col
		car_visual.accent_neon_color = col


func apply_full_appearance(
	main_col: Color,
	stripe_col: Color,
	neon_col: Color,
	rim_col: Color,
	style: CarVisualBase.BodyStyle,
	w_style: CarVisualBase.WheelStyle = CarVisualBase.WheelStyle.SPORT,
	accessory: CarVisualBase.RoofAccessory = CarVisualBase.RoofAccessory.NONE,
	finish: int = 0,
	livery_id: int = 0,
	parts: int = 0
) -> void:
	car_color = main_col
	apply_class_stats(style)
	if is_instance_valid(car_visual):
		car_visual.apply_palette(main_col, stripe_col, neon_col, rim_col, style, w_style, accessory)
		car_visual.paint_finish = finish
		car_visual.livery = livery_id
		car_visual.tuning_parts = parts


func apply_class_stats(style: CarVisualBase.BodyStyle) -> void:
	match style:
		CarVisualBase.BodyStyle.SPORT:
			car_class_name = "Deportivo Apex GT"
			car_class_perk = "⚡ Derrape Maestro (+38% carga de mini-turbo)"
			max_speed = 23.0
			boost_max_speed = 30.2
			acceleration = 27.2
			turn_speed = 2.76
			drift_turn_speed = 3.68
			drift_charge_rate = 1.38
			ice_grip_mult = 1.0
			knockback_resist = 0.96
			bump_power = 1.0
		CarVisualBase.BodyStyle.MUSCLE_V8:
			car_class_name = "Muscle V8 Street"
			car_class_perk = "🔥 Salida Explosiva + Empuje V8 (+35%)"
			max_speed = 22.6
			boost_max_speed = 29.8
			acceleration = 31.8
			turn_speed = 2.58
			drift_turn_speed = 3.42
			drift_charge_rate = 1.12
			ice_grip_mult = 1.0
			knockback_resist = 1.20
			bump_power = 1.35
		CarVisualBase.BodyStyle.FORMULA:
			car_class_name = "Fórmula Apex GP-X"
			car_class_perk = "🏁 Velocidad Punta Máxima y Giro de precisión"
			max_speed = 24.4
			boost_max_speed = 31.4
			acceleration = 28.6
			turn_speed = 3.05
			drift_turn_speed = 3.62
			drift_charge_rate = 1.02
			ice_grip_mult = 0.72
			knockback_resist = 0.78
			bump_power = 0.80
		CarVisualBase.BodyStyle.OFFROAD:
			car_class_name = "Dakar Baja 4x4"
			car_class_perk = "❄️ Inmune al Hielo y Estable en Saltos"
			max_speed = 21.9
			boost_max_speed = 29.0
			acceleration = 28.0
			turn_speed = 2.66
			drift_turn_speed = 3.46
			drift_charge_rate = 1.06
			ice_grip_mult = 5.5
			knockback_resist = 1.18
			bump_power = 1.14
		CarVisualBase.BodyStyle.MONSTER_3D:
			car_class_name = "Monster 3D Titan"
			car_class_perk = "🛡️ Peso Pesado (+55% resistencia a choques)"
			max_speed = 22.1
			boost_max_speed = 29.3
			acceleration = 26.8
			turn_speed = 2.52
			drift_turn_speed = 3.36
			drift_charge_rate = 1.0
			ice_grip_mult = 2.1
			knockback_resist = 1.55
			bump_power = 1.45


var _engine_audio: EngineAudio = null


func set_engine_audio(enabled: bool) -> void:
	# Solo los carros manejados en esta PC suenan (evita 4 motores sintetizados a la vez).
	if enabled and not is_instance_valid(_engine_audio):
		_engine_audio = EngineAudio.new()
		_engine_audio.name = "EngineAudio"
		_engine_audio.car = self
		_engine_audio.position = Vector3(0.0, 0.6, 0.6)
		add_child(_engine_audio)
	elif not enabled and is_instance_valid(_engine_audio):
		_engine_audio.queue_free()
		_engine_audio = null


func _input_prefix() -> String:
	if control_type == ControlType.PLAYER_2:
		return "p2_"
	return "" if solo_player_all_keys else "p1_"


func gear_top_speed(g: int) -> float:
	var top := (boost_max_speed if boost_timer > 0.0 else max_speed) * speed_scale
	return GEAR_TOPS[clampi(g, 1, GEAR_TOPS.size()) - 1] * top * 1.02


func is_shifting() -> bool:
	return _shift_timer > 0.0


func shift_gear(dir: int) -> void:
	var ng := clampi(gear + dir, 1, GEAR_TOPS.size())
	if ng == gear or _shift_timer > 0.0:
		return
	gear = ng
	# Manual: cambio rápido. Automática: un poco más lenta (la manual bien usada gana tiempo).
	_shift_timer = 0.09 if manual_gearbox else 0.2
	gear_shifted.emit(self, gear)


func _update_transmission(delta: float, fwd_speed: float, throttle: float) -> float:
	# Devuelve el multiplicador de aceleración según marcha, RPM y si se está cambiando.
	if _shift_timer > 0.0:
		_shift_timer = maxf(0.0, _shift_timer - delta)
	var spd := maxf(0.0, fwd_speed)
	var top := gear_top_speed(gear)
	var lower_top := gear_top_speed(gear - 1) if gear > 1 else 0.0
	var band := clampf(spd / maxf(1.0, top), 0.0, 1.05)
	var target_rpm := IDLE_RPM + band * (REDLINE_RPM - IDLE_RPM)
	if absf(fwd_speed) < 0.5 and throttle > 0.05:
		target_rpm = lerpf(IDLE_RPM, 3600.0, throttle) # acelerando parado
	elif fwd_speed < -0.5:
		target_rpm = IDLE_RPM + clampf(-fwd_speed / maxf(1.0, reverse_max_speed), 0.0, 1.0) * 4500.0
	rpm = lerpf(rpm, target_rpm, clampf(delta * 14.0, 0.0, 1.0))

	if not manual_gearbox:
		if band > 0.94 and gear < GEAR_TOPS.size():
			shift_gear(1)
		elif gear > 1 and spd < lower_top * 0.7:
			shift_gear(-1)

	if fwd_speed < 0.0:
		return 1.0
	# Curva de torque: poco empuje con RPM muy bajas, máximo cerca del 75 % y cae al llegar al corte.
	var t := clampf((rpm - IDLE_RPM) / (REDLINE_RPM - IDLE_RPM), 0.0, 1.0)
	var torque := clampf(0.5 + 1.1 * t - 0.75 * t * t, 0.45, 1.0)
	var mult := torque * GEAR_PULL[gear - 1] * 1.08
	if _shift_timer > 0.0:
		mult *= 0.15
	return mult


func is_human() -> bool:
	return control_type == ControlType.PLAYER_1 or control_type == ControlType.PLAYER_2


func _reset_motion_state(t: Transform3D) -> void:
	# Estado común a reiniciar y reaparecer.
	_drift_blend = 0.0
	global_transform = t
	velocity = Vector3.ZERO
	_tip_timer = 0.0
	_tip_dir = Vector3.ZERO
	if is_instance_valid(_visual_root):
		_visual_root.rotation = Vector3.ZERO
	last_grounded_y = t.origin.y
	boost_timer = 0.0
	drift_charge = 0.0
	is_drifting = false
	drift_dir = 0.0
	_drift_tier = 0
	_steer_input = 0.0
	gear = 1
	rpm = IDLE_RPM
	_shift_timer = 0.0
	throttle_input = 0.0
	_ice_overlap_count = 0
	is_on_ice = false
	_knockback_timer = 0.0
	_car_bump_cooldown = 0.0
	_last_ramp_vy = 0.0
	_was_on_ramp = false
	_loop_active = false
	_loop_piece = null
	_loop_angle = 0.0
	_loop_cooldown = 0.0
	_wall_active = false
	_wall_piece = null
	_portal_cooldown = 0.0
	_bounce_wall_cooldown = 0.0
	_hop_cooldown = 0.0
	_coyote_timer = 0.0
	_respawn_grace_timer = 2.6
	weather_wind_force = Vector3.ZERO
	has_fallen = false
	_ai_stuck_timer = 0.0
	_ai_reverse_timer = 0.0
	_net_active = false
	_net_target_pos = t.origin
	_net_target_rot_y = t.basis.get_euler().y
	visible = true
	collision_layer = 2
	if is_instance_valid(car_visual):
		car_visual.reset_tilt()
	# Teletransporte: que la interpolación de física no "arrastre" el carro desde la posición anterior.
	reset_physics_interpolation()


func reset_to_transform(t: Transform3D) -> void:
	_reset_motion_state(t)
	has_finished = false
	safe_piece_idx = 0
	last_checkpoint_idx = -1
	last_checkpoint_piece_idx = 0
	last_checkpoint_transform = t
	has_checkpoint = false
	parkour_falls = 0
	ai_waypoint_idx = 0
	ai_target_spot = null
	_ai_route = []
	_ai_route_idx = 0
	_ai_park_wait = 0.0
	track_wp_idx = 0
	track_progress = 0.0
	race_position = 1
	lap = 0
	on_runoff = false


func respawn_on_track(t: Transform3D, wp_idx: int) -> void:
	_reset_motion_state(t)
	ai_waypoint_idx = wp_idx
	track_wp_idx = maxi(track_wp_idx, wp_idx)


func apply_boost(duration: float = 0.85, impulse: float = 5.5) -> void:
	boost_timer = maxf(boost_timer, duration)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var horiz := Vector3(velocity.x, 0.0, velocity.z)
	horiz += forward * impulse
	if horiz.length() > boost_max_speed:
		horiz = horiz.normalized() * boost_max_speed
	velocity.x = horiz.x
	velocity.z = horiz.z
	boosted.emit(self)


func apply_knockback(push_vec: Vector3) -> void:
	var resist := maxf(0.5, knockback_resist)
	velocity.x += push_vec.x / resist
	velocity.z += push_vec.z / resist
	velocity.y = maxf(velocity.y, push_vec.y / sqrt(resist))
	_knockback_timer = 0.32
	floor_snap_length = 0.0
	bumped.emit(self, push_vec.length())


func try_mini_hop() -> bool:
	# Hydraulic mini-hop ([Shift] / [F]): jump logs, small gaps & add extra reach on stunts!
	if _hop_cooldown > 0.0 or _loop_active or _wall_active or has_fallen or has_finished:
		return false
	if not is_on_floor() and _coyote_timer <= 0.0:
		return false
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	velocity.y = maxf(velocity.y + 8.5, 11.4)
	velocity.x += fwd.x * 2.8
	velocity.z += fwd.z * 2.8
	_hop_cooldown = 1.55
	_coyote_timer = 0.0
	_was_on_ramp = false
	floor_snap_length = 0.0
	_spawn_shockwave_ring()
	boosted.emit(self)
	return true


func _spawn_shockwave_ring() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.65
	tm.outer_radius = 1.0
	tm.rings = 24
	tm.ring_segments = 10
	ring.mesh = tm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.42, 0.0, 0.92)
	mat.emission_enabled = true
	mat.emission = Color("#ff6b00")
	mat.emission_energy_multiplier = 2.8
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(ring)
	ring.global_position = global_position + Vector3(0.0, 0.85, 0.0)
	ring.scale = Vector3(0.4, 0.4, 0.4)

	var tw := ring.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector3(8.5, 1.5, 8.5), 0.42).set_ease(Tween.EASE_OUT)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.42)
	tw.chain().tween_callback(ring.queue_free)


func apply_remote_state(pos: Vector3, rot_y: float, vel: Vector3, steer: float, drifting: bool, boosting: bool) -> void:
	_net_target_pos = pos
	_net_target_rot_y = rot_y
	_net_active = true
	velocity = vel
	_steer_input = steer
	is_drifting = drifting
	boost_timer = 0.25 if boosting else 0.0
	if has_fallen and pos.y > -2.0:
		has_fallen = false
		visible = true
		collision_layer = 2


func _physics_process(delta: float) -> void:
	if control_type == ControlType.REMOTE:
		if _net_active:
			if global_position.distance_to(_net_target_pos) > 8.0:
				global_position = _net_target_pos
			else:
				global_position = global_position.lerp(_net_target_pos, clampf(delta * 16.0, 0.0, 1.0))
			rotation.y = lerp_angle(rotation.y, _net_target_rot_y, clampf(delta * 16.0, 0.0, 1.0))
		var r_fwd := -global_transform.basis.z
		r_fwd.y = 0.0
		r_fwd = r_fwd.normalized()
		var r_right := global_transform.basis.x
		r_right.y = 0.0
		r_right = r_right.normalized()
		var r_horiz := Vector3(velocity.x, 0.0, velocity.z)
		current_speed_kmh = r_horiz.length() * 4.2
		_update_visuals(delta, r_horiz.dot(r_fwd), r_horiz.dot(r_right))
		return

	if has_fallen:
		return

	if _car_bump_cooldown > 0.0:
		_car_bump_cooldown = maxf(0.0, _car_bump_cooldown - delta)
	if _loop_cooldown > 0.0:
		_loop_cooldown = maxf(0.0, _loop_cooldown - delta)
	if _portal_cooldown > 0.0:
		_portal_cooldown = maxf(0.0, _portal_cooldown - delta)
	if _bounce_wall_cooldown > 0.0:
		_bounce_wall_cooldown = maxf(0.0, _bounce_wall_cooldown - delta)
	if _hop_cooldown > 0.0:
		_hop_cooldown = maxf(0.0, _hop_cooldown - delta)
	if _respawn_grace_timer > 0.0:
		_respawn_grace_timer = maxf(0.0, _respawn_grace_timer - delta)

	# Manual Player-Controlled 360° Vertical Loop (NO auto-boost! Hold throttle & keep centered!)
	if _wall_cool > 0.0:
		_wall_cool = maxf(0.0, _wall_cool - delta)
	if _wall_active:
		if not is_instance_valid(_wall_piece):
			_wall_active = false
		else:
			_wall_ride_step(delta)
			return
	if _loop_active:
		if not is_instance_valid(_loop_piece):
			_loop_active = false
		else:
			var loop_steer := 0.0
			var loop_throttle := 0.0
			if controls_enabled:
				match control_type:
					ControlType.PLAYER_1:
						loop_throttle = Input.get_axis("brake", "accelerate") if solo_player_all_keys else Input.get_axis("p1_brake", "p1_accelerate")
						loop_steer = Input.get_axis("steer_right", "steer_left") if solo_player_all_keys else Input.get_axis("p1_steer_right", "p1_steer_left")
					ControlType.PLAYER_2:
						loop_throttle = Input.get_axis("p2_brake", "p2_accelerate")
						loop_steer = Input.get_axis("p2_steer_right", "p2_steer_left")
					ControlType.BOT:
						loop_throttle = 1.0
						loop_steer = clampf(_loop_lat * (1.2 if _loop_hard else 0.5) + (_loop_lat_v * 0.45 if _loop_hard else 0.0), -1.0, 1.0)

			# Player controls lateral line on open-edge loop & throttle against gravity!
			var grav_k := 14.5
			var drive_k := 0.96
			var edge := 3.75
			var stall_v := 6.8
			if _loop_hard:
				# Bucle del parkour, Parte 44 (Edu: "sigue dando la vuelta en automático" y "al
				# ligero contacto con el borde se cae"): lo maneja uno. Sin acelerador el carro
				# pierde velocidad enseguida y se cae arriba; el volante mueve el carro de lado y la
				# inercia lateral con la que entraste se mantiene (hay que corregirla). Solo se cae
				# por el borde cuando el centro del carro ya pasó la orilla (no por rozarla).
				# Parte 46 (Edu: "lo sigue pasando en automático"): el motor casi no empuja dentro
				# del bucle; lo pasa la velocidad con la que llegas (~70 km/h o más y acelerando).
				# Además el carro se va de lado y hay que corregir con el volante.
				grav_k = 24.0
				drive_k = 0.35
				edge = _loop_half_w + 0.12
				stall_v = 8.0
				_loop_lat_v = move_toward(_loop_lat_v, -loop_steer * 3.6, 7.0 * delta)
				# Parte 46b (Edu: "sigue pasándose solo"): el empuje de lado es más fuerte y cambia
				# de sentido a mitad del bucle; sin volante el carro se sale siempre
				var push := _loop_drift_dir * (3.4 * absf(sin(_loop_angle)) + 2.2 * sin(_loop_angle * 2.0 + 0.6))
				# Lento (sin impulso) no se va de lado: solo se devuelve por la rampa
				push *= clampf((absf(_loop_speed) - 4.0) / 8.0, 0.0, 1.0)
				_loop_lat += (_loop_lat_v + push) * delta
			else:
				_loop_lat -= loop_steer * 5.2 * delta
			var grav_tang := -sin(_loop_angle) * grav_k
			var drive_acc := loop_throttle * acceleration * drive_k
			if absf(loop_throttle) < 0.05:
				drive_acc = (-16.0 if _loop_hard else -4.5) * signf(_loop_speed)
				if _loop_speed < 0.5:
					drive_acc = 0.0 # bajando de espaldas: la gravedad lo devuelve sin frenarlo
			_loop_speed = clampf(_loop_speed + (drive_acc + grav_tang) * delta, -8.0, boost_max_speed * 1.08)
			_loop_angle += (_loop_speed / maxf(2.0, _loop_radius)) * delta

			# Fall off if steering past the open edge OR stalling upside-down without enough speed!
			var fell_edge := absf(_loop_lat) > edge
			var stalled_top := (_loop_angle > 1.15 and _loop_angle < 4.95 and _loop_speed < stall_v)
			# Parado en la pared del bucle (sin acelerar): se cae, no se queda pegado
			if _loop_hard and _loop_angle > 1.15 and _loop_angle < TAU - 0.3 and absf(_loop_speed) < 2.0:
				stalled_top = true
			var rolled_back := (_loop_angle < 0.0)
			if fell_edge or stalled_top or rolled_back:
				var cur_f := TrackPiece.eval_loop_360_frame(clampf(_loop_angle, 0.0, TAU), _loop_radius, _loop_z0, _loop_shift)
				var exit_dir: Vector3 = (_loop_piece.global_transform.basis * cur_f["forward"]).normalized()
				_loop_active = false
				_loop_piece = null
				_loop_cooldown = 0.75
				rotation.x = 0.0
				rotation.z = 0.0
				velocity = exit_dir * _loop_speed + Vector3(0.0, -3.5, 0.0)
			elif _loop_angle >= TAU:
				# Exit cleanly upright keeping the player's earned speed (NO fake auto-boost!)
				var exit_local := Vector3(_loop_shift + _loop_lat * 0.75, 0.70, _loop_z0 - 0.8)
				var exit_world := _loop_piece.global_transform * exit_local
				var exit_basis := _loop_piece.global_transform.basis.orthonormalized()
				global_transform = Transform3D(exit_basis, exit_world)
				velocity = (-exit_basis.z) * maxf(_loop_speed, 10.0)
				last_grounded_y = exit_world.y
				_loop_active = false
				_loop_piece = null
				_loop_cooldown = 0.80
				_sync_bot_waypoint_ahead()
			else:
				var frame := TrackPiece.eval_loop_360_frame(_loop_angle, _loop_radius, _loop_z0, _loop_shift)
				var local_pos: Vector3 = frame["pos"] + frame["right"] * _loop_lat + frame["up"] * 0.55
				var local_basis := Basis(frame["right"], frame["up"], -frame["forward"])
				var world_pos := _loop_piece.global_transform * local_pos
				var world_basis := (_loop_piece.global_transform.basis * local_basis).orthonormalized()
				global_transform = Transform3D(world_basis, world_pos)
				velocity = (-world_basis.z) * _loop_speed
				last_grounded_y = maxf(last_grounded_y, world_pos.y - 4.0)
				current_speed_kmh = absf(_loop_speed) * 4.2
				if is_instance_valid(car_visual):
					car_visual.reset_tilt()
					car_visual.set_wheel_visuals(loop_steer * 0.35, -_loop_speed * delta * 2.8)
					car_visual.set_effects(loop_throttle < -0.1, boost_timer > 0.0)
			return

	var throttle := 0.0
	var steer := 0.0
	var drift_held := false

	if controls_enabled and not has_finished:
		match control_type:
			ControlType.PLAYER_1, ControlType.PLAYER_2:
				# Acciones: sin prefijo = 1 jugador (todo teclado + cualquier mando);
				# "p1_"/"p2_" = pantalla compartida (cada uno su lado del teclado y su mando).
				var pre := _input_prefix()
				throttle = Input.get_axis(pre + "brake", pre + "accelerate")
				steer = Input.get_axis(pre + "steer_right", pre + "steer_left")
				drift_held = Input.is_action_pressed(pre + "drift")
				if Input.is_action_just_pressed(pre + "hop"):
					try_mini_hop()
				if manual_gearbox:
					if Input.is_action_just_pressed(pre + "shift_up"):
						shift_gear(1)
					if Input.is_action_just_pressed(pre + "shift_down"):
						shift_gear(-1)
			ControlType.BOT:
				var ai_in := _compute_bot_inputs(delta)
				throttle = ai_in.x
				steer = ai_in.y
				drift_held = ai_in.z > 0.5

	if control_type == ControlType.BOT:
		_steer_input = steer
	else:
		# Rampa de dirección: con teclado el giro entra progresivo y vuelve rápido al centro.
		var steer_rate := STEER_RETURN if (absf(steer) < absf(_steer_input) or signf(steer) != signf(_steer_input)) else STEER_RAMP_UP
		_steer_input = move_toward(_steer_input, steer, steer_rate * delta)
	steer = _steer_input
	_brake_active = throttle < -0.1

	if boost_timer > 0.0:
		boost_timer = maxf(0.0, boost_timer - delta)
	if _knockback_timer > 0.0:
		_knockback_timer = maxf(0.0, _knockback_timer - delta)

	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right := global_transform.basis.x
	right.y = 0.0
	right = right.normalized()

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var fwd_speed := horiz_vel.dot(forward)
	var lat_speed := horiz_vel.dot(right)
	var on_floor := is_on_floor()
	if on_floor:
		last_grounded_y = global_position.y
		_coyote_timer = 0.18
	elif _coyote_timer > 0.0:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)

	# Drift state & 2-tier mini-turbo charge (boosted by class drift_charge_rate)
	# El derrape se inicia girando y se mantiene mientras sostengas el botón; la dirección queda fijada.
	var can_start_drift := drift_held and on_floor and fwd_speed > 8.0 and absf(steer) > 0.22
	var keep_drift := is_drifting and drift_held and fwd_speed > 4.5 and (on_floor or _coyote_timer > 0.0)
	if can_start_drift and not is_drifting:
		drift_dir = signf(steer)
	if keep_drift or (can_start_drift and not is_drifting):
		is_drifting = true
		# Cerrar el derrape (girar hacia el mismo lado) carga más rápido que abrirlo.
		var tight := clampf(steer * drift_dir, -1.0, 1.0)
		var charge_mult := lerpf(0.55, 1.25, (tight + 1.0) * 0.5)
		if on_floor:
			drift_charge = minf(1.8, drift_charge + delta * drift_charge_rate * charge_mult)
		var new_tier := 2 if drift_charge >= 1.2 else (1 if drift_charge >= 0.55 else 0)
		if new_tier > _drift_tier:
			_drift_tier = new_tier
			drift_tier_reached.emit(self, new_tier)
		# Dirección efectiva del derrape: siempre hacia drift_dir, más cerrada o más abierta según el input.
		# Más sutil: el giro del derrape es más abierto y se controla más con la dirección
		steer = drift_dir * clampf(0.55 + 0.45 * tight, 0.15, 1.0)
		_drift_tight = (tight + 1.0) * 0.5
	else:
		if is_drifting and on_floor:
			if drift_charge >= 1.2:
				apply_boost(0.85, 6.2)
			elif drift_charge >= 0.55:
				apply_boost(0.55, 4.2)
		is_drifting = false
		drift_dir = 0.0
		drift_charge = 0.0
		_drift_tier = 0

	# El derrape entra en ~0.35 s y al soltar sigue deslizando ~0.5 s (más largo y suave)
	_drift_blend = move_toward(_drift_blend, 1.0 if is_drifting else 0.0, delta * (2.9 if is_drifting else 2.0))

	# Steering (very limited in mid-air so lining up jumps requires skill)
	var speed_factor := clampf(absf(fwd_speed) / 6.0, 0.0, 1.0)
	if absf(fwd_speed) > 0.45:
		var dir_sign := 1.0 if fwd_speed >= -0.2 else -1.0
		var active_turn := lerpf(turn_speed, drift_turn_speed * 0.9, _drift_blend)
		var air_mult := 1.0 if on_floor else 0.14
		# A alta velocidad el giro se reduce (más estable); en derrape no, porque ahí es donde se cierra la curva.
		var hs_t := clampf((absf(fwd_speed) - 8.0) / maxf(1.0, max_speed - 8.0), 0.0, 1.0)
		var high_speed_mult := lerpf(lerpf(1.0, HIGH_SPEED_STEER_MULT, hs_t * hs_t), 1.0, _drift_blend)
		# Derrape controlado: pasado ~28° de deslizamiento el carro deja de cerrarse (no trompea)
		var slip_mult := 1.0
		if _drift_blend > 0.0 and fwd_speed > 1.0:
			var slip_deg := rad_to_deg(absf(atan2(lat_speed, fwd_speed)))
			slip_mult = lerpf(1.0, clampf(1.0 - (slip_deg - 38.0) / 12.0, 0.12, 1.0), _drift_blend)
		rotate_y(steer * active_turn * speed_factor * dir_sign * air_mult * high_speed_mult * slip_mult * delta)

		forward = -global_transform.basis.z
		forward.y = 0.0
		forward = forward.normalized()
		right = global_transform.basis.x
		right.y = 0.0
		right = right.normalized()
		fwd_speed = horiz_vel.dot(forward)
		lat_speed = horiz_vel.dot(right)

	var skill_cap := ai_skill * ai_rubber if control_type == ControlType.BOT else 1.0
	var active_max := (boost_max_speed if boost_timer > 0.0 else max_speed) * skill_cap * speed_scale
	throttle_input = throttle
	var trans_mult := _update_transmission(delta, fwd_speed, throttle)
	if on_runoff and on_floor:
		# Zona de escape (pasto/arena): el carro pierde velocidad, salirse cuesta tiempo.
		active_max *= 0.5
		if fwd_speed > active_max:
			fwd_speed = move_toward(fwd_speed, active_max, 22.0 * delta)
	if manual_gearbox and fwd_speed > 0.0:
		# Con caja manual, cada marcha tiene su velocidad máxima (corte de inyección).
		active_max = minf(active_max, gear_top_speed(gear))

	if on_floor:
		if throttle > 0.05:
			var accel := acceleration * accel_scale * trans_mult * (1.45 if boost_timer > 0.0 else 1.0)
			if fwd_speed < 0.0:
				accel = brake_decel
			fwd_speed = move_toward(fwd_speed, active_max * throttle, accel * delta)
		elif throttle < -0.05:
			if fwd_speed > 0.5:
				fwd_speed = move_toward(fwd_speed, 0.0, brake_decel * delta)
			else:
				fwd_speed = move_toward(fwd_speed, reverse_max_speed * throttle, acceleration * 0.75 * delta)
		else:
			var drag := coast_drag * (0.35 if is_on_ice else 1.0) * lerpf(0.45, 1.0, clampf(track_grip, 0.0, 1.0))
			fwd_speed = move_toward(fwd_speed, 0.0, drag * delta)

		if boost_timer > 0.0 and fwd_speed < boost_max_speed * speed_scale * 0.92:
			fwd_speed = move_toward(fwd_speed, boost_max_speed * speed_scale, acceleration * 1.15 * delta)

		var grip := 10.5 * weather_grip_mult * track_grip
		if _knockback_timer > 0.0:
			grip = 1.8
		elif is_on_ice:
			grip = clampf(1.25 * ice_grip_mult, 0.9, 9.2)
		elif _drift_blend > 0.0:
			# Cerrar el derrape (girar hacia la curva) agarra más y la trayectoria se cierra (U);
			# abrirlo agarra menos y el carro desliza largo
			var dg := lerpf(drift_grip, 3.6, clampf((_drift_tight - 0.35) / 0.65, 0.0, 1.0))
			grip = lerpf(grip, dg * weather_grip_mult * sqrt(track_grip), _drift_blend)
		var spd_before := Vector2(fwd_speed, lat_speed).length()
		lat_speed = lerpf(lat_speed, 0.0, clampf(grip * delta, 0.0, 1.0))
		if ClimbRouteBuilder.slide_active and not is_on_ice:
			# Parkour: en las curvas inclinadas (peralte / contraperalte) el carro resbala hacia abajo
			var sfn := global_transform.basis.inverse() * get_floor_normal()
			if absf(sfn.x) > 0.2:
				# Lento resbala más; con velocidad el carro se sostiene mejor en la curva
				# Parte 44 (Edu: "queda recto y se resbala"): con velocidad el peralte sostiene el carro
				lat_speed += sfn.x * 20.0 * clampf(1.25 - absf(fwd_speed) / 14.0, 0.08, 1.0) * delta
		if _drift_blend > 0.0 and fwd_speed > 0.0 and _knockback_timer <= 0.0:
			# En derrape la velocidad se conserva: el carro desliza largo en vez de frenarse
			var spd_after := Vector2(fwd_speed, lat_speed).length()
			if spd_after > 0.5:
				# Conserva la mayor parte de la velocidad (menos si el derrape va cerrado)
				var keep_frac := lerpf(0.85, 0.65, _drift_tight) * _drift_blend
				var keep := lerpf(spd_after, spd_before * (1.0 - 0.35 * delta), keep_frac) / spd_after
				fwd_speed *= keep
				lat_speed *= keep

		# Skill-based ramp launch calibrated strictly for real front jump ramps (>=16°), never banked curves or wallrides!
		var fn := get_floor_normal()
		if fn.y < 0.965 and fwd_speed > 5.5:
			var local_fn := global_transform.basis.inverse() * fn
			var slope_fwd := (forward - fn * forward.dot(fn)).normalized()
			if slope_fwd.y > 0.28 and absf(local_fn.x) < 0.24:
				_was_on_ramp = true
				# Rampas curvas (Parte 46): se queda con el tramo más empinado aunque el piso
				# se lea un instante más plano en el quiebre a alta velocidad
				_last_ramp_vy = maxf(_last_ramp_vy if _was_on_ramp else 0.0, slope_fwd.y * fwd_speed * 1.25)
				_ramp_latch = 0.12
			elif _ramp_latch <= 0.0:
				_was_on_ramp = false
				_last_ramp_vy = 0.0
		elif _ramp_latch <= 0.0:
			_was_on_ramp = false
			_last_ramp_vy = 0.0
		# El borde de la rampa puede leerse plano un instante a alta velocidad: el despegue se mantiene
		_ramp_latch = maxf(0.0, _ramp_latch - delta)
	else:
		fwd_speed = move_toward(fwd_speed, 0.0, 1.5 * delta)
		lat_speed = move_toward(lat_speed, 0.0, 1.0 * delta)
		if _was_on_ramp:
			velocity.y = maxf(velocity.y, _last_ramp_vy)
			_was_on_ramp = false
			_last_ramp_vy = 0.0

	var new_horiz := forward * fwd_speed + right * lat_speed
	if weather_wind_force.length_squared() > 0.01 and controls_enabled and _respawn_grace_timer <= 0.0:
		# Never blow a freshly respawned or stationary car off a narrow platform!
		var move_factor := clampf(absf(fwd_speed) / 6.0, 0.0, 1.0) if on_floor else 1.0
		var wind_air_mult := 0.65 if on_floor else 1.15
		new_horiz += (weather_wind_force / maxf(0.8, knockback_resist)) * wind_air_mult * move_factor * delta
	if race_wind_on and not RaceTrackBuilder.wind_zones.is_empty():
		# Viento cruzado de los saltos: en el aire empuja de lado; en el suelo solo un poco
		var zw := RaceTrackBuilder.wind_at(global_position)
		if zw != Vector3.ZERO:
			new_horiz += zw * (1.0 if not on_floor else 0.25) * delta
	velocity.x = new_horiz.x
	velocity.z = new_horiz.z
	_update_speed_lines()

	if not on_floor:
		velocity.y -= gravity * delta
	elif _knockback_timer <= 0.0 and velocity.y < 0.0:
		velocity.y = -0.5

	floor_snap_length = 0.0 if (velocity.y > 0.6 or _was_on_ramp or _knockback_timer > 0.0) else 0.45
	if not ClimbRouteBuilder.lift_zones.is_empty() and not has_fallen:
		var lz := ClimbRouteBuilder.lift_at(global_position)
		if not lz.is_empty():
			_apply_lift(lz, delta)

	_apply_edge_tip(delta, on_floor)
	move_and_slide()
	_detect_floor_surface()
	_handle_car_collisions()
	_check_overlapping_hazards()

	current_speed_kmh = Vector2(velocity.x, velocity.z).length() * 4.2
	_update_visuals(delta, fwd_speed, lat_speed)

	var dynamic_fall_y := minf(fall_y_threshold, last_grounded_y - 10.5) if last_grounded_y <= 2.0 else (last_grounded_y - 10.5)
	if not _loop_active and not _wall_active and global_position.y < dynamic_fall_y and not has_fallen:
		has_fallen = true
		controls_enabled = false
		visible = false
		collision_layer = 0
		fell_off.emit(self)


# Elevador de viento del parkour: sube el carro por la columna de aire, lo endereza hacia
# la salida y arriba lo empuja hacia la plataforma de aterrizaje.
func _apply_lift(lz: Dictionary, delta: float) -> void:
	var c: Vector3 = lz["c"]
	var ex: Vector3 = lz["exit"]
	var hold_y := float(lz["top_y"]) + 2.2
	floor_snap_length = 0.0
	var want_yaw := atan2(-ex.x, -ex.z)
	rotation.y = lerp_angle(rotation.y, want_yaw, clampf(delta * 3.5, 0.0, 1.0))
	if global_position.y < hold_y - 0.5:
		velocity.y = move_toward(velocity.y, ClimbRouteBuilder.LIFT_SPEED, 50.0 * delta)
		var to_c := Vector3(c.x - global_position.x, 0.0, c.z - global_position.z)
		velocity.x = to_c.x * 2.2
		velocity.z = to_c.z * 2.2
	else:
		velocity.y = (hold_y - global_position.y) * 3.0
		var push := 12.0 if absf(angle_difference(rotation.y, want_yaw)) < 0.35 else 0.0
		velocity.x = -sin(rotation.y) * push
		velocity.z = -cos(rotation.y) * push
	last_grounded_y = maxf(last_grounded_y, global_position.y - 2.0)


func _wall_ride_step(delta: float) -> void:
	# Velocidad: solo el acelerador empuja; en la pared hay que ir rápido o te resbalas y caes
	var thr := 0.0
	var st := 0.0
	if controls_enabled:
		match control_type:
			ControlType.PLAYER_1, ControlType.PLAYER_2:
				var pre := _input_prefix()
				thr = Input.get_axis(pre + "brake", pre + "accelerate")
				st = Input.get_axis(pre + "steer_right", pre + "steer_left")
			ControlType.BOT:
				thr = 1.0
	var f := TrackPiece.eval_wall_frame(clampf(_wall_phi, 0.0, PI), _wall_r, _wall_side)
	var b: float = f["bank"]
	var fwd: Vector3 = f["forward"]
	var up_n: Vector3 = f["up"]
	var across: Vector3 = f["across"]
	var right_v := fwd.cross(up_n).normalized()
	var acr_sign := signf(across.dot(right_v))
	if control_type == ControlType.BOT:
		st = clampf((_wall_s * 0.9 + _wall_sv * 0.35) * acr_sign, -1.0, 1.0)
	var acc := thr * acceleration * 0.75
	if absf(thr) < 0.05:
		acc = -7.0
	_wall_speed = clampf(_wall_speed + acc * delta, 0.0, boost_max_speed * 1.05)
	# Volante: sube/baja por la pared. Gravedad: si vas lento te resbalas hacia abajo
	var target_sv := -st * 3.6 * acr_sign
	_wall_sv = move_toward(_wall_sv, target_sv, 8.0 * delta)
	# Parte 46b (Edu: "se hace solo"): la pared siempre te jala hacia abajo; sin volante
	# te sales por la orilla de abajo antes de terminar la media vuelta
	var need := 16.0
	var slide := sin(b) * (2.6 + maxf(0.0, need - _wall_speed) * 0.6)
	_wall_s += (_wall_sv - slide) * delta
	_wall_phi += (_wall_speed / maxf(4.0, _wall_r)) * delta
	var half := _wall_w * 0.5
	var off_edge := absf(_wall_s) > half + 0.12
	var too_slow := b > deg_to_rad(40.0) and _wall_speed < 7.0
	if off_edge or too_slow:
		var w_fwd: Vector3 = (_wall_piece.global_transform.basis * fwd).normalized()
		var w_up: Vector3 = (_wall_piece.global_transform.basis * up_n).normalized()
		_wall_active = false
		_wall_piece = null
		_wall_cool = 0.8
		rotation.x = 0.0
		rotation.z = 0.0
		velocity = w_fwd * _wall_speed + w_up * 2.0 + Vector3(0.0, -2.0, 0.0)
		return
	if _wall_phi >= PI:
		var ex: Dictionary = TrackPiece.eval_wall_frame(PI, _wall_r, _wall_side)
		# Sale 2,5 m ya dentro de la recta de salida (en la orilla misma el volcado leía vacío)
		var exit_local: Vector3 = ex["pos"] + (ex["across"] as Vector3) * _wall_s + (ex["forward"] as Vector3) * 2.5 + Vector3(0.0, 0.5, 0.0)
		var exit_basis := (_wall_piece.global_transform.basis * Basis(Vector3.UP, PI)).orthonormalized()
		global_transform = Transform3D(exit_basis, _wall_piece.global_transform * exit_local)
		velocity = (-exit_basis.z) * maxf(_wall_speed, 8.0)
		last_grounded_y = global_position.y
		_wall_active = false
		_wall_piece = null
		# Corto: en las 3 paredes seguidas la siguiente llega en medio segundo
		_wall_cool = 0.2
		_sync_bot_waypoint_ahead()
		return
	var lp: Vector3 = (f["pos"] as Vector3) + across * _wall_s + up_n * 0.55
	var lb := Basis(right_v, up_n, -fwd)
	var wb := (_wall_piece.global_transform.basis * lb).orthonormalized()
	global_transform = Transform3D(wb, _wall_piece.global_transform * lp)
	velocity = (-wb.z) * _wall_speed
	last_grounded_y = maxf(last_grounded_y, global_position.y - 4.0)
	current_speed_kmh = _wall_speed * 4.2
	if is_instance_valid(car_visual):
		car_visual.reset_tilt()
		car_visual.ground_roll = 0.0
		car_visual.set_wheel_visuals(st * 0.35, -_wall_speed * delta * 2.8)
		car_visual.set_effects(thr < -0.1, boost_timer > 0.0)


func _apply_edge_tip(delta: float, on_floor: bool) -> void:
	_tip_timer = maxf(0.0, _tip_timer - delta)
	if on_floor and not _loop_active and not _wall_active and not has_fallen:
		var space := get_world_3d().direct_space_state
		var hit: Array[bool] = []
		for lp in TIP_PTS:
			var from := global_transform * (lp + Vector3(0.0, 0.6, 0.0))
			var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0.0, -1.35, 0.0), 1)
			q.exclude = [get_rid()]
			hit.append(not space.intersect_ray(q).is_empty())
		var left_out := not hit[1] and not hit[3]
		var right_out := not hit[2] and not hit[4]
		var front_out := not hit[1] and not hit[2]
		var back_out := not hit[3] and not hit[4]
		if not hit[0] or left_out or right_out or ((front_out or back_out) and absf(velocity.dot(-global_transform.basis.z)) < 6.0):
			var d := Vector3.ZERO
			for k in range(1, 5):
				if not hit[k]:
					d += global_transform.basis * TIP_PTS[k]
			d.y = 0.0
			if d.length() > 0.01:
				_tip_dir = d.normalized()
				_tip_local = global_transform.basis.inverse() * _tip_dir
				_tip_timer = 0.6
				# Sin piso bajo el centro se va de una; con solo un lado afuera, se ladea y resbala
				# (velocidad mínima hacia el vacío: el freno/arrastre no puede dejarlo colgado)
				var min_v := 3.0 if not hit[0] else 1.6
				var along := velocity.dot(_tip_dir)
				if along < min_v:
					velocity += _tip_dir * (min_v - along)
				velocity.y = minf(velocity.y, -1.5)
				floor_snap_length = 0.0
	# Inclinación visual hacia el vacío (rueda sobre el borde y sigue girando al caer)
	if not is_instance_valid(_visual_root):
		return
	var target := Vector3.ZERO
	if _tip_timer > 0.0 or (not on_floor and _tip_dir != Vector3.ZERO and velocity.y < -1.0):
		var dl := _tip_local
		var amt := 0.55 if on_floor else 1.3
		target = Vector3(dl.z * amt * 0.6, 0.0, -dl.x * amt * 1.15)
	elif on_floor:
		_tip_dir = Vector3.ZERO
	var k := clampf(delta * (6.0 if target != Vector3.ZERO else 10.0), 0.0, 1.0)
	_visual_root.rotation.x = lerpf(_visual_root.rotation.x, target.x, k)
	_visual_root.rotation.z = lerpf(_visual_root.rotation.z, target.z, k)


func _detect_floor_surface() -> void:
	on_runoff = false
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col.get_normal().y > 0.6:
			var other := col.get_collider()
			if other is Node and (other as Node).get_meta("surface", "") == "runoff":
				on_runoff = true
				return


func _handle_car_collisions() -> void:
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		var other := col.get_collider()
		if other is PhysicsBody3D and other.has_meta("hazard_mover") and _knockback_timer <= 0.05:
			var hmover: HazardMover = other.get_meta("hazard_mover")
			if is_instance_valid(hmover):
				apply_knockback(hmover.get_push_vector(global_position, other.global_position))
		elif other is CarController and other != self and _car_bump_cooldown <= 0.0:
			var other_car := other as CarController
			var push_dir := other_car.global_position - global_position
			push_dir.y = 0.0
			if push_dir.length_squared() < 0.01:
				push_dir = Vector3.RIGHT
			push_dir = push_dir.normalized()

			var rel_speed := (velocity - other_car.velocity).length()
			var impulse := clampf(6.5 + rel_speed * 0.42, 6.5, 16.5) * bump_power
			other_car.apply_knockback(push_dir * impulse + Vector3(0.0, 1.6, 0.0))
			apply_knockback(-push_dir * (impulse * 0.42) + Vector3(0.0, 1.0, 0.0))
			_car_bump_cooldown = 0.22
			other_car._car_bump_cooldown = 0.22
			break


func _check_overlapping_hazards() -> void:
	if not is_instance_valid(_sensor):
		return
	for area in _sensor.get_overlapping_areas():
		if not area.has_meta("trigger_type"):
			continue
		var t_type: String = area.get_meta("trigger_type")
		if t_type == "hazard_push" and _knockback_timer <= 0.0 and area.has_meta("hazard_mover"):
			var mover: HazardMover = area.get_meta("hazard_mover")
			if is_instance_valid(mover):
				apply_knockback(mover.get_push_vector(global_position, area.global_position))
				break
		elif t_type == "finish":
			_on_finish_line()


func _on_finish_line() -> void:
	if has_finished or has_fallen:
		return
	if not lap_race:
		has_finished = true
		finished_track.emit(self)
		return
	# Circuito: solo cuenta la vuelta si de verdad recorriste casi toda la pista.
	if track_progress < 0.75:
		return
	lap += 1
	if lap >= laps_total:
		has_finished = true
		finished_track.emit(self)
		return
	track_wp_idx = 0
	track_progress = 0.0
	safe_piece_idx = 0
	ai_waypoint_idx = 0
	_sync_bot_waypoint_ahead()
	lap_completed.emit(self, lap)


func _compute_bot_inputs(delta: float) -> Vector3:
	# Returns Vector3(throttle, steer, drift_flag)
	var speed := Vector2(velocity.x, velocity.z).length()

	if _ai_reverse_timer > 0.0:
		_ai_reverse_timer -= delta
		return Vector3(-0.75, 0.8 if ai_lane_offset >= 0.0 else -0.8, 0.0)

	var target_pos := global_position + (-global_transform.basis.z * 8.0)
	var want_stop := false

	if ai_mode == "race":
		if ai_waypoints.is_empty():
			return Vector3(0.8, 0.0, 0.0)

		while ai_waypoint_idx < ai_waypoints.size() - 1:
			var wp := ai_waypoints[ai_waypoint_idx]
			if Vector2(wp.x - global_position.x, wp.z - global_position.z).length() < 6.0:
				ai_waypoint_idx += 1
			else:
				break

		_ai_try_hops(speed)
		var look_idx := mini(ai_waypoint_idx + 1, ai_waypoints.size() - 1)
		target_pos = ai_waypoints[ai_waypoint_idx].lerp(ai_waypoints[look_idx], 0.45)
		# Small lane offset except near narrow/jump sections
		var seg_dir := (ai_waypoints[look_idx] - ai_waypoints[ai_waypoint_idx])
		seg_dir.y = 0.0
		if seg_dir.length_squared() > 0.1:
			var seg_right := seg_dir.normalized().cross(Vector3.UP)
			var lane_scale := 1.0
			if ai_waypoint_idx < ai_lane_scales.size():
				lane_scale = minf(ai_lane_scales[ai_waypoint_idx], ai_lane_scales[look_idx] if look_idx < ai_lane_scales.size() else 1.0)
			target_pos += seg_right * (ai_lane_offset * 0.75 * lane_scale)
		# Viento cruzado: apuntar contra el viento antes del salto (lo que se espera que empuje)
		if race_wind_on:
			for z in RaceTrackBuilder.wind_zones:
				var za: Vector3 = z["a"]
				var zb: Vector3 = z["b"]
				var to_a := Vector2(za.x - global_position.x, za.z - global_position.z)
				var gap_l := Vector2(zb.x - za.x, zb.z - za.z).length()
				if to_a.length() < 55.0 and absf(za.y - global_position.y) < 8.0 or (Vector2(zb.x - global_position.x, zb.z - global_position.z).length() < gap_l + 2.0 and absf(za.y - global_position.y) < 8.0):
					var tair := (gap_l + 6.0) / maxf(10.0, speed)
					var drift_m := 0.5 * float(z["f"]) * RaceTrackBuilder.wind_gust(z) * tair * tair
					target_pos -= (z["dir"] as Vector3) * clampf(drift_m, 0.0, 2.4)
					break

	elif ai_mode == "parking" and is_instance_valid(ai_parking_arena) and ai_parking_arena.own_spots:
		var nxt := ai_parking_arena.get_next_spot_for(self)
		if nxt != ai_target_spot:
			if is_instance_valid(ai_target_spot):
				# Pausa "humana" entre maniobras: más larga cuanto menos hábil es el bot
				_ai_park_wait = clampf((1.05 - ai_skill) * 45.0, 1.5, 11.0)
			_ai_route = ai_parking_arena.get_bot_route(self, ai_target_spot, nxt)
			_ai_route_idx = 0
			ai_target_spot = nxt
		if _ai_park_wait > 0.0:
			_ai_park_wait -= delta
		if nxt == null or _ai_park_wait > 0.0:
			want_stop = true
			target_pos = global_position
		elif _ai_route_idx < _ai_route.size():
			var rp: Vector3 = _ai_route[_ai_route_idx]["p"]
			target_pos = rp
			var hd := Vector2(rp.x - global_position.x, rp.z - global_position.z).length()
			if rp.y - global_position.y > 2.2 and hd < 7.0 and is_on_floor():
				# Se cayó (salto fallido): volver a empezar la entrada a este sitio
				_ai_route = ai_parking_arena.get_bot_route(self, null, nxt)
				_ai_route_idx = 0
			elif hd < 3.2:
				_ai_route_idx += 1
		else:
			target_pos = nxt.global_position - nxt.global_transform.basis.z * 0.6
			if nxt.is_well_parked(self):
				want_stop = true
		_ai_try_hops(speed)

	elif ai_mode == "parking":
		if is_instance_valid(ai_parking_arena):
			if not is_instance_valid(ai_target_spot) or ai_target_spot.claimed:
				ai_target_spot = _pick_bot_parking_spot()

			if is_instance_valid(ai_target_spot):
				var spot_pos := ai_target_spot.global_position
				var dist_to_spot := Vector2(spot_pos.x - global_position.x, spot_pos.z - global_position.z).length()
				if dist_to_spot < 2.1:
					want_stop = true
					target_pos = spot_pos
				else:
					# Navigate via central hub if switching between outer wings
					var my_wing := _wing_id(global_position)
					var tgt_wing := _wing_id(spot_pos)
					if my_wing != tgt_wing and my_wing != 0 and tgt_wing != 0:
						# If coming back from North VIP island, take the West return bridge (x = -10)
						if my_wing == 1:
							target_pos = Vector3(-10.0, 0.0, -24.0) if global_position.z < -25.0 else Vector3(-10.0, 0.0, -14.0)
						# If coming back from South VIP island, take the East return bridge (x = 10.2)
						elif my_wing == 2:
							target_pos = Vector3(10.2, 0.0, 26.0) if global_position.z > 27.0 else Vector3(10.2, 0.0, 14.0)
						else:
							target_pos = Vector3(0.0, 0.0, 0.0)
					elif my_wing == 0 and tgt_wing == 1 and global_position.z > -16.0:
						# Line up straight with the North ramp at X = 0
						target_pos = Vector3(0.0, 0.0, -26.0) if absf(global_position.x) < 3.0 else Vector3(0.0, 0.0, -14.0)
					elif my_wing == 0 and tgt_wing == 2 and global_position.z < 16.0:
						# Line up with South twin bridge / jump
						target_pos = Vector3(3.8, 0.0, 26.0) if global_position.x >= 0.0 else Vector3(-3.8, 0.0, 26.0)
					else:
						target_pos = spot_pos

	elif ai_mode == "collapse":
		target_pos = ai_collapse_safe_pos
		var dist_safe := Vector2(target_pos.x - global_position.x, target_pos.z - global_position.z).length()
		if dist_safe < 5.5:
			var closest_rival: CarController = null
			var best_d := 11.0
			for r in rival_cars:
				if is_instance_valid(r) and r != self and not r.has_fallen:
					var rd := global_position.distance_to(r.global_position)
					if rd < best_d and r.global_position.distance_to(ai_collapse_safe_pos) < 12.5:
						best_d = rd
						closest_rival = r
			if closest_rival != null:
				target_pos = closest_rival.global_position
			elif dist_safe < 2.4:
				want_stop = true

	# Stuck recovery if bot hits a pillar
	if not want_stop and speed < 1.5 and is_on_floor():
		_ai_stuck_timer += delta
		if _ai_stuck_timer > 1.1:
			_ai_stuck_timer = 0.0
			_ai_reverse_timer = 0.55
			return Vector3(-0.8, 0.7, 0.0)
	else:
		_ai_stuck_timer = 0.0

	if want_stop:
		var brake_t := -1.0 if speed > 1.8 else 0.0
		return Vector3(brake_t, 0.0, 0.0)

	var to_target := target_pos - global_position
	to_target.y = 0.0
	if to_target.length_squared() < 0.05:
		return Vector3(0.0, 0.0, 0.0)

	var desired_dir := to_target.normalized()
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var rgt := global_transform.basis.x
	rgt.y = 0.0
	rgt = rgt.normalized()

	var cross_side := desired_dir.dot(rgt)
	var dot_fwd := desired_dir.dot(fwd)
	var steer_val := clampf(-cross_side * 2.4, -1.0, 1.0)
	if dot_fwd < -0.2:
		steer_val = 1.0 if cross_side < 0.0 else -1.0

	var throttle_val := 1.0
	var drift_flag := 0.0
	if ai_mode == "parking" and is_instance_valid(ai_parking_arena) and ai_parking_arena.own_spots and is_instance_valid(ai_target_spot):
		# Velocidad deseada: la del punto de ruta actual; al final, despacio hacia el puesto
		var want_v := 14.0
		if _ai_route_idx < _ai_route.size():
			want_v = float(_ai_route[_ai_route_idx]["v"])
		else:
			var d_tgt := Vector2(target_pos.x - global_position.x, target_pos.z - global_position.z).length()
			want_v = clampf(d_tgt * 0.9, 1.6, 7.0)
		throttle_val = 1.0 if speed < want_v else (-0.7 if speed > want_v + 2.0 else 0.0)
		if dot_fwd < 0.3 and speed > 6.0:
			throttle_val = -0.5
	elif ai_mode == "parking" and is_instance_valid(ai_target_spot):
		var d_spot := Vector2(ai_target_spot.global_position.x - global_position.x, ai_target_spot.global_position.z - global_position.z).length()
		if d_spot < 8.0:
			throttle_val = 0.35 if speed > 7.5 else 0.7
	elif dot_fwd < 0.45 and speed > 13.0:
		throttle_val = 0.55
		drift_flag = 1.0
	var near_jump := false
	for jp in ai_jump_points:
		var dj := jp - global_position
		if dj.length() < 70.0 and dj.dot(-global_transform.basis.z) > -6.0:
			near_jump = true
			break
	if near_jump:
		throttle_val = 1.0
		drift_flag = 0.0
	elif ai_mode == "race":
		# Frenar antes de las curvas cerradas (horquillas, esquinas de la torre)
		var lim := _ai_corner_speed_limit()
		if speed > lim + 1.0:
			throttle_val = -0.7
		elif speed > lim - 0.5:
			throttle_val = minf(throttle_val, 0.15)

	return Vector3(throttle_val, steer_val, drift_flag)


func _ai_corner_speed_limit() -> float:
	# Velocidad máxima según lo cerradas que vienen las curvas en los próximos ~40 m.
	var lim := 99.0
	var n := ai_waypoints.size()
	var dist := 0.0
	var prev := global_position
	var grip := (10.5 + 3.0 * ai_skill) * track_grip
	for j in range(ai_waypoint_idx, mini(ai_waypoint_idx + 10, n - 2)):
		var a := ai_waypoints[j]
		var b := ai_waypoints[j + 1]
		var c := ai_waypoints[j + 2]
		dist += Vector2(a.x - prev.x, a.z - prev.z).length()
		prev = a
		var d1 := Vector2(b.x - a.x, b.z - a.z)
		var d2 := Vector2(c.x - b.x, c.z - b.z)
		if d1.length() < 0.5 or d2.length() < 0.5:
			continue
		var ang := absf(d1.angle_to(d2))
		if ang < 0.02:
			continue
		var r := ((d1.length() + d2.length()) * 0.5) / ang
		var v_c := sqrt(grip * r) * 0.7
		lim = minf(lim, sqrt(v_c * v_c + 2.0 * 10.0 * dist))
	return lim


func _ai_try_hops(speed: float) -> void:
	# Escalones: saltar (mini-salto) justo antes del borde
	if ai_hop_points.is_empty() or _hop_cooldown > 0.0 or not is_on_floor() or speed < 6.0:
		return
	var fwd_h := -global_transform.basis.z
	fwd_h.y = 0.0
	fwd_h = fwd_h.normalized()
	for hp in ai_hop_points:
		var to_h := hp - global_position
		if absf(to_h.y) > 3.0:
			continue
		to_h.y = 0.0
		var dist_h := to_h.length()
		if dist_h < 6.2 and dist_h > 2.4 and to_h.normalized().dot(fwd_h) > 0.8:
			try_mini_hop()
			return


func _wing_id(p: Vector3) -> int:
	if p.z < -17.5:
		return 1 # North VIP
	if p.z > 17.5:
		return 2 # South VIP
	if p.x > 17.5:
		return 3 # East Sweeper
	if p.x < -17.5:
		return 4 # West Ice
	return 0 # Center Hub


func _pick_bot_parking_spot() -> ParkingSpot:
	if not is_instance_valid(ai_parking_arena):
		return null
	var candidates: Array[ParkingSpot] = []
	for s in ai_parking_arena.spots:
		if is_instance_valid(s) and not s.claimed:
			candidates.append(s)
	if candidates.is_empty():
		return null
	# Score spots by distance + slight random preference so bots spread across the arena
	var best: ParkingSpot = candidates[0]
	var best_score := INF
	for s in candidates:
		var d := global_position.distance_to(s.global_position) + randf_range(-10.0, 14.0)
		if d < best_score:
			best_score = d
			best = s
	return best


func _update_visuals(delta: float, fwd_speed: float, lat_speed: float) -> void:
	if not is_instance_valid(car_visual):
		return

	var target_roll := clampf(-_steer_input * 0.14 - lat_speed * 0.012, -0.26, 0.26)
	var target_pitch := 0.0
	var g_roll := 0.0
	if is_on_floor():
		var fn := get_floor_normal()
		var local_n := global_transform.basis.inverse() * fn
		target_pitch = clampf(atan2(local_n.z, local_n.y), -0.42, 0.42)
		# Peralte: el carro entero se inclina con el piso (antes quedaba recto y "flotando")
		g_roll = clampf(-atan2(local_n.x, local_n.y), -0.65, 0.65)
		if boost_timer > 0.0:
			target_pitch += 0.06
		elif _brake_active and fwd_speed > 2.0:
			target_pitch -= 0.07
	else:
		target_pitch = clampf(velocity.y * 0.035, -0.45, 0.45)

	var drift_yaw := drift_dir * 0.22 if is_drifting else 0.0
	if not is_on_floor() and absf(velocity.y) < 2.0:
		g_roll = car_visual.ground_roll # un salto corto entre muestras no lo endereza
	car_visual.ground_roll = lerpf(car_visual.ground_roll, g_roll, clampf(delta * 8.0, 0.0, 1.0))
	car_visual.set_body_tilt(target_pitch, drift_yaw, target_roll, delta)
	car_visual.set_wheel_visuals(_steer_input * 0.42, -fwd_speed * delta * 3.6)

	var show_flames := boost_timer > 0.0 or (is_drifting and drift_charge >= 0.55)
	car_visual.set_effects(_brake_active, show_flames)

	if is_instance_valid(_drift_particles):
		var emit_drift := (is_drifting or boost_timer > 0.0) and is_on_floor() and absf(fwd_speed) > 6.0
		_drift_particles.emitting = emit_drift
		if emit_drift and _drift_particle_mat:
			var pcol := Color("#f1f5f9")
			if boost_timer > 0.0 or drift_charge >= 1.2:
				pcol = Color("#00f5d4")
			elif drift_charge >= 0.55:
				pcol = Color("#ff8800")
			_drift_particle_mat.albedo_color = pcol
			_drift_particle_mat.emission = pcol

	if is_instance_valid(_turbo_sparks):
		_turbo_sparks.emitting = (boost_timer > 0.0 or (is_drifting and drift_charge >= 0.55) or _hop_cooldown > 1.15)


func _on_trigger_area_entered(area: Area3D) -> void:
	if not area.has_meta("trigger_type"):
		return
	var t_type: String = area.get_meta("trigger_type")
	match t_type:
		"boost":
			apply_boost(0.85, 5.2)
		"ice":
			_ice_overlap_count += 1
			is_on_ice = _ice_overlap_count > 0
		"finish":
			_on_finish_line()
		"wall_ride":
			if not _wall_active and _wall_cool <= 0.0 and area.has_meta("wall_piece"):
				var wp: TrackPiece = area.get_meta("wall_piece")
				if is_instance_valid(wp):
					var pf := -wp.global_transform.basis.z
					pf.y = 0.0
					var cf := -global_transform.basis.z
					cf.y = 0.0
					if pf.normalized().dot(cf.normalized()) > 0.3:
						_wall_piece = wp
						_wall_r = float(area.get_meta("wall_r"))
						_wall_w = float(area.get_meta("wall_w"))
						_wall_side = float(area.get_meta("wall_side"))
						var lpw := wp.global_transform.inverse() * global_position
						_wall_s = clampf(-lpw.x * _wall_side, -_wall_w * 0.5, _wall_w * 0.5)
						_wall_sv = 0.0
						_wall_phi = 0.0
						_wall_speed = Vector2(velocity.x, velocity.z).length()
						_wall_active = true
		"loop_360":
			if not _loop_active and _loop_cooldown <= 0.0 and area.has_meta("loop_piece"):
				var lp: TrackPiece = area.get_meta("loop_piece")
				if is_instance_valid(lp):
					var piece_fwd := (-lp.global_transform.basis.z)
					piece_fwd.y = 0.0
					var car_fwd := (-global_transform.basis.z)
					car_fwd.y = 0.0
					if piece_fwd.normalized().dot(car_fwd.normalized()) > 0.20:
						var entry_spd := Vector2(velocity.x, velocity.z).length()
						_loop_hard = lp.has_meta("loop_hard")
						# Parte 48 (Edu: "si voy muy lento lo traspasa y se cae"): el bucle agarra
						# al carro a cualquier velocidad; si no lleva impulso sube un poco y la
						# gravedad lo devuelve (o se cae si ya iba de lado/arriba)
						if entry_spd < 2.5:
							return
						_loop_half_w = float(lp.get_meta("loop_half_w", 3.7))
						_loop_drift_dir = 1.0 if randf() < 0.5 else -1.0
						var local_p := lp.global_transform.inverse() * global_position
						_loop_piece = lp
						_loop_radius = float(area.get_meta("loop_radius"))
						_loop_z0 = float(area.get_meta("loop_z0"))
						_loop_shift = float(area.get_meta("loop_shift"))
						_loop_lat = clampf(local_p.x, -3.2, 3.2)
						# Inercia lateral con la que entra (si entra torcido, se sigue yendo de lado)
						var lp_right := lp.global_transform.basis.x.normalized()
						_loop_lat_v = clampf(velocity.dot(lp_right), -4.0, 4.0)
						_loop_angle = 0.02
						_loop_speed = entry_spd
						_loop_active = true
		"portal_warp":
			if _portal_cooldown <= 0.0 and area.has_meta("portal_piece"):
				var pp: TrackPiece = area.get_meta("portal_piece")
				if is_instance_valid(pp):
					var exit_local: Vector3 = area.get_meta("portal_exit_local")
					var local_p := pp.global_transform.inverse() * global_position
					var lat := clampf(local_p.x, -2.4, 2.4)
					var exit_world := pp.global_transform * (exit_local + Vector3(lat, 0.0, 0.0))
					var exit_basis := pp.global_transform.basis.orthonormalized()
					global_transform = Transform3D(exit_basis, exit_world)
					reset_physics_interpolation()
					velocity = (-exit_basis.z) * maxf(velocity.length(), max_speed * 1.05)
					_portal_cooldown = 0.85
					_sync_bot_waypoint_ahead()
					_spawn_shockwave_ring()
					apply_boost(0.95, 6.5)
		"bounce_wall":
			if _bounce_wall_cooldown <= 0.0 and area.has_meta("bounce_piece") and area.has_meta("bounce_local_dir"):
				var bp: TrackPiece = area.get_meta("bounce_piece")
				if is_instance_valid(bp):
					var local_dir: Vector3 = area.get_meta("bounce_local_dir")
					var world_dir := (bp.global_transform.basis * local_dir)
					world_dir.y = 0.0
					if world_dir.length_squared() < 0.01:
						world_dir = -global_transform.basis.z
					world_dir = world_dir.normalized()
					var b_spd := float(area.get_meta("bounce_speed", 14.5))
					var b_up := float(area.get_meta("bounce_up", 3.2))
					var align_nose := bool(area.get_meta("bounce_align", true))
					velocity = world_dir * b_spd + Vector3(0.0, b_up, 0.0)
					if align_nose:
						var target_yaw := atan2(-world_dir.x, -world_dir.z)
						rotation.y = target_yaw
					_bounce_wall_cooldown = 0.65
					_knockback_timer = 0.22
					floor_snap_length = 0.0
					_spawn_shockwave_ring()
					bumped.emit(self, b_spd)
		"checkpoint":
			if area.has_meta("cp_index") and area.has_meta("cp_piece"):
				var cp_idx := int(area.get_meta("cp_index"))
				var cp_piece: TrackPiece = area.get_meta("cp_piece")
				if cp_idx > last_checkpoint_idx and is_instance_valid(cp_piece):
					var cp_local: Vector3 = area.get_meta("cp_local_pos")
					var cp_pidx := int(area.get_meta("cp_piece_idx", safe_piece_idx))
					last_checkpoint_idx = cp_idx
					if cp_pidx >= 0:
						last_checkpoint_piece_idx = cp_pidx
						safe_piece_idx = maxi(safe_piece_idx, cp_pidx)
					has_checkpoint = true
					var base_xf: Transform3D = cp_piece.placement_transform if cp_piece.placement_transform != Transform3D.IDENTITY else cp_piece.global_transform
					last_checkpoint_transform = Transform3D(base_xf.basis.orthonormalized(), base_xf * cp_local)
					if is_human():
						if area.has_meta("cp_ring"):
							var ring_mi: MeshInstance3D = area.get_meta("cp_ring")
							if is_instance_valid(ring_mi):
								ring_mi.material_override = VisualProps.make_emissive_mat(Color("#22c55e"), 2.4, 0.2)
						if area.has_meta("cp_beam"):
							var beam_mi: MeshInstance3D = area.get_meta("cp_beam")
							if is_instance_valid(beam_mi):
								beam_mi.visible = false
					checkpoint_reached.emit(self, cp_idx)


func _sync_bot_waypoint_ahead() -> void:
	if ai_waypoints.is_empty():
		return
	var best_i := ai_waypoint_idx
	var best_d := INF
	var max_scan := mini(ai_waypoints.size() - 1, ai_waypoint_idx + 14)
	for i in range(ai_waypoint_idx, max_scan + 1):
		var d := global_position.distance_squared_to(ai_waypoints[i])
		if d < best_d:
			best_d = d
			best_i = i
	ai_waypoint_idx = mini(best_i + 1, ai_waypoints.size() - 1)


func _on_trigger_area_exited(area: Area3D) -> void:
	if area.has_meta("trigger_type") and area.get_meta("trigger_type") == "ice":
		_ice_overlap_count = maxi(0, _ice_overlap_count - 1)
		is_on_ice = _ice_overlap_count > 0


func _setup_drift_particles() -> void:
	_drift_particles = CPUParticles3D.new()
	_drift_particles.position = Vector3(0.0, 0.30, 1.55)
	_drift_particles.emitting = false
	_drift_particles.amount = 34
	_drift_particles.lifetime = 0.55
	_drift_particles.direction = Vector3(0.0, 0.42, 1.0)
	_drift_particles.spread = 38.0
	_drift_particles.initial_velocity_min = 3.5
	_drift_particles.initial_velocity_max = 7.5
	_drift_particles.gravity = Vector3(0.0, 1.8, 0.0)
	_drift_particles.scale_amount_min = 0.35
	_drift_particles.scale_amount_max = 0.85
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.42
	pmesh.height = 0.84
	pmesh.radial_segments = 8
	pmesh.rings = 5
	_drift_particle_mat = StandardMaterial3D.new()
	_drift_particle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drift_particle_mat.albedo_color = Color(0.95, 0.96, 0.98, 0.72)
	_drift_particle_mat.emission_enabled = true
	_drift_particle_mat.emission = Color("#f1f5f9")
	_drift_particle_mat.emission_energy_multiplier = 0.9
	pmesh.material = _drift_particle_mat
	_drift_particles.mesh = pmesh
	add_child(_drift_particles)

	# Explosive cyan/neon turbo & hop sparks shooting behind the exhaust!
	_turbo_sparks = CPUParticles3D.new()
	_turbo_sparks.position = Vector3(0.0, 0.42, 1.65)
	_turbo_sparks.emitting = false
	_turbo_sparks.amount = 44
	_turbo_sparks.lifetime = 0.36
	_turbo_sparks.direction = Vector3(0.0, 0.32, 1.0)
	_turbo_sparks.spread = 46.0
	_turbo_sparks.initial_velocity_min = 6.5
	_turbo_sparks.initial_velocity_max = 13.5
	_turbo_sparks.gravity = Vector3(0.0, -5.0, 0.0)
	_turbo_sparks.scale_amount_min = 0.25
	_turbo_sparks.scale_amount_max = 0.72
	var smesh := BoxMesh.new()
	smesh.size = Vector3(0.14, 0.14, 0.58)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color("#00f5d4")
	smat.emission_enabled = true
	smat.emission = Color("#38bdf8")
	smat.emission_energy_multiplier = 3.2
	smesh.material = smat
	_turbo_sparks.mesh = smesh
	add_child(_turbo_sparks)


func _update_speed_lines() -> void:
	# Estelas de velocidad alrededor del carro del jugador cuando va muy rápido
	if not is_human():
		return
	if _speed_lines == null:
		_speed_lines = CPUParticles3D.new()
		_speed_lines.amount = 40
		_speed_lines.lifetime = 0.45
		_speed_lines.local_coords = false
		_speed_lines.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_speed_lines.emission_box_extents = Vector3(4.5, 2.0, 3.0)
		_speed_lines.direction = Vector3(0.0, 0.0, 1.0)
		_speed_lines.spread = 0.0
		_speed_lines.gravity = Vector3.ZERO
		_speed_lines.initial_velocity_min = 2.0
		_speed_lines.initial_velocity_max = 4.0
		_speed_lines.particle_flag_align_y = true
		var m := BoxMesh.new()
		m.size = Vector3(0.03, 2.2, 0.03)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.35)
		m.material = mat
		_speed_lines.mesh = m
		_speed_lines.position = Vector3(0.0, 1.2, -9.0)
		_speed_lines.emitting = false
		add_child(_speed_lines)
	var top := max_speed * speed_scale
	var v := Vector2(velocity.x, velocity.z).length()
	_speed_lines.emitting = controls_enabled and v > top * 0.78
