extends Node
## Global, payload-free event channel. Systems talk through this instead of
## holding references to each other. Nothing here owns state.

signal notification(text: String, kind: String)
signal money_changed(value: int)
signal reputation_changed(track: String, value: int)
signal level_changed(level: int, xp: int, xp_max: int)
signal day_changed(day: int)

signal player_spawned(player: Node)
signal player_moved(position: Vector3)
signal player_entered_vehicle(vehicle: Node)
signal player_exited_vehicle(vehicle: Node)
signal interaction_available(text: String, target: Node)
signal interaction_cleared

signal location_entered(location_id: String, label: String)
signal purchase_completed(kind: String, id: String, price: int)
signal race_started(race_id: String)
signal race_finished(race_id: String, position: int, total_time: float)
signal race_failed(race_id: String)
signal mission_completed(mission_id: String)
signal mission_progress(mission_id: String, text: String)
signal wanted_level_changed(level: int)
signal business_income(amount: int, business_name: String)
signal sector_loaded(coord: Vector2i)
signal sector_unloaded(coord: Vector2i)
signal sector_changed(coord: Vector2i)

signal net_status_changed(status: String)
signal net_players_changed(players: Array)
signal chat_message(sender: String, text: String)
signal remote_player_spawned(peer_id: int)
signal remote_player_despawned(peer_id: int)
signal remote_state(peer_id: int, data: Dictionary)
