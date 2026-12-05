extends Node

func _ready() -> void:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client("127.0.0.1", 7790)
	print("RAW_CLIENT_CREATE: ", err, " (", error_string(err), ")")
	multiplayer.multiplayer_peer = peer
	for i in 40:
		await get_tree().create_timer(0.1).timeout
		if peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			break
	print("RAW_CLIENT_STATUS: ", peer.get_connection_status())
	print("RAW_CLIENT_PEERS: ", multiplayer.get_peers())
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(0)
