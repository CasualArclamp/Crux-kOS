# Craft files

The folder `craft/` has six craft files for the VAB.

| File | Boosters | Payload | Boot file |
|---|---|---|---|
| `Crux 0.craft` | 0 | None | `boot/launch.ks` |
| `Crux 2.craft` | 2 | None | `boot/launch.ks` |
| `Crux 4.craft` | 4 | None | `boot/launch.ks` |
| `Crux 0 AUS 2A.craft` | 0 | AUS 2A satellite | `boot/crux0_geo.ks` |
| `Crux 2 AUS 2A.craft` | 2 | AUS 2A satellite | `boot/crux2_geo.ks` |
| `Crux 4 AUS 2A.craft` | 4 | AUS 2A satellite | `boot/crux4_geo.ks` |

## Installation

1. Copy the craft files to `saves/<your save>/Ships/VAB` in the KSP folder.
2. Install the scripts. Refer to [Installation and first flight](INSTALL.md).
3. Load a craft in the VAB.

## The launcher

| Stage | Name | Size | Engine | Propellant |
|---|---|---|---|---|
| Core | Acrux | 5 m | RS-68K | 200 t of hydrogen and oxygen |
| Upper stage | Mimosa | 3.75 m | MB-60 | 24 t of hydrogen and oxygen |
| Booster | Gacrux | 3 m | LE-7A | 45 t of hydrogen and oxygen each |

The Mimosa stage has:

- A kOS processor and avionics.
- Four RCS blocks with hydrazine.
- Two pressurised bottles with hydrazine, helium and electric charge.
- Tank insulation against boil-off.

## The AUS 2A satellite

The satellite has a mass of about 1.3 t. It has no apogee motor, because the
Mimosa stage puts it directly into GEO.

| Band | Antenna | Earth coverage from GEO |
|---|---|---|
| UHF | Omnidirectional antenna | Full |
| S | 0.5 m dish | Full, beam of about 19° |
| X | Dish with a 0.14 m aperture | Full, beam of about 18° |

The Earth is 17.4° wide from GEO. Thus each beam is wider than that.

## Estimated payload

| Version | To GEO, direct | To GTO |
|---|---|---|
| Crux 0 | 2.9 t | 6.3 t |
| Crux 2 | 4.6 t | 9.2 t |
| Crux 4 | 5.9 t | 11.6 t |

These values are estimates from the rocket equation. They are not flight
results.

## Necessary mods

The craft files use parts from these mods:

- Realism Overhaul, with Real Solar System and RealFuels
- ROEngines
- ROSolar
- Procedural Parts
- ReStock Plus
- RealAntennas
- kOS

Refer to [Install the necessary mods with CKAN](CKAN.md) for the steps.

A craft does not load if a part is absent. KSP then shows the name of the
absent part.

## Test status

| Craft | Status |
|---|---|
| `Crux 0 AUS 2A` | Flown to GEO |
| `Crux 2 AUS 2A` | Flown to the parking orbit |
| `Crux 4 AUS 2A` | Not flown |
| `Crux 0`, `Crux 2`, `Crux 4` | Not flown |
