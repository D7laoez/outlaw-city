# BUILD GUIDE — OUTLAW CITY

## Requirements

* Godot **4.7.2-stable** (Windows x64). On this machine:
  `D:\Tools\Godot\Godot_v4.7.2-stable_win64.exe`
  (console variant: `..._win64_console.exe` — use this one for CLI output).
* Export templates 4.7.2 installed in
  `%APPDATA%\Godot\export_templates\4.7.2.stable\` (already present).
* No other dependencies. No package manager, no addons.

## Run the game (opens a window)

```
"D:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path .
```

Run the produced build (opens a window):

```
./build/OutlawCity.exe
```

Headless boot check of the same build:

```
./build/OutlawCity.exe --headless --quit-after 90   # exit 0
```

## Headless checks (no window)

```
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"

# 1. Import + resource validation
"$G" --headless --path . --import

# 2. Parse gate: every GDScript must load and instantiate (61 scripts / 0 fail)
"$G" --headless --path . --quit-after 3000 res://tests/unit/ParseCheck.tscn

# 3. Unit tests: economy, saves, garage, businesses, missions (56 assertions)
"$G" --headless --path . --quit-after 3000 res://tests/unit/TestRunner.tscn

# 4. World integration: streaming, vehicle, live save (33 assertions)
"$G" --headless --path . --quit-after 9000 res://tests/integration/WorldSmoke.tscn

# 5. Systems integration: traffic, pedestrians, full race, police (19 assertions)
"$G" --headless --path . --quit-after 12000 res://tests/integration/SystemsTest.tscn
```

Every runner prints `OK:` / `FAIL:` per assertion, a `=== RESULT: n passed,
m failed ===` summary, and exits non-zero on failure. ParseCheck prints
`PARSE_OK: 61` / `PARSE_FAIL: 0`. `--quit-after` is only an outer guard.

## Frame-time benchmark (needs a window)

```
"$G" --path . res://tests/performance/Benchmark.tscn -- --preset=1 --res=1280x720 --frames=180
```

Presets: 0 Low, 1 Medium, 2 High, 3 Very High. The harness disables vsync and
the FPS cap, warms up for 60 frames, then samples `--frames` frames.

Measured on this machine (i7-1065G7 / Iris Plus) after distance-LOD throttling:

| Config | avg FPS | p95 | 1% low | physics |
|---|---:|---:|---:|---:|
| Medium 1280×720, 180 frames | 44.9 | 28.92 ms | 25.0 | 5.63 ms |
| Low 1280×720 | 50.5 | — | 28.1 | — |
| Medium 1920×1080, 120 frames | 24.0 | 45.04 ms | — | — |

This is integrated graphics, not the RTX 4060 target. 1080p at 60 FPS is not
achieved here. See `PERFORMANCE_REPORT.md`.

## Verification captures (needs a window)

```
"$G" --path . -- --benchmark --capture
```

Writes `captures/01_street.png`, `02_driving.png`, `03_night.png` and exits.
`captures/` is git-ignored.

## Dedicated server

```
"$G" --headless --path . -- --dedicated-server --port=7777
```

This hosts an ENet server through `NetMgr`. The session layer has been verified
with two localhost processes using the harness in `tests/multiplayer/`; a
dedicated-server export has not been produced or tested. See
`MULTIPLAYER_SETUP.md`.

## Two-process multiplayer smoke test

```
# terminal 1
"$G" --headless --path . res://tests/multiplayer/MpServer.tscn

# terminal 2
"$G" --headless --path . res://tests/multiplayer/MpClient.tscn
```

Server listens on 7788; both exit 0 on pass. Verified output: 2 players,
`SERVER_GOT_CHAT: true`, client `CONNECTED` with peer `[1]`.

## Where the game writes data

| Item | Path |
|---|---|
| Saves | `%APPDATA%\Godot\app_userdata\OUTLAW CITY\saves\slot_N.json` |
| Save backups | `…\saves\slot_N.bak` |
| Settings | `%APPDATA%\Godot\app_userdata\OUTLAW CITY\settings.cfg` |

## Export (produced, boot-tested headless)

```
"$G" --headless --path . --export-release "Windows Desktop" build/OutlawCity.exe
```

`export_presets.cfg` exists with two presets:

| Preset | Output | Status |
|---|---|---|
| Windows Desktop | `build/OutlawCity.exe` | produced 2026-12-05 11:30, 110,165,104 bytes (≈106 MB) |
| Windows Dedicated Server | `build/OutlawCityServer.exe` | preset exists; not exported |

The client build boots headless:

```
./build/OutlawCity.exe --headless --quit-after 90   # exit 0
```

Preset options: x86_64, embedded PCK, no code signing; `captures/*`, `tests/*`,
`tools/*` and `Documentation/*` are excluded from the package.

**This is not a release validation.** Windowed launch, clean-machine launch,
installer packaging and code signing have not been tested. Do not claim a
shippable release from a headless boot alone.
