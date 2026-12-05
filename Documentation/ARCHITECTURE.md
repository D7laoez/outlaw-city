# ARCHITECTURE — OUTLAW CITY

## Runtime shape

```
bootstrap.tscn (Node)
  └── main_menu.tscn (Control, built in code)
        └── world.tscn (Node3D)  ← the game
              ├── WorldEnvironment + Sky + DirectionalLight3D
              ├── DayNight (sky/sun cycle, street-light pool)
              ├── Weather (clear / overcast / rain particles + wet road)
              ├── Player (CharacterBody3D + ThirdPersonCamera)
              ├── Sectors (SectorManager → SectorBuilder per sector)
              ├── Vehicles (spawned from garage data)
              ├── LocationMarker pads (garage / race / location)
              └── GameUI (CanvasLayer → HUD + PauseMenu + panels)
```

Systems that are optional at runtime (traffic, NPCs, race runner, police) are
attached through `world._add_system()`, which skips any script that does not
exist yet. This is deliberate: their absence must never break the game loop.

## Autoloads (and why each one exists)

| Autoload | Script | Responsibility |
|---|---|---|
| `EventBus` | `core/event_bus.gd` | Signal-only channel. Owns no state. |
| `InputSetup` | `core/input_setup.gd` | Registers the whole InputMap once at boot. |
| `Settings` | `settings/settings_manager.gd` | `user://settings.cfg`, display, presets. |
| `Data` | `core/data_registry.gd` | Static catalogues + world tables. |
| `AudioMgr` | `audio/audio_manager.gd` | Buses, stream cache, positional one-shots. |
| `SaveMgr` | `save/save_manager.gd` | Versioned, checksummed, atomic JSON saves. |
| `Game` | `core/game_manager.gd` | Player state, money, XP, day, holds managers. |
| `NetMgr` | `networking/network_manager.gd` | ENet sessions, server-authoritative RPCs. |

`Game` creates and owns the long-lived managers so they survive scene reloads:
`garage`, `businesses`, `properties`, `missions`, `inventory`, `wanted`.

## Data flow rules

1. Money only changes through `Game.spend()` / `Game.earn()`. Both validate
   amount, balance and duplicate transaction ids, and both write the ledger.
2. Gameplay systems never reach into each other; they emit on `EventBus` or call
   `Game`.
3. Tunable numbers live in `resources/**` (`.tres` / `missions.json`) or in
   `Data` constants, not inside gameplay scripts.
4. Save data is plain JSON. No object deserialisation from disk.

## World streaming

* World is 5×5 sectors of 500 m (`Data.GRID_SIZE`, `Data.SECTOR_SIZE`).
* `SectorManager` keeps a 3×3 window (`STREAM_RADIUS = 1`) and caches layouts
  out to `CACHE_RADIUS = 2`.
* Layout generation runs on `WorkerThreadPool`; results are parked in a
  mutex-guarded dictionary because this engine build does not return worker
  values through `wait_for_task_completion()`.
* Scene construction (MultiMeshes + collision) happens on the main thread, at
  most `_build_budget` sectors per frame.
* Before a sector unloads, `get_state()` is captured into `states[coord]`.
* Sector coordinates are keyed `Vector2i`; duplicates are impossible because
  both `active` and `pending` are keyed by the same coordinate.

### Coordinate convention

Everything inside a generated sector is authored in **world** coordinates.
`SectorBuilder` therefore offsets the ground plane and ground collider to
`layout["origin"]`. Getting this wrong silently removes the floor from every
sector except (0,0) — this is exactly the bug fixed in Session 1.

## Rendering

Forward+ (Vulkan). `world.apply_graphics_settings()` maps `Settings.graphics_preset`
to shadow distance, MSAA, SSAO and glow, and is re-applied on
`Settings.settings_changed`. Culling and batching use shared MultiMeshes per
sector; there is no LOD scheme yet.

## Save format

`user://saves/slot_N.json` with `slot_0` as autosave and `slot_1..3` manual.

```json
{ "version": 2,
  "meta": { "version": 2, "timestamp": ..., "date": ..., "checksum": "..." },
  "data": { "money": ..., "garage": {...}, "businesses": {...}, "missions": {...} } }
```

Write path: temp file → copy previous to `.bak` → rename temp over the slot.
Load path: primary, then `.bak`, with a canonicalised SHA-256 integrity check and
a version migration step before `Game.from_dict()`.

## Networking

`NetMgr` is an ENet session layer: host/client modes, lobby player list, chat,
transform relay with rate limiting and bounds rejection, and server-validated
purchases and race results. Offline play never touches it. **No two-process or
cross-machine session has been run yet** — see `MULTIPLAYER_SETUP.md`.
