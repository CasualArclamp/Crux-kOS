# Settings

Each script has its settings at the top of the file. Change a value in a text
editor and save the file. The next start of the script uses the new value.

## `launch.ks`

| Setting | Default | Meaning |
|---|---|---|
| `TURN_START_SPEED` | 50 m/s | The rocket flies vertically below this speed. |
| `TURN_END_ALT` | 130,000 m | The pitch program gets to 0° at this altitude. |
| `TURN_SHAPE` | 0.45 | A smaller value gives an earlier turn. |
| `MAX_AOA` | 4° | Limit of the angle of attack at high dynamic pressure. |
| `HIGH_Q` | 0.03 atm | The limit is active above this dynamic pressure. |
| `PEG_MIN_ALT` | 45,000 m | No closed-loop guidance below this altitude. |
| `ULLAGE_MAX_TIME` | 12 s | Longest RCS ullage push. |
| `PEG_CYCLE` | 2 s | Time between guidance solutions. |
| `PEG_STEPS` | 40 | Steps of the trajectory prediction. |
| `CLIMB_LIM_ALT` | 35,000 m | The climb-rate limit is active above this altitude. |
| `CLIMB_LIM_TAU` | 80 s | Permitted climb rate = (target altitude − altitude) ÷ this value. |
| `ROLL_ALT` | 150 m | Altitude above the pad where the roll program starts. |

## `crux_geo.ks`

| Setting | Default | Meaning |
|---|---|---|
| `GEO_ALT` | 35,786 km | Target altitude. |
| `ULLAGE_TIME` | 12 s | RCS ullage before the ignition. |
| `DISPOSAL_DV` | 8 m/s | RCS burn of the empty stage after the release. |

## `lib_point.ks`

| Setting | Default | Meaning |
|---|---|---|
| `PT_RATE` | 4° each second | Maximum turn rate. |
| `PT_TAU` | 5 s | Time constant of the approach. A larger value is softer. |
| `PT_BAND` | 0.4° each second | Rate error that gives full control. |
| `PT_WARP_ANGLE` | 0.5° | Pointing error that permits the warp. |
| `PT_WARP_RATE` | 0.1° each second | Maximum turn rate that permits the warp. |
| `PT_WARP_HOLD` | 2 s | Angle and rate must stay good for this time. |
| `PT_WARP_LEAD` | 10 s | The warp stops this long before the ullage. |
| `PT_PREWARP` | 240 s | A long coast warps first to this time before the burn. |

## `apogee.ks`

| Setting | Default | Meaning |
|---|---|---|
| `ALIGN_TIME` | 300 s | Time before the burn when the satellite starts to point. |
| `SPIN_TIME` | 100 s | Time before the burn when the spin starts. |
| `ULLAGE_TIME` | 10 s | RCS ullage for a liquid engine. |
| `TRIM_DONE` | 0.3 m/s | The trim stops below this error. |
| `TRIM_MAX_TIME` | 3,600 s | Time limit of the trim. |
