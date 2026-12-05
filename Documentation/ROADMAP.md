# ROADMAP — OUTLAW CITY

Status vocabulary: NOT STARTED · IN PROGRESS · BLOCKED ·
IMPLEMENTED — NOT TESTED · TESTED — NEEDS POLISH · COMPLETE — VERIFIED

| # | Milestone | Status | Notes |
|---|-----------|--------|-------|
| 0 | Project audit, docs, git checkpoint | COMPLETE — VERIFIED | Baseline commit `532c28e`, this doc set |
| 1 | Core foundation: bootstrap, menu, player, camera, settings, saves | TESTED — NEEDS POLISH | Saves were unloadable before Session 1; fixed and covered by tests |
| 2 | Vehicles: physics, entry/exit, damage, garage data | TESTED — NEEDS POLISH | Handling under-tuned (compact 0→100 km/h ≈ 24 s measured); garage UI unopened in a run |
| 3 | City foundation: roads, buildings, districts, lighting, day/night, weather | TESTED — NEEDS POLISH | Streaming verified; visuals not re-inspected after the ground fix |
| 4 | World streaming, caching, sector state | COMPLETE — VERIFIED | 9-sector window, unload verified, no duplicates |
| 5 | Traffic + pedestrians + navigation | NOT STARTED | Scripts in the tree are work-in-progress and currently fail to parse |
| 6 | Racing framework + AI opponents | NOT STARTED | Race data and the race board exist; no runner |
| 7 | Economy, businesses, properties, finance UI | TESTED — NEEDS POLISH | Managers tested; finance/business screens not opened in a run |
| 8 | Missions, story, dialogue | TESTED — NEEDS POLISH | Engine + opening chain tested; dialogue UI absent |
| 9 | Police, wanted, pursuits | IN PROGRESS | Wanted heat works; patrols and pursuits absent |
| 10 | Multiplayer: ENet, dedicated server, validation | IMPLEMENTED — NOT TESTED | Code exists; no session has been run |
| 11 | Content production (districts, interiors, cars, events) | IN PROGRESS | Procedural city + 12 cars + 9 businesses + 4 race definitions |
| 12 | Performance, polish, QA | IN PROGRESS | Harness ready, no frame-time measurements yet |
| 13 | Windows x64 release | NOT STARTED | Export templates installed; no export run |

## Next session (S2) — proposed order

1. **Measure first.** Run the benchmark matrix on this machine, then on the
   RTX 4060 machine; write real numbers into `PERFORMANCE_REPORT.md`.
2. **Handling pass.** Tune the drive-force constant, add rolling resistance and
   longitudinal tyre slip from measured 0–100 times per class.
3. **Open every screen** in a windowed session and fix layout/behaviour defects
   (garage, finance, journal, map, race board).
4. **Vehicle storage flow.** Store/retrieve across properties, not just the home
   garage.
5. Only then start traffic/NPCs.

## Deferred with reasons

* **Racing runner**: needs a race state machine, checkpoints, positions and
  rewards; deliberately not mixed into Session 1's foundation work.
* **Traffic/NPCs**: require navigation baking and pooling; must not be added
  before the sector streaming budget is measured.
* **Audio**: no licensed assets yet; `AudioMgr` no-ops safely until they exist.
