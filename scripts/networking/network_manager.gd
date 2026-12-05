extends Node
## ENet session layer. Server-authoritative for purchases, chat, transforms and
## race submissions. Offline play never touches this node.

enum Mode { OFFLINE, HOST, CLIENT }
enum Status { OFFLINE, HOSTING, CONNECTING, CONNECTED }

const DEFAULT_PORT := 7777
const MAX_PLAYERS := 8

var mode: Mode = Mode.OFFLINE
var status: Status = Status.OFFLINE
var players: Dictionary = {}
var dedicated := false
var port := DEFAULT_PORT
var last_error := ""

var _last_send := 0.0
var _state_rates: Dictionary = {}
var _leaderboards: Dictionary = {}

func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)

func is_online() -> bool:
	return mode != Mode.OFFLINE

func is_server() -> bool:
	return mode == Mode.HOST

func is_client() -> bool:
	return mode == Mode.CLIENT

func host(p := DEFAULT_PORT, max_players := MAX_PLAYERS, is_dedicated := false) -> bool:
	leave(false)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(p, max_players)
	if err != OK:
		last_error = "Cannot host on port %d (%s)" % [p, error_string(err)]
		EventBus.notification.emit(last_error, "error")
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.HOST
	dedicated = is_dedicated
	port = p
	players = {1: {"name": Game.player_name if not is_dedicated else "SERVER", "level": Game.level}}
	status = Status.HOSTING
	EventBus.net_status_changed.emit("Hosting on port %d" % p)
	_emit_players()
	print("[NET] Hosting on %d (max %d)" % [p, max_players])
	return true

func join(address: String, p := DEFAULT_PORT) -> bool:
	leave(false)
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address, p)
	if err != OK:
		last_error = "Cannot connect to %s:%d (%s)" % [address, p, error_string(err)]
		EventBus.notification.emit(last_error, "error")
		return false
	multiplayer.multiplayer_peer = peer
	mode = Mode.CLIENT
	port = p
	status = Status.CONNECTING
	EventBus.net_status_changed.emit("Connecting to %s:%d" % [address, p])
	print("[NET] Connecting to %s:%d" % [address, p])
	return true

func leave(notify := true) -> void:
	if mode != Mode.OFFLINE:
		if multiplayer.multiplayer_peer:
			multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = null
	mode = Mode.OFFLINE
	status = Status.OFFLINE
	dedicated = false
	players.clear()
	_leaderboards.clear()
	if notify:
		EventBus.net_status_changed.emit("Offline")
		EventBus.net_players_changed.emit([])
		print("[NET] Disconnected")

func player_list() -> Array:
	var arr := []
	for id in players.keys():
		var p: Dictionary = players[id]
		arr.append({"id": int(id), "name": str(p.get("name", "Player")), "level": int(p.get("level", 1)), "host": int(id) == 1})
	arr.sort_custom(func(a, b): return a["id"] < b["id"])
	return arr

func _emit_players() -> void:
	EventBus.net_players_changed.emit(player_list())

# --- Connection callbacks ---------------------------------------------------

func _on_peer_connected(id: int) -> void:
	if not multiplayer.is_server():
		return
	players[id] = {"name": "Player %d" % id, "level": 1}
	print("[NET] Peer connected: %d" % id)
	_sync_players()

func _on_peer_disconnected(id: int) -> void:
	players.erase(id)
	EventBus.remote_player_despawned.emit(id)
	_sync_players()
	if multiplayer.is_server():
		print("[NET] Peer disconnected: %d" % id)

func _on_connected_to_server() -> void:
	status = Status.CONNECTED
	EventBus.net_status_changed.emit("Connected")
	_rpc_hello.rpc_id(1, Game.player_name, Game.level)

func _on_connection_failed() -> void:
	last_error = "Connection failed"
	EventBus.notification.emit(last_error, "error")
	leave()

func _on_server_disconnected() -> void:
	EventBus.notification.emit("Disconnected from host.", "warning")
	leave()

# --- Lobby ------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(pname: String, plevel: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	players[id] = {"name": pname.strip_edges().substr(0, 24), "level": clampi(plevel, 1, Game.MAX_LEVEL)}
	_sync_players()

func _sync_players() -> void:
	_emit_players()
	if multiplayer.is_server():
		_rpc_players.rpc(players)

@rpc("authority", "call_remote", "reliable")
func _rpc_players(list: Dictionary) -> void:
	players = list.duplicate(true)
	_emit_players()

func start_session() -> void:
	if not is_server():
		return
	_rpc_session_start.rpc()
	Game.new_game()
	Game.start_world()
	EventBus.notification.emit("Session started.", "success")

@rpc("authority", "call_remote", "reliable")
func _rpc_session_start() -> void:
	if Game.state == Game.State.MENU:
		Game.new_game()
		Game.start_world()
	else:
		EventBus.notification.emit("Host started the session.", "info")

# --- Chat -------------------------------------------------------------------

func send_chat(text: String) -> void:
	var clean := _sanitize(text)
	if clean == "":
		return
	if is_client():
		_rpc_chat_request.rpc_id(1, clean)
	elif is_server():
		_broadcast_chat(1, clean)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_chat_request(text: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var sender := str(players.get(id, {}).get("name", "Player"))
	_broadcast_chat(id, "%s: %s" % [sender, _sanitize(text)])

func _broadcast_chat(_id: int, line: String) -> void:
	EventBus.chat_message.emit("", line)
	if multiplayer.is_server():
		_rpc_chat.rpc(line)

@rpc("authority", "call_remote", "reliable")
func _rpc_chat(line: String) -> void:
	EventBus.chat_message.emit("", line)

func _sanitize(text: String) -> String:
	var t := text.replace("\n", " ").strip_edges()
	if t.length() > 180:
		t = t.substr(0, 180)
	return t

# --- Purchases (server validated) ------------------------------------------

func request_purchase(kind: String, id: String) -> void:
	if not is_client():
		return
	_rpc_request_purchase.rpc_id(1, kind, id)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_request_purchase(kind: String, id: String) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	var ok := false
	match kind:
		"vehicle":
			ok = Data.vehicle_spec(id) != null and Game.garage.purchase(id)
		"business":
			ok = Data.business_spec(id) != null and Game.businesses.purchase(id)
		"property":
			ok = not Data.property_def(id).is_empty() and Game.properties.purchase(id)
		_:
			ok = false
	_rpc_purchase_result.rpc_id(peer, ok, kind, id)
	if ok:
		_rpc_sync_state.rpc_id(peer, Game.money, Game.garage.to_dict(), Game.businesses.to_dict(), Game.properties.to_dict())

@rpc("authority", "call_remote", "reliable")
func _rpc_sync_state(wallet: int, garage: Dictionary, businesses: Dictionary, properties: Dictionary) -> void:
	Game.money = maxi(0, wallet)
	if typeof(garage) == TYPE_DICTIONARY:
		Game.garage.from_dict(garage)
	if typeof(businesses) == TYPE_DICTIONARY:
		Game.businesses.from_dict(businesses)
	if typeof(properties) == TYPE_DICTIONARY:
		Game.properties.from_dict(properties)
	EventBus.money_changed.emit(Game.money)
	EventBus.notification.emit("Account synced from server.", "success")

@rpc("authority", "call_remote", "reliable")
func _rpc_purchase_result(ok: bool, kind: String, id: String) -> void:
	EventBus.notification.emit(("Purchase approved: %s" if ok else "Purchase rejected: %s") % id, "success" if ok else "error")
	EventBus.purchase_completed.emit(kind, id, 0)

# --- Transforms -------------------------------------------------------------

func broadcast_transform(pos: Vector3, rot_y: float, vehicle_uid: String) -> void:
	if not is_online():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_send < 0.1:
		return
	_last_send = now
	if is_client():
		_rpc_state.rpc_id(1, pos, rot_y, vehicle_uid)
	else:
		_relay_state(1, pos, rot_y, vehicle_uid)

@rpc("any_peer", "call_remote", "unreliable")
func _rpc_state(pos: Vector3, rot_y: float, vehicle_uid: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var now := Time.get_ticks_msec() / 1000.0
	var window := float(_state_rates.get(id, 0.0))
	if now - window < 0.03:
		return
	_state_rates[id] = now
	if pos.x < 0 or pos.x > 2600 or pos.z < 0 or pos.z > 2600 or pos.y < -10 or pos.y > 400:
		return
	EventBus.remote_state.emit(id, {"pos": pos, "rot": rot_y, "vehicle": vehicle_uid})
	_relay_state(id, pos, rot_y, vehicle_uid)

func _relay_state(id: int, pos: Vector3, rot_y: float, vehicle_uid: String) -> void:
	for pid in multiplayer.get_peers():
		if pid != id:
			_rpc_remote_state.rpc_id(pid, id, pos, rot_y, vehicle_uid)

@rpc("authority", "call_remote", "unreliable")
func _rpc_remote_state(id: int, pos: Vector3, rot_y: float, vehicle_uid: String) -> void:
	EventBus.remote_state.emit(id, {"pos": pos, "rot": rot_y, "vehicle": vehicle_uid})

# --- Race results -----------------------------------------------------------

func submit_race_result(race_id: String, total_time: float, position: int) -> void:
	if not is_online():
		return
	if is_client():
		_rpc_race_result.rpc_id(1, race_id, total_time, position)
	else:
		_record_result(1, race_id, total_time, position)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_race_result(race_id: String, total_time: float, position: int) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if Data.race_def(race_id) == null:
		return
	if total_time < 8.0 or total_time > 3600.0 or position < 1 or position > 8:
		return
	_record_result(id, race_id, total_time, position)

func _record_result(id: int, race_id: String, total_time: float, position: int) -> void:
	if not _leaderboards.has(race_id):
		_leaderboards[race_id] = []
	_leaderboards[race_id].append({"peer": id, "time": total_time, "position": position})
	_leaderboards[race_id].sort_custom(func(a, b): return a["time"] < b["time"])
	EventBus.notification.emit("Race result recorded (%s, P%d, %.1fs)." % [race_id, position, total_time], "info")

func leaderboard(race_id: String) -> Array:
	return _leaderboards.get(race_id, []).duplicate(true)
