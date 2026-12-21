# Black box

`lib_blackbox.ks` records a flight in a CSV file. `launch.ks`, `crux_geo.ks`
and `apogee.ks` use it. The Falcon 9 booster has its own recorder. Refer to
[Falcon 9 booster landing](F9-LANDING.md#black-box).

## Files

The recorder writes to `Ships/Script/logs` in the KSP folder. Make this folder
before the first flight.

| Script | File name |
|---|---|
| `launch.ks` | `launch_<vessel>_<time>.csv` |
| `crux_geo.ks` | The file of `launch.ks`. After a restart in orbit: `crux_geo_<vessel>_<time>.csv` |
| `apogee.ks` | `apogee_<vessel>_<time>.csv` |
| `stationkeep.ks` | `stationkeep_<vessel>_<time>.csv`, one line each 10 minutes |

The recorder writes one line each second. It also writes a line for each
phase change and each message of the flight log. It writes only while the
vessel has a connection to the archive. It writes no lines in a time warp
that a script waits for with no loop.

## Columns

| Column | Content | Unit |
|---|---|---|
| `t` | Time from the start of the recorder | s |
| `ut` | Game time | s |
| `phase` | Flight phase | – |
| `status` | Vessel status from KSP | – |
| `stage` | Stage number | – |
| `alt_m` | Altitude | m |
| `apo_km`, `per_km` | Apogee and perigee | km |
| `inc` | Inclination | ° |
| `lat`, `lng` | Position on the Earth | ° |
| `v_orb`, `v_srf` | Orbital and surface speed | m/s |
| `vspd` | Vertical speed | m/s |
| `pitch`, `hdg` | Attitude | ° |
| `aim_err` | Angle to the last direction of the RCS controller. -1 = not in use | ° |
| `spin_dps` | Turn rate, all axes together | °/s |
| `ctl_pitch`, `ctl_yaw`, `ctl_roll`, `ctl_fore` | Control commands of the script, -1 to 1 | – |
| `rcs` | RCS on (1) or off (0) | – |
| `mass_t` | Mass | t |
| `thrust_kn`, `avail_kn` | Thrust now and available thrust | kN |
| `q_kpa` | Dynamic pressure | kPa |
| `warp` | Time warp rate | – |
| `ec` | Electric charge | kJ |
| `event` | Message or phase change. Empty for a normal line | – |

In a burn, `aim_err` shows the angle to the direction of the coast before the
burn.

## Setting

`BOX_PERIOD` in `lib_blackbox.ks` is the time between two lines. The default
is 1 s.

## Test status

The recorder is not flown.
