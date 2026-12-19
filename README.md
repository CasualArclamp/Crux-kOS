# Crux-kOS

kOS scripts that fly a rocket from the pad to orbit in Kerbal Space Program
with Realism Overhaul (RO) and Real Solar System (RSS).

The scripts ask for the orbit type. They then fly the ascent, the transfer
burn and the burn at the apogee with no pilot input.

## Scripts

| File | Function |
|---|---|
| `launch.ks` | Generic ascent to LEO, MEO, HEO, GTO or GEO. |
| `crux_geo.ks` | Full GEO mission for the Crux launchers. It also releases the satellite. |
| `apogee.ks` | Apogee burn for a satellite with its own motor. |
| `lib_display.ks` | Flight display in the kOS terminal. |
| `lib_point.ks` | Attitude control with RCS for a stage that coasts. |
| `boot/` | Boot files that start a script on the pad. |

## Documents

- [Installation and first flight](docs/INSTALL.md)
- [Modes of operation](docs/MODES.md)
- [Flight sequence](docs/FLIGHT-SEQUENCE.md)
- [Guidance methods](docs/GUIDANCE.md)
- [Crux GEO mission](docs/CRUX-GEO.md)
- [Apogee script](docs/APOGEE.md)
- [Settings](docs/SETTINGS.md)
- [Test status](docs/STATUS.md)

## Requirements

- Kerbal Space Program 1.12.5
- Realism Overhaul and Real Solar System
- kOS 1.3 or later

## Licence

GPL-3.0-or-later. Refer to [LICENSE](LICENSE).
