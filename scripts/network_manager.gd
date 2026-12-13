class_name NetworkManager
extends Node

signal room_state_changed(players: Array[Dictionary], config: Dictionary, is_host: bool)
signal connection_status_changed(status_text: String, connected: bool, is_host: bool)
signal remote_match_start_requested(config: Dictionary)
signal remote_car_state_received(slot_index: int, pos: Vector3, rot_y: float, vel: Vector3, steer: float, drifting: bool, boosting: bool)
signal remote_build_piece_committed(piece_id: String)
signal remote_race_event(kind: String, slot_index: int, value: float)

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 8

var is_online: bool = false
var is_host: bool = false
var my_slot_index: int = 0
var local_player_name: String = "Piloto 1"
var local_appearance: Dictionary = {}

# Array of 8 slot dictionaries: { "slot": 0..7, "peer_id": int (0=Bot), "name": String, "ready": bool, "appearance": Dictionary }
var room_slots: Array[Dictionary] = []
var room_config: Dictionary = {
	"mode": "random_circuit", # "gta_parkour", "random_circuit" (Carrera), "parking_chaos"
	"length": 24,
	"tracks": 3,
	"style": "balanced",
	"season": "cielo",
	"seed": 4829,
}

var _peer: ENetMultiplayerPeer = null


func _ready() -> void:
	_init_empty_slots()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _init_empty_slots() -> void:
	room_slots.clear()
	for i in range(MAX_PLAYERS):
		room_slots.append({
			"slot": i,
			"peer_id": 0,
			"name": "Espacio vacío",
			"ready": true,
			"appearance": {},
		})


# Código de sala: la IP de la red local del anfitrión escrita en 7 letras/números
# (base 32 sin letras confusas). Ej.: 192.168.1.34 → "TC-60N0-0H2".
const CODE_ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ"


static func ip_to_room_code(ip: String) -> String:
	var parts := ip.split(".")
	if parts.size() != 4:
		return ""
	var v := 0
	for p in parts:
		v = (v << 8) | (int(p) & 255)
	var out := ""
	for _i in range(7):
		out = CODE_ALPHABET[v & 31] + out
		v >>= 5
	return "TC-%s-%s" % [out.substr(0, 4), out.substr(4, 3)]


static func room_code_to_ip(code: String) -> String:
	var c := code.strip_edges().to_upper().replace("TC", "").replace("-", "").replace(" ", "")
	c = c.replace("O", "0").replace("I", "1").replace("L", "1")
	if c.length() != 7:
		return ""
	var v := 0
	for ch in c:
		var d := CODE_ALPHABET.find(ch)
		if d < 0:
			return ""
		v = (v << 5) | d
	return "%d.%d.%d.%d" % [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]


func get_room_code() -> String:
	return ip_to_room_code(get_local_lan_ip())


# El jugador cambió de carro en la sala: se lo cuenta al anfitrión.
func update_local_appearance(appearance: Dictionary) -> void:
	local_appearance = appearance.duplicate()
	if not is_online:
		return
	if is_host:
		room_slots[0]["appearance"] = local_appearance.duplicate()
		_rpc_sync_room.rpc(room_slots, room_config)
		room_state_changed.emit(room_slots, room_config, true)
	else:
		_rpc_client_appearance.rpc_id(1, local_appearance)


@rpc("any_peer", "reliable")
func _rpc_client_appearance(appearance: Dictionary) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	for i in range(MAX_PLAYERS):
		if int(room_slots[i]["peer_id"]) == sender_id:
			room_slots[i]["appearance"] = appearance
	_rpc_sync_room.rpc(room_slots, room_config)
	room_state_changed.emit(room_slots, room_config, true)


func get_local_lan_ip() -> String:
	for addr in IP.get_local_addresses():
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			return addr
	return "127.0.0.1"


func host_room(p_name: String, appearance: Dictionary, port: int = DEFAULT_PORT) -> bool:
	leave_room()
	local_player_name = p_name.strip_edges()
	if local_player_name.is_empty():
		local_player_name = "Anfitrión"
	local_appearance = appearance.duplicate()

	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		connection_status_changed.emit("Error al abrir puerto %d (código %d)" % [port, err], false, false)
		return false

	multiplayer.multiplayer_peer = _peer
	is_online = true
	is_host = true
	my_slot_index = 0
	_init_empty_slots()
	room_slots[0] = {
		"slot": 0,
		"peer_id": 1,
		"name": local_player_name,
		"ready": true,
		"appearance": local_appearance.duplicate(),
	}

	var lan_ip := get_local_lan_ip()
	connection_status_changed.emit("Sala activa  •  IP LAN: %s:%d  (Local: 127.0.0.1:%d)" % [lan_ip, port, port], true, true)
	room_state_changed.emit(room_slots, room_config, true)
	return true


func join_room(ip_address: String, p_name: String, appearance: Dictionary, port: int = DEFAULT_PORT) -> bool:
	leave_room()
	local_player_name = p_name.strip_edges()
	if local_player_name.is_empty():
		local_player_name = "Invitado"
	local_appearance = appearance.duplicate()

	var target_ip := ip_address.strip_edges()
	if target_ip.is_empty():
		target_ip = "127.0.0.1"

	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(target_ip, port)
	if err != OK:
		connection_status_changed.emit("No se pudo conectar a %s:%d" % [target_ip, port], false, false)
		return false

	multiplayer.multiplayer_peer = _peer
	is_online = true
	is_host = false
	connection_status_changed.emit("Conectando a %s:%d..." % [target_ip, port], false, false)
	return true


func leave_room() -> void:
	if _peer != null:
		_peer.close()
		_peer = null
	multiplayer.multiplayer_peer = null
	is_online = false
	is_host = false
	my_slot_index = 0
	_init_empty_slots()
	connection_status_changed.emit("Desconectado (Modo Local)", false, false)
	room_state_changed.emit(room_slots, room_config, false)


func update_room_config(new_config: Dictionary) -> void:
	room_config = new_config.duplicate()
	if is_online and is_host:
		_rpc_sync_room.rpc(room_slots, room_config)
	room_state_changed.emit(room_slots, room_config, is_host)


func toggle_local_ready() -> void:
	if not is_online:
		return
	if is_host:
		room_slots[0]["ready"] = not room_slots[0]["ready"]
		_rpc_sync_room.rpc(room_slots, room_config)
		room_state_changed.emit(room_slots, room_config, true)
	else:
		_rpc_client_toggle_ready.rpc_id(1)


func host_start_match() -> void:
	if not is_online or not is_host:
		return
	if int(room_config.get("seed", 0)) == 0:
		room_config["seed"] = randi_range(1000, 99999)
	_rpc_sync_room.rpc(room_slots, room_config)
	_rpc_start_match.rpc(room_config)


func broadcast_car_state(slot_index: int, pos: Vector3, rot_y: float, vel: Vector3, steer: float, drifting: bool, boosting: bool) -> void:
	if not is_online:
		return
	_rpc_car_state.rpc(slot_index, pos, rot_y, vel, steer, drifting, boosting)


func broadcast_build_piece(piece_id: String) -> void:
	if not is_online:
		return
	_rpc_build_piece.rpc(piece_id)


func _on_peer_connected(_peer_id: int) -> void:
	# Client will send its registration RPC upon connected_to_server
	pass


func _on_peer_disconnected(peer_id: int) -> void:
	if not is_host:
		return
	for i in range(MAX_PLAYERS):
		if int(room_slots[i]["peer_id"]) == peer_id:
			room_slots[i] = {
				"slot": i,
				"peer_id": 0,
				"name": "Espacio vacío",
				"ready": true,
				"appearance": {},
			}
	_rpc_sync_room.rpc(room_slots, room_config)
	room_state_changed.emit(room_slots, room_config, true)


func _on_connected_to_server() -> void:
	connection_status_changed.emit("¡Conectado a la sala! Esperando al anfitrión...", true, false)
	_rpc_register_client.rpc_id(1, local_player_name, local_appearance)


func _on_connection_failed() -> void:
	leave_room()
	connection_status_changed.emit("No se encontró ninguna sala en esa IP/Puerto.", false, false)


func _on_server_disconnected() -> void:
	leave_room()
	connection_status_changed.emit("El anfitrión cerró la sala.", false, false)


@rpc("any_peer", "reliable")
func _rpc_register_client(p_name: String, appearance: Dictionary) -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	var assigned := -1
	for i in range(1, MAX_PLAYERS):
		if int(room_slots[i]["peer_id"]) == 0:
			assigned = i
			break
	if assigned == -1:
		return
	room_slots[assigned] = {
		"slot": assigned,
		"peer_id": sender_id,
		"name": p_name,
		"ready": false,
		"appearance": appearance,
	}
	_rpc_assign_slot.rpc_id(sender_id, assigned)
	_rpc_sync_room.rpc(room_slots, room_config)
	room_state_changed.emit(room_slots, room_config, true)


@rpc("authority", "reliable")
func _rpc_assign_slot(slot_idx: int) -> void:
	my_slot_index = slot_idx


@rpc("any_peer", "reliable")
func _rpc_client_toggle_ready() -> void:
	if not is_host:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	for i in range(MAX_PLAYERS):
		if int(room_slots[i]["peer_id"]) == sender_id:
			room_slots[i]["ready"] = not room_slots[i]["ready"]
			break
	_rpc_sync_room.rpc(room_slots, room_config)
	room_state_changed.emit(room_slots, room_config, true)


@rpc("authority", "reliable")
func _rpc_sync_room(slots_data: Array, cfg: Dictionary) -> void:
	room_slots.clear()
	for s in slots_data:
		room_slots.append(s)
	room_config = cfg.duplicate()
	room_state_changed.emit(room_slots, room_config, is_host)


@rpc("authority", "call_local", "reliable")
func _rpc_start_match(cfg: Dictionary) -> void:
	room_config = cfg.duplicate()
	remote_match_start_requested.emit(room_config)


func _sender_controls_slot(sender_id: int, slot_index: int) -> bool:
	# Un jugador solo puede mover su propio carro; el host (id 1) además mueve a los bots.
	if slot_index < 0 or slot_index >= room_slots.size():
		return false
	var owner_peer := int(room_slots[slot_index].get("peer_id", 0))
	if owner_peer == sender_id:
		return true
	return sender_id == 1 and owner_peer == 0


@rpc("any_peer", "unreliable_ordered")
func _rpc_car_state(slot_index: int, pos: Vector3, rot_y: float, vel: Vector3, steer: float, drifting: bool, boosting: bool) -> void:
	if not _sender_controls_slot(multiplayer.get_remote_sender_id(), slot_index):
		return
	remote_car_state_received.emit(slot_index, pos, rot_y, vel, steer, drifting, boosting)


func broadcast_race_event(kind: String, slot_index: int, value: float = 0.0) -> void:
	if not is_online or multiplayer.multiplayer_peer == null:
		return
	_rpc_race_event.rpc(kind, slot_index, value)


@rpc("any_peer", "reliable")
func _rpc_race_event(kind: String, slot_index: int, value: float) -> void:
	var sender := multiplayer.get_remote_sender_id()
	match kind:
		"fell":
			# Cada jugador informa sus propias caídas (el host las de los bots).
			if not _sender_controls_slot(sender, slot_index):
				return
		_:
			# Llegadas, puntos de parqueo y fin de ronda: solo el host decide.
			if sender != 1:
				return
	remote_race_event.emit(kind, slot_index, value)


@rpc("authority", "reliable")
func _rpc_build_piece(piece_id: String) -> void:
	remote_build_piece_committed.emit(piece_id)
