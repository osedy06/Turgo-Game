class_name MusicDirector
extends Node

## Música y ambiente de fondo (todo original: tools/generar_audio.sh).
## - Menú y garaje: canción del menú en bucle, sin ambiente.
## - En juego: arranca con la canción del mundo y, al terminar, sigue con otra al azar
##   (nunca repite la misma seguida). Ambiente propio de cada mundo en bucle.
## - Música en el canal "Musica", ambiente en "Ambiente" (Configuración). M pausa la música.

const MUSIC_DIR := "res://assets/audio/musica/"
const AMB_DIR := "res://assets/audio/ambiente/"
const TURBO := "res://assets/audio/musica_carrera.ogg"
const GAME_TRACKS: Array[String] = ["turbo", "desierto", "lava", "hielo", "espacio", "bosque"]
const WORLD_TRACK := {
	"hielo": "hielo", "nieve": "hielo", "lava": "lava", "desierto": "desierto",
	"espacio": "espacio", "futurista": "espacio", "hierba": "bosque", "forestal": "bosque",
	"agua": "turbo", "cielo": "turbo",
}
const WORLD_AMB := {
	"hielo": "hielo", "nieve": "hielo", "lava": "lava", "desierto": "desierto",
	"espacio": "espacio", "futurista": "viento", "hierba": "bosque", "forestal": "bosque",
	"agua": "agua", "cielo": "viento",
}
const MUSIC_DB := -9.0
const AMB_DB := -14.0
const FADE := 1.6

var main_ref: Node = null
var paused := false
var _mus: Array[AudioStreamPlayer] = []
var _cur := 0
var _amb: Array[AudioStreamPlayer] = []
var _amb_cur := 0
var _track := ""
var _amb_name := ""
var _in_game := false
var _world := ""
var _check_t := 0.0
var _cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in range(2):
		var p := AudioStreamPlayer.new()
		p.name = "Music%d" % i
		p.bus = "Musica"
		p.volume_db = -80.0
		p.finished.connect(_on_track_finished.bind(i))
		add_child(p)
		_mus.append(p)
		var a := AudioStreamPlayer.new()
		a.name = "Ambiente%d" % i
		a.bus = "Ambiente"
		a.volume_db = -80.0
		add_child(a)
		_amb.append(a)
	_play_track("menu")


func _process(delta: float) -> void:
	_check_t -= delta
	if _check_t > 0.0 or not is_instance_valid(main_ref):
		return
	_check_t = 0.4
	var st: int = int(main_ref.get("state"))
	var in_game: bool = st != 0 and st != 1 # MENU, GARAGE
	var world: String = str(main_ref.get("active_season"))
	if in_game == _in_game and world == _world:
		return
	_in_game = in_game
	_world = world
	if in_game:
		_play_track(str(WORLD_TRACK.get(world, "turbo")))
		_play_amb(str(WORLD_AMB.get(world, "viento")))
	else:
		_play_track("menu")
		_play_amb("")


func toggle_pause() -> bool:
	paused = not paused
	for p in _mus:
		p.stream_paused = paused
	return paused


func current_track() -> String:
	return _track


func _load(path: String, loop: bool) -> AudioStream:
	if _cache.has(path):
		return _cache[path]
	if not ResourceLoader.exists(path):
		return null
	var st := load(path) as AudioStreamOggVorbis
	if st == null:
		return null
	st.loop = loop
	_cache[path] = st
	return st


func _track_path(name: String) -> String:
	return TURBO if name == "turbo" else MUSIC_DIR + name + ".ogg"


func _play_track(name: String) -> void:
	if name == _track and _mus[_cur].playing:
		return
	# El menú suena en bucle; las del juego terminan y pasan a otra
	var st := _load(_track_path(name), name == "menu")
	if st == null:
		return
	_track = name
	var old := _mus[_cur]
	_cur = 1 - _cur
	var p := _mus[_cur]
	p.stream = st
	p.volume_db = -30.0
	p.play()
	p.stream_paused = paused
	create_tween().tween_property(p, "volume_db", MUSIC_DB, FADE)
	if old.playing:
		var tw_out := create_tween()
		tw_out.tween_property(old, "volume_db", -60.0, FADE)
		tw_out.tween_callback(old.stop)


func _on_track_finished(idx: int) -> void:
	if idx != _cur or not _in_game:
		return
	var pool: Array[String] = []
	for t in GAME_TRACKS:
		if t != _track:
			pool.append(t)
	_track = "" # deja que _play_track arranque la siguiente
	_play_track(pool[randi() % pool.size()])


func _play_amb(name: String) -> void:
	if name == _amb_name:
		return
	_amb_name = name
	var old := _amb[_amb_cur]
	if old.playing:
		var tw_out := create_tween()
		tw_out.tween_property(old, "volume_db", -60.0, FADE)
		tw_out.tween_callback(old.stop)
	if name == "":
		return
	var st := _load(AMB_DIR + "amb_" + name + ".ogg", true)
	if st == null:
		return
	_amb_cur = 1 - _amb_cur
	var a := _amb[_amb_cur]
	a.stream = st
	a.volume_db = -40.0
	a.play(randf() * 20.0)
	create_tween().tween_property(a, "volume_db", AMB_DB, FADE * 1.5)
