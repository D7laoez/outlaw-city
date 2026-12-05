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
              ├── Traffic (TrafficManager → 18 pooled TrafficVehicle)
              ├── NPCs (NPCManager → 30 pooled Pedestrian)
              ├── RaceManager (4 race definitions, 3 AI opponents)
              ├── Police (PoliceManager → up to 3 pursuit units)
              ├── LocationMarker pads (garage / race / location)
              └── GameUI (CanvasLayer → HUD + PauseMenu + modal panels)
```

Systems that are optional at runtime are attached through
`world._add_system()`, which skips any script that does not exist. Traffic,
pedestrians, the race manager and police are created this way; a missing
subsystem degrades one feature instead of breaking the game loop. The race
board, race results modal, dealership/property screen and settings panel are
loaded on demand by `GameUI` through `ResourceLoader.exists()`.

## Autoloads (and why each one exists)

| Autoload | Script | Responsibility |
|---|---|---|
| `EventBus` | `core/event_bus.gd` | Signal-only channel. Owns no state. |
| `InputSetup` | `core/input_setup.gd` | Registers the whole InputMap once at boot. |
| `Settings` | `settings/settings_manager.gd` | `user://settings.cfg`, display, presets, keybinds. |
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

## Simulation systems

### Traffic (`traffic_manager.gd`, `traffic_vehicle.gd`)

* Fixed pool of 18 `CharacterBody3D` cars (`Data.TRAFFIC_BUDGET`), pooled and
  reused; `active_count()` reports only live cars.
* Lane points are offset 3.4 m from road centres; the next target is the next
  road-grid intersection. A small traffic-light cycle gates north/south and
  east/west movement on a 24 s clock.
* Maintain tick every 0.55 s: despawn beyond 300 m, spawn 80–190 m from the
  player on the nearest road, reject a spawn within 18 m of another car.
* Distance LOD: full physics update near the player, half rate beyond 70 m,
  one-third rate beyond 120 m.

### Pedestrians (`npc_manager.gd`, `pedestrian.gd`)

* Fixed pool of 30 pooled `CharacterBody3D` walkers (`Data.NPC_BUDGET`).
* Spawn 45–150 m from the player on a block-perimeter sidewalk route; despawn
  beyond 230 m. Maintain tick every 0.6 s.
* Walk speed 1.35 m/s. A threat pass every 0.35 s scares walkers within 11 m of
  a player vehicle moving faster than 22 km/h.
* Distance LOD: full update inside 60 m, half rate 60–110 m, one-third rate
  beyond 110 m.

### Racing (`race_manager.gd`)

* State machine: `IDLE → COUNTDOWN → RACING → FINISHED → IDLE`.
* Four definitions in `Data.RACES`: Core Loop (2 laps), Dock Sprint (1), North
  Run (1), Hills Circuit (3); 3 AI opponents use the same raycast vehicle
  physics and a checkpoint-steering controller.
* Registration requires being in a vehicle, the level gate and the entry fee.
  Countdown is 3.2 s. Checkpoint acceptance is 17 m for the player and 21 m for
  AI. Finishing pays the full prize for P1 or 25% for other positions, adds
  reputation/XP and emits `EventBus.race_finished`.
* The race board (`race_ui.gd`) calls `RaceManager.start_race()` directly. The
  results modal (`race_results.gd`) offers CONTINUE and REPLAY; `game_ui.gd`
  restarts the race on a deferred call. The Core Loop flow is covered by
  `SystemsTest`; replay verification is IN PROGRESS.

### Police and wanted (`police_manager.gd`, `wanted_system.gd`)

* Wanted has 5 levels driven by heat. `report_crime(severity)` adds heat (18 per
  severity unit, 0.6 s minimum between reports); thresholds are 8/25/45/65/85.
  Breaking line of sight for 14 s cools heat by 30 per tick.
* Police spawns up to `min(level, 3)` units every 4 s, 120 m from the player on
  the nearest road, using sedan physics with a red/blue lightbar. Units chase
  with AI input, mark `wanted.seen` inside 90 m, and are culled beyond 420 m or
  when the wanted level clears.
* `SystemsTest` proves spawn and despawn; pursuit driving and the complete
  escape loop are not asserted.

## Audio

`AudioMgr` owns four buses — Music, SFX, Ambient, Vehicle — plus a stream cache.
It plays the generated WAVs in `assets/audio/`:

* looping engine audio on every vehicle (`engine_loop`), horn and crash
  one-shots, UI clicks, menu and world music, city and rain ambience;
* `siren`, `tyre_squeal` and `ui_confirm` are generated and imported but not
  yet referenced by gameplay code.

No third-party sample is used; see `ASSET_MANIFEST.md`.

## UI and settings

`game_ui.gd` hosts the HUD, pause menu and on-demand panels: garage, business,
journal, map, race board, dealership/property, settings, save slot and
multiplayer lobby. `race_results.gd` is created on `EventBus.race_finished`.
Settings includes keyboard remapping via `Settings.set_binding()` /
`Settings.apply_bindings()`, persisted in `user://settings.cfg`. The UI smoke
test is IN PROGRESS; panel construction is not a verified end-to-end claim.

## Rendering

Forward+ (Vulkan). `world.apply_graphics_settings()` maps `Settings.graphics_preset`
to shadow distance, MSAA, SSAO and glow, and is re-applied on
`Settings.settings_changed`. Culling and batching use shared MultiMeshes per
sector. Medium/720p measured 145 draw calls and 364,919 primitives with traffic,
pedestrians and police active. There is no mesh LOD scheme; the only distance
LOD is update-rate throttling for traffic and pedestrians.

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

## Runtime entry points

`bootstrap.gd` reads `OS.get_cmdline_user_args()`:

| Argument | Effect |
|---|---|
| `--dedicated-server` / `--server` | starts `NetMgr` in dedicated-server mode (optional `--port=NNNN`) |
| `--benchmark` | loads `world.tscn` directly instead of the menu |
| `--capture` | world runs a fixed 1280×720 capture sequence and exits |

The benchmark scene is a separate entry (`tests/performance/Benchmark.tscn`) and
does not use `--benchmark`.

## Networking

`NetMgr` is an ENet session layer: host/client modes, lobby player list, chat,
transform relay with rate limiting and bounds rejection, and server-validated
purchases and race results. Offline play never touches it.

A **two-process localhost session has been verified**: the server player list
reached 2, chat `Rookie: session handshake` was received, and the client reached
`CONNECTED` with peer `[1]` and a two-player list. `network_manager.gd` was
byte-identical to `HEAD` during that run. **Cross-machine play, remote peer
spawning and network race synchronisation remain untested** — see
`MULTIPLAYER_SETUP.md`.
