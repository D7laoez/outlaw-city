extends Node
## Two-process multiplayer test — server side. Stays up until a client connects
## and talks, or two minutes pass (the harness starts the client right after).

var _got_chat := false
var _chat_line := ""
var _peak_players := 0

func _ready() -> void:
	EventBus.net_players_changed.connect(func(list: Array) -> void:
		_peak_players = maxi(_peak_players, list.size())
		print("SERVER_PLAYER_LIST: ", JSON.stringify(list))
	)
	EventBus.chat_message.connect(func(_sender: String, text: String) -> void:
		_got_chat = true
		_chat_line = text
		print("SERVER_CHAT: ", text)
	)
	var ok: bool = NetMgr.host(7788, 8, true)
	print("SERVER_HOST_OK: ", ok)
	var waited := 0.0
	while waited < 120.0:
		await get_tree().create_timer(0.25).timeout
		waited += 0.25
		_peak_players = maxi(_peak_players, NetMgr.players.size())
		if _peak_players >= 2 and _got_chat:
			break
	_peak_players = maxi(_peak_players, NetMgr.players.size())
	var passed: bool = ok and _peak_players >= 2 and _got_chat and _chat_line.contains("session handshake")
	print("SERVER_PLAYERS: ", _peak_players)
	print("SERVER_PLAYERS_PEAK: ", _peak_players)
	print("SERVER_GOT_CHAT: ", _got_chat)
	print("SERVER_CHAT_LINE: ", _chat_line)
	print("SERVER_FINAL_STATUS: ", NetMgr.status)
	print("SERVER_PASS: ", passed)
	await get_tree().create_timer(2.0).timeout
	get_tree().quit(0 if passed else 1)
