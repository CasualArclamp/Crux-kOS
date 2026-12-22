# Test status

This document shows which functions flew in the game. All flights were in
KSP 1.12.5 with Realism Overhaul, from Cape Canaveral.

## Flown

| Function | Result |
|---|---|
| Ascent to a 185 km parking orbit, two stages | 185 km × 187 km, 28.54° |
| Closed-loop guidance with a thrust-to-weight ratio of 0.47 | 184 km × 187 km |
| Transfer burn to GTO at the equator | 189 km × 35,852 km |
| GEO burn with the full plane change | 35,866 km × 35,997 km, 0.13° |
| Velocity error after the GEO burn | 0.7 m/s and 0.9 m/s |
| Booster separation, two boosters | Correct |
| Core throttle-down and the return to full thrust | Correct sequence |
| Flight display | Correct |
| RCS controller in the coast | No overshoot |
| Fairing release at 95 km | Correct |
| Stage 1 cut-off with a propellant reserve of 20% | Correct |
| Fairing release for a fairing part with its own decoupler | Correct |
| Falcon 9 booster landing | Flight 20 (reserve 17%, at the pad): touchdown at 1.5 m/s, 14 m from the landing point, 7.9 t of usable propellant left. Flight 25 (reserve 14%, LZ-1): touchdown at 0.4 m/s, 30 m from the point, 2.9 t left |

## Not flown

| Function | Note |
|---|---|
| Climb-rate limit | It replaced an apogee limit that acted too late. |
| Early cut-off of a strong lower stage | New. |
| Core thrust value on the RO lever scale | The first version gave 80% for a request of 58%. |
| Roll program | New. |
| MEO and HEO modes | The GEO mode uses the same burn code. |
| Apogee motor option | New. |
| Parking orbits to wait | New. |
| GEO longitude question | New. The position calculation is not flown. |
| Black box in `launch.ks`, `crux_geo.ks` and `apogee.ks` | New. Not flown. |
| `stationkeep.ks` | New. Tested in a simulation only. |
| Large-bus subassemblies with the top RCS ring and the engines | Generated files. Not loaded in the game. |
| Engine burns in `stationkeep.ks` | Not flown. |
| RCS controller for a turn of more than 90° | The first law tumbled at 16° each second on a 127° turn. The new law takes the shortest way. Tested in a simulation only. |
| Warp when the stage is still | The first limit was too strict. The new limit is not flown. |
| Stage computer off after the release | New. |
| Four boosters | Two boosters use the same logic. |
| Falcon 9 booster landing accuracy | The stage moved 70 m to 100 m across the track before the landing burn on flights 21 to 23. Flight 25 confirmed the correction. A swing of about 50 m stays in the descent. The nozzles move in small fast steps in the boostback; a longer settling time made the stage overshoot. Refer to [Falcon 9 booster landing](F9-LANDING.md). |
| Steeper ascent with a stage 1 reserve | New. |

## Known limits

- The stage does not trim the orbit with RCS. The user trims with the satellite.
- kOS needs a radio link to read the archive in RO.
- Liquid hydrogen boils off in a long coast. Use tank insulation.
- `launch.ks` does not release the payload. `crux_geo.ks` does.
