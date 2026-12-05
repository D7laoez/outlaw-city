# ASSET MANIFEST — OUTLAW CITY

Rule: nothing enters this project without a row here. No ripped assets, no
unverified licences, no non-commercial assets in a commercial build.

## Current state: no third-party art assets

Every visual currently in the game is generated at runtime by project code:

| Asset | Origin | Licence | Notes |
|---|---|---|---|
| Building window atlas | `CityGenerator._window_texture()` | Original project code | 64×64 procedural image |
| Road, sidewalk, lamp, water, grass materials | `CityGenerator` static builders | Original project code | `StandardMaterial3D` |
| Street/building geometry | `SectorBuilder` MultiMeshes | Original project code | Box/cylinder/sphere primitives |
| Player character mesh | `player_controller.gd` `_build_body()` | Original project code | Capsule/box primitives |
| Vehicle bodies, wheels, lights | `vehicle.gd` `_build_visual()` | Original project code | Box/cylinder primitives |
| UI theme, icons, slider grabber | `UIFactory` | Original project code | `SystemFont` (Bahnschrift/Segoe UI/Arial) |
| Rain particles | `weather_system.gd` | Original project code | `QuadMesh` + `ParticleProcessMaterial` |

`SystemFont` references fonts installed on the player's Windows machine. No font
files are redistributed, so no font licence is triggered.

## Audio

No audio files exist yet. `AudioMgr` returns `null` for a missing stream and
every caller tolerates it, so the game is silent but functional. Audio assets
must be added with a manifest row each (Freesound/OpenGameArt, CC0 preferred).

## Intake checklist for every future asset

1. Record: name, source URL, author, licence, commercial use, modification
   rights, attribution requirement, date checked, file path, in-game usage.
2. Prefer CC0. For CC BY, copy the required credit line into
   `THIRD_PARTY_NOTICES.md` and, if the licence requires it, into the credits UI.
3. Reject anything with an unclear licence, NC terms, or no author.
4. Never use manufacturer logos, real car names or protected designs.

## Planned sources (verified only when actually used)

Poly Haven (CC0 HDRIs/textures), ambientCG (CC0 PBR materials), Kenney (CC0 UI),
OpenGameArt (per-asset licences), Freesound (CC0/CC BY), Mixamo (check current
Adobe terms before use). No asset has been downloaded yet.
