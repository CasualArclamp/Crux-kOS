# Falcon 9 booster landing

The scripts fly a two-stage rocket from the pad. Stage 1 comes back to the
launch site and lands. They are made for the `Falcon9-PEKKA` craft.

No part of this document is flown yet. Refer to [Test status](STATUS.md).

## Files

| File | Runs on | Function |
|---|---|---|
| `f9_orbit.ks` | Stage 2 computer | It starts `launch.ks` with fixed answers. |
| `f9_land.ks` | Stage 1 computer | Boostback, entry burn and landing. |
| `boot/f9_stage2.ks` | Stage 2 computer | Boot file. |
| `boot/f9_booster.ks` | Stage 1 computer | Boot file. It also starts in flight. |

The craft file is not in this repository. It is part of the PEKKA mod.

## Preparation

1. Load `Falcon9-PEKKA` in the VAB.
2. Right-click the second stage. Set the kOS boot file to `f9_stage2.ks`.
3. Right-click the first stage. Set the kOS boot file to `f9_booster.ks`.
4. Launch the craft. Two kOS terminals open.
5. Push Enter in the terminal of stage 2.

Each stage must have its own kOS processor. The PEKKA stages have one.

## Sequence

| Step | Computer | What occurs |
|---|---|---|
| Ascent | Stage 2 | `launch.ks` flies the pitch program with the nine engines. |
| Cut-off | Stage 2 | The engines stop when 20% of the stage 1 propellant remains. |
| Separation | Stage 2 | Stage 2 separates, does the ullage and starts its engine. |
| Flip | Stage 1 | After 3 s, the booster turns to the launch site with RCS, at 8° each second. |
| Boostback burn | Stage 1 | Three engines burn until the impact point is at the landing point. |
| Vessel change | Stage 1 | After 20 s, the booster becomes the active vessel. |
| Coast | Stage 1 | The grid fins come out. The booster points engines first. |
| Entry burn | Stage 1 | At 55 km, three engines burn until the speed is 600 m/s. |
| Descent | Stage 1 | The booster steers with its angle of attack. |
| Landing burn | Stage 1 | The centre engine burns. The legs come out at 400 m. |
| Touchdown | Stage 1 | The engine stops at the ground. |

Stage 2 continues to a 200 km orbit with the same guidance as the other
launchers.

## Limit: the two stages at the same time

KSP calculates physics only near the active vessel. PhysicsRangeExtender
increases that range, and its default is 100 km. Above 100 km, the mod causes
vessel shake and phantom forces.

The stages are more than 100 km apart about one minute after the boostback
burn. Thus only one stage can complete its flight:

| You follow | Result |
|---|---|
| The booster (default) | The booster lands. Stage 2 stops its burn when it goes out of range, and it falls back. |
| Stage 2 | Stage 2 gets to orbit. The game deletes the booster in the atmosphere. |

To follow stage 2, push the key for action group 10 before the separation.
The booster then does not become the active vessel.

The mod FMRS can keep the two results. It saves the game at the separation,
and you fly the booster after stage 2 is in orbit. The boot file of the
booster starts the landing when the saved game loads. This procedure is not
flown.

## Landing point

The default landing point is 400 m north of the pad. A landing on the pad
would hit the launch clamps.

You can set a different point in two ways:

- Change `LAND_NORTH` and `LAND_EAST` in `f9_land.ks`.
- Put a landed vessel with the name `LZ-1` at the point.

## Guidance

| Phase | Method |
|---|---|
| Boostback burn | The script calculates the impact point of the path with no atmosphere. It includes the rotation of the planet. The thrust points along the horizontal error. |
| Boostback end | Below an error of 15 km, one engine burns at minimum thrust. The cut-off is at the smallest error. |
| Entry burn | The top points against the velocity. A tilt of 6° or less moves the impact point. |
| Descent | The prediction keeps the speed and lets gravity turn the path. The top tilts away from the landing point by 10° or less, because the air pushes the stage to the opposite side. |
| Landing burn | Constant deceleration to zero speed at the ground. The script calculates the necessary thrust from the speed and the height. |
| Last 150 m | The top points up. A small tilt stops the horizontal speed. |

The aim point of the two burns is behind the landing point, because drag
makes the path shorter. The values are `BB_OVERSHOOT` and `ENTRY_OVERSHOOT`.

The engine cannot hold a hover. The minimum thrust of one engine is more than
the weight of an empty booster. Thus the landing burn starts late and ends at
the ground.

## Settings

The values are at the top of `f9_land.ks` and `f9_orbit.ks`.

| Value | Default | Meaning |
|---|---|---|
| `RESERVE_PCT` | 20 | Stage 1 propellant that stays for the landing, % |
| `PARK_KM` | 200 | Parking orbit of stage 2, km |
| `LAND_NORTH`, `LAND_EAST` | 400, 0 | Landing point from the pad, m |
| `FOCUS_DELAY` | 20 | Time from the separation to the vessel change, s |
| `FLIP_RATE` | 8 | Turn rate of the flip and of the coast, deg/s |
| `BB_OVERSHOOT` | 3000 | Aim point behind the landing point in the boostback, m |
| `BB_MIN_PROP` | 20 | Boostback cut-off at this propellant mass, t |
| `ENTRY_ALT` | 55000 | Start of the entry burn, m |
| `ENTRY_END_SPEED` | 600 | End of the entry burn, m/s |
| `AERO_AOA` | 10 | Largest angle of attack in the descent, deg |
| `LAND_PLAN` | 0.8 | Planned thrust fraction of the landing burn |
| `LAND_LEAD` | 2.0 | Ignition lead for the engine start, s |
| `LEG_ALT` | 400 | Height for the landing legs, m |

In `launch.ks`, the same cut-off is the question "Stage 1 propellant to keep
for a landing". The preset key is `reserve`.

## Messages that help with the adjustment

The event list shows the error at each step:

- "Boostback cut-off. Impact error ... km."
- "Entry burn complete at ... km, ... m/s."
- "Landing burn at ... m, ... m/s, ... m error."
- "Engine cut-off at ... m/s. Distance to the landing point ... m."

| Symptom | Change |
|---|---|
| The booster lands short of the point | Increase `BB_OVERSHOOT`. |
| The booster flies past the point | Decrease `BB_OVERSHOOT`. |
| The booster has no propellant for the landing | Increase `RESERVE_PCT`. |
| The booster hits the ground with speed | Increase `LAND_LEAD` or decrease `LAND_PLAN`. |
| The booster stops above the ground | Decrease `LAND_LEAD`. |
| The booster breaks up in the descent | Decrease `ENTRY_END_SPEED` or `AERO_AOA`. |

## Known risks

- The engines have a limited number of ignitions. The centre engine uses four.
- TestFlight can cause an ignition failure. If the centre engine does not start in the landing burn, the script starts the two side engines.
- The flip uses the RCS controller of `lib_point.ks`. Change `FLIP_RATE` for a faster or slower flip.
