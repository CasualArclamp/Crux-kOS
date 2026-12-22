# Crux-kOS

[![release](https://img.shields.io/github/v/release/CasualArclamp/Crux-kOS?logo=github&label=release)](https://github.com/CasualArclamp/Crux-kOS/releases/latest) [![downloads](https://img.shields.io/github/downloads/CasualArclamp/Crux-kOS/total?logo=github&label=downloads)](https://github.com/CasualArclamp/Crux-kOS/releases)

kOS scripts that fly a rocket from the pad to orbit in Kerbal Space Program
with Realism Overhaul (RO) and Real Solar System (RSS).

The scripts ask for the orbit type. They then fly the ascent, the transfer
burn and the burn at the apogee with no pilot input.

## Start screen

```
  _____ _____  __  ____   __      ____   _____
 / ___// __  \/ / / /\ \ / /_____/ __ \ / ___/
/ /__ / /_/ _/ /_/ /  >   </____/ /_/ /_\__ \
\___//_/ |_| \____/  /_/ \_\    \____//_____/
 _ _ __ ___ _  __ _ ___ __ _ _  ___ _ __ _ ___
    C R U X - O S   //   FLIGHT WARE   // v1.3
```

## Scripts

| File | Function |
|---|---|
| `launch.ks` | Generic ascent to LEO, MEO, HEO, GTO or GEO. |
| `crux_geo.ks` | Full GEO mission for the Crux launchers. It also releases the satellite. |
| `apogee.ks` | Apogee burn for a satellite with its own motor. |
| `stationkeep.ks` | Station keeping on a GEO satellite, with a slot box display. |
| `f9_orbit.ks`, `f9_land.ks` | Falcon 9 flight with a booster landing at the launch site or at a landing zone. |
| `lib_display.ks` | Flight display in the kOS terminal. |
| `lib_point.ks` | Attitude control with RCS for a stage that coasts. |
| `lib_blackbox.ks` | Black box: one CSV line each second in `logs/`. |
| `lib_splash.ks` | Start screen of Crux-OS. |
| `boot/` | Boot files that start a script on the pad. |
| `craft/` | Craft files of the Crux launchers, with and without a satellite, and of a Falcon 1. |
| `subassemblies/` | Eight communication satellites for LEO, MEO, HEO and GEO. |

## Documents

- [Install the necessary mods with CKAN](docs/CKAN.md)
- [Installation and first flight](docs/INSTALL.md)
- [Modes of operation](docs/MODES.md)
- [Flight sequence](docs/FLIGHT-SEQUENCE.md)
- [Guidance methods](docs/GUIDANCE.md)
- [Crux GEO mission](docs/CRUX-GEO.md)
- [Apogee script](docs/APOGEE.md)
- [Falcon 9 booster landing](docs/F9-LANDING.md)
- [Craft files](docs/CRAFT.md)
- [Black box](docs/BLACKBOX.md)
- [Station keeping](docs/STATIONKEEP.md)
- [Satellite subassemblies](docs/SUBASSEMBLIES.md)
- [Settings](docs/SETTINGS.md)
- [Test status](docs/STATUS.md)

## Requirements

- Kerbal Space Program 1.12.5
- Realism Overhaul and Real Solar System
- kOS 1.3 or later

## Thanks

Thank you to PEKKA for the Falcon 9 model. The booster landing uses the
`Falcon9-PEKKA` craft from [PEKKAsMods](https://github.com/PEKKA-Space/PEKKAsMods): the stages, the grid
fins, the landing legs and the engines. The model is the work of PEKKA, with
the licence CC BY 3.0 US. It is not in this repository.

Download the mod from the [PEKKAsMods releases](https://github.com/PEKKA-Space/PEKKAsMods/releases).

## Licence

GPL-3.0-or-later. Refer to [LICENSE](LICENSE).
