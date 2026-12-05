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
| Street racing | enter events, win, raise racing reputation | race data exists, runner missing |
| Business empire | buy, upgrade, collect daily net income | `BusinessManager` (tested) |
| Vehicle industry | buy, repair, upgrade, resell vehicles | `GarageManager` (tested) |
| Exploration & missions | discover locations, complete contracts | `MissionManager` (tested) |
| Multiplayer | races, events, rankings | `NetMgr` (unverified) |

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
| Player controller, camera, interaction | IMPLEMENTED — TESTED |
| Vehicle physics (suspension, drivetrain, damage) | IMPLEMENTED — TESTED (handling under-tuned) |
| Vehicle ownership, upgrades, repair, paint | IMPLEMENTED — TESTED |
| Sector streaming | IMPLEMENTED — TESTED |
| Save/load, backup, migration | IMPLEMENTED — TESTED |
| Mission engine + opening chain | IMPLEMENTED — TESTED |
| Business economy | IMPLEMENTED — TESTED |
| HUD, pause, garage, finance, journal, map screens | IMPLEMENTED — NOT TESTED (panels build; not opened in a run) |
| Day/night + weather | IMPLEMENTED — NOT TESTED |
| Racing events | NOT STARTED (data only) |
| Traffic, pedestrians | NOT STARTED |
| Police patrols/pursuits | NOT STARTED (wanted heat only) |
| Multiplayer sessions | NOT TESTED |
| Audio | NOT STARTED (no assets) |
| Windows export | NOT TESTED |
