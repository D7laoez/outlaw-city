extends Node

func _ready() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(7790, 8)
	print("RAW_SERVER_CREATE: ", err, " (", error_string(err), ")")
	multiplayer.multiplayer_peer = peer
	print("RAW_SERVER_STATUS: ", peer.get_connection_status())
	await get_tree().create_timer(20.0).timeout
	print("RAW_SERVER_PEERS: ", multiplayer.get_peers())
	get_tree().quit(0)
