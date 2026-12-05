# PERFORMANCE REPORT — OUTLAW CITY

## Status

**No frame-time numbers have been measured yet.** The benchmark harness is built
and ready, but it requires a windowed run and windowed runs were stopped on
request during Session 1. Nothing in this report is estimated: anything not
measured is marked NOT MEASURED.

## Harness

```
GODOT="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
"$GODOT" --path . res://tests/performance/Benchmark.tscn -- --preset=1 --res=1280x720 --frames=240
```

Output line format:

```
[BENCH] preset=<0-3> res=<WxH> frames=<n> avg_ms=<> p95_ms=<> avg_fps=<> low1pct_fps=<> physics_ms=<> draws=<> prims=<> objects=<> static_mb=<>
```

The harness disables vsync and the FPS cap so the numbers describe the renderer,
not the display refresh. It boots the real city scene, warms up for 60 frames,
then samples `--frames` frames.

Planned matrix (not yet run): presets Low and Medium at 1280×720 and 1920×1080,
three runs each, on this machine and on the RTX 4060 target machine.

## Measured facts (from headless runs)

These are real measurements, but they are **simulation** numbers, not rendering
numbers. Headless mode runs physics and scripts without a renderer.

| Measurement | Value | How |
|---|---|---|
| Physics tick rate | 60 Hz | `project.godot` |
| Active sectors at steady state | 9 | `STREAM_RADIUS = 1` → 3×3 |
| Sector count after travel | 9, old sectors unloaded | integration test |
| Vehicle rest height (compact, 1150 kg) | 0.583 m, 4/4 wheels grounded | probe |
| Vehicle standing drift | 0.0 km/h | probe |
| Compact acceleration 0→11.8 km/h | 2.9 s | integration, AI throttle |
| Save file load | passes checksum, ~instant for this data size | unit test |

## Known performance risks in the current code

1. **Per-sector draw calls.** Each sector builds separate MultiMeshes for slabs,
   buildings, markings, lamps, trunks and leaves. Nine sectors is ~45–60 draw
   calls before vehicles, UI and props. Fine for now; needs measurement.
2. **Grounding cost.** Each vehicle runs 4 raycasts per physics tick plus a
   second pass for lateral grip.
3. **Sector build spikes.** Scene construction happens on the main thread at a
   budget of 2 sectors per frame; layout generation is on worker threads.
4. **No LOD yet.** Buildings are full-detail boxes with a shared triplanar
   material; there is no visibility-range or mesh LOD scheme.

## What must be measured before any performance claim

* Frame time at 1080p for each preset on the RTX 4060 machine.
* Draw calls per sector and per frame.
* VRAM (texture + mesh) and static memory growth while travelling.
* Frame-time spikes during sector transitions (this is the most likely defect).
* 8-player session cost (after multiplayer exists).

Target remains 60 FPS at 1080p on the RTX 4060 / i5-14400F profile. On this
machine (Iris Plus iGPU) that target is not expected to be reachable and must
not be claimed.
