# ROADMAP — OUTLAW CITY

Status vocabulary:
**NOT STARTED · IN PROGRESS · BLOCKED · IMPLEMENTED — NOT TESTED ·
IMPLEMENTED — TESTED (scoped) · TESTED — NEEDS POLISH · COMPLETE — VERIFIED**

`COMPLETE — VERIFIED` is used only where an automated test directly proves the
claim. `IMPLEMENTED — TESTED` is a scoped claim: a specific runtime check passed,
but the feature is not fully covered. Everything else is scoped in the notes.

| # | Milestone | Status | Evidence / notes |
|---|-----------|--------|------------------|
| 0 | Project audit, documentation, git checkpoint | COMPLETE — VERIFIED | Session 3 commit `fe0ebff`; this doc set refreshed 2026-12-05. Process artifact, no runtime test applies |
| 1 | Core foundation: bootstrap, menu, player, camera, settings, saves | TESTED — NEEDS POLISH | Save/load is COMPLETE — VERIFIED; player spawn/enter-exit and the camera rig/SpringArm are asserted by `WorldExtra`; menu/settings covered by UI smoke |
| 2 | Vehicles: physics, entry/exit, damage, garage data, 12 specs | TESTED — NEEDS POLISH | Spawn, suspension rest, throttle, brake, enter/exit covered; compact 0→100 km/h measured at **14.21 s** in `DrivingTest`; damping mode fixed (`DAMP_MODE_REPLACE`) |
| 3 | City foundation: roads, buildings, districts, lighting, day/night, weather | TESTED — NEEDS POLISH | `WorldExtra` proves all 7 districts and all 25 sector cells resolve; Poly Haven asphalt/concrete/facade PBR maps + rooftop AC/tank/antenna and sidewalk furniture added; visual inspection still missing |
| 3b | CC0 character/vehicle asset pass | COMPLETE — VERIFIED | Kenney protagonist rig + idle/walk/run/jump copied into an AnimationLibrary (`CharacterProbe` bone delta 0.217); four pedestrian variants, eight car bodies, paint tint; Poly Haven maps bound (`MaterialProbe`). Licences recorded |
| 4 | World streaming, caching, sector state, 9-sector window | COMPLETE — VERIFIED | `WorldSmoke` + `WorldExtra`: 9 sectors max, exact radius window, no duplicates, idempotent refresh, clean shutdown |
| 5 | Traffic, pedestrians, city life | TESTED — NEEDS POLISH | `SystemsTest`: 18-car traffic pool and 30-pedestrian pool are active in the real scene. Distance-LOD throttling added. Lane following, traffic-light obedience, avoidance and crowd behaviour have no assertions |
| 6 | Racing framework, checkpoints, laps, AI opponents | TESTED — NEEDS POLISH | `SystemsTest` runs Core Loop end-to-end; `DrivingTest` verifies the results modal, reward, REPLAY with 3 AI and 4 rebuilt rings (18/18). Other 3 race definitions untested |
| 7 | Economy, businesses (9), properties (6), finance UI | TESTED — NEEDS POLISH | Business manager has 8 unit assertions; `PropertyTest` 16/16 covers purchase/capacity/save; dealership screen builds (112 controls); finance interactions untested |
| 7b | UI screens: HUD, pause, garage, dealership, business, journal, map, race board, settings | TESTED — NEEDS POLISH | `UiSmoke` 29/29 opens, builds and closes every screen; settings stores keybindings. No click-through assertions |
| 8 | Missions (9), story, dialogue | TESTED — NEEDS POLISH | Mission engine and opening chain covered; journal now renders the stored dialogue line; no dialogue conversation UI |
| 9 | Police, wanted levels, pursuits | IMPLEMENTED — TESTED | `SystemsTest`: crime raises wanted to ≥3, police units spawn, clear makes them despawn; line-of-sight is now aggregated per tick, pursuit driving not asserted |
| 10 | Multiplayer: ENet, dedicated server, validation | IMPLEMENTED — TESTED (localhost two-process) | Server saw 2 players and received `Rookie: session handshake`; client reached CONNECTED with peer `[1]`. Server now pushes authoritative wallet/garage state and the world spawns remote capsules; those two paths are NOT TESTED yet. Cross-machine remains NOT TESTED |
| 11 | Content production: districts, cars, businesses, missions, races, audio | IN PROGRESS | 7 district types, 12 vehicles, 9 businesses, 6 properties, 9 missions, 4 races, 11 original WAVs |
| 12 | Performance, polish, QA | IN PROGRESS | Medium/720p now 44.9 avg FPS (145 draws), Low/720p 50.5, Medium/1080p 24.0 on Iris Plus. 1080p at 60 FPS is NOT achieved on the integrated dev machine; RTX 4060 not measured |
| 13 | Windows x64 release | TESTED — NEEDS POLISH | `build/OutlawCity.exe` rebuilt **148,997,400 bytes** (14:29) and boots `--headless --quit-after 90` exit 0; dedicated-server argument prints `listening on port 7801`; windowed, clean-machine, installer and signing untested |

## What is actually proven

* **Streaming:** `WorldSmoke` — start sector loaded, 9-sector cap, no duplicate
  nodes, `(2,2) → (1,1) → (3,2)` travel streams the destination and unloads a
  far sector, node count matches the active set.
* **Saves:** 16 unit assertions across round-trip, recovery and migration, plus
  save/load while the world is live.
* **Money:** 12 unit assertions covering rejection, duplicate transaction ids,
  balance immutability and the ledger.
* **Driving:** spawn on the road, suspension rest, no standing drift, throttle
  and brake response, enter/exit.
* **Racing, traffic, police:** the 19-assertion `SystemsTest`, plus the
  18-assertion `DrivingTest` for acceleration, results and replay.
* **World/player/camera:** the 52-assertion `WorldExtra` (districts, camera rig,
  sector window, idempotent refresh, clean shutdown).
* **UI screens:** the 29-assertion `UiSmoke` (every screen builds and closes).
* **Properties:** the 16-assertion `PropertyTest` (purchase, capacity, save).
* **Multiplayer:** two localhost processes — server player list reached 2,
  `SERVER_GOT_CHAT: true`, `SERVER_CHAT: Rookie: session handshake`, client
  `CLIENT_STATUS: 3` (CONNECTED) with `CLIENT_PEERS: [1]`. Cross-machine is not
  proven.
* **Parse gate:** 64 scripts load and instantiate, 0 failures.
* **Assets:** `CharacterProbe` and `MaterialProbe` pass; Poly Haven + Kenney are
  CC0 and recorded in `ASSET_MANIFEST.md`.

## Next session — proposed order

1. **Collect cross-machine evidence.** Re-run the localhost two-process check
   across two machines on one LAN, record output, and check disconnect cleanup,
   duplicate-purchase rejection and 8-peer cost.
2. **Measure the target.** Run the 1080p benchmark matrix (presets Low/Medium,
   three runs each) on the RTX 4060 / i5-14400F machine and write the numbers
   into `PERFORMANCE_REPORT.md`. The integrated machine already shows 1080p/60
   is not reachable there. Re-measure after the skinned characters and car
   models, which have no post-asset FPS number yet.
3. **Human visual QA.** Capture day/rain/night/race frames with the new models
   and PBR surfaces and check scale, facing direction, clipping and lighting.
4. **Coverage gaps.** Add assertions for traffic lane behaviour, pedestrian
   avoidance, AI race positions, property/finance click-through and the
   remaining three race definitions.
5. **Handling pass, if still needed.** Compact 0→100 is 14.20 s; tune per-class
   targets and add rolling resistance/longitudinal slip if the feel is off.
6. **Content and interiors.** The city is procedural; interiors and a dialogue
   conversation UI are the largest remaining content gaps.

## Not deferred any more

Racing, traffic, pedestrians, police, audio and the Windows export all exist in
the tree now. The old roadmap deferred them; that is no longer accurate.

## Still deliberately out of scope

* **Visual quality claims:** the CC0 models and PBR maps are integrated and
  probe-tested, but there has been no human art-direction pass or reference
  comparison.
* **1080p / RTX 4060 performance claims:** requires the target machine and the
  benchmark matrix.
* **Cross-machine multiplayer:** requires a second PC and recorded evidence.
* **Installer, code signing, store submission:** none of these exist.
