# ASSET MANIFEST — OUTLAW CITY

Rule: nothing enters this project without a row here. No ripped assets, no
unverified licences, no non-commercial assets in a commercial build.

## Current state: no third-party assets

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

All 11 WAVs are original project assets generated from scratch by
`tools/build/generate_audio.py` (Python standard library, deterministic seed
1977). No sample, loop or recording from a third party is used. Format:
22,050 Hz mono, 16-bit PCM; total 3,599,482 bytes (≈3.4 MiB). Godot imported
them into `assets/audio/` on 2026-12-05.

| File | Duration | Origin | Licence | In-game usage |
|---|---:|---|---|---|
| `engine_loop.wav` | 1.00 s | `tools/build/generate_audio.py` | Original project code | looping engine audio per vehicle |
| `ui_click.wav` | 0.07 s | `tools/build/generate_audio.py` | Original project code | UI button click |
| `ui_confirm.wav` | 0.22 s | `tools/build/generate_audio.py` | Original project code | generated; not referenced by gameplay yet |
| `crash.wav` | 0.70 s | `tools/build/generate_audio.py` | Original project code | collision one-shot |
| `horn.wav` | 0.42 s | `tools/build/generate_audio.py` | Original project code | horn one-shot |
| `city_ambient.wav` | 8.00 s | `tools/build/generate_audio.py` | Original project code | looping city ambience (clear/overcast) |
| `rain_loop.wav` | 6.00 s | `tools/build/generate_audio.py` | Original project code | looping rain ambience |
| `music_menu.wav` | 31.00 s | `tools/build/generate_audio.py` | Original project code | looping menu music |
| `music_world.wav` | 31.00 s | `tools/build/generate_audio.py` | Original project code | looping world music |
| `siren.wav` | 2.00 s | `tools/build/generate_audio.py` | Original project code | generated; police do not reference it yet |
| `tyre_squeal.wav` | 1.20 s | `tools/build/generate_audio.py` | Original project code | generated; vehicle does not reference it yet |

`AudioMgr` returns `null` for a missing stream and every caller tolerates it, so
a missing audio file degrades to silence rather than a crash. No audio playback
is covered by an automated test.

## Third-party audio

None. If a third-party sound is added later, it needs a row above with source
URL, author, licence, commercial-use and attribution terms before it is used.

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
Adobe terms before use). No third-party asset has been downloaded or bundled.
