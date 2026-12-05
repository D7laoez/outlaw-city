# MULTIPLAYER SETUP — OUTLAW CITY

## Status: IMPLEMENTED — NOT TESTED

`NetMgr` (`scripts/networking/network_manager.gd`) implements the session layer,
but **no host/client session has been run**, locally or across machines. Treat
every claim below as "code exists", not "works".

## Design

* Transport: ENet, `MAX_PLAYERS = 8` by default, port 7777.
* Modes: OFFLINE (default), HOST (server authoritative), CLIENT.
* Offline play never touches `NetMgr`, so single-player has no network
  dependency at all.

## Server authority

| Concern | Handling |
|---|---|
| Purchases (vehicle / business / property) | client sends intent, server validates id + funds via the same `Game.garage/businesses/properties` calls, result returned to the requester |
| Chat | sanitised server-side (newlines stripped, length capped at 180), broadcast by server |
| Transforms | unreliable RPC, per-peer rate limit (30 ms), world-bounds rejection (0–2600 m, y −10…400) |
| Race results | rejected unless the race id exists, time is 8–3600 s and position is 1–8 |
| Lobby | server owns the player list and pushes it to clients |

Client-submitted money or rewards are never trusted.

## Running a session

```
# server (headless)
"$G" --headless --path . -- --dedicated-server --port=7777

# client
"$G" --path .      # MULTIPLAYER → join 127.0.0.1:7777
```

## Not implemented yet

* Reconnection and session resume.
* Vehicle/player spawning for remote peers in the world scene (the signal path
  exists via `EventBus.remote_state`, but nothing consumes it yet).
* Race synchronisation (there is no race runner yet).
* Persistent leaderboards beyond the in-memory session table.
* Moderation tooling beyond chat sanitisation.

## Verification checklist before this file can lose its warning

1. Two processes on this machine connect, exchange chat, and move vehicles.
2. Run the same test across two machines on one LAN (requires the second PC).
3. Confirm a client cannot buy with insufficient funds by faking an RPC.
4. Confirm duplicate purchase RPCs are rejected.
5. Confirm a disconnect does not leave a ghost player.
6. Measure cost with 8 connected peers.

Only then may multiplayer be described as working.
