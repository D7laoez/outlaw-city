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

## Headless checks (no window)

```
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"

# 1. Import + resource validation
"$G" --headless --path . --import

# 2. Unit tests (economy, saves, garage, businesses, missions)
"$G" --headless --path . --quit-after 3000 res://tests/unit/TestRunner.tscn

# 3. World integration test (streaming, vehicle, live save)
"$G" --headless --path . --quit-after 9000 res://tests/integration/WorldSmoke.tscn
```

Both test scenes print `OK:` / `FAIL:` per assertion, a `=== RESULT: n passed,
m failed ===` summary, and exit non-zero on failure.

## Frame-time benchmark (needs a window)

```
"$G" --path . res://tests/performance/Benchmark.tscn -- --preset=1 --res=1280x720 --frames=240
```

Presets: 0 Low, 1 Medium, 2 High, 3 Very High. The harness disables vsync.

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

This hosts an ENet server through `NetMgr`. It has **not** been validated against
a client yet — see `MULTIPLAYER_SETUP.md`.

## Where the game writes data

| Item | Path |
|---|---|
| Saves | `%APPDATA%\Godot\app_userdata\OUTLAW CITY\saves\slot_N.json` |
| Save backups | `…\saves\slot_N.bak` |
| Settings | `%APPDATA%\Godot\app_userdata\OUTLAW CITY\settings.cfg` |

## Export (not yet exercised)

```
"$G" --headless --path . --export-release "Windows Desktop" build/OutlawCity.exe
```

An `export_presets.cfg` does not exist yet, so this will fail until one is added
in milestone 13. Do not claim a release build until it has been produced and
launched on a clean machine.
