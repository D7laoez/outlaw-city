# GAME DESIGN DOCUMENT — OUTLAW CITY
### Build Your Empire. Own the Streets.

## Identity

Open-world urban action game with street racing, a business empire and vehicle
ownership. Single-player first, ENet multiplayer second. Fictional city of
**Novara City**. No horror, no supernatural content, no real brands.

Original cars are fictional (Vesper Hatch, and eleven more in
`resources/vehicles/`). No manufacturer names, logos or protected designs.

## The player's start

$5,000, one compact car, no property, no businesses, no reputation. Level 1.

## Progression paths

| Path | Loop | Backed by |
|---|---|---|
| Street racing | enter events, win, raise racing reputation | `RaceManager` — 4 events, 3 AI opponents, countdown/checkpoints/laps/rewards; Core Loop tested end-to-end |
| Business empire | buy, upgrade, collect daily net income | `BusinessManager` (tested) |
| Vehicle industry | buy, repair, upgrade, resell vehicles | `GarageManager` (tested) + dealership screen |
| Exploration & missions | discover locations, complete contracts | `MissionManager` (tested) |
| City life | traffic, pedestrians, police response | `TrafficManager` (18), `NPCManager` (30), `PoliceManager` (wanted-driven) |
| Multiplayer | races, events, rankings | `NetMgr` — localhost two-process verified; cross-machine untested |

## Districts

| Sector map key | District | Purpose |
|---|---|---|
| downtown | The Glass Core | skyscrapers, commerce, business purchases |
| industrial | Steel and Smoke | warehouses, workshops, freight |
| residential | Home Streets | houses, shops, safehouses |
| luxury | High Ground | villas, showrooms, premium events |
| harbor | Salt and Containers | terminals, containers, waterfront roads |
| suburbs | Open Asphalt | highways, fuel stops |
| underground | Off the Grid | hidden garages, unsanctioned races |

Each sector carries a district profile (palette, floor range, density, police
weight) used by the generator, the minimap and the mission text.

## Vehicles

12 specs, each with mass, power (kW), top speed, gears, grip, steering lock,
brake force and drivetrain. Seven upgrade lines (engine, transmission, brakes,
tyres, suspension, exhaust, body) each change real handling numbers:
power, top speed, grip, braking, mass and steering lock.

## Economy

Every business has purchase price, base income, daily expense, upgrade cost and
max level. Income/expense scale with level. A day applies `income - expense` to
the wallet through `Game.earn`/`Game.spend`, so the ledger stays truthful.

## Missions

Missions are data (`resources/missions/missions.json`): id, giver, district,
summary, dialogue, prerequisites, objectives, rewards. Objectives are evaluated
against live state (`visit`, `own_vehicle`, `business`, `property`, `race_won`,
`earn_money`, `missions_done`, `wanted_escape`), never against scripted flags.

## Status of advertised content

| Feature | Status |
|---|---|
| Player controller, interaction | TESTED — NEEDS POLISH |
| Camera rig | IMPLEMENTED — NOT TESTED (no camera assertion) |
| Vehicle physics (suspension, drivetrain, damage) | TESTED — NEEDS POLISH (handling tune not re-verified) |
| Vehicle ownership, upgrades, repair, paint | TESTED — NEEDS POLISH (manager covered; garage UI under smoke test) |
| Sector streaming | COMPLETE — VERIFIED |
| Save/load, backup, migration | COMPLETE — VERIFIED |
| Mission engine + opening chain | TESTED — NEEDS POLISH |
| Business economy | TESTED — NEEDS POLISH |
| HUD, pause, garage, dealership, finance, journal, map screens | TESTED — NEEDS POLISH (UI smoke test IN PROGRESS) |
| Day/night + weather | IMPLEMENTED — NOT TESTED |
| Racing events (4) + 3 AI opponents | TESTED — NEEDS POLISH (Core Loop verified; other 3 events and AI racecraft not covered) |
| Race results modal + REPLAY | IN PROGRESS (modal exists; replay verification pending) |
| Traffic, pedestrians | TESTED — NEEDS POLISH (pools active; behaviour beyond presence not asserted) |
| Police patrols/pursuits | IMPLEMENTED — TESTED (spawn/despawn; pursuit driving not asserted) |
| Multiplayer sessions | IMPLEMENTED — TESTED (localhost two-process); cross-machine NOT TESTED |
| Audio | IMPLEMENTED — NOT TESTED (11 original WAVs, wired, no playback assertion) |
| Windows export | TESTED — NEEDS POLISH (headless boot only) |

## Performance reality

On the integrated development machine (i7-1065G7 / Iris Plus), the post-LOD
benchmark is 44.9 average FPS at 1280×720 Medium, 50.5 at Low, and 24.0 at
1920×1080 Medium. **1080p at 60 FPS is not achieved on this machine.** The
RTX 4060 target machine has not been measured.
