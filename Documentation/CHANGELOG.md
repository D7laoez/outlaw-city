# CHANGELOG — OUTLAW CITY

## Session 4 — 2026-12-05 (CC0 visual asset pass)

### Added

* **Poly Haven PBR surface set** (CC0, 2K): `asphalt_01` (albedo/normal/
  roughness) on every road plane, `concrete_pavement_02` on sidewalk slabs, and
  `rectangular_facade_tiles` normal/roughness on building facades. Materials fall
  back to the original flat colours if a map is missing.
* **Kenney Animated Characters Protagonists 1.2** (CC0): rigged medium,
  feminine, large and small characters; idle/walk/run/jump GLB clips are copied
  into a runtime `AnimationLibrary`. The player uses the medium body; the 30
  pooled pedestrians use all four variants with distance/velocity-driven
  walk/run playback. Primitive bodies remain as a hidden fallback.
* **Kenney Car Kit 3.1** (CC0): eight bodies (sedan, sedan-sports, SUV, van,
  taxi, police, race, hatchback) are selected by `VehicleSpec.klass`. Player car
  paint tints the model body; traffic cars pick sedan/SUV/sports/taxi/van models.
* **Building and sidewalk detail**: batched rooftop AC units, water tanks and
  antennas, plus benches, planters and bins along every block. Six extra
  `MultiMeshInstance3D` draws per sector, no per-object nodes.
* **Asset probes**: `CharacterProbe` (model, four clips, bone motion on Run) and
  `MaterialProbe` (road/walk/facade maps bound). Both pass.

### Fixed

* `AnimationPlayer` has no `add_animation` in Godot 4 — the character loader now
  builds an `AnimationLibrary` and calls `add_animation_library("", lib)`.
* Type-inference errors in `sector_builder.gd` (`side` loop is Variant) fixed
  with explicit `float` locals; `ParseCheck` is 64/0 again.

### Licence / scope notes

* All imported assets are CC0; source URL, author, file path and usage are in
  `Documentation/ASSET_MANIFEST.md`, notices in `THIRD_PARTY_NOTICES.md`.
* Mixamo, Freesound, Fab and itch.io were not used: they need an account/login
  or an API token, and no credential was entered. Poly Haven and Kenney were
  downloaded from the publishers' own endpoints/API.
* No new performance run was made in this session; the 44.9 FPS / 24.0 FPS
  figures predate the added skinned characters and traffic models. A fresh
  windowed benchmark is still required before claiming the 1080p target.
* Windows export rebuilt at 14:29: `build/OutlawCity.exe`, **148,997,400
  bytes** (was 110,182,456); headless boot exit 0 and the dedicated-server
  argument still prints `listening on port 7801`.

## Session 3 — 2026-12-05 (multi-agent verification + hardening)

### Fixed (from the read-only audit)

* **HUD could freeze on the sixth notification** — the trim loop freed nodes
  with deferred `queue_free` without removing them from the tree, so the child
  count never dropped. It now removes then frees (`hud.gd`).
* **Vehicle acceleration was capped at ~49 km/h** — `linear_damp_mode` was
  `COMBINE`, adding the project default (0.1) on top of the car's 0.08.
  Replaced with `DAMP_MODE_REPLACE` + `linear_damp = 0.02`; compact 0→100 km/h
  now measures **14.21 s**.
* **Dedicated server hosted an empty lobby** — it now loads `world.tscn` after
  `host()`, so clients join a simulated world.
* **Quit-to-menu autosave silently failed while paused** — autosave now accepts
  `PLAYING` or `PAUSED`.
* **Location/race pads could not be interacted with** — the marker root is now a
  `StaticBody3D` on layer 7, so the player's interaction ray hits it. Vehicles no
  longer collide with marker pads.
* **Police line-of-sight was last-unit-wins** — closeness is aggregated once per
  tick, so one far unit cannot cancel a pursuit.
* **Sector workers and stale builds could outlive the world** — `world._exit_tree`
  calls `shutdown()`, which waits for pending tasks; builds outside the current
  radius window are discarded.
* **Malformed save sections could abort the load** instead of falling back to
  `.bak` — `meta`/`data` types are validated before casting.
* **Race abort emitted an empty id** — the id is captured before clearing.
* **Selling the active car left a ghost vehicle** — the garage UI disables SELL
  while that car is spawned in the world.
* **Duplicate transaction ids never expired** — ids now carry a 3 s TTL and are
  pruned, so a legitimate rebuy after a sale works while double-clicks are
  rejected.
* **Garage capacity ignored properties** — capacity is `4 + total property
  slots`; dealership shows that value.
* **RESET DEFAULTS left custom keybinds** — it now clears bindings and resets
  every setting.
* **Multiplayer purchases touched only the host wallet** — the server now pushes
  an authoritative wallet/garage/business/property snapshot to the buyer, and
  the world spawns remote player capsules from validated transforms.
* **Journal hid mission dialogue** — the stored `dialogue` line is rendered in
  the mission card.
* **Map OWNED flag compared location ids to property ids** — removed the false
  comparison; owned properties remain listed in the property legend.

### Added verification

* `WorldExtra`: 52 assertions (districts, camera rig, sector window, idempotent
  refresh, clean shutdown).
* `DrivingTest`: 18 assertions (0→100 km/h, results modal, REPLAY with 3 AI and
  4 rebuilt rings).
* `PropertyTest`: 16 assertions (purchase, capacity, save/load round-trip).
* `UiSmoke`: 29 assertions (every screen opens, builds and closes).
* Total verified: **56 + 16 + 33 + 52 + 19 + 18 + 29 = 223 assertions**, plus
  **61 scripts / 0 parse failures**.
* Windows export rebuilt at 13:18: `build/OutlawCity.exe`, **110,182,456 bytes**;
  headless boot exit 0; dedicated-server argument prints
  `[OUTLAW CITY] Dedicated server listening on port 7799` and loads the world.

## Session 2 — 2026-12-05

### Added / completed

* **Traffic** (`traffic_manager.gd`, `traffic_vehicle.gd`): 18-car pooled
  kinematic traffic with lane following, a 24 s light cycle, distance
  spawn/despawn and update-rate LOD.
* **Pedestrians** (`npc_manager.gd`, `pedestrian.gd`): 30-walker pool on
  sidewalk routes, vehicle-threat reaction, distance-gated updates.
* **Racing** (`race_manager.gd`): 4 events, 3 AI opponents, countdown,
  checkpoints, 2–3 laps, live positions, prize/reputation payouts, one reward
  per race, and a race board wired to `start_race`.
* **Race results modal** (`race_results.gd`): position, time, prize, CONTINUE
  and REPLAY; `game_ui.gd` restarts the selected race after the modal closes.
* **Police and wanted** (`police_manager.gd`, `wanted_system.gd`): 5 wanted
  levels, heat decay, up to 3 pursuit sedans with lightbars, spawn/despawn.
* **Audio**: 11 original procedural WAVs generated by
  `tools/build/generate_audio.py`; `AudioMgr` wires engine loops, horn, crash,
  UI click, menu/world music and city/rain ambience.
* **Dealership/property screen** (`dealership_ui.gd`): vehicle and property
  purchases reachable from the pause menu and garage.
* **Keyboard remapping** in Settings: persisted to `user://settings.cfg` via
  `Settings.set_binding()` / `Settings.apply_bindings()`.
* **Parse gate** (`tests/unit/ParseCheck.gd`): 61 scripts load and instantiate,
  0 failures.
* **SystemsTest** (`tests/integration/SystemsTest.gd`): 19 assertions covering
  traffic, pedestrians, a full Core Loop race and police spawn/despawn.
* **Windows export**: `export_presets.cfg` plus `build/OutlawCity.exe`
  (110,165,104 bytes), boot-tested with `--headless --quit-after 90` exit 0.
* **Two-process localhost multiplayer test**: server saw 2 players, received
  chat, client reached CONNECTED with peer `[1]`; core `network_manager.gd`
  byte-identical to HEAD. Cross-machine still untested.
* **Distance LOD** for traffic and pedestrians: full rate near the player,
  1/2 or 1/3 rate farther out.

### Verified

* Unit tests: **56 passed / 0 failed**.
* WorldSmoke: **33 passed / 0 failed**.
* SystemsTest: **19 passed / 0 failed**.
* ParseCheck: **61 scripts / 0 failures**.
* Export boot: **exit 0** (headless).
* Benchmark, Medium 1280×720, 180 frames, after LOD: **22.25 ms / 44.9 FPS**,
  p95 28.92 ms, 1% low 25.0 FPS, physics 5.63 ms, 145 draws, 364,919 prims.
* Benchmark, Low 1280×720: 50.5 FPS, 1% low 28.1.
* Benchmark, Medium 1920×1080, 120 frames: 24.0 FPS, p95 45.04 ms.
  1080p/60 is **not** achieved on the integrated dev machine.

### Changed

* Documentation set rewritten to match the tree: README, ROADMAP, GDD,
  ARCHITECTURE, TECHNICAL_DESIGN, TEST_REPORT, PERFORMANCE_REPORT,
  ASSET_MANIFEST, BUILD_GUIDE, MULTIPLAYER_SETUP, THIRD_PARTY_NOTICES.
* Roadmap no longer claims racing/traffic/police/audio/export are unbuilt.

### Open

* Cross-machine multiplayer and 8-peer load: **NOT TESTED**.
* Remote peer spawning and network race sync: **NOT IMPLEMENTED**.
* UI smoke test and race REPLAY verification: **IN PROGRESS**.
* Audio playback: **NOT TESTED**.
* Visual quality: **NOT VERIFIED**.
* RTX 4060 / 1080p performance: **NOT MEASURED**; 1080p/60 is not achieved on
  the Iris Plus dev machine.
* Vehicle handling tune is not re-verified after the latest damping change;
  `tests/integration/DrivingTest.tscn` exists but its result is not recorded.
* `SystemsTest` prints lambda-capture errors while police units are freed, and
  headless runs print ObjectDB/resource leak warnings at shutdown; tests still
  exit 0.

### Resolved from Session 1

* The four WIP scripts (`npc`, `racing`, `traffic`, `police`) now parse and run.
* Frame-time numbers now exist (see above); the old "no measurements" note is
  obsolete.

## Session 1 — 2026-12-05

### Added

* **World hub** (`scenes/world/world.tscn`, `scripts/world/world.gd`): environment
  and sky, day/night, weather, streaming, player spawn on the road at the home
  garage, owned-vehicle spawn, location and race markers, UI layer, graphics
  preset application, frame-capture mode.
* **UI layer**: `game_ui.gd` host, `pause_menu.gd`, and four data-backed panels —
  `garage_ui.gd` (upgrade/repair/paint/sell/store), `business_ui.gd` (income,
  expenses, upgrades, purchase catalog, ledger), `journal_ui.gd` (active /
  available / completed missions), `map_ui.gd` (district grid, locations,
  properties), plus an honest `race_ui.gd` that disables starts until the race
  runner exists (now enabled in Session 2).
* **Input setup** extracted to the `InputSetup` autoload; every action is now
  created before binding, so missing `look_up`/`look_down` actions no longer
  spam errors.
* **Test harness**: `tests/unit/TestRunner` (56 assertions), 
  `tests/integration/WorldSmoke` (33 assertions), both with watchdogs and real
  exit codes; `tests/performance/Benchmark` scene for frame-time sampling.
* **Documentation set**: GDD, architecture, technical design, roadmap, asset
  manifest, third-party notices, performance report, test report, build guide,
  multiplayer setup, this changelog.

### Fixed

* **Saves could never be loaded** — checksum was computed before JSON
  serialisation and verified after parsing. Now hashed over a canonical form.
* **No sector ever streamed in** — worker tasks lost their return value; layouts
  now arrive through a mutex-guarded result map.
* **Ground and water in the wrong place** — per-sector ground was sector-local
  while buildings were world-space, so nothing outside sector (0,0) had a floor.
* **Cars launched into the air** — suspension damping sign was inverted.
* **Half power on FWD/RWD cars** — drive force is now split across driven wheels.
* **Parked cars never moved** — `apply_force` does not wake a sleeping rigid
  body; input now wakes it.
* **MultiMesh colour errors** — `use_colors` is set before `instance_count`.
* **HUD wrapping** — money and reputation printed one character per line.
* **Worker-thread data access** — world lookup helpers are static and reached
  through a preloaded script instead of the `Data` autoload node.
* Input actions `look_up`/`look_down` were used by the camera but never created
  (≈800 engine errors per minute of runtime).

### Changed

* Player spawn moved onto the road at x = 1250 so no building can overlap it.
* `--capture` mode added to `world.gd` for self-captured verification frames.

### Known issues

* Vehicle handling is under-tuned: the 90 kW compact accelerates at ≈1.1 m/s²
  (0→100 km/h ≈ 24 s). Tuning is scheduled for Session 2.
* Four WIP system scripts (`scripts/npc`, `scripts/racing`, `scripts/traffic`,
  `scripts/police/police_manager.gd`) failed to parse and were excluded from
  this checkpoint. **Resolved in Session 2.**
* No frame-time numbers existed at that point; no windowed verification after
  the ground fix. **Superseded by the Session 2 benchmark.**
