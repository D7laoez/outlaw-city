# OUTLAW CITY
### Build Your Empire. Own the Streets.

Open-world urban game for Windows, built with **Godot 4.7.2** and GDScript.
Fictional city of Novara City. Single-player first, ENet multiplayer second.

## Run

```
"D:\Tools\Godot\Godot_v4.7.2-stable_win64.exe" --path .
```

## Test (headless, no window)

```
G="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
"$G" --headless --path . --import
"$G" --headless --path . --quit-after 3000 res://tests/unit/TestRunner.tscn
"$G" --headless --path . --quit-after 9000 res://tests/integration/WorldSmoke.tscn
```

## Current state

Sector streaming, vehicle physics, garage, businesses, mission engine and the
save system are implemented and covered by automated tests. Racing, traffic,
pedestrians, police patrols, audio and the Windows export are not built yet.
Read `Documentation/ROADMAP.md` for the honest per-feature status, and
`Documentation/TEST_REPORT.md` for what has actually been run.

## Documentation

`Documentation/` — GDD, ARCHITECTURE, TECHNICAL_DESIGN, ROADMAP, TEST_REPORT,
PERFORMANCE_REPORT, ASSET_MANIFEST, THIRD_PARTY_NOTICES, BUILD_GUIDE,
MULTIPLAYER_SETUP, CHANGELOG.
