# CHANGELOG — OUTLAW CITY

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
  runner exists.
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
  `scripts/police/police_manager.gd`) currently fail to parse and are excluded
  from this checkpoint.
* No frame-time numbers yet; no windowed verification after the ground fix.
