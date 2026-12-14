@tool
class_name CarVisualBase
extends Node3D

enum BodyStyle {
	SPORT,
	MUSCLE_V8,
	FORMULA,
	OFFROAD,
	MONSTER_3D,
}

const BLENDER_MONSTER_PATH := "res://assets/cars/edu/muscle_monster_v8.glb"
const STYLE_GLB_PATHS: Dictionary = {
	BodyStyle.SPORT: "res://assets/cars/edu/sport_hyper_gt.glb",
	BodyStyle.MUSCLE_V8: "res://assets/cars/edu/muscle_street_v8.glb",
	BodyStyle.FORMULA: "res://assets/cars/edu/formula_apex_f1.glb",
	BodyStyle.OFFROAD: "res://assets/cars/edu/offroad_baja_4x4.glb",
	BodyStyle.MONSTER_3D: "res://assets/cars/edu/muscle_monster_v8.glb",
}
# Carros de Edu (assets/cars/edu): una sola textura compartida; el shader cambia la
# pintura horneada (tonos dorado/verde) por los colores, acabado y vinilo del garaje.
const EDU_TEX_COLOR := "res://assets/cars/edu/color.jpg"
const EDU_TEX_ORM := "res://assets/cars/edu/orm.jpg"
const EDU_TEX_NORMAL := "res://assets/cars/edu/normal.png"
const EDU_SHADER_CODE := """
shader_type spatial;
uniform sampler2D tex_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap;
uniform vec4 body_col : source_color = vec4(1.0, 0.3, 0.2, 1.0);
uniform vec4 second_col : source_color = vec4(1.0);
uniform float metal = 0.3;
uniform float rough = 0.24;
uniform float flake = 0.0;
uniform int livery = 0;
uniform float pearl = 0.0;
uniform float chameleon = 0.0;
uniform float glow = 0.0;
uniform mat4 car_inv;
varying vec3 cpos;
float hash3(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y);
	float b = mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y);
	return mix(a, b, f.z);
}
vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + 1e-10)), d / (q.x + 1e-10), q.x);
}
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cpos = (car_inv * vec4(w, 1.0)).xyz;
}
void fragment() {
	vec3 t = texture(tex_color, UV).rgb;
	vec3 orm = texture(tex_orm, UV).rgb;
	vec3 tg = pow(t, vec3(1.0 / 2.2));
	vec3 hsv = rgb2hsv(tg);
	float paint = smoothstep(0.16, 0.30, hsv.y) * smoothstep(0.12, 0.24, hsv.z)
		* smoothstep(0.035, 0.055, hsv.x) * (1.0 - smoothstep(0.44, 0.50, hsv.x));
	float m = 0.0;
	if (livery == 1) {
		float ax = abs(cpos.x);
		m = step(0.06, ax) * step(ax, 0.19);
	} else if (livery == 2) {
		m = 1.0 - step(0.62, cpos.y);
	} else if (livery == 3) {
		vec3 q = floor(cpos * 5.0);
		m = mod(q.x + q.y + q.z, 2.0);
	} else if (livery == 4) {
		float band = abs((cpos.y - 0.6) + cpos.z * 0.32);
		m = step(0.38, abs(cpos.x)) * (1.0 - step(0.08, band));
	} else if (livery == 5) {
		// Llamas: salen del frente (−Z) y se abren hacia atrás con bordes ondulados
		float edge = -0.75 + 0.6 * abs(sin(cpos.y * 21.0 + 0.7)) + 0.3 * sin(cpos.y * 47.0 + abs(cpos.x) * 6.0);
		m = smoothstep(0.03, -0.03, cpos.z - edge);
	} else if (livery == 6) {
		// Camuflaje: manchas suaves en dos tonos
		m = step(0.52, vnoise(cpos * 2.3 + vec3(3.1)));
	} else if (livery == 7) {
		// Degradado del frente hacia atrás
		m = smoothstep(-1.6, 1.6, cpos.z);
	} else if (livery == 8) {
		// Capó y techo de fibra de carbono
		m = step(0.56, cpos.y) * step(abs(cpos.x), 0.55) * step(cpos.z, -0.35);
	} else if (livery == 9) {
		// Rayas de tigre
		m = step(0.55, sin(cpos.z * 14.0 + sin(cpos.y * 9.0) * 2.0 + abs(cpos.x) * 3.0));
	}
	float shade = clamp(mix(0.9, hsv.z / 0.7, 0.45), 0.5, 1.2);
	vec3 base = body_col.rgb;
	vec3 sec = second_col.rgb;
	if (livery == 8) {
		// Tejido de carbono: cuadritos diagonales oscuros
		vec2 g = floor(vec2(cpos.x + cpos.z, cpos.x - cpos.z) * 18.0);
		sec = mix(vec3(0.03), vec3(0.13), mod(g.x + g.y, 2.0));
	}
	vec3 pc = mix(base, sec, m);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.4);
	// Camaleón: el color cambia al principal ↔ secundario según el ángulo
	pc = mix(pc, mix(sec, base, m), clamp(fres * 1.6, 0.0, 1.0) * chameleon);
	// Perlado: brillo nacarado claro en los bordes
	pc = mix(pc, pc * 0.6 + vec3(0.42, 0.4, 0.5), fres * pearl);
	pc *= shade;
	ALBEDO = mix(t, pc, paint);
	EMISSION = pc * glow * paint * (0.55 + 0.45 * fres);
	float n = fract(sin(dot(floor(cpos * 70.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	METALLIC = mix(orm.b * 0.6, metal, paint);
	ROUGHNESS = mix(max(orm.g, 0.35), clamp(rough + (n - 0.5) * flake, 0.02, 1.0), paint);
	NORMAL_MAP = texture(tex_normal, UV).rgb;
	SPECULAR = 0.5;
}
"""
static var _edu_shader: Shader = null
var _mat_edu: ShaderMaterial

const STYLE_ROOF_POS: Dictionary = {
	BodyStyle.SPORT: Vector3(0.0, 1.04, 0.1),
	BodyStyle.MUSCLE_V8: Vector3(0.0, 1.06, 0.25),
	BodyStyle.FORMULA: Vector3(0.0, 1.08, 0.3),
	BodyStyle.OFFROAD: Vector3(0.0, 1.34, 0.12),
	BodyStyle.MONSTER_3D: Vector3(0.0, 1.34, 0.25),
}
const STYLE_EXHAUST_Z: Dictionary = {
	BodyStyle.SPORT: Vector3(0.32, 0.45, 1.68),
	BodyStyle.MUSCLE_V8: Vector3(0.36, 0.35, 1.56),
	BodyStyle.FORMULA: Vector3(0.18, 0.4, 1.4),
	BodyStyle.OFFROAD: Vector3(0.36, 0.45, 1.5),
	BodyStyle.MONSTER_3D: Vector3(0.38, 0.6, 1.55),
}

enum WheelStyle {
	SPORT,
	MONSTER,
	NEON_RING,
	SLICK_WIDE,
}

enum RoofAccessory {
	NONE,
	SIREN,
	TURBO_JET,
	CROWN,
}

@export_group("Colores del Auto")
@export var body_color: Color = Color("#ff4d2e"):
	set(value):
		body_color = value
		_apply_colors()

@export var secondary_color: Color = Color("#f8fafc"):
	set(value):
		secondary_color = value
		_apply_colors()

@export var accent_neon_color: Color = Color("#00f5d4"):
	set(value):
		accent_neon_color = value
		_apply_colors()

@export var window_color: Color = Color("#1e293b"):
	set(value):
		window_color = value
		_apply_colors()

@export var rim_color: Color = Color("#e2e8f0"):
	set(value):
		rim_color = value
		_apply_colors()

@export_group("Diseño y Piezas")
@export var body_style: BodyStyle = BodyStyle.MUSCLE_V8:
	set(value):
		body_style = value
		_apply_style()

@export var wheel_style: WheelStyle = WheelStyle.NEON_RING:
	set(value):
		wheel_style = value
		if _built:
			_rebuild_wheels()
			_apply_style()

@export var roof_accessory: RoofAccessory = RoofAccessory.NONE:
	set(value):
		roof_accessory = value
		_apply_style()

@export var show_spoiler: bool = true:
	set(value):
		show_spoiler = value
		_apply_style()

@export var show_underglow: bool = true:
	set(value):
		show_underglow = value
		_apply_style()

# Tuneo de pintura: acabado (0 brillante, 1 metálico, 2 mate, 3 cromo) y
# vinilo (0 liso, 1 doble franja, 2 dos tonos, 3 cuadros, 4 rayo lateral).
@export var paint_finish: int = 0:
	set(value):
		paint_finish = value
		_apply_colors()
@export var livery: int = 0:
	set(value):
		livery = value
		_apply_colors()

# Piezas de tuneo modeladas en Blender (assets/blender/build_tuning_parts.py).
# Máscara de bits: 1 compresor, 2 alerón GT, 4 barra de luces, 8 defensa, 16 escapes, 32 rines.
@export_flags("Compresor", "Aleron GT", "Barra de luces", "Defensa", "Escapes", "Rines") var tuning_parts: int = 0:
	set(value):
		tuning_parts = value
		_apply_tuning_parts()

const PART_BLOWER := 1
const PART_WING := 2
const PART_LIGHTBAR := 4
const PART_BULLBAR := 8
const PART_EXHAUST := 16
const PART_RIMS := 32
const PART_GLB := {
	PART_BLOWER: "res://assets/cars/parts/blower.glb",
	PART_WING: "res://assets/cars/parts/gt_wing.glb",
	PART_LIGHTBAR: "res://assets/cars/parts/light_bar.glb",
	PART_BULLBAR: "res://assets/cars/parts/bullbar.glb",
}
const EXHAUST_GLB_L := "res://assets/cars/parts/side_exhaust_l.glb"
const EXHAUST_GLB_R := "res://assets/cars/parts/side_exhaust_r.glb"
const RIM_GLB := "res://assets/cars/parts/rim_tuner.glb"
# Anclaje de cada pieza por carrocería: [posición (espacio del modelo), escala].
# Escapes: posición del lado derecho (el izquierdo se espeja en x).
const STYLE_PART_ANCHORS := {
	BodyStyle.SPORT: {
		PART_BLOWER: [Vector3(0.0, 0.73, -0.92), 1.0],
		PART_WING: [Vector3(0.0, 1.1, 1.28), 1.0],
		PART_LIGHTBAR: [Vector3(0.0, 1.0, -0.05), 0.9],
		PART_BULLBAR: [Vector3(0.0, 0.0, -1.72), 0.85],
		PART_EXHAUST: [Vector3(0.86, 0.3, 0.0), 1.0],
	},
	BodyStyle.MUSCLE_V8: {
		PART_BLOWER: [Vector3(0.0, 0.7, -1.1), 1.15],
		PART_WING: [Vector3(0.0, 0.79, 1.3), 1.0],
		PART_LIGHTBAR: [Vector3(0.0, 1.04, -0.05), 0.9],
		PART_BULLBAR: [Vector3(0.0, 0.0, -1.62), 0.9],
		PART_EXHAUST: [Vector3(0.78, 0.3, 0.0), 1.0],
	},
	BodyStyle.FORMULA: {
		PART_BLOWER: [Vector3(0.0, 0.86, 0.9), 0.8],
		PART_WING: [Vector3(0.0, 0.96, 1.5), 1.05],
		PART_LIGHTBAR: [Vector3(0.0, 1.06, 0.38), 0.7],
		PART_BULLBAR: [Vector3(0.0, 0.0, -1.78), 0.8],
		PART_EXHAUST: [Vector3(0.72, 0.36, 0.0), 0.9],
	},
	BodyStyle.OFFROAD: {
		PART_BLOWER: [Vector3(0.0, 0.86, -0.95), 1.05],
		PART_WING: [Vector3(0.0, 0.86, 1.2), 0.95],
		PART_LIGHTBAR: [Vector3(0.0, 1.3, -0.22), 1.0],
		PART_BULLBAR: [Vector3(0.0, 0.08, -1.6), 1.0],
		PART_EXHAUST: [Vector3(0.75, 0.42, 0.0), 1.0],
	},
	BodyStyle.MONSTER_3D: {
		PART_BLOWER: [Vector3(0.0, 0.93, -0.9), 1.35],
		PART_WING: [Vector3(0.0, 0.92, 1.42), 0.95],
		PART_LIGHTBAR: [Vector3(0.0, 1.3, -0.05), 1.0],
		PART_BULLBAR: [Vector3(0.0, 0.28, -1.66), 1.0],
		PART_EXHAUST: [Vector3(0.85, 0.62, 0.0), 1.0],
	},
}

const PAINT_SHADER_CODE := """
shader_type spatial;
uniform vec4 body_col : source_color = vec4(1.0, 0.3, 0.2, 1.0);
uniform vec4 second_col : source_color = vec4(1.0);
uniform float metal = 0.3;
uniform float rough = 0.24;
uniform float flake = 0.0;
uniform int livery = 0;
uniform mat4 car_inv;
varying vec3 cpos;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	cpos = (car_inv * vec4(w, 1.0)).xyz;
}
void fragment() {
	float m = 0.0;
	if (livery == 1) {
		float ax = abs(cpos.x);
		m = step(0.06, ax) * step(ax, 0.19);
	} else if (livery == 2) {
		m = 1.0 - step(0.62, cpos.y);
	} else if (livery == 3) {
		vec3 q = floor(cpos * 5.0);
		m = mod(q.x + q.y + q.z, 2.0);
	} else if (livery == 4) {
		float band = abs((cpos.y - 0.6) + cpos.z * 0.32);
		m = step(0.38, abs(cpos.x)) * (1.0 - step(0.08, band));
	}
	ALBEDO = mix(body_col.rgb, second_col.rgb, m);
	METALLIC = metal;
	float n = fract(sin(dot(floor(cpos * 70.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	ROUGHNESS = clamp(rough + (n - 0.5) * flake, 0.02, 1.0);
	SPECULAR = 0.6;
}
"""
const FINISH_PRESETS := [
	{"metal": 0.25, "rough": 0.16, "flake": 0.0}, # brillante
	{"metal": 0.7, "rough": 0.32, "flake": 0.14}, # metálico con escarcha
	{"metal": 0.0, "rough": 0.88, "flake": 0.0}, # mate
	{"metal": 1.0, "rough": 0.06, "flake": 0.0}, # cromo
	{"metal": 0.35, "rough": 0.12, "flake": 0.05, "pearl": 0.9}, # perlado
	{"metal": 0.4, "rough": 0.5, "flake": 0.0}, # satinado
	{"metal": 0.75, "rough": 0.18, "flake": 0.08, "chameleon": 1.0}, # camaleón
	{"metal": 0.1, "rough": 0.3, "flake": 0.0, "glow": 2.2}, # neón (la carrocería brilla)
]
static var _paint_shader: Shader = null
var _mat_body_paint: ShaderMaterial

var body_pivot: Node3D
var _wheels_root: Node3D
var _wheel_pivots: Array[Node3D] = []
var _wheel_meshes: Array[Node3D] = []
var _flame_nodes: Array[Node3D] = []

var _glb_entries: Dictionary = {} # BodyStyle -> Dictionary
var _active_glb_style: int = -1
var _glb_root: Node3D
var _glb_body_pivot: Node3D
var _glb_wheel_pivots: Array[Node3D] = []
var _glb_wheel_meshes: Array[Node3D] = []
var _glb_wheel_spinners: Array = []
var _mat_accent_paint: StandardMaterial3D
var _acc_holder: Node3D

var _spoiler_group: Node3D
var _sport_cabin: Node3D
var _formula_nose: Node3D
var _offroad_rack: Node3D
var _v8_engine_group: Node3D
var _bullbar_group: Node3D
var _underglow_mesh: MeshInstance3D

var _acc_siren: Node3D
var _acc_turbo: Node3D
var _acc_crown: Node3D
var _siren_red_mat: StandardMaterial3D
var _siren_blue_mat: StandardMaterial3D

var _mat_body: StandardMaterial3D
var _mat_secondary: StandardMaterial3D
var _mat_neon: StandardMaterial3D
var _mat_window: StandardMaterial3D
var _mat_rim: StandardMaterial3D
var _mat_chrome: StandardMaterial3D
var _mat_dark: StandardMaterial3D
var _mat_gunmetal: StandardMaterial3D
var _mat_headlight: StandardMaterial3D
var _mat_brakelight: StandardMaterial3D
var _mat_flame: StandardMaterial3D
var _mat_gold: StandardMaterial3D
var _mat_intake_red: StandardMaterial3D
var _built: bool = false


func _ready() -> void:
	_build_car_mesh()
	_apply_colors()
	_apply_style()


func _process(_delta: float) -> void:
	if _mat_body_paint:
		_mat_body_paint.set_shader_parameter("car_inv", global_transform.affine_inverse())
	if _mat_edu:
		_mat_edu.set_shader_parameter("car_inv", global_transform.affine_inverse())
	if roof_accessory == RoofAccessory.SIREN and _siren_red_mat and _siren_blue_mat:
		var pulse := sin(Time.get_ticks_msec() * 0.014) > 0.0
		_siren_red_mat.emission_energy_multiplier = 3.2 if pulse else 0.3
		_siren_blue_mat.emission_energy_multiplier = 0.3 if pulse else 3.2


func apply_palette(
	main_col: Color,
	stripe_col: Color,
	neon_col: Color,
	wheel_rim_col: Color,
	style: BodyStyle = body_style,
	w_style: WheelStyle = wheel_style,
	accessory: RoofAccessory = roof_accessory
) -> void:
	body_color = main_col
	secondary_color = stripe_col
	accent_neon_color = neon_col
	rim_color = wheel_rim_col
	body_style = style
	wheel_style = w_style
	roof_accessory = accessory


func set_body_tilt(pitch: float, yaw: float, roll: float, delta: float) -> void:
	var t_x := clampf(delta * 10.0, 0.0, 1.0)
	var t_y := clampf(delta * 9.0, 0.0, 1.0)
	if is_instance_valid(body_pivot):
		body_pivot.rotation.x = lerpf(body_pivot.rotation.x, pitch, t_x)
		body_pivot.rotation.y = lerpf(body_pivot.rotation.y, yaw, t_y)
		body_pivot.rotation.z = lerpf(body_pivot.rotation.z, roll, t_x)
	if is_instance_valid(_glb_body_pivot):
		# Carros de Edu: la inclinación de la rampa y el derrape giran el carro COMPLETO
		# (carrocería + llantas). Antes solo giraba la carrocería y parecía que las llantas
		# se desprendían.
		if is_instance_valid(_glb_root):
			_glb_root.rotation.x = lerpf(_glb_root.rotation.x, pitch, t_x)
			_glb_root.rotation.y = lerpf(_glb_root.rotation.y, yaw, t_y)
		_glb_body_pivot.rotation.x = 0.0
		_glb_body_pivot.rotation.y = 0.0
		# Sin balanceo propio de la carrocería: Edu veía que las llantas "rebotaban" respecto al
		# carro. El balanceo lateral también se aplica al carro completo, muy suave.
		_glb_body_pivot.rotation.z = 0.0
		if is_instance_valid(_glb_root):
			_glb_root.rotation.z = lerpf(_glb_root.rotation.z, clampf(roll * 0.25, -0.05, 0.05), t_x)


func reset_tilt() -> void:
	if is_instance_valid(body_pivot):
		body_pivot.rotation = Vector3.ZERO
	if is_instance_valid(_glb_body_pivot):
		_glb_body_pivot.rotation = Vector3.ZERO
	if is_instance_valid(_glb_root):
		_glb_root.rotation = Vector3.ZERO


func set_wheel_visuals(steer_angle: float, spin_delta: float) -> void:
	for i in range(mini(2, _wheel_pivots.size())):
		if is_instance_valid(_wheel_pivots[i]):
			_wheel_pivots[i].rotation.y = steer_angle
	for w in _wheel_meshes:
		if is_instance_valid(w):
			w.rotate_x(spin_delta)
	for i in range(mini(2, _glb_wheel_pivots.size())):
		if is_instance_valid(_glb_wheel_pivots[i]):
			_glb_wheel_pivots[i].rotation.y = steer_angle
	for w in (_glb_wheel_spinners if not _glb_wheel_spinners.is_empty() else _glb_wheel_meshes):
		if is_instance_valid(w):
			w.rotate_x(spin_delta)


func set_effects(braking: bool, flames_visible: bool) -> void:
	if _mat_brakelight:
		_mat_brakelight.emission_energy_multiplier = 2.8 if braking else 0.45
	for flame in _flame_nodes:
		if is_instance_valid(flame):
			flame.visible = flames_visible
			if flames_visible:
				var pulse := 0.85 + 0.35 * sin(Time.get_ticks_msec() * 0.04)
				flame.scale = Vector3(1.0, 1.0, pulse)


func _apply_colors() -> void:
	if not _built:
		return
	if _mat_body:
		_mat_body.albedo_color = body_color
		var fp: Dictionary = FINISH_PRESETS[clampi(paint_finish, 0, FINISH_PRESETS.size() - 1)]
		_mat_body.metallic = fp["metal"]
		_mat_body.roughness = fp["rough"]
	if _mat_body_paint:
		var fp2: Dictionary = FINISH_PRESETS[clampi(paint_finish, 0, FINISH_PRESETS.size() - 1)]
		_mat_body_paint.set_shader_parameter("body_col", body_color)
		_mat_body_paint.set_shader_parameter("second_col", secondary_color)
		_mat_body_paint.set_shader_parameter("metal", fp2["metal"])
		_mat_body_paint.set_shader_parameter("rough", fp2["rough"])
		_mat_body_paint.set_shader_parameter("flake", fp2["flake"])
		_mat_body_paint.set_shader_parameter("livery", livery)
	if _mat_edu:
		var fp3: Dictionary = FINISH_PRESETS[clampi(paint_finish, 0, FINISH_PRESETS.size() - 1)]
		_mat_edu.set_shader_parameter("body_col", body_color)
		_mat_edu.set_shader_parameter("second_col", secondary_color)
		_mat_edu.set_shader_parameter("metal", fp3["metal"])
		_mat_edu.set_shader_parameter("rough", fp3["rough"])
		_mat_edu.set_shader_parameter("flake", fp3["flake"])
		_mat_edu.set_shader_parameter("livery", livery)
		_mat_edu.set_shader_parameter("pearl", float(fp3.get("pearl", 0.0)))
		_mat_edu.set_shader_parameter("chameleon", float(fp3.get("chameleon", 0.0)))
		_mat_edu.set_shader_parameter("glow", float(fp3.get("glow", 0.0)))
	if _mat_secondary:
		_mat_secondary.albedo_color = secondary_color
	if _mat_neon:
		_mat_neon.albedo_color = accent_neon_color
		_mat_neon.emission = accent_neon_color
	if _mat_accent_paint:
		_mat_accent_paint.albedo_color = accent_neon_color
	if _mat_window:
		_mat_window.albedo_color = window_color
	if _mat_rim:
		_mat_rim.albedo_color = rim_color


static func _wheel_profile(mi: MeshInstance3D, xf: Transform3D) -> Dictionary:
	# Radio máximo del perfil por sectores (en el espacio del eje): mide qué tan redonda es
	var bins: Array[float] = []
	bins.resize(24)
	bins.fill(0.0)
	var x0 := INF
	var x1 := -INF
	for si in range(mi.mesh.get_surface_count()):
		var verts: PackedVector3Array = mi.mesh.surface_get_arrays(si)[Mesh.ARRAY_VERTEX]
		var step := maxi(1, verts.size() / 4000)
		for q in range(0, verts.size(), step):
			var p := xf * verts[q]
			x0 = minf(x0, p.x)
			x1 = maxf(x1, p.x)
			var b := int(fposmod(atan2(p.z, p.y), TAU) / TAU * 24.0) % 24
			bins[b] = maxf(bins[b], Vector2(p.y, p.z).length())
	var lo := 99.0
	var hi := 0.0
	for r in bins:
		lo = minf(lo, r)
		hi = maxf(hi, r)
	var sorted := bins.duplicate()
	sorted.sort()
	return {"round": hi - lo, "r": hi, "med": sorted[sorted.size() / 2], "w": x1 - x0}


static func _fix_unround_wheels(pivots: Array[Node3D], meshes: Array[Node3D], spinners: Array[Node3D]) -> void:
	# Algunas llantas traseras de los carros de Edu vienen deformes (pedazos de guardafango
	# pegados, partes cortadas): al girar parecían saltar. Se cambian por la llanta delantera
	# del mismo lado, que sí es redonda, a la misma altura de eje y con el ancho original.
	if meshes.size() < 4:
		return
	var prof: Array = []
	for k in range(meshes.size()):
		var mi := meshes[k] as MeshInstance3D
		prof.append(_wheel_profile(mi, mi.transform) if mi and mi.mesh else {"round": 99.0, "r": 0.0, "w": 0.0})
	for k in range(meshes.size()):
		var pk: Dictionary = prof[k]
		if float(pk["round"]) <= 0.045:
			continue
		var donor := -1
		for cand in [k % 2, (k + 1) % 2, 2 + k % 2, 2 + (k + 1) % 2]:
			if cand != k and float((prof[cand] as Dictionary)["round"]) <= 0.03:
				donor = cand
				break
		if donor < 0:
			continue
		var dm := meshes[donor] as MeshInstance3D
		var km := meshes[k] as MeshInstance3D
		# Centro largo (Z) del arco de la llanta original: su caja sí cae en el guardafango
		var oab := km.get_aabb()
		var cz := (km.transform * (oab.position + oab.size * 0.5)).z + spinners[k].position.z
		spinners[k].position.z = cz
		km.mesh = dm.mesh
		var pd: Dictionary = prof[donor]
		var wr := clampf(float(pk["w"]) / maxf(0.05, float(pd["w"])), 0.8, 1.5)
		# Radio real de la llanta deforme (la mayoría de su contorno), no el de los pedazos sueltos
		var rr := clampf(float(pk["med"]), float(pd["r"]) * 0.95, float(pd["r"]) * 1.2)
		var sc := rr / maxf(0.05, float(pd["r"]))
		var xf := dm.transform
		if (donor % 2) != (k % 2):
			# Del otro lado: espejo en X para que el rin mire hacia afuera
			xf = Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), Vector3.ZERO) * xf
		xf = Transform3D(Basis.from_scale(Vector3(wr, sc, sc)), Vector3.ZERO) * xf
		km.transform = xf
		# Eje a la altura que deja la llanta apoyada en el mismo piso que la buena
		var donor_c := pivots[donor].position.y + spinners[donor].position.y
		spinners[k].position.y = donor_c - float(pd["r"]) + rr - pivots[k].position.y


static func _wheel_axle_center(mi: MeshInstance3D, xf: Transform3D, fallback: Vector3) -> Vector3:
	# Círculo mínimo (aprox. Badoiu-Clarkson) del perfil Y-Z de la llanta
	var pts: Array[Vector2] = []
	for si in range(mi.mesh.get_surface_count()):
		var arr := mi.mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var step := maxi(1, verts.size() / 4000)
		for q in range(0, verts.size(), step):
			var p := xf * verts[q]
			pts.append(Vector2(p.y, p.z))
	if pts.size() < 8:
		return fallback
	var c := Vector2(fallback.y, fallback.z)
	for it in range(1, 400):
		var far := c
		var best := -1.0
		for p in pts:
			var dd := c.distance_squared_to(p)
			if dd > best:
				best = dd
				far = p
		c += (far - c) / float(it + 1)
	return Vector3(fallback.x, c.x, c.y)


# Las llantas grandes (Monster, Neón) crecen desde el eje y se hundían en el piso:
# subimos todo el modelo lo justo para que la parte baja de las llantas toque y = 0.
func _rest_wheels_on_floor() -> void:
	if not is_instance_valid(_glb_root) or not is_inside_tree():
		return
	_glb_root.position.y = 0.0
	_glb_root.rotation = Vector3.ZERO
	var inv := global_transform.affine_inverse()
	var lo := INF
	for m in _glb_wheel_meshes:
		var mi := m as MeshInstance3D
		if is_instance_valid(mi):
			var ab: AABB = (inv * mi.global_transform) * mi.get_aabb()
			lo = minf(lo, ab.position.y)
	if lo != INF:
		_glb_root.position.y = -lo


func _apply_style() -> void:
	if not _built:
		return

	var active_entry: Dictionary = _ensure_glb_loaded(body_style)
	var use_glb := not active_entry.is_empty()

	for st_key in _glb_entries.keys():
		var ent: Dictionary = _glb_entries[st_key]
		var r_node: Node3D = ent["root"]
		if is_instance_valid(r_node):
			r_node.visible = (int(st_key) == int(body_style))

	if use_glb:
		_active_glb_style = int(body_style)
		_glb_root = active_entry["root"]
		_glb_body_pivot = active_entry["body_pivot"]
		_glb_wheel_pivots = active_entry["wheel_pivots"]
		_glb_wheel_meshes = active_entry["wheel_meshes"]
		_glb_wheel_spinners = active_entry.get("wheel_spinners", [])
		var ug: MeshInstance3D = active_entry.get("underglow", null)
		if is_instance_valid(ug):
			ug.visible = show_underglow

		# Apply live WheelStyle scale & suspension stance to the Blender wheels!
		var w_scale := Vector3.ONE
		var body_lift := 0.0
		match wheel_style:
			WheelStyle.SPORT:
				w_scale = Vector3(1.0, 1.0, 1.0)
			WheelStyle.MONSTER:
				w_scale = Vector3(1.16, 1.24, 1.24)
				body_lift = 0.10
			WheelStyle.NEON_RING:
				w_scale = Vector3(1.06, 1.04, 1.04)
			WheelStyle.SLICK_WIDE:
				w_scale = Vector3(1.26, 0.94, 0.94)
		for wp in _glb_wheel_pivots:
			if is_instance_valid(wp):
				wp.scale = w_scale
		if is_instance_valid(_glb_body_pivot):
			_glb_body_pivot.position.y = body_lift
		_rest_wheels_on_floor()
		if _mat_neon:
			_mat_neon.emission_energy_multiplier = 3.2 if wheel_style == WheelStyle.NEON_RING else 2.2

		# Move roof accessories cleanly onto this sculpted car's roof!
		if is_instance_valid(_acc_holder) and is_instance_valid(_glb_body_pivot):
			if _acc_holder.get_parent() != _glb_body_pivot:
				if _acc_holder.get_parent():
					_acc_holder.get_parent().remove_child(_acc_holder)
				_glb_body_pivot.add_child(_acc_holder)
			_acc_holder.position = STYLE_ROOF_POS.get(body_style, Vector3(0.0, 1.32, 0.22))
	else:
		_glb_root = null
		_glb_body_pivot = null
		_glb_wheel_pivots = []
		_glb_wheel_meshes = []
		_glb_wheel_spinners = []
		if is_instance_valid(_acc_holder) and is_instance_valid(body_pivot):
			if _acc_holder.get_parent() != body_pivot:
				if _acc_holder.get_parent():
					_acc_holder.get_parent().remove_child(_acc_holder)
				body_pivot.add_child(_acc_holder)
			_acc_holder.position = Vector3(0.0, 1.32, 0.22)

	if is_instance_valid(body_pivot):
		body_pivot.visible = not use_glb
	if is_instance_valid(_wheels_root):
		_wheels_root.visible = not use_glb

	if is_instance_valid(_spoiler_group):
		_spoiler_group.visible = show_spoiler
	if is_instance_valid(_underglow_mesh):
		_underglow_mesh.visible = show_underglow
	if is_instance_valid(_sport_cabin):
		_sport_cabin.visible = (body_style != BodyStyle.FORMULA)
	if is_instance_valid(_formula_nose):
		_formula_nose.visible = (body_style == BodyStyle.FORMULA)
	if is_instance_valid(_offroad_rack):
		_offroad_rack.visible = (body_style == BodyStyle.OFFROAD)
	if is_instance_valid(_v8_engine_group):
		_v8_engine_group.visible = (body_style == BodyStyle.MUSCLE_V8 or body_style == BodyStyle.OFFROAD)
	if is_instance_valid(_bullbar_group):
		_bullbar_group.visible = (body_style == BodyStyle.MUSCLE_V8 or body_style == BodyStyle.OFFROAD)

	if is_instance_valid(_acc_siren):
		_acc_siren.visible = (roof_accessory == RoofAccessory.SIREN)
	if is_instance_valid(_acc_turbo):
		_acc_turbo.visible = (roof_accessory == RoofAccessory.TURBO_JET)
	if is_instance_valid(_acc_crown):
		_acc_crown.visible = (roof_accessory == RoofAccessory.CROWN)
	_apply_tuning_parts()

	var lift_y := 0.0
	match body_style:
		BodyStyle.SPORT:
			lift_y = 0.0
		BodyStyle.MUSCLE_V8:
			lift_y = 0.08
		BodyStyle.FORMULA:
			lift_y = -0.05
		BodyStyle.OFFROAD:
			lift_y = 0.16

	if wheel_style == WheelStyle.MONSTER:
		lift_y += 0.20

	if is_instance_valid(body_pivot):
		body_pivot.position.y = lift_y


func _build_car_mesh() -> void:
	if _built:
		return
	_built = true

	for c in get_children():
		c.queue_free()
	_wheel_pivots.clear()
	_wheel_meshes.clear()
	_flame_nodes.clear()

	_mat_body = _make_mat(body_color, 0.24, 0.30)
	if _paint_shader == null:
		_paint_shader = Shader.new()
		_paint_shader.code = PAINT_SHADER_CODE
	_mat_body_paint = ShaderMaterial.new()
	_mat_body_paint.shader = _paint_shader
	if _edu_shader == null:
		_edu_shader = Shader.new()
		_edu_shader.code = EDU_SHADER_CODE
	_mat_edu = ShaderMaterial.new()
	_mat_edu.shader = _edu_shader
	if ResourceLoader.exists(EDU_TEX_COLOR):
		_mat_edu.set_shader_parameter("tex_color", load(EDU_TEX_COLOR))
		_mat_edu.set_shader_parameter("tex_orm", load(EDU_TEX_ORM))
		_mat_edu.set_shader_parameter("tex_normal", load(EDU_TEX_NORMAL))
	_mat_secondary = _make_mat(secondary_color, 0.28, 0.18)
	_mat_neon = _make_mat(accent_neon_color, 0.18, 0.08, accent_neon_color, 2.3)
	_mat_accent_paint = _make_mat(accent_neon_color, 0.26, 0.14)
	_mat_window = _make_mat(window_color, 0.08, 0.65)
	_mat_rim = _make_mat(rim_color, 0.22, 0.65)
	_mat_chrome = _make_mat(Color("#cbd5e1"), 0.16, 0.85)
	_mat_dark = _make_mat(Color("#0f172a"), 0.62, 0.18)
	_mat_gunmetal = _make_mat(Color("#334155"), 0.42, 0.55)
	_mat_headlight = _make_mat(Color("#fef08a"), 0.2, 0.1, Color("#fef08a"), 2.0)
	_mat_brakelight = _make_mat(Color("#ef4444"), 0.25, 0.1, Color("#ef4444"), 0.45)
	_mat_flame = _make_mat(Color("#00f5d4"), 0.1, 0.0, Color("#00f5d4"), 2.8)
	_mat_gold = _make_mat(Color("#ffd166"), 0.22, 0.70, Color("#ffd166"), 0.55)
	_mat_intake_red = _make_mat(Color("#ef4444"), 0.25, 0.2, Color("#ef4444"), 1.2)
	_siren_red_mat = _make_mat(Color("#ef4444"), 0.2, 0.1, Color("#ef4444"), 2.5)
	_siren_blue_mat = _make_mat(Color("#3b82f6"), 0.2, 0.1, Color("#3b82f6"), 2.5)

	body_pivot = Node3D.new()
	body_pivot.name = "BodyPivot"
	add_child(body_pivot)

	# Sculpted lower chassis + upper muscular waist
	_add_box(body_pivot, Vector3(0.0, 0.38, 0.0), Vector3(1.56, 0.36, 2.84), _mat_body)
	_add_box(body_pivot, Vector3(0.0, 0.60, -0.05), Vector3(1.50, 0.22, 2.72), _mat_body)
	# Hood bulge & center racing stripe + twin accent pins
	_add_box(body_pivot, Vector3(0.0, 0.72, -0.82), Vector3(1.36, 0.10, 1.08), _mat_body)
	_add_box(body_pivot, Vector3(0.0, 0.78, -0.82), Vector3(0.42, 0.04, 1.12), _mat_secondary)
	_add_box(body_pivot, Vector3(0.0, 0.72, 0.94), Vector3(0.42, 0.04, 0.78), _mat_secondary)

	# Flared wheel arch fenders (4 corners for chunky stylized muscle silhouette)
	for fpos in [
		Vector3(-0.84, 0.50, -0.82),
		Vector3(0.84, 0.50, -0.82),
		Vector3(-0.84, 0.50, 0.82),
		Vector3(0.84, 0.50, 0.82),
	]:
		_add_box(body_pivot, fpos, Vector3(0.24, 0.30, 0.88), _mat_dark)
		_add_box(body_pivot, fpos + Vector3(0.0, 0.15, 0.0), Vector3(0.22, 0.07, 0.72), _mat_gunmetal)

	# Chrome side exhaust pipes + side accent stripe
	for sx in [-0.84, 0.84]:
		_add_box(body_pivot, Vector3(sx, 0.24, 0.0), Vector3(0.12, 0.10, 1.05), _mat_chrome)
		_add_box(body_pivot, Vector3(sx * 0.96, 0.35, 0.0), Vector3(0.08, 0.09, 1.18), _mat_neon)

	# Front dark radiator grille + iconic glowing circular HALO headlights (O   O)
	_add_box(body_pivot, Vector3(0.0, 0.44, -1.43), Vector3(1.44, 0.34, 0.08), _mat_dark)
	for slat_y in [0.36, 0.44, 0.52]:
		_add_box(body_pivot, Vector3(0.0, slat_y, -1.47), Vector3(0.66, 0.035, 0.04), _mat_gunmetal)
	for hx in [-0.50, 0.50]:
		var halo := MeshInstance3D.new()
		var h_tor := TorusMesh.new()
		h_tor.inner_radius = 0.11
		h_tor.outer_radius = 0.165
		h_tor.rings = 16
		h_tor.ring_segments = 8
		halo.mesh = h_tor
		halo.position = Vector3(hx, 0.46, -1.48)
		halo.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		halo.material_override = _mat_neon
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body_pivot.add_child(halo)

		var core := MeshInstance3D.new()
		var c_cyl := CylinderMesh.new()
		c_cyl.top_radius = 0.09
		c_cyl.bottom_radius = 0.09
		c_cyl.height = 0.05
		c_cyl.radial_segments = 10
		core.mesh = c_cyl
		core.position = Vector3(hx, 0.46, -1.46)
		core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		core.material_override = _mat_headlight
		body_pivot.add_child(core)

	# Heavy Steel Front Bull-Bar Bumper (Muscle V8 / Offroad)
	_bullbar_group = Node3D.new()
	body_pivot.add_child(_bullbar_group)
	_add_box(_bullbar_group, Vector3(0.0, 0.24, -1.58), Vector3(1.42, 0.11, 0.12), _mat_gunmetal)
	_add_box(_bullbar_group, Vector3(0.0, 0.54, -1.58), Vector3(1.18, 0.09, 0.10), _mat_gunmetal)
	_add_box(_bullbar_group, Vector3(-0.34, 0.39, -1.58), Vector3(0.11, 0.42, 0.11), _mat_gunmetal)
	_add_box(_bullbar_group, Vector3(0.34, 0.39, -1.58), Vector3(0.11, 0.42, 0.11), _mat_gunmetal)
	_add_box(_bullbar_group, Vector3(-0.68, 0.37, -1.55), Vector3(0.09, 0.30, 0.10), _mat_gunmetal)
	_add_box(_bullbar_group, Vector3(0.68, 0.37, -1.55), Vector3(0.09, 0.30, 0.10), _mat_gunmetal)

	# Exposed Chrome V8 Supercharger Engine on the Hood (like reference Image 2!)
	_v8_engine_group = Node3D.new()
	_v8_engine_group.position = Vector3(0.0, 0.78, -0.78)
	body_pivot.add_child(_v8_engine_group)
	# Engine block & chrome blower housing
	_add_box(_v8_engine_group, Vector3(0.0, 0.14, 0.0), Vector3(0.62, 0.28, 0.68), _mat_gunmetal)
	_add_box(_v8_engine_group, Vector3(0.0, 0.34, 0.0), Vector3(0.54, 0.22, 0.62), _mat_chrome)
	# Blower air scoop with 3 red intake butterflies
	_add_box(_v8_engine_group, Vector3(0.0, 0.50, -0.02), Vector3(0.56, 0.16, 0.54), _mat_chrome)
	for rx in [-0.15, 0.0, 0.15]:
		var intake := MeshInstance3D.new()
		var ic := CylinderMesh.new()
		ic.top_radius = 0.055
		ic.bottom_radius = 0.055
		ic.height = 0.06
		ic.radial_segments = 10
		intake.mesh = ic
		intake.position = Vector3(rx, 0.50, -0.30)
		intake.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		intake.material_override = _mat_intake_red
		_v8_engine_group.add_child(intake)
	# Front belt pulley
	var pulley := MeshInstance3D.new()
	var pcyl := CylinderMesh.new()
	pcyl.top_radius = 0.11
	pcyl.bottom_radius = 0.11
	pcyl.height = 0.08
	pcyl.radial_segments = 12
	pulley.mesh = pcyl
	pulley.position = Vector3(0.0, 0.24, -0.38)
	pulley.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	pulley.material_override = _mat_dark
	_v8_engine_group.add_child(pulley)
	# 6 angled chrome exhaust header stubs (3 per side)
	for side in [-1.0, 1.0]:
		for ez in [-0.20, 0.0, 0.20]:
			var pipe := MeshInstance3D.new()
			var ep := CylinderMesh.new()
			ep.top_radius = 0.045
			ep.bottom_radius = 0.05
			ep.height = 0.26
			ep.radial_segments = 8
			pipe.mesh = ep
			pipe.position = Vector3(side * 0.38, 0.20, ez)
			pipe.rotation_degrees = Vector3(0.0, 0.0, -side * 32.0)
			pipe.material_override = _mat_chrome
			_v8_engine_group.add_child(pipe)

	# Sport / Muscle / Offroad Cabin with pillars + side mirrors
	_sport_cabin = Node3D.new()
	body_pivot.add_child(_sport_cabin)
	_add_box(_sport_cabin, Vector3(0.0, 0.94, 0.20), Vector3(1.24, 0.46, 1.18), _mat_window)
	_add_box(_sport_cabin, Vector3(0.0, 1.19, 0.24), Vector3(1.16, 0.10, 0.98), _mat_body)
	_add_box(_sport_cabin, Vector3(0.0, 1.25, 0.24), Vector3(0.40, 0.04, 0.98), _mat_secondary)
	# Side mirrors
	_add_box(_sport_cabin, Vector3(-0.74, 0.80, -0.22), Vector3(0.20, 0.12, 0.14), _mat_body)
	_add_box(_sport_cabin, Vector3(0.74, 0.80, -0.22), Vector3(0.20, 0.12, 0.14), _mat_body)

	# Formula style aerodynamic nose + cockpit halo
	_formula_nose = Node3D.new()
	body_pivot.add_child(_formula_nose)
	_add_box(_formula_nose, Vector3(0.0, 0.34, -1.66), Vector3(1.94, 0.14, 0.46), _mat_secondary)
	_add_box(_formula_nose, Vector3(0.0, 0.54, -1.28), Vector3(0.75, 0.32, 0.95), _mat_body)
	_add_box(_formula_nose, Vector3(0.0, 0.82, 0.26), Vector3(0.72, 0.36, 0.95), _mat_window)
	_add_box(_formula_nose, Vector3(0.0, 1.06, 0.48), Vector3(0.42, 0.28, 0.42), _mat_secondary)

	# Offroad roof rack + light bar
	_offroad_rack = Node3D.new()
	body_pivot.add_child(_offroad_rack)
	_add_box(_offroad_rack, Vector3(0.0, 1.32, 0.22), Vector3(1.02, 0.12, 0.88), _mat_dark)
	_add_box(_offroad_rack, Vector3(0.0, 1.40, -0.18), Vector3(0.88, 0.14, 0.14), _mat_headlight)
	_add_box(_offroad_rack, Vector3(0.0, 0.58, 1.52), Vector3(0.64, 0.64, 0.26), _mat_dark)

	_build_roof_accessories()

	# Dual-Blade GT Rear Spoiler with endplates (like reference Image 2!)
	_spoiler_group = Node3D.new()
	body_pivot.add_child(_spoiler_group)
	_add_box(_spoiler_group, Vector3(-0.56, 0.92, 1.18), Vector3(0.10, 0.48, 0.22), _mat_dark)
	_add_box(_spoiler_group, Vector3(0.56, 0.92, 1.18), Vector3(0.10, 0.48, 0.22), _mat_dark)
	_add_box(_spoiler_group, Vector3(0.0, 1.16, 1.24), Vector3(1.76, 0.10, 0.42), _mat_body)
	_add_box(_spoiler_group, Vector3(0.0, 1.22, 1.24), Vector3(0.44, 0.04, 0.44), _mat_secondary)
	_add_box(_spoiler_group, Vector3(-0.90, 1.16, 1.24), Vector3(0.07, 0.34, 0.48), _mat_secondary)
	_add_box(_spoiler_group, Vector3(0.90, 1.16, 1.24), Vector3(0.07, 0.34, 0.48), _mat_secondary)

	# Rear bumper & brake lights
	_add_box(body_pivot, Vector3(0.0, 0.28, 1.44), Vector3(1.58, 0.22, 0.18), _mat_dark)
	_add_box(body_pivot, Vector3(-0.52, 0.52, 1.44), Vector3(0.42, 0.16, 0.08), _mat_brakelight)
	_add_box(body_pivot, Vector3(0.52, 0.52, 1.44), Vector3(0.42, 0.16, 0.08), _mat_brakelight)

	_underglow_mesh = _add_box(body_pivot, Vector3(0.0, 0.14, 0.0), Vector3(1.52, 0.07, 2.45), _mat_neon)
	_underglow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for x_off in [-0.36, 0.36]:
		var flame_holder := Node3D.new()
		flame_holder.position = Vector3(x_off, 0.30, 1.52)
		flame_holder.visible = false
		body_pivot.add_child(flame_holder)
		var f_mi := _add_box(flame_holder, Vector3(0.0, 0.0, 0.38), Vector3(0.24, 0.24, 0.90), _mat_flame)
		f_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flame_nodes.append(flame_holder)

	_wheels_root = Node3D.new()
	_wheels_root.name = "WheelsRoot"
	add_child(_wheels_root)
	_rebuild_wheels()

	_glb_entries.clear()
	_active_glb_style = -1
	_ensure_glb_loaded(body_style)


func _ensure_glb_loaded(style: BodyStyle) -> Dictionary:
	if _glb_entries.has(style):
		return _glb_entries[style]
	var path: String = str(STYLE_GLB_PATHS.get(style, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return {}
	var packed := load(path) as PackedScene
	if packed == null:
		return {}

	var root_node := Node3D.new()
	root_node.name = "BlenderCar_%d" % int(style)
	root_node.scale = Vector3(0.82, 0.82, 0.82)
	root_node.visible = false
	add_child(root_node)

	var bp := Node3D.new()
	bp.name = "GLBBodyPivot"
	root_node.add_child(bp)

	var inst := packed.instantiate()
	bp.add_child(inst)
	_override_glb_materials(inst)

	var pivots: Array[Node3D] = []
	var meshes: Array[Node3D] = []
	var spinners: Array[Node3D] = []
	var wheel_names: Array[String] = ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]
	for wname in wheel_names:
		var wnode := inst.find_child(wname, true, false) as Node3D
		if wnode:
			var wpos := wnode.position
			wnode.owner = null
			wnode.get_parent().remove_child(wnode)
			var pivot := Node3D.new()
			pivot.name = wname + "_Pivot"
			pivot.position = wpos
			root_node.add_child(pivot)
			wnode.position = Vector3.ZERO
			# La llanta gira sobre el centro real de su malla (no sobre el origen del .glb):
			# así no "baila" ni sube y baja al rodar.
			var spinner := Node3D.new()
			spinner.name = wname + "_Spin"
			pivot.add_child(spinner)
			var mi := wnode as MeshInstance3D
			if mi and mi.mesh:
				var ab := mi.get_aabb()
				var c := wnode.transform * (ab.position + ab.size * 0.5)
				# La malla de la llanta (hecha con IA) no es perfectamente redonda: el centro de su
				# caja quedaba hasta 13 cm fuera del eje real y la llanta "saltaba" al girar.
				# Se usa el centro del círculo mínimo que contiene el perfil de la llanta.
				c = _wheel_axle_center(mi, wnode.transform, c)
				c.x = 0.0 # el eje lateral queda donde estaba (solo se centra alto y largo)
				spinner.position = c
				wnode.position = -c
			spinner.add_child(wnode)
			pivots.append(pivot)
			meshes.append(wnode)
			spinners.append(spinner)
	_fix_unround_wheels(pivots, meshes, spinners)

	# Glowing underglow plate under sculpted car
	var ug := _add_box(bp, Vector3(0.0, 0.14, 0.0), Vector3(1.32, 0.05, 2.25), _mat_neon)
	ug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Boost exhaust flames calibrated to this car's rear pipes
	var ex: Vector3 = STYLE_EXHAUST_Z.get(style, Vector3(0.36, 0.50, 1.64))
	for sx in [-1.0, 1.0]:
		var fh := Node3D.new()
		fh.position = Vector3(sx * ex.x, ex.y, ex.z)
		fh.visible = false
		bp.add_child(fh)
		var f_mi := _add_box(fh, Vector3(0.0, 0.0, 0.36), Vector3(0.22, 0.22, 0.84), _mat_flame)
		f_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_flame_nodes.append(fh)

	var entry := {
		"root": root_node,
		"body_pivot": bp,
		"wheel_pivots": pivots,
		"wheel_meshes": meshes,
		"wheel_spinners": spinners,
		"underglow": ug,
		"parts": _build_tuning_parts(style, bp, meshes),
	}
	_glb_entries[style] = entry
	return entry


func _instance_part(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	_override_glb_materials(inst)
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return inst


# Crea (ocultas) las piezas de tuneo de una carrocería; devuelve {bit: [nodos]}.
func _build_tuning_parts(style: BodyStyle, bp: Node3D, wheel_meshes: Array[Node3D]) -> Dictionary:
	var out := {}
	var anchors: Dictionary = STYLE_PART_ANCHORS.get(style, STYLE_PART_ANCHORS[BodyStyle.SPORT])
	for bit in PART_GLB.keys():
		var inst := _instance_part(PART_GLB[bit])
		if inst == null or not anchors.has(bit):
			continue
		var a: Array = anchors[bit]
		inst.position = a[0]
		inst.scale = Vector3.ONE * float(a[1])
		inst.visible = false
		bp.add_child(inst)
		out[bit] = [inst]
	if anchors.has(PART_EXHAUST):
		var ea: Array = anchors[PART_EXHAUST]
		var ep: Vector3 = ea[0]
		var nodes: Array = []
		for sx in [-1.0, 1.0]:
			var inst := _instance_part(EXHAUST_GLB_R if sx > 0.0 else EXHAUST_GLB_L)
			if inst == null:
				continue
			inst.position = Vector3(ep.x * sx, ep.y, ep.z)
			inst.scale = Vector3.ONE * float(ea[1])
			inst.visible = false
			bp.add_child(inst)
			nodes.append(inst)
		out[PART_EXHAUST] = nodes
	var rims: Array = []
	for w in wheel_meshes:
		var mi := w as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var bb := mi.get_aabb()
		var center := bb.get_center()
		# Eje del rin = lado de afuera del carro expresado en el espacio local de la rueda
		# (las mallas de las ruedas vienen giradas distinto según el lado).
		var outward := 1.0 if w.name.ends_with("R") else -1.0
		var axis := (w.transform.basis.inverse() * Vector3(outward, 0.0, 0.0)).normalized()
		var half_w := absf(axis.x) * bb.size.x * 0.5 + absf(axis.y) * bb.size.y * 0.5 + absf(axis.z) * bb.size.z * 0.5
		var dims := [bb.size.x, bb.size.y, bb.size.z]
		dims.sort()
		var radius: float = dims[2] * 0.5
		var inst := _instance_part(RIM_GLB)
		if inst == null:
			continue
		var up := Vector3.UP if absf(axis.y) < 0.9 else Vector3.FORWARD
		var zb := axis.cross(up).normalized()
		var yb := zb.cross(axis).normalized()
		inst.transform = Transform3D(Basis(axis, yb, zb).scaled(Vector3.ONE * radius * 0.68), center + axis * (half_w + 0.012))
		inst.visible = false
		w.add_child(inst)
		rims.append(inst)
	out[PART_RIMS] = rims
	return out


func _apply_tuning_parts() -> void:
	if not _built:
		return
	for st_key in _glb_entries.keys():
		var parts: Dictionary = _glb_entries[st_key].get("parts", {})
		for bit in parts.keys():
			var on := (tuning_parts & int(bit)) != 0
			for n in parts[bit]:
				if is_instance_valid(n):
					n.visible = on


func _override_glb_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			for s_idx in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(s_idx)
				if orig == null:
					continue
				var mname := orig.resource_name
				if mname.begins_with("Mat_EduTex"):
					mi.set_surface_override_material(s_idx, _mat_edu)
				elif mname.begins_with("Mat_Body"):
					mi.set_surface_override_material(s_idx, _mat_body_paint)
				elif mname.begins_with("Mat_Accent"):
					mi.set_surface_override_material(s_idx, _mat_accent_paint)
				elif mname.begins_with("Mat_Secondary"):
					mi.set_surface_override_material(s_idx, _mat_secondary)
				elif mname.begins_with("Mat_Neon"):
					mi.set_surface_override_material(s_idx, _mat_neon)
				elif mname.begins_with("Mat_Rim"):
					mi.set_surface_override_material(s_idx, _mat_rim)
				elif mname.begins_with("Mat_Glass"):
					mi.set_surface_override_material(s_idx, _mat_window)
				elif mname.begins_with("Mat_Brake"):
					mi.set_surface_override_material(s_idx, _mat_brakelight)
				elif mname.begins_with("Mat_Chrome"):
					mi.set_surface_override_material(s_idx, _mat_chrome)
				elif mname.begins_with("Mat_Dark"):
					mi.set_surface_override_material(s_idx, _mat_dark)
				elif mname.begins_with("Mat_Light"):
					mi.set_surface_override_material(s_idx, _mat_headlight)
	for ch in node.get_children():
		_override_glb_materials(ch)


func _build_roof_accessories() -> void:
	_acc_holder = Node3D.new()
	_acc_holder.name = "RoofAccHolder"
	_acc_holder.position = Vector3(0.0, 1.32, 0.22)
	body_pivot.add_child(_acc_holder)

	_acc_siren = Node3D.new()
	_acc_holder.add_child(_acc_siren)
	_add_box(_acc_siren, Vector3(0.0, 0.0, 0.0), Vector3(0.96, 0.10, 0.30), _mat_dark)
	_add_box(_acc_siren, Vector3(-0.26, 0.12, 0.0), Vector3(0.40, 0.18, 0.26), _siren_red_mat)
	_add_box(_acc_siren, Vector3(0.26, 0.12, 0.0), Vector3(0.40, 0.18, 0.26), _siren_blue_mat)

	_acc_turbo = Node3D.new()
	_acc_turbo.position = Vector3(0.0, -0.18, 0.54)
	_acc_holder.add_child(_acc_turbo)
	for x_off in [-0.32, 0.32]:
		var pod := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.19
		cyl.bottom_radius = 0.24
		cyl.height = 0.95
		cyl.radial_segments = 10
		pod.mesh = cyl
		pod.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		pod.position = Vector3(x_off, 0.16, 0.0)
		pod.material_override = _mat_chrome
		_acc_turbo.add_child(pod)

		var glow := MeshInstance3D.new()
		var gc := CylinderMesh.new()
		gc.top_radius = 0.16
		gc.bottom_radius = 0.16
		gc.height = 0.12
		gc.radial_segments = 10
		glow.mesh = gc
		glow.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		glow.position = Vector3(x_off, 0.16, 0.48)
		glow.material_override = _mat_neon
		_acc_turbo.add_child(glow)

	_acc_crown = Node3D.new()
	_acc_holder.add_child(_acc_crown)
	_add_box(_acc_crown, Vector3(0.0, 0.08, 0.0), Vector3(0.72, 0.16, 0.72), _mat_gold)
	for px in [-0.26, 0.0, 0.26]:
		for pz in [-0.26, 0.26]:
			_add_box(_acc_crown, Vector3(px, 0.26, pz), Vector3(0.14, 0.24, 0.14), _mat_gold)


func _rebuild_wheels() -> void:
	if not is_instance_valid(_wheels_root):
		return
	for c in _wheels_root.get_children():
		c.queue_free()
	_wheel_pivots.clear()
	_wheel_meshes.clear()

	var radius := 0.35
	var width := 0.30
	var x_spread := 0.88
	var y_pos := 0.35

	match wheel_style:
		WheelStyle.SPORT:
			radius = 0.36
			width = 0.30
			x_spread = 0.88
			y_pos = 0.36
		WheelStyle.MONSTER:
			radius = 0.52
			width = 0.46
			x_spread = 1.00
			y_pos = 0.50
		WheelStyle.NEON_RING:
			radius = 0.40
			width = 0.36
			x_spread = 0.92
			y_pos = 0.40
		WheelStyle.SLICK_WIDE:
			radius = 0.36
			width = 0.46
			x_spread = 0.94
			y_pos = 0.36

	var wheel_positions := [
		Vector3(-x_spread, y_pos, -0.82),
		Vector3(x_spread, y_pos, -0.82),
		Vector3(-x_spread, y_pos, 0.82),
		Vector3(x_spread, y_pos, 0.82),
	]

	for i in range(wheel_positions.size()):
		var pos: Vector3 = wheel_positions[i]
		var is_left := pos.x < 0.0
		var pivot := Node3D.new()
		pivot.position = pos
		_wheels_root.add_child(pivot)
		_wheel_pivots.append(pivot)

		var spin_node := Node3D.new()
		pivot.add_child(spin_node)
		_wheel_meshes.append(spin_node)

		var tire := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = radius
		cyl.bottom_radius = radius
		cyl.height = width
		cyl.radial_segments = 16
		tire.mesh = cyl
		tire.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		tire.material_override = _mat_dark
		spin_node.add_child(tire)

		var hub := MeshInstance3D.new()
		var hub_cyl := CylinderMesh.new()
		hub_cyl.top_radius = radius * 0.56
		hub_cyl.bottom_radius = radius * 0.56
		hub_cyl.height = width + 0.03
		hub_cyl.radial_segments = 10
		hub.mesh = hub_cyl
		hub.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		hub.material_override = _mat_rim
		spin_node.add_child(hub)

		match wheel_style:
			WheelStyle.SPORT:
				var out_x := -(width * 0.5 + 0.02) if is_left else (width * 0.5 + 0.02)
				_add_box(spin_node, Vector3(out_x, 0.0, 0.0), Vector3(0.03, radius * 1.05, 0.09), _mat_dark)
				_add_box(spin_node, Vector3(out_x, 0.0, 0.0), Vector3(0.03, 0.09, radius * 1.05), _mat_dark)
			WheelStyle.MONSTER:
				for lug in range(8):
					var ang := (float(lug) / 8.0) * TAU
					var l_mi := MeshInstance3D.new()
					var lb := BoxMesh.new()
					lb.size = Vector3(width * 0.92, 0.12, 0.18)
					l_mi.mesh = lb
					l_mi.position = Vector3(0.0, cos(ang) * radius, sin(ang) * radius)
					l_mi.rotation.x = ang
					l_mi.material_override = _mat_dark
					spin_node.add_child(l_mi)
			WheelStyle.NEON_RING:
				var out_x := -(width * 0.5 + 0.01) if is_left else (width * 0.5 + 0.01)
				var ring := MeshInstance3D.new()
				var torus := TorusMesh.new()
				torus.inner_radius = radius * 0.56
				torus.outer_radius = radius * 0.78
				torus.rings = 18
				torus.ring_segments = 8
				ring.mesh = torus
				ring.position = Vector3(out_x, 0.0, 0.0)
				ring.rotation_degrees = Vector3(0.0, 0.0, 90.0)
				ring.material_override = _mat_neon
				ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				spin_node.add_child(ring)
				for lug in range(8):
					var ang := (float(lug) / 8.0) * TAU
					var l_mi := MeshInstance3D.new()
					var lb := BoxMesh.new()
					lb.size = Vector3(width * 0.88, 0.07, 0.13)
					l_mi.mesh = lb
					l_mi.position = Vector3(0.0, cos(ang) * radius, sin(ang) * radius)
					l_mi.rotation.x = ang
					l_mi.material_override = _mat_dark
					spin_node.add_child(l_mi)
			WheelStyle.SLICK_WIDE:
				var out_x := -(width * 0.5 + 0.01) if is_left else (width * 0.5 + 0.01)
				var stripe := MeshInstance3D.new()
				var st_torus := TorusMesh.new()
				st_torus.inner_radius = radius * 0.68
				st_torus.outer_radius = radius * 0.80
				st_torus.rings = 16
				st_torus.ring_segments = 6
				stripe.mesh = st_torus
				stripe.position = Vector3(out_x, 0.0, 0.0)
				stripe.rotation_degrees = Vector3(0.0, 0.0, 90.0)
				stripe.material_override = _mat_secondary
				spin_node.add_child(stripe)


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _make_mat(color: Color, roughness: float, metallic: float, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = energy
	return m
