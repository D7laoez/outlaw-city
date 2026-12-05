# TECHNICAL DESIGN — OUTLAW CITY

Engine: **Godot 4.7.2-stable**, Forward+, GDScript. Physics: GodotPhysics3D at
60 Hz. Renderer fallback: `gl_compatibility` for mobile/web presets.

## Physics layers

| Layer | Use |
|---|---|
| 1 | World (ground, buildings, props) |
| 2 | Player |
| 3 | Vehicle |
| 4 | NPC |
| 5 | Traffic |
| 6 | Props |
| 7 | Triggers |
| 8 | Police |

Vehicle wheel raycasts use mask `1 | 32` (World + Props) and exclude the car's
own RID.

## Vehicle model (`scripts/vehicles/vehicle.gd`)

Raycast suspension, one ray per wheel:

```
rest        = wheel_radius + ride_height          (compact: 0.62 m)
ray_length  = rest + SUSPENSION_TRAVEL (0.42)
compression = clamp(rest - hit_distance, -0.1, 0.42)
rel         = point_velocity · (-up)              (compression rate)
force       = stiffness * compression + damping * rel      # k·x + c·ẋ
stiffness   = mass * 32.0      damping = mass * 4.6
force       = clamp(force, 0, mass * 40)
apply_force(up * force, contact - origin)
```

Sign matters. `k·x - c·ẋ` inverts damping and makes the car jump on every
landing — that was Session 1's most visible bug.

Drivetrain: `engine_force = power(kW) * 34 * throttle * power_curve`, split
across driven wheels (`fwd` = front 2, `rwd` = rear 2, `awd` = all 4).
`power_curve = 1 - (v/top)^2.2`. Braking applies `brake_kN * 900 * brake_input`
on all four wheels. Lateral grip is a clamped impulse opposing lateral contact
velocity, with the handbrake cutting rear grip to 32%.

`apply_force` does not wake a sleeping `RigidBody3D`, so any driver input wakes
the body explicitly. Without this, a parked car never moves.

Damage: collisions above 5 m/s add damage scaled by impact; damage reduces
effective power (up to 35%) and resale value, and repair costs scale with it.

## Sector generation

Deterministic per sector: `seed = hash("novara_<x>_<y>")`. A sector is 4×4
blocks at 125 m road spacing, 14 m road width, 4 m sidewalks. Building height
range comes from the district profile. Output is pure data
(`buildings`, `slabs`, `parks`, `lamps`, `markings`, `water`, `origin`), which
`SectorBuilder` turns into MultiMeshes plus one `StaticBody3D` holding all
collision boxes for the sector.

Thread safety: generation never touches the `Data` autoload node. `Data`'s
lookup helpers are `static` and are reached through a preloaded
`const DataScript` so worker threads only touch plain script data.

## Rendering budget decisions

* One shared material per surface class (building with procedural window atlas,
  road, sidewalk, lamp, water, grass, markings), reused across all sectors.
* Buildings cast shadows; markings, lamps, trunks and leaves do not.
* Street lamps are emissive geometry plus a pooled `OmniLight3D` ring around the
  player (6 lights max) rather than one real light per lamp.
* Vehicle headlights are emissive lenses for everyone; real `SpotLight3D`s only
  on the player's car, energy 0 by day.
* Presets: Low 60 m shadows / no MSAA / no SSAO; Medium 120 m / 2× MSAA;
  High 180 m / 4×; Very High 260 m / 4× + SSAO.

## Save/load

`SAVE_VERSION = 2`. Atomic write: temp file, copy current to `.bak`, rename.
Integrity: SHA-256 over a canonicalised copy of the data (integral floats folded
to ints, keys sorted) so a JSON round-trip cannot change the digest. Loading
falls back to the `.bak` copy and then migrates by version before applying.

## Error handling rules

* Optional systems are loaded through `ResourceLoader.exists()` and skipped if
  absent, so a missing subsystem degrades a feature instead of breaking boot.
* Every user-facing failure goes through `Game.notify(text, "error")` so it is
  visible in the HUD instead of only in the console.
* Tests fail loudly: `quit(1)` on any failed assertion, watchdog `quit(2)` if a
  run stalls.
