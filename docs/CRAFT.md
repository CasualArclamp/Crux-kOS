# Craft files

The folder `craft/` has seven craft files for the VAB.

| File | Boosters | Payload | Boot file |
|---|---|---|---|
| `Crux 0.craft` | 0 | None | `boot/launch.ks` |
| `Crux 2.craft` | 2 | None | `boot/launch.ks` |
| `Crux 4.craft` | 4 | None | `boot/launch.ks` |
| `Crux 0 AUS 2A.craft` | 0 | AUS 2A satellite | `boot/crux0_geo.ks` |
| `Crux 2 AUS 2A.craft` | 2 | AUS 2A satellite | `boot/crux2_geo.ks` |
| `Crux 4 AUS 2A.craft` | 4 | AUS 2A satellite | `boot/crux4_geo.ks` |
| `Falcon 1.craft` | 0 | Lorikeet satellite, 165 kg | `boot/launch.ks` |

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

## Falcon 1

`Falcon 1.craft` is a small two-stage launcher for low Earth orbit. It is a
copy of the SpaceX Falcon 1, made from the parts of the test install. It is
not a Crux launcher, but it flies with the same script, `launch.ks`.

| Item | Value |
|---|---|
| Height | About 20 m |
| Diameter | 1.7 m for stage 1, 1.5 m for stage 2 and the fairing |
| Mass at lift-off | 27.1 t, with the launch clamp |
| Stage 1 | Merlin 1C, 21.1 t of RP-1 and oxygen |
| Stage 2 | AJ10-190, 3.4 t of MMH and MON3 |
| Payload | Lorikeet satellite, about 165 kg |

Stage 2 has:

- A pressure-fed engine with 33.4 kN of thrust and 500 ignitions.
- A high-pressure tank that also holds the helium for the engine.
- Four 28 N RCS blocks below the tank.
- Two COPV bottles with hydrazine, helium and electric charge.
- An avionics unit with a kOS processor.

The fairing and the interstage are Procedural Fairings parts. The interstage
sides stay on stage 1.

Differences from the real rocket:

- The AJ10-190 replaces the Kestrel engine, because the test install has no
  Kestrel part. Thus the propellant of stage 2 is MMH and MON3.
- The Merlin 1C has the Falcon 9 thrust of 423 kN at sea level. The real
  Falcon 1 engine had 347 kN.
- Stage 1 has no roll control.

The Lorikeet satellite has a Ranger core, a service module with hydrazine,
four thrusters, an antenna and two solar wings of 173 W each. Extend the
wings after the fairing separation. They cannot retract.

## Necessary mods

The craft files use parts from these mods:

- Realism Overhaul, with Real Solar System and RealFuels
- ROEngines
- ROSolar
- Procedural Parts
- ReStock Plus
- RealAntennas
- kOS

`Falcon 1.craft` also uses parts from these mods:

- Procedural Fairings (CKAN identifier `ProceduralFairings`)
- EDBMods, for the four satellite thrusters (`EDB-SE-0004B`). This mod was
  not installed with CKAN in the test install.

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
| `Falcon 1` | Flown to a 199 km by 210 km orbit with `launch.ks` |
