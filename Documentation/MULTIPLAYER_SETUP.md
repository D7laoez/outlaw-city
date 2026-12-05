# MULTIPLAYER SETUP — OUTLAW CITY

## Status: IMPLEMENTED — TESTED (localhost two-process)

`NetMgr` (`scripts/networking/network_manager.gd`) implements the session layer.
A **two-process localhost session has been verified** on 2026-12-05. Server and
client were separate processes on this machine; no core networking edits were
made for the test — `network_manager.gd` was byte-identical to `HEAD`.

Verified output:

```
SERVER_PLAYERS: 2
SERVER_GOT_CHAT: true
SERVER_CHAT: Rookie: session handshake
CLIENT_STATUS: 3          # CONNECTED
CLIENT_PEERS: [1]
CLIENT_PLAYERS: host id 1 + client id 1642010271
```

**Scope:** connect, lobby player list and chat over localhost; disconnect cleanup
was observed but is not asserted. Cross-machine play, remote vehicle/player
spawning, race synchronisation and 8-player load remain **NOT TESTED**.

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

## Two-process smoke test (verified)

The harness lives in `tests/multiplayer/`. Start the server first, then the
client in a second terminal:

```
# terminal 1
"$G" --headless --path . res://tests/multiplayer/MpServer.tscn

# terminal 2
"$G" --headless --path . res://tests/multiplayer/MpClient.tscn
```

The server listens on port 7788, waits for a client, sends/receives chat and
quits with exit 0 when the check passes. The client joins 127.0.0.1:7788 and
exits 0 on success. `RawServer.tscn` / `RawClient.tscn` are lower-level packet
probes kept for protocol debugging.

## Not implemented yet

* Reconnection and session resume.
* Vehicle/player spawning for remote peers in the world scene (the signal path
  exists via `EventBus.remote_state`, but nothing consumes it yet).
* Network race synchronisation. The local race runner exists (4 events, 3 AI
  opponents), but race state is not replicated and remote racers are not spawned.
* Persistent leaderboards beyond the in-memory session table.
* Moderation tooling beyond chat sanitisation.

## Verification checklist

| Check | Status | Evidence / blocker |
|---|---|---|
| Two localhost processes connect, exchange chat, show both players | **VERIFIED** | `SERVER_PLAYERS: 2`, `SERVER_GOT_CHAT: true`, client `CONNECTED` with peer `[1]` |
| Disconnect cleanup | **OBSERVED — NOT ASSERTED** | Server logged the peer disconnect and its list returned to 1; the test asserts the 2-player peak, not the post-disconnect state |
| Core networking code unchanged for the test | **VERIFIED** | `network_manager.gd` byte-identical to `HEAD` |
| Duplicate purchase RPCs rejected | **NOT TESTED** | Validation code exists; no two-process purchase probe |
| Client cannot buy with insufficient funds by faking an RPC | **NOT TESTED** | Same |
| Same test across two machines on one LAN | **NOT TESTED** | Requires the second PC |
| Remote peer vehicles/players spawn and move | **NOT IMPLEMENTED** | No consumer for `EventBus.remote_state` |
| Race state synchronised between peers | **NOT IMPLEMENTED** | Local race runner only |
| 8 connected peers cost | **NOT TESTED** | No load harness |

Localhost session transport is proven. The remaining items are either missing
code or require a second machine; neither may be described as working.
