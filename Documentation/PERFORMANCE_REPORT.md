# PERFORMANCE REPORT — OUTLAW CITY

## Status

Measured on **2026-12-05** on the development machine:

* CPU/GPU: i7-1065G7 / Intel Iris Plus integrated graphics
* RAM: 16 GB · OS: Windows 10
* Engine: Godot 4.7.2-stable, Forward+
* Preset 1 = Medium, preset 0 = Low; vsync disabled by the harness

**This is not the RTX 4060 / i5-14400F target machine.** The target profile has
not run the benchmark. 1080p at 60 FPS is **NOT achieved on the integrated dev
machine**; no 60 FPS claim is supported by any data here.

**Session 4 caveat:** these numbers were captured before the Poly Haven 2K PBR
maps, four skinned pedestrian variants, the Kenney traffic-car models and the
extra MultiMesh street/rooftop detail were added. No windowed benchmark has been
run since; the asset pass has **no post-integration FPS measurement** yet.

## Harness

```bash
GODOT="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
"$GODOT" --path . res://tests/performance/Benchmark.tscn -- --preset=1 --res=1280x720 --frames=180
"$GODOT" --path . res://tests/performance/Benchmark.tscn -- --preset=0 --res=1280x720
"$GODOT" --path . res://tests/performance/Benchmark.tscn -- --preset=1 --res=1920x1080 --frames=120
```

The harness boots the real `world.tscn`, disables vsync and the FPS cap, warms
up for 60 frames, then samples `--frames` frames. Output format:

```
[BENCH] preset=<0-3> res=<WxH> frames=<n> avg_ms=<> p95_ms=<> avg_fps=<> low1pct_fps=<> physics_ms=<> draws=<> prims=<> objects=<> static_mb=<>
```

## Measured results

### Preset 1 (Medium), 1280×720, 180 frames

```
[BENCH] preset=1 res=1280x720 frames=180 avg_ms=22.25 p95_ms=28.92 avg_fps=44.9 low1pct_fps=25.0 physics_ms=5.63 draws=145 prims=364919
```

| Metric | Value |
|---|---|
| Average frame time | **22.25 ms** |
| Average FPS | **44.9** |
| 95th percentile frame time | 28.92 ms |
| 1% low FPS | 25.0 |
| Physics time | 5.63 ms |
| Draw calls | 145 |
| Primitives | 364,919 |

This run was made **after distance-LOD throttling** was added to traffic and
pedestrians (full update rate near the player, 1/2 rate beyond 60–70 m, 1/3 rate
beyond 110–120 m). Pre-LOD numbers are superseded and are not quoted as current
results.

### Preset 0 (Low), 1280×720

**50.5 average FPS, 1% low 28.1 FPS.**

### Preset 1 (Medium), 1920×1080, 120 frames

**24.0 average FPS, p95 45.04 ms.** This is the only 1080p data point. It is on
integrated graphics, not the RTX 4060 target.

## Interpretation

* Medium/720p is 44.9 average FPS after LOD throttling, with physics at 5.63 ms
  and 145 draw calls.
* Low/720p reaches 50.5 average FPS but its 1% low is 28.1 FPS, so frame-time
  spikes remain.
* Medium/1080p is 24.0 average FPS on this iGPU. This does not predict RTX 4060
  performance, and it definitively does not demonstrate 1080p/60 here.
* Physics at 5.63 ms leaves roughly 11 ms of the 16.67 ms frame budget at 60 Hz
  on paper, but the actual average frame is 22.25 ms at 720p Medium. Rendering
  and frame pacing, not only physics, limit this machine.

## Not measured

* RTX 4060 / i5-14400F at 1080p for any preset.
* Multi-run variance (three runs per config) and thermal steady state.
* VRAM and texture-memory growth while travelling.
* Frame-time spikes during sector transitions, isolated from ordinary spikes.
* 8-player session cost.
* Post-LOD 1080p at presets 0, 2 and 3.

## Known performance risks in the current code

1. **Per-sector draw calls.** Each sector builds separate MultiMeshes for slabs,
   buildings, markings, lamps, trunks and leaves. Medium/720p measured 145 draws
   with city life active — still worth watching at 1080p.
2. **Grounding cost.** Each vehicle runs four raycasts per physics tick plus a
   lateral-grip pass. Physics measured 5.63 ms after LOD throttling.
3. **Sector build spikes.** Scene construction happens on the main thread at a
   budget of 2 sectors per frame; layout generation is on worker threads.
4. **No mesh LOD yet.** Buildings are full-detail boxes with a shared triplanar
   material. The only distance LOD currently is update-rate throttling for
   traffic and pedestrians, not geometry reduction.
5. **No authored occlusion/visibility tuning.** The engine has occlusion culling
   enabled, but no per-sector visibility ranges are authored.

## What must be measured before any performance claim

* Frame time at 1080p for each preset on the RTX 4060 machine, three runs each.
* Draw calls per sector and per frame at 1080p.
* VRAM (texture + mesh) and static memory growth while travelling.
* Frame-time spikes during sector transitions.
* 8-player session cost.

Target remains 60 FPS at 1080p on the RTX 4060 / i5-14400F profile. That target
is **not measured** and must not be claimed. On this machine (Iris Plus iGPU),
Medium/720p is 44.9 FPS and Medium/1080p is 24.0 FPS; 60 FPS at 1080p is not
reachable here.
