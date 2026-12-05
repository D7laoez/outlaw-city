class_name MultiplayerPanel
extends Control
## Lobby: host/join, player list, chat and session start. ENet only.

signal closed

var _status_lbl: Label
var _players_box: VBoxContainer
var _chat_log: RichTextLabel
var _chat_input: LineEdit
var _start_btn: Button
var _host_btn: Button
var _join_btn: Button
var _name_input: LineEdit
var _ip_input: LineEdit

func _ready() -> void:
	theme = UIFactory.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIFactory.dim_overlay(self)
	var p := UIFactory.modal(self, 700)
	var v := UIFactory.vbox(10)
	p.add_child(v)

	var head := UIFactory.hbox()
	var t := UIFactory.title("MULTIPLAYER", 28)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	_status_lbl = UIFactory.label("Offline", 13, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	head.add_child(_status_lbl)
	v.add_child(head)
	v.add_child(UIFactory.label("ENet · 8 player sessions · server-authoritative purchases and results", 12, UIFactory.MUTED))
	v.add_child(UIFactory.hline())

	var form := UIFactory.hbox(10)
	var name_col := UIFactory.vbox(4)
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_col.add_child(UIFactory.label("CALLSIGN", 11, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	_name_input = LineEdit.new()
	_name_input.text = Game.player_name
	_name_input.max_length = 24
	_name_input.placeholder_text = "Callsign"
	name_col.add_child(_name_input)
	form.add_child(name_col)

	var ip_col := UIFactory.vbox(4)
	ip_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip_col.add_child(UIFactory.label("HOST ADDRESS", 11, UIFactory.MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	_ip_input = LineEdit.new()
	_ip_input.text = "127.0.0.1"
	_ip_input.placeholder_text = "127.0.0.1"
	ip_col.add_child(_ip_input)
	form.add_child(ip_col)
	v.add_child(form)

	var actions := UIFactory.hbox(8)
	_host_btn = UIFactory.button("HOST SESSION", true, 44)
	_host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_host_btn.pressed.connect(_on_host)
	actions.add_child(_host_btn)
	_join_btn = UIFactory.button("JOIN", false, 44)
	_join_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_join_btn.pressed.connect(_on_join)
	actions.add_child(_join_btn)
	_start_btn = UIFactory.button("START SESSION", true, 44)
	_start_btn.visible = false
	_start_btn.pressed.connect(_on_start)
	actions.add_child(_start_btn)
	v.add_child(actions)

	var cols := UIFactory.hbox(20)
	v.add_child(cols)
	var left := UIFactory.vbox(8)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left)
	left.add_child(UIFactory.label("PLAYERS", 11, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	_players_box = UIFactory.vbox(4)
	left.add_child(_players_box)
	left.add_child(UIFactory.label("Host must start the session. Clients spawn into Novara once the host confirms.", 12, UIFactory.MUTED))
	var right := UIFactory.vbox(8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UIFactory.label("CHAT", 11, UIFactory.ACCENT, HORIZONTAL_ALIGNMENT_LEFT, true))
	_chat_log = RichTextLabel.new()
	_chat_log.bbcode_enabled = true
	_chat_log.scroll_following = true
	_chat_log.custom_minimum_size = Vector2(0, 130)
	_chat_log.add_theme_font_size_override("normal_font_size", 13)
	right.add_child(_chat_log)
	_chat_input = LineEdit.new()
	_chat_input.placeholder_text = "Message…"
	_chat_input.text_submitted.connect(_send_chat)
	right.add_child(_chat_input)

	var bottom := UIFactory.hbox(10)
	var close := UIFactory.button("BACK", false, 44)
	close.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close.pressed.connect(_close)
	bottom.add_child(close)
	var leave := UIFactory.button("LEAVE SESSION", false, 44)
	leave.pressed.connect(func() -> void:
		NetMgr.leave()
		_refresh_status("Offline")
		_start_btn.visible = false
	)
	bottom.add_child(leave)
	v.add_child(bottom)

	EventBus.net_status_changed.connect(_refresh_status)
	EventBus.net_players_changed.connect(_refresh_players)
	EventBus.chat_message.connect(_on_chat)
	_refresh_players(NetMgr.player_list())

func _on_host() -> void:
	Game.player_name = _name_input.text.strip_edges().substr(0, 24)
	if Game.player_name == "":
		Game.player_name = "Host"
	if NetMgr.host(7777, 8, false):
		_refresh_status("Hosting on port 7777")
		_start_btn.visible = true

func _on_join() -> void:
	Game.player_name = _name_input.text.strip_edges().substr(0, 24)
	if Game.player_name == "":
		Game.player_name = "Runner"
	var ip := _ip_input.text.strip_edges()
	if ip == "":
		ip = "127.0.0.1"
	NetMgr.join(ip, 7777)

func _on_start() -> void:
	NetMgr.start_session()

func _refresh_status(text: String) -> void:
	if _status_lbl:
		_status_lbl.text = text

func _refresh_players(list: Array) -> void:
	if not _players_box:
		return
	UIFactory.clear(_players_box)
	if list.is_empty():
		var l := UIFactory.label("No players connected.", 13, UIFactory.MUTED)
		_players_box.add_child(l)
		return
	for p in list:
		var row := UIFactory.hbox(8)
		row.add_child(UIFactory.chip("HOST" if p.get("host", false) else "P%d" % int(p.get("id", 0)), UIFactory.ACCENT if p.get("host", false) else UIFactory.MUTED))
		row.add_child(UIFactory.label(str(p.get("name", "Player")), 14))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(sp)
		row.add_child(UIFactory.label("Lv %d" % int(p.get("level", 1)), 12, UIFactory.MUTED))
		_players_box.add_child(row)

func _send_chat(text: String) -> void:
	NetMgr.send_chat(text)
	_chat_input.text = ""

func _on_chat(_sender: String, text: String) -> void:
	_chat_log.append_text("[color=#8b93a3]»[/color] " + text + "\n")

func _close() -> void:
	if NetMgr.is_online() and not NetMgr.dedicated:
		NetMgr.leave()
	closed.emit()
