class_name GameCamera
extends Camera3D

enum CamMode {
	TITLE,
	GARAGE,
	BUILD,
	RACE,
	PARKOUR_CHASE,
}

var mode: CamMode = CamMode.TITLE
var race_target: CarController
var race_targets: Array[CarController] = []
var garage_target: CarController = null
# Encaje de la cámara del garaje con la plataforma de la imagen de fondo (taller_garaje.jpg).
const GARAGE_PITCH_DEG := 17.0
const GARAGE_DIST := 7.6
const GARAGE_SHIFT_X := 1.75
const GARAGE_SHIFT_Y := 0.45
var build_focus: Vector3 = Vector3.ZERO
var build_yaw_offset: float = 0.0

# 0 = Cercana (default, auto grande), 1 = Media, 2 = Panorámica
var zoom_preset: int = 0
var _zoom_scales: Array[float] = [0.62, 0.82, 1.05]

var _current_look: Vector3 = Vector3.ZERO
var _shake_amount: float = 0.0
var _title_angle: float = 0.35


func _ready() -> void:
	fov = 43.0
	# La cámara se mueve en _process (cada fotograma): no debe interpolarse ella misma,
	# pero sí lee la posición interpolada del carro para seguirlo sin tirones.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func _smooth_xf(n: Node3D) -> Transform3D:
	return n.get_global_transform_interpolated()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_C:
			zoom_preset = (zoom_preset + 1) % _zoom_scales.size()
		elif event.keycode == KEY_V and race_targets.size() <= 1:
			if mode == CamMode.PARKOUR_CHASE:
				mode = CamMode.RACE
			elif mode == CamMode.RACE:
				mode = CamMode.PARKOUR_CHASE
			if is_instance_valid(race_target):
				snap_to_target(race_target.global_position)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_preset = maxi(0, zoom_preset - 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_preset = mini(_zoom_scales.size() - 1, zoom_preset + 1)


func add_shake(amount: float) -> void:
	_shake_amount = minf(1.2, _shake_amount + amount)


func snap_to_target(pos: Vector3) -> void:
	_current_look = pos
	var z_scale := _zoom_scales[zoom_preset]
	if mode == CamMode.PARKOUR_CHASE and is_instance_valid(race_target):
		var fwd := -race_target.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length_squared() < 0.01:
			fwd = Vector3.FORWARD
		fwd = fwd.normalized()
		global_position = pos - fwd * (11.5 * clampf(z_scale + 0.35, 0.85, 1.35)) + Vector3(0.0, 5.2, 0.0)
		_current_look = pos + fwd * 6.0 + Vector3(0.0, 1.2, 0.0)
	else:
		global_position = pos + Vector3(7.5, 16.5, 13.5) * z_scale
	look_at(_current_look, Vector3.UP)


func _process(delta: float) -> void:
	var target_pos := global_position
	var desired_look := _current_look
	var target_fov := 43.0
	var z_scale := _zoom_scales[zoom_preset]

	match mode:
		CamMode.TITLE:
			_title_angle += delta * 0.24
			desired_look = Vector3(0.0, 0.8, -11.0)
			target_pos = desired_look + Vector3(sin(_title_angle) * 16.0, 11.5, cos(_title_angle) * 16.0)
			target_fov = 44.0

		CamMode.GARAGE:
			# Cámara fija con el mismo ángulo de la foto del taller (fondo): el carro gira solo
			# sobre la plataforma, a la izquierda de la pantalla, lejos del panel del garaje.
			var g_center := garage_target.global_position if is_instance_valid(garage_target) else Vector3(0.0, 0.0, -7.2)
			var g_pitch := deg_to_rad(GARAGE_PITCH_DEG)
			target_pos = g_center + Vector3(0.0, sin(g_pitch), cos(g_pitch)) * GARAGE_DIST + Vector3(GARAGE_SHIFT_X, GARAGE_SHIFT_Y, 0.0)
			desired_look = target_pos + Vector3(0.0, -sin(g_pitch), -cos(g_pitch)) * GARAGE_DIST
			target_fov = 40.0

		CamMode.BUILD:
			if Input.is_action_pressed("cam_left"):
				build_yaw_offset -= delta * 1.45
			if Input.is_action_pressed("cam_right"):
				build_yaw_offset += delta * 1.45

			var base_offset := Vector3(11.0, 22.5, 17.5).rotated(Vector3.UP, build_yaw_offset) * clampf(z_scale * 1.25, 0.85, 1.3)
			desired_look = build_focus
			target_pos = desired_look + base_offset
			target_fov = 45.0

		CamMode.RACE:
			var alive_targets: Array[CarController] = []
			for t in race_targets:
				if is_instance_valid(t) and not t.has_fallen:
					alive_targets.append(t)
			if alive_targets.is_empty() and is_instance_valid(race_target):
				alive_targets.append(race_target)

			if not alive_targets.is_empty():
				var center := Vector3.ZERO
				var avg_vel := Vector3.ZERO
				var any_boost := false
				for t in alive_targets:
					center += _smooth_xf(t).origin
					avg_vel += Vector3(t.velocity.x, 0.0, t.velocity.z)
					if t.boost_timer > 0.0:
						any_boost = true
				center /= float(alive_targets.size())
				avg_vel /= float(alive_targets.size())

				var max_spread := 0.0
				for t in alive_targets:
					max_spread = maxf(max_spread, center.distance_to(_smooth_xf(t).origin))

				var look_ahead := avg_vel * 0.24
				if look_ahead.length() > 7.5:
					look_ahead = look_ahead.normalized() * 7.5

				desired_look = center + Vector3(0.0, 0.4, 0.0) + look_ahead
				var speed_zoom := clampf(avg_vel.length() * 0.08, 0.0, 2.5)
				var spread_zoom := clampf(max_spread * 0.55, 0.0, 14.0)
				var base_race := Vector3(7.5, 16.5, 13.5) * z_scale
				target_pos = desired_look + base_race + Vector3(spread_zoom * 0.25, speed_zoom + spread_zoom, speed_zoom * 0.65 + spread_zoom * 0.72)
				target_fov = (49.0 if any_boost else 43.0) + clampf(avg_vel.length() * 0.22, 0.0, 8.0)

		CamMode.PARKOUR_CHASE:
			# Iconic GTA V 3rd-Person Behind-the-Car Stunt Chase Camera!
			if is_instance_valid(race_target):
				var car := race_target
				var car_xf := _smooth_xf(car)
				var fwd := -car_xf.basis.z
				if car._loop_active:
					# Pull back to cinematic side-rear angle during 360° loops so you see the full vertical loop!
					fwd = -car._loop_piece.global_transform.basis.z if is_instance_valid(car._loop_piece) else Vector3.FORWARD
				fwd.y = 0.0
				if fwd.length_squared() < 0.01:
					fwd = Vector3.FORWARD
				fwd = fwd.normalized()
				var right := fwd.cross(Vector3.UP).normalized()
				var chase_scales: Array[float] = [0.92, 1.18, 1.48]
				var chase_scale: float = chase_scales[zoom_preset]
				var dist_back: float = 10.6 * chase_scale
				var height_up: float = 4.4 * chase_scale
				var side_off := right * (5.5 if car._loop_active else 0.0)
				target_pos = car_xf.origin - fwd * dist_back + Vector3(0.0, height_up, 0.0) + side_off
				desired_look = car_xf.origin + fwd * 6.8 + Vector3(0.0, 1.35, 0.0)
				# Sensación de velocidad: el ángulo se abre y la cámara se queda un poco atrás al ir rápido
				var top := maxf(1.0, car.max_speed * car.speed_scale)
				var sp_t := clampf(Vector2(car.velocity.x, car.velocity.z).length() / top, 0.0, 1.3)
				target_fov = (64.0 if (car.boost_timer > 0.0 or car._loop_active) else 56.0) + 12.0 * sp_t * sp_t
				target_pos -= fwd * (1.6 * sp_t)
				if sp_t > 0.85 and car.is_on_floor():
					_shake_amount = maxf(_shake_amount, 0.04 * (sp_t - 0.85) / 0.45)

	var pos_smooth := 1.0 - exp(-7.0 * delta)
	var look_smooth := 1.0 - exp(-9.5 * delta)
	global_position = global_position.lerp(target_pos, pos_smooth)
	_current_look = _current_look.lerp(desired_look, look_smooth)
	fov = lerpf(fov, target_fov, clampf(delta * 6.5, 0.0, 1.0))

	if _shake_amount > 0.001:
		var offset := Vector3(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0)
		) * _shake_amount * 0.65
		global_position += offset
		_shake_amount = maxf(0.0, _shake_amount - delta * 3.0)

	if global_position.distance_squared_to(_current_look) > 0.05:
		look_at(_current_look, Vector3.UP)
