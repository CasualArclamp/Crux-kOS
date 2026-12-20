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
| Warp when the stage is still | The first limit was too strict. The new limit is not flown. |
| Stage computer off after the release | New. |
| Four boosters | Two boosters use the same logic. |
| Stage 1 cut-off with a propellant reserve | New. |
| Falcon 9 booster landing | Flown to the boostback ignition: cut-off at 20%, separation, vessel change and ignition were correct. The flip took 41 s. The steps after that are not flown. |
| Fairing release for a fairing part with its own decoupler | New. |

## Known limits

- The stage does not trim the orbit with RCS. The user trims with the satellite.
- kOS needs a radio link to read the archive in RO.
- Liquid hydrogen boils off in a long coast. Use tank insulation.
- `launch.ks` does not release the payload. `crux_geo.ks` does.
