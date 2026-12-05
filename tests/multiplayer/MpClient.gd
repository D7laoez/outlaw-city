extends Node
## Two-process multiplayer test — client side.

var _got_chat := false

func _ready() -> void:
	EventBus.chat_message.connect(func(_sender: String, text: String) -> void:
		_got_chat = true
		print("CLIENT_CHAT: ", text)
	)
	await get_tree().create_timer(2.0).timeout
	var ok: bool = NetMgr.join("127.0.0.1", 7788)
	print("CLIENT_JOIN_OK: ", ok)
	var waited := 0.0
	while waited < 15.0 and NetMgr.status != NetMgr.Status.CONNECTED:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
	var connected: bool = NetMgr.status == NetMgr.Status.CONNECTED
	var peers: Array = multiplayer.get_peers()
	var plist: Array = NetMgr.player_list()
	print("CLIENT_STATUS: ", NetMgr.status)
	print("CLIENT_PEERS: ", peers)
	print("CLIENT_PLAYERS: ", JSON.stringify(plist))
	print("CLIENT_PLAYERS_COUNT: ", plist.size())
	if connected:
		NetMgr.send_chat("session handshake")
		await get_tree().create_timer(2.0).timeout
	var passed: bool = ok and connected and peers.size() >= 1 and plist.size() >= 2 and _got_chat
	print("CLIENT_GOT_CHAT: ", _got_chat)
	print("CLIENT_PASS: ", passed)
	NetMgr.leave()
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if passed else 1)
