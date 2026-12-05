# OUTLAW CITY
### Build Your Empire. Own the Streets.

Open-world urban game for Windows, built with **Godot 4.7.2-stable** and GDScript.
The city is the fictional **Novara City**: a procedural 5×5 grid of 500 m sectors,
seven district types, and a single-player career with street racing, businesses,
properties and police heat. ENet multiplayer is implemented and has now been
run as a two-process localhost session; cross-machine play is still untested.

## Status — 2026-12-05

Status vocabulary: **COMPLETE — VERIFIED** means an automated test directly
proves the claim. **IMPLEMENTED — TESTED** is a scoped claim: a specific runtime
check passed, but the feature is not fully covered. **TESTED — NEEDS POLISH**
means the happy path was exercised but coverage or polish is incomplete.
**IMPLEMENTED — NOT TESTED** means code and content exist but nothing has
verified them at runtime.

| Area | Status | Evidence |
|---|---|---|
| World streaming, 9-sector window | COMPLETE — VERIFIED | `WorldSmoke`: 9 sectors, no duplicates, travel loads/unloads |
| Player, vehicle loop | TESTED — NEEDS POLISH | `WorldSmoke` spawn/drive/enter/exit; `WorldExtra` 52/52 asserts the camera rig, 7 districts and sector bounds; compact 0→100 km/h measured at 14.21 s |
| Save/load, backup, migration | COMPLETE — VERIFIED | 16 unit assertions plus live-world save in `WorldSmoke` |
| Money API and transaction ledger | COMPLETE — VERIFIED | 12 unit assertions on spend/earn/rejection/ledger |
| Garage, businesses, missions, dealership | TESTED — NEEDS POLISH | Managers unit-tested; `UiSmoke` 29/29 opens every screen; `PropertyTest` 16/16 covers purchase, slots and save round-trip |
| Traffic and pedestrians | TESTED — NEEDS POLISH | `SystemsTest`: pools active; lane-following/avoidance not asserted |
| Racing (4 events, 3 AI) | TESTED — NEEDS POLISH | `SystemsTest`: Core Loop countdown, 4 checkpoints, 2 laps, finish, reward once, car unfrozen. `DrivingTest`: results modal, REPLAY, 3 AI and 4 rings rebuilt (18/18) |
| Police and wanted | IMPLEMENTED — TESTED | `SystemsTest`: wanted rises, police spawns, units despawn after clear; pursuit driving not asserted |
| UI screens | TESTED — NEEDS POLISH | `UiSmoke` 29/29: garage, dealership, business, map, journal, race board, settings, results wiring; controls have no interaction assertions |
| Audio (11 original WAVs) | IMPLEMENTED — NOT TESTED | Assets import; `AudioMgr` wiring exists; no automated audio assertion |
| Multiplayer (ENet) | IMPLEMENTED — TESTED (localhost two-process) | 2 players, chat delivered, client CONNECTED with a 2-player list. Cross-machine NOT TESTED |
| Windows export | TESTED — NEEDS POLISH | `build/OutlawCity.exe` exists and boots headless; no windowed or clean-machine launch |
| Visual quality | TESTED — NEEDS POLISH | `MaterialProbe` binds Poly Haven PBR maps; `CharacterProbe` drives the Kenney skinned model with a copied AnimationLibrary and proves bone motion. Human visual QA is still missing |
| Third-party assets | COMPLETE — VERIFIED | CC0 Poly Haven textures (3 sets) + Kenney Car Kit / Animated Characters imported; `MaterialProbe` + `CharacterProbe` PASS; licence rows recorded in `ASSET_MANIFEST.md` |
| RTX 4060 / 60 FPS at 1080p | NOT MEASURED | 1080p on this iGPU is 24.0 FPS; target hardware has not run |

## Assets & credits

Only CC0 assets from the publishers' own sites are bundled:

* **Poly Haven** — `asphalt_01`, `concrete_pavement_02`,
  `rectangular_facade_tiles` (2K PBR maps): https://polyhaven.com (CC0).
* **Kenney** — *Animated Characters Protagonists 1.2* and *Car Kit 3.1*:
  https://kenney.nl (CC0). Credit given as a courtesy:
  “Characters and vehicles by Kenney (www.kenney.nl)”.

The player is a rigged Kenney character with idle/walk/run/jump clips; pedestrians
use four body variants with walk/run clips; player, AI and traffic cars use eight
Kenney bodies, with paint tinting on the player car. Roads, sidewalks and facades
use the Poly Haven PBR sets. Everything else remains procedural project code.
Mixamo, Freesound, Fab and itch.io were not used because they require an account
or API token; no credentials were entered. Full licence table:
`Documentation/ASSET_MANIFEST.md`.

## Run

From the project directory, opening a window:

```bash
"D:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path .
```

Or run the existing Windows build:

```bash
./build/OutlawCity.exe
```

## Test (headless)

```bash
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"

"$G" --headless --path . --import
"$G" --headless --path . --quit-after 3000  res://tests/unit/ParseCheck.tscn
"$G" --headless --path . --quit-after 3000  res://tests/unit/TestRunner.tscn
"$G" --headless --path . --quit-after 3000  res://tests/unit/PropertyTest.tscn
"$G" --headless --path . --quit-after 9000  res://tests/integration/WorldSmoke.tscn
"$G" --headless --path . --quit-after 12000 res://tests/integration/WorldExtra.tscn
"$G" --headless --path . --quit-after 12000 res://tests/integration/SystemsTest.tscn
"$G" --headless --path . --quit-after 12000 res://tests/integration/DrivingTest.tscn
"$G" --headless --path . --quit-after 9000  res://tests/integration/UiSmoke.tscn
"$G" --headless --path . --quit-after 3000  res://tests/integration/CharacterProbe.tscn
"$G" --headless --path . --quit-after 3000  res://tests/integration/MaterialProbe.tscn
```

Last run on this machine (2026-12-05):

| Suite | Result |
|---|---|
| ParseCheck | **PARSE_OK: 64, PARSE_FAIL: 0**, exit 0 |
| Unit tests | **56 passed / 0 failed**, exit 0 |
| PropertyTest | **16 passed / 0 failed**, exit 0 |
| WorldSmoke | **33 passed / 0 failed**, exit 0 |
| WorldExtra | **52 passed / 0 failed**, exit 0 |
| SystemsTest | **19 passed / 0 failed**, exit 0 |
| DrivingTest | **18 passed / 0 failed**, exit 0 (0→100 km/h 14.20 s) |
| UiSmoke | **29 passed / 0 failed**, exit 0 |
| CharacterProbe | **PASS** — model + AnimationLibrary, bone moves on Run |
| MaterialProbe | **PASS** — Poly Haven albedo/normal/roughness bound |

`--quit-after` is an outer guard; each runner prints its own summary and exits
non-zero on failure.

Multiplayer was exercised with two localhost processes (server and client):
server saw 2 players and received `Rookie: session handshake`; client reached
`CONNECTED` with peer `[1]` and a two-player list containing host id 1 and
client id 1642010271. Core `network_manager.gd` was byte-identical to HEAD
during that run. Cross-machine play is still NOT TESTED.

## Measured performance

Windowed runs on this machine — i7-1065G7, Intel Iris Plus integrated, 16 GB
RAM, Windows 10 — after distance-LOD throttling of traffic and pedestrians:

| Config | Result |
|---|---|
| preset 1 (Medium), 1280×720, 180 frames | **avg 22.25 ms / 44.9 FPS**, p95 28.92 ms, 1% low 25.0 FPS, physics 5.63 ms, 145 draws, 364,919 primitives |
| preset 0 (Low), 1280×720 | **50.5 avg FPS**, 1% low 28.1 FPS |
| preset 1 (Medium), 1920×1080, 120 frames | **24.0 avg FPS**, p95 45.04 ms |

**1080p at 60 FPS is NOT achieved on this integrated dev machine.** No RTX 4060
run has been made, so the 60 FPS / 1080p target on the target hardware remains
**NOT MEASURED**.

Benchmark command:

```bash
"$G" --path . res://tests/performance/Benchmark.tscn -- --preset=1 --res=1280x720 --frames=180
```

## Build

```bash
"$G" --headless --path . --export-release "Windows Desktop" build/OutlawCity.exe
```

`build/OutlawCity.exe` is **148,997,400 bytes (≈142 MB)**, rebuilt 2026-12-05
14:29 with the PBR textures and Kenney models embedded. Boot check:

```bash
./build/OutlawCity.exe --headless --quit-after 90   # exit 0
```

This proves the export starts; it is not a release validation. Windowed launch,
clean-machine launch, packaging and code signing are untested. See
`Documentation/BUILD_GUIDE.md`.

## Default controls

| Action | Key |
|---|---|
| Move / drive | W A S D or arrow keys |
| Sprint / jump on foot | Shift / Space |
| Enter or exit vehicle, interact | E or F |
| Handbrake (in vehicle) | Space |
| Camera toggle | C |
| Map / garage / journal / businesses / races | M / G / J / B / R |
| Horn | H |
| Pause | Esc |
| Help | F1 |

Gamepad: left stick moves, right stick looks, triggers drive, A interacts,
B handbrakes, Y toggles camera, Start pauses.

Keyboard bindings can be remapped in Settings; the choice is persisted to
`user://settings.cfg` and applied with `Settings.apply_bindings()`.

## Documentation

`Documentation/` — GDD, ARCHITECTURE, TECHNICAL_DESIGN, ROADMAP, TEST_REPORT,
PERFORMANCE_REPORT, ASSET_MANIFEST, THIRD_PARTY_NOTICES, BUILD_GUIDE,
MULTIPLAYER_SETUP, CHANGELOG.
