# TEST REPORT — OUTLAW CITY

Last run: 2026-12-05 (Session 1). Engine: Godot 4.7.2-stable.
Machine: i7-1065G7 / Intel Iris Plus / 16 GB / Windows 10.

Only commands that were actually executed are listed. Exit codes are the real
shell exit codes, not interpretations.

## Runner

```
GODOT="/d/Tools/Godot/Godot_v4.7.2-stable_win64_console.exe"
```

| # | Command | Exit | Result |
|---|---------|------|--------|
| 1 | `"$GODOT" --headless --path . --import` | 0 | 0 parse errors, all resources resolved |
| 2 | `"$GODOT" --headless --path . --quit-after 3000 res://tests/unit/TestRunner.tscn` | 0 | **56 passed, 0 failed** |
| 3 | `"$GODOT" --headless --path . --quit-after 9000 res://tests/integration/WorldSmoke.tscn` | 0 | **33 passed, 0 failed** |

`--quit-after` is an outer guard only: both runners print their own summary and
call `quit(1)` on failure, and both have an internal watchdog that fails the run
if it stalls.

## Unit coverage (`tests/unit/TestRunner.gd`)

| Area | Assertions | What is actually checked |
|------|-----------|--------------------------|
| Economy | 11 | zero/negative/overdraw rejection, balance immutability on rejection, duplicate transaction-id rejection, earn/negative-earn, transaction log |
| Progression | 4 | XP threshold level-up, leftover XP, reputation gain, reputation floor at 0 |
| Save round-trip | 8 | write slot, state reset, reload, wallet, reputation, owned vehicle and vehicle damage restored |
| Save recovery | 3 | corrupt primary falls back to `.bak`, corrupt primary+backup rejected, checksum mismatch rejected |
| Save migration | 5 | version 1 payload migrates, wallet/day/level preserved, v2 fields filled |
| Garage | 10 | cannot sell only car, purchase blocked without funds, purchase succeeds, upgrade raises effective power, upgrade cap, damage lowers power, repair clears damage |
| Businesses | 8 | purchase, income, expenses, daily net applied to wallet, upgrade raises level and income, purchase blocked without funds |
| Missions | 6 | auto-start, prerequisite gating, direct start of locked mission rejected, visit objective completes mission, reward paid, next mission unlocks |

Tests back up all four save slots before running and restore them afterwards, so
they do not destroy a real career save.

## Integration coverage (`tests/integration/WorldSmoke.gd`)

Boots the real `world.tscn` headless and drives it:

* player spawns, stands on ground collision, height is at street level
* starter vehicle spawns, settles on its suspension, sits at road height, is not drifting
* throttle accelerates the car and it travels forward; brakes slow it down again
* 9 sectors stream in around the player and never exceed the stream radius
* no duplicate sector nodes; sector node count always equals the active set
* travel (2,2) → (1,1) → (3,2) loads the destination sector and unloads far ones
* HUD binds, district name and time-of-day resolve
* player enters and exits the vehicle
* save and load while the world is live, wallet restored

## Not tested (and why)

| Check | Status | Reason |
|-------|--------|--------|
| Frame time / draw calls / VRAM | **NOT MEASURED** | Benchmark harness exists (`tests/performance/Benchmark.tscn`) but needs a windowed run; windowed runs were stopped on request |
| Visual inspection after the ground fix | **NOT VERIFIED** | Captures were taken before the fix; no new windowed run was made |
| Cross-machine multiplayer | **NOT TESTED** | Requires a second machine |
| Two-client session | **NOT TESTED** | Not run in Session 1 |
| Audio | **NOT TESTED** | No audio assets exist yet; all `AudioMgr` calls no-op when a stream is missing |

## Bugs found by these tests (fixed in Session 1)

1. **Saves could never be loaded.** The checksum was computed over ints before
   JSON serialisation and verified against floats after parsing, so every load
   failed the integrity check. Fixed by hashing a canonicalised form (integral
   floats folded back to ints, keys sorted).
2. **No sector ever streamed.** `WorkerThreadPool.wait_for_task_completion()`
   returned the wrong value on this engine build, so every layout came back
   null. Fixed with a mutex-guarded result handoff.
3. **Ground collision was in the wrong place.** Per-sector ground was offset in
   sector-local space while buildings were in world space, so everything except
   sector (0,0) had no floor. Player and car fell through. Fixed by offsetting
   ground and water to the layout origin.
4. **Suspension damper had an inverted sign**, so every landing launched the car
   several metres into the air. Fixed to `F = k·x + c·ẋ`.
5. **Driven wheels received half the intended power** (0.25 per wheel applied to
   drive wheels only). Fixed by splitting the total force across driven wheels.
6. **A parked car never moved**: `apply_force()` does not wake a sleeping
   `RigidBody3D`. Fixed by waking the body on driver input.
7. **MultiMesh instance colours were set after `instance_count`**, producing
   hundreds of engine errors per sector. Fixed by setting `use_colors` first.
8. **HUD money and reputation wrapped one character per line** because the
   top-bar labels inherited word-wrap. Fixed with explicit minimum widths and
   autowrap disabled.
