# TEST REPORT — OUTLAW CITY

Last run: **2026-12-05** (Session 4). Engine: Godot 4.7.2-stable.
Machine: i7-1065G7 / Intel Iris Plus / 16 GB / Windows 10.
Project: `D:\OUTLAW_CITY`.

Only commands that were actually executed are listed. Exit codes are the real
shell exit codes, not interpretations.

## Runner

```bash
GODOT="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
```

| # | Command | Exit | Result |
|---|---------|------|--------|
| 1 | `"$GODOT" --headless --path . --quit-after 3000 res://tests/unit/ParseCheck.tscn` | 0 | **PARSE_OK: 64, PARSE_FAIL: 0** |
| 2 | `"$GODOT" --headless --path . --quit-after 3000 res://tests/unit/TestRunner.tscn` | 0 | **56 passed, 0 failed** |
| 3 | `"$GODOT" --headless --path . --quit-after 3000 res://tests/unit/PropertyTest.tscn` | 0 | **16 passed, 0 failed** |
| 4 | `"$GODOT" --headless --path . --quit-after 9000 res://tests/integration/WorldSmoke.tscn` | 0 | **33 passed, 0 failed** |
| 5 | `"$GODOT" --headless --path . --quit-after 12000 res://tests/integration/WorldExtra.tscn` | 0 | **52 passed, 0 failed** |
| 6 | `"$GODOT" --headless --path . --quit-after 12000 res://tests/integration/SystemsTest.tscn` | 0 | **19 passed, 0 failed** |
| 7 | `"$GODOT" --headless --path . --quit-after 12000 res://tests/integration/DrivingTest.tscn` | 0 | **18 passed, 0 failed** (0→100: 14.20 s) |
| 8 | `"$GODOT" --headless --path . --quit-after 9000 res://tests/integration/UiSmoke.tscn` | 0 | **29 passed, 0 failed** |
| 9 | `"$GODOT" --headless --path . res://tests/integration/CharacterProbe.tscn` | 0 | **PASS** — 4 clips, Run bone delta 0.217 |
| 10 | `"$GODOT" --headless --path . res://tests/integration/MaterialProbe.tscn` | 0 | **PASS** — road/walk/facade textures bound |
| 11 | `"$GODOT" --headless --path . res://tests/multiplayer/MpServer.tscn` (terminal 1) + `MpClient.tscn` (terminal 2) | 0 | **PASS** — localhost, see evidence below |
| 12 | `./build/OutlawCity.exe --headless --quit-after 90` | 0 | exported build boots; no fatal errors |

**223 assertions** across the seven headless suites, all passing on this
machine, plus **two asset probes**. ParseCheck currently loads **64 scripts / 0
failures**.

`--quit-after` is an outer guard only: every runner prints its own
`=== RESULT: n passed, m failed ===` summary and calls `quit(1)` on failure,
and the integration runners have internal watchdogs that fail the run if it
stalls. A pass therefore means the assertions ran, not merely that the process
started.

## Asset integration (`tests/integration/CharacterProbe.gd`, `MaterialProbe.gd`)

| Probe | Evidence |
|---|---|
| CharacterProbe | Kenney `character-medium.glb` loads; `AnimationLibrary` exposes `Idle`, `Jump`, `Run`, `Walk`; playing `Run` moves bone 1 by 0.217 world units in 0.45 s |
| MaterialProbe | `CityGenerator.road_material()` has the asphalt diffuse + normal maps; `walk_material()` has the concrete diffuse; `building_material()` has the facade normal; all three paths are imported |

The Poly Haven sets and both Kenney packs are CC0; licence rows and source URLs
are in `Documentation/ASSET_MANIFEST.md`. No human visual QA or fresh
windowed performance run has been performed since these assets were added.

## Unit coverage (`tests/unit/TestRunner.gd`) — 56 assertions

| Area | Assertions | What is actually checked |
|------|-----------:|--------------------------|
| Economy | 12 | zero/negative/overdraw rejection, balance immutability on rejection, duplicate transaction-id rejection, earn/negative-earn, transaction log and latest amount |
| Progression | 4 | XP threshold level-up, leftover XP, reputation gain, reputation floor at 0 |
| Save round-trip | 7 | write slot, state reset, reload, wallet, reputation, owned vehicle and vehicle damage restored |
| Save recovery | 3 | corrupt primary falls back to `.bak`, corrupt primary+backup rejected, checksum mismatch rejected |
| Save migration | 6 | version-1 payload migrates, wallet/day/level preserved, v2 fields filled |
| Garage | 10 | cannot sell only car, purchase blocked without funds, purchase succeeds, upgrade raises effective power, upgrade cap, damage lowers power, repair clears damage |
| Businesses | 8 | purchase, income, expenses, daily net applied to wallet, upgrade raises level and income, purchase blocked without funds |
| Missions | 6 | auto-start, prerequisite gating, direct start of locked mission rejected, visit objective completes mission, reward paid, next mission unlocks |

Tests back up all four save slots before running and restore them afterwards, so
they do not destroy a real career save.

## Integration coverage (`tests/integration/WorldSmoke.gd`)

Boots the real `world.tscn` headless and drives it:

* player spawns, stands on ground collision, height is at street level
* starter vehicle spawns, settles on its suspension, sits at road height, is not drifting
* throttle accelerates the car and it travels forward; brakes slow it down again
* 9 sectors stream in around the player and never exceed the stream radius
* no duplicate sector nodes; sector node count always equals the active set
* travel (2,2) → (1,1) → (3,2) loads the destination sector and unloads far ones
* HUD binds, district name and time-of-day resolve
* player enters and exits the vehicle
* save and load while the world is live, wallet restored

## Systems coverage (`tests/integration/SystemsTest.gd`) — 19 assertions

Boots the real world and exercises the previously unbuilt systems:

| Group | Assertions | Checks |
|-------|-----------:|--------|
| System presence | 4 | traffic, NPC, race and police managers exist |
| City life | 2 | traffic cars are active and pedestrians are active |
| Driving | 1 | player is driving the starter vehicle |
| Race setup | 4 | race registers, enters COUNTDOWN, builds 4 checkpoints, countdown ends into RACING |
| Race completion | 5 | race finishes after the final lap, final position is 1–4, reward is paid, `races_run` counted once, player car is not left frozen |
| Police | 3 | crime raises wanted to ≥3, police units spawn, units despawn after `wanted.clear()` |

The race is `downtown_loop` (2 laps, 4 checkpoints). The other three race
definitions and AI racecraft are not covered by these assertions; the replay
flow is covered by `DrivingTest` below.

## Additional suites — 115 assertions

| Suite | Assertions | What is actually checked |
|-------|-----------:|--------------------------|
| `WorldExtra.gd` | 52 | all 25 sector cells resolve to one of the 7 districts; camera rig exists and is current with a SpringArm on layers 1\|32; teleport travel keeps ≤9 sectors, exactly the radius window, no duplicates; double `_refresh` is idempotent; `shutdown()` leaves zero sector nodes |
| `DrivingTest.gd` | 18 | compact 0→100 km/h measured **14.21 s / 225.2 m**; race results modal appears; reward paid; REPLAY enters COUNTDOWN with exactly 3 AI cars and 4 rebuilt rings, all live in the scene |
| `PropertyTest.gd` | 16 | six property definitions; purchase math, ownership, storage slots; duplicate and unknown purchases rejected; slot-3 save/load restores ownership, slots and wallet; original saves restored |
| `UiSmoke.gd` | 29 | garage (73 controls), dealership (112), business (70), map (165), journal (26) and race board (50) open, build, close and leave the tree unpaused; results wiring present; settings panel builds 26 controls |

## Parse gate (`tests/unit/ParseCheck.gd`) — 61 scripts

Walks `res://scripts` and `res://tests`, loads every `.gd` file and checks
`can_instantiate()`:

```
=== OUTLAW CITY / parse gate ===
PARSE_OK: 61
PARSE_FAIL: 0
```

This catches broken UI files that the gameplay suites never open.

## Multiplayer evidence — localhost, two processes

The server/client harness under `tests/multiplayer/` was run as two localhost
processes. Recorded output:

```
SERVER_PLAYER_LIST: [{"host":true,"id":1,"level":1,"name":"SERVER"},
                     {"host":false,"id":1642010271,"level":1,"name":"Rookie"}]
SERVER_CHAT: Rookie: session handshake
SERVER_PLAYERS: 2
SERVER_GOT_CHAT: true

CLIENT_STATUS: 3          # CONNECTED
CLIENT_PEERS: [1]
CLIENT_PLAYERS: [{"host":true,"id":1,...},{"host":false,"id":1642010271,...}]
CLIENT_CHAT: Rookie: session handshake
```

`scripts/networking/network_manager.gd` was byte-identical to `HEAD` during the
run; no core networking code was edited to make the test pass.

Scope: this proves a **localhost two-process** session — connect, lobby player
list and chat. Disconnect cleanup was observed in the log but is not asserted.
It does **not** prove cross-machine play, remote vehicle/player spawning, race
synchronisation or 8-player load.

## Measured benchmark

Windowed runs on this machine (i7-1065G7 / Iris Plus), after distance-LOD
throttling was added to traffic and pedestrians. Vsync disabled.

| Preset | Resolution | Frames | avg_ms | avg_fps | p95_ms | 1% low fps | physics_ms | draws | prims |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 (Medium) | 1280×720 | 180 | 22.25 | **44.9** | 28.92 | 25.0 | 5.63 | 145 | 364,919 |
| 0 (Low) | 1280×720 | — | — | **50.5** | — | 28.1 | — | — | — |
| 1 (Medium) | 1920×1080 | 120 | — | **24.0** | 45.04 | — | — | — | — |

This run is after distance-LOD throttling of traffic and pedestrians; earlier
pre-LOD values are superseded and not quoted as current.

**1080p at 60 FPS is NOT achieved on this integrated dev machine.** No RTX 4060
run and no multi-run matrix exists. Do not convert these numbers into a 60 FPS
target claim.

## Not tested (and why)

| Check | Status | Reason |
|-------|--------|--------|
| RTX 4060 / target 60 FPS at 1080p | **NOT MEASURED** | Target machine has not run the harness; this iGPU measured 24.0 FPS at 1080p Medium |
| Visual quality | **NOT VERIFIED** | Captures exist at 1280×720; no side-by-side or art-direction review |
| Audio playback | **NOT TESTED** | Assets import and wiring exists; no assertion listens to a bus |
| UI screens end-to-end | **TESTED (build/close)** | `UiSmoke`: 29/29 screens open, build and close; no click-through assertions |
| Race REPLAY flow | **TESTED** | `DrivingTest`: replay enters COUNTDOWN with 3 AI and 4 rings, no duplicates |
| Property manager / purchases | **TESTED** | `PropertyTest`: 16/16 including save/load round-trip |
| Camera / streaming extras | **TESTED** | `WorldExtra`: 52/52 camera rig, district and sector-bound checks |
| Cross-machine multiplayer | **NOT TESTED** | Requires a second machine |
| Remote peer spawning / race sync | **IMPLEMENTED — NOT TESTED** | Server broadcasts validated state and the world spawns remote capsules; no automated two-client assertion yet |
| Windowed launch of the exported build | **NOT TESTED** | Only `--headless --quit-after 90` was run |
| Clean-machine / installer / signing | **NOT TESTED** | No clean machine, installer or certificate |
| Finance UI | **NOT TESTED** | Business panel builds; no purchase/upgrade click assertions |
| Traffic lane following / traffic lights | **NOT TESTED** | Only `active_count() > 0` is asserted |
| Pedestrian avoidance / reaction | **NOT TESTED** | Only `active_count() > 0` is asserted |
| AI race positions / remaining 3 races | **NOT TESTED** | Only Core Loop player flow is asserted |
| Police pursuit driving / escape cooldown | **NOT TESTED** | Only spawn/despawn is asserted |

## Log noise observed

These do not fail any assertion, but they are real and should be cleaned up:

* `SystemsTest` prints repeated
  `ERROR: Lambda capture at index 0 was freed. Passed "null" instead.`
  while police units are being freed and at teardown. The run still reports
  **19 passed, 0 failed** and exits 0.
* `WorldSmoke`, `SystemsTest` and the exported build print
  `ObjectDB instances were leaked at exit` / `resources still in use at exit`
  warnings at shutdown. Exit codes remain 0.

## Bugs found by these tests (fixed in Session 1)

1. **Saves could never be loaded.** The checksum was computed over ints before
   JSON serialisation and verified against floats after parsing, so every load
   failed the integrity check. Fixed by hashing a canonicalised form (integral
   floats folded back to ints, keys sorted).
2. **No sector ever streamed.** `WorkerThreadPool.wait_for_task_completion()`
   returned the wrong value on this engine build, so every layout came back
   null. Fixed with a mutex-guarded result handoff.
3. **Ground collision was in the wrong place.** Per-sector ground was offset in
   sector-local space while buildings were in world space, so everything except
   sector (0,0) had no floor. Player and car fell through. Fixed by offsetting
   ground and water to the layout origin.
4. **Suspension damper had an inverted sign**, so every landing launched the car
   several metres into the air. Fixed to `F = k·x + c·ẋ`.
5. **Driven wheels received half the intended power** (0.25 per wheel applied to
   drive wheels only). Fixed by splitting the total force across driven wheels.
6. **A parked car never moved**: `apply_force()` does not wake a sleeping
   `RigidBody3D`. Fixed by waking the body on driver input.
7. **MultiMesh instance colours were set after `instance_count`**, producing
   hundreds of engine errors per sector. Fixed by setting `use_colors` first.
8. **HUD money and reputation wrapped one character per line** because the
   top-bar labels inherited word-wrap. Fixed with explicit minimum widths and
   autowrap disabled.
