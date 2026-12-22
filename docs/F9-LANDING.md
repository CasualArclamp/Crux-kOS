# Falcon 9 booster landing

The scripts fly a two-stage rocket from the pad. Stage 1 comes back to the
launch site and lands. They are made for the `Falcon9-PEKKA` craft.

The booster did 25 flights. The best result at the launch pad is flight 20:
1.5 m/s, 14 m from the landing point. The best result at Landing Zone 1 is
flight 25: 0.4 m/s, 30 m from the point, with a reserve of 14 %. Refer to
the flight reports at the end of this document and to
[Test status](STATUS.md).

The stage 2 terminal asks for the landing zone before the countdown. Refer
to [Landing zone](#landing-zone).

## Files

| File | Runs on | Function |
|---|---|---|
| `f9_orbit.ks` | Stage 2 computer | It starts `launch.ks` with fixed answers. |
| `f9_land.ks` | Stage 1 computer | Boostback, entry burn and landing. |
| `boot/f9_stage2.ks` | Stage 2 computer | Boot file. |
| `boot/f9_booster.ks` | Stage 1 computer | Boot file. It also starts in flight. |

The craft file is not in this repository. It is part of
[PEKKAsMods](https://github.com/PEKKA-Space/PEKKAsMods/releases). Thank you
to PEKKA for this model.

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
| Cut-off | Stage 2 | The engines stop when 14% of the stage 1 propellant remains (`RESERVE_PCT`). |
| Separation | Stage 2 | Stage 2 separates, does the ullage and starts its engine. |
| Flip | Stage 1 | After 3 s, the booster turns to the launch site with RCS. |
| Boostback burn | Stage 1 | Three engines burn until the impact point is at the landing point. |
| Vessel change | Stage 1 | 8 s after the separation, the booster becomes the active vessel. Action group 10 on: no change. |
| Coast | Stage 1 | The grid fins come out. The booster turns one time to 40° above the horizon and waits. When the retrograde direction arrives at that attitude, the top follows it. |
| Entry burn | Stage 1 | At 55 km, three engines burn until the speed is 600 m/s. |
| Descent | Stage 1 | The booster steers with its angle of attack. |
| Landing burn | Stage 1 | 1 then 3 then 1: the centre engine starts at minimum thrust, then three engines burn until the centre engine alone can stop the stage, then the centre engine lands it. The stage tilts to move the landing point (dogleg). The legs come out at 400 m. |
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

The default landing point is 100 m west of the pad. The booster records the
pad position at the launch. A landing on the pad
would hit the launch clamps.

You can set a different point in two ways:

- Change `LAND_NORTH` and `LAND_EAST` in `f9_land.ks`.
- Put a landed vessel with the name `LZ-1` at the point.

## Steering

| Condition | Steering |
|---|---|
| `USE_SMARTASS` is true and the booster is the active vessel | MechJeb Smart A.S.S., in surface mode with heading and pitch |
| If not, in a burn | kOS steering with the engine gimbal |
| If not, with no thrust | RCS controller `rcsStep` in `f9_land.ks` |

A large turn with no thrust goes with the top through the sky. Above 60° of
error, the aim moves to the up direction.

In the atmosphere, above 3 kPa of dynamic pressure, the grid fins steer and
the RCS is off. If the pointing error grows, the script changes the control
sign of the fins one time. If the error grows again, the RCS steers.

The RCS pushes the propellant down before an ignition only if the propellant
is not stable.

The RCS uses much nitrogen on this large stage. Thus:

- The flip is fast, at 8° each second. The turn after the boostback burn is slow, at 2.5° each second.
- The RCS gives no thrust for a small rate error.
- The RCS is off in a burn. The engine gimbal steers.
- With no thrust, the long prediction runs one time each second. The RCS controller then runs many times each second.

In the coast, while the booster climbs, the top points against the horizontal
velocity. That direction is almost fixed, thus the RCS uses little nitrogen.
After the highest point, the top follows the retrograde direction.

The kOS steering overshoots with RCS only. Thus the script does not use it
in a coast.

`USE_SMARTASS` is false by default. The addon `kOS.MechJeb2.Addon` 0.0.5
needs MechJeb 2.16.0.0 Dev 2128. With MechJeb 2.15.4, the addon stops the
script with the error `Unsupported MechJeb API`. kOS cannot catch that error.

## Guidance

| Phase | Method |
|---|---|
| Boostback burn | The script predicts the landing point. The thrust points along the horizontal error. |
| Boostback end | Below an error of 15 km, one engine burns at minimum thrust. The cut-off is at the smallest error. |
| Entry burn | The top points against the velocity. A tilt of 6° or less moves the landing point. |
| Descent | The top tilts away from the landing point by 10° or less, because the air pushes the stage to the opposite side. |
| Landing burn | A simulation sets the thrust for zero speed at the ground. Above 25 kPa the air steers the stage, below 6 kPa the tilted thrust steers it. |
| Last 150 m | The top points up. A small tilt stops the horizontal speed. |

The prediction of the landing point has three parts:

1. The path with no atmosphere to the altitude of the entry burn.
2. The entry burn against the velocity, down to `ENTRY_END_SPEED`. The deceleration is from the thrust of three engines and the mass.
3. A fall with no thrust. The speed stays and gravity turns the path down.

It includes the rotation of the planet.

The landing burn is a hover slam. The script measures the drag from the
change of the velocity. Then it simulates a burn at 80% thrust with the engine
start delay, gravity and the drag. The drag in the simulation changes with the
Mach number. The ignition is at the moment when that
burn stops the booster at the ground. The display shows the result as
`STOP H`.

The engine cannot hold a hover. The minimum thrust of one engine is about 1.6
times the weight of the booster. Thus an early ignition stops the booster
above the ground, and the script must not start the burn early.

## Settings

The values are at the top of `f9_land.ks` and `f9_orbit.ks`.

| Value | Default | Meaning |
|---|---|---|
| `RESERVE_PCT` | 20 | Stage 1 propellant that stays for the landing, % |
| `PARK_KM` | 200 | Parking orbit of stage 2, km |
| `LAND_NORTH`, `LAND_EAST` | 0, -100 | Landing point from the pad, m |
| `FOCUS_DELAY` | 20 | Time from the separation to the vessel change, s |
| `FLIP_RATE` | 8 | Turn rate of the flip and of the coast, deg/s |
| `USE_SMARTASS` | false | Steering with MechJeb Smart A.S.S. |
| `BLACK_BOX` | true | Flight record in a CSV file |
| `BB_MIN_PROP` | 16 | Boostback cut-off at this usable propellant mass, t |
| `RESIDUAL_T` | 6 | Propellant that the engines cannot use, t |
| `FIN_Q_ON` | 3 | The grid fins steer above this dynamic pressure, kPa |
| `LAND_MAX_ALT` | 25000 | No landing burn above this height, m |
| `ENTRY_ALT` | 55000 | Start of the entry burn, m |
| `ENTRY_END_SPEED` | 600 | End of the entry burn, m/s |
| `AERO_AOA` | 10 | Largest angle of attack in the descent, deg |
| `LAND_PLAN` | 0.8 | Planned thrust fraction of the landing burn |
| `LAND_ENGINES` | 3 | Engines at the start of the landing burn. 1 gives a burn on the centre engine only |
| `LAND_SWITCH_SPEED` | 150 | Below this speed the side engines stop, m/s |
| `LAND_LEAD` | 2.0 | Ignition lead for the engine start, s |
| `LEG_ALT` | 400 | Height for the landing legs, m |

In `launch.ks`, the same cut-off is the question "Stage 1 propellant to keep
for a landing". The preset key is `reserve`.

## Display

The booster has its own display. It shows no orbit values.

| Area | Content |
|---|---|
| Numbers | Radar height, vertical and horizontal speed, load, dynamic pressure, distance to the landing point, predicted error, stop height, time to the ignition and pointing error |
| Bars | Throttle, usable propellant and an estimate of the propellant for the landing burn |
| Top view | North is up. `+` is the landing point, `o` is the predicted point and `^` is the booster. `X` shows that the predicted point is on the landing point. |
| Event list | The last seven events |

The scale of the top view changes with the distance. `EDGE` shows the
distance from the centre to the edge.

## Black box

The booster writes a record to `Ships/Script/logs/f9_booster_<time>.csv`,
two lines each second. Each event of the event list is also a line.

The columns are: time from the separation, phase, altitude, radar height,
vertical speed, horizontal speed, speed, pitch, heading, pointing error,
mass, usable propellant, thrust, throttle lever, dynamic pressure, drag
deceleration, landing point error, distance to the landing point, Smart
A.S.S. flag and event.

The record needs a radio link to the archive.

## Adjustment

| Symptom | Change |
|---|---|
| The booster lands short of the point | Increase `AERO_TAU_SPEED`. |
| The booster flies past the point | Decrease `AERO_TAU_SPEED`. |
| The booster has no propellant for the landing | Increase `RESERVE_PCT`. |
| The booster hits the ground with speed | Increase `LAND_LEAD` or `LAND_STOP_H`. |
| The booster stops above the ground | Decrease `LAND_LEAD` or `LAND_STOP_H`. |
| The booster breaks up in the descent | Decrease `ENTRY_END_SPEED` or `AERO_AOA`. |

## First flight

The first flight was with the first version of the script.

| Step | Result |
|---|---|
| Stage 1 cut-off at 20% | Correct, at 55 km and 2,153 m/s |
| Separation, fairing release, vessel change | Correct |
| Flip with the kOS steering | 41 s, too slow |
| Boostback burn | 78 s. Impact error 0.4 km at the cut-off. |
| Coast with the kOS steering | Overshoot of the RCS |
| Entry burn | From 1,453 m/s at 53 km to 599 m/s at 41 km |
| Landing burn | It started at 20 km, much too early. The usable propellant was empty at 700 m. |
| End | The booster fell into the sea, 10.5 km short of the landing point. |

Corrections after that flight:

- The landing burn starts when a simulated burn with drag stops the booster at the ground.
- The prediction includes the entry burn. That burn made the path 10 km shorter than the first prediction.
- The propellant values subtract the part that the engines cannot use.
- The ascent is steeper when stage 1 keeps a reserve.
- Smart A.S.S. or the RCS controller replaces the kOS steering in a coast.

These corrections are not flown.

## Second flight

The second flight was with the RCS controller and the black box.

| Step | Result |
|---|---|
| Flip | 21 s to the ignition, no overshoot |
| Boostback burn | 55 s. The steeper ascent left 40 t of propellant. |
| Entry burn | It started at 53 km and 1,288 m/s. |
| Landing burn | It started at 11.9 km and 699 m/s, with a mass of 48.6 t. The throttle was low for too long. |
| End | The booster hit the sea at 191 m/s, 32 km short of the landing point. |

The cause was the landing prediction. It applied the rotation of the planet
to the burn and to the fall, which are already in the frame of the surface.
That moved the predicted point about 35 km to the west.

Corrections after that flight:

- The prediction applies the rotation only to the path with no atmosphere.
- The landing burn simulation uses the drag curve from the black box. The drag decreases much below Mach 1.
- The simulation also sets the throttle in the landing burn.
- The landing burn can start below 25 km, for a heavy booster.
- The prediction of the entry burn uses the real mass and gravity.
- A large turn goes with the top through the sky.
- The coast holds a level attitude while the booster climbs.
- The grid fins steer in the atmosphere.
- The landing point is 100 m west of the pad.

These corrections are not flown.

## Third flight

The booster landed.

| Step | Result |
|---|---|
| Flip | Over the top, 16 s to the ignition |
| Boostback burn | 57 s. Predicted error 0.4 km at the cut-off. |
| Coast | The nitrogen became empty two times. The user filled the tank. |
| Entry burn | From 1,304 m/s at 54 km to 599 m/s at 35 km |
| Grid fins | The reversed sign made the error larger. The script changed the sign, and the fins then held the attitude. |
| Landing burn | 59 s at 69% thrust, from 20 km. The predicted stop height stayed between 0 and 7 m. |
| Touchdown | 3.7 m/s, 717 m from the landing point, with 9.8 t of usable propellant |

Corrections after that flight:

- The RCS control uses much less nitrogen. Refer to [Steering](#steering).
- The grid fins start with the normal sign.
- The landing burn steers with the horizontal travel from the simulation. The straight-line estimate was wrong by about 1.7 km.
- The black box records the direction to the landing point.

These corrections are not flown.

## Fourth flight

The flip and the boostback burn were correct. In the coast, the booster
rolled at 77° each second and did not find the target. It used the nitrogen
tank three times. The entry burn made the attitude correct again, and the
booster landed at 3.6 m/s, 2,189 m from the landing point. The grid fins held
the attitude with the normal sign.

The cause was the RCS controller of `lib_point.ks`. In this script it had no
roll reference, thus it did not see the roll and did not stop it. Its pitch
and yaw rates were then wrong.

Correction: `f9_land.ks` has its own controller, `rcsStep`. It measures the
three turn rates from the movement of the body axes, turns on the shortest
way and stops the roll. A small simulation of the control law gives a
correct 180° turn, also with a start roll of 20° each second. It is not
flown.

The landing was 2.0 km short and 0.9 km to the side. In the landing burn,
the script tilted the top to the target. At high dynamic pressure the air
pushes a tilted stage to the opposite side, and that force was larger than
the side force of the thrust.

Correction: in the landing burn, above 25 kPa the top tilts away from the
target, as in the fall with no thrust. Below 6 kPa the top tilts to the
target. Between these values there is no tilt. It is not flown.

## Fifth flight

All phases were correct.

| Step | Result |
|---|---|
| Flip | 230,000 units of nitrogen, half of the earlier value |
| Turn after the boostback burn | Over the top at 2.4° each second, 50,000 units of nitrogen |
| Roll | None |
| Nitrogen at the landing | 51% of the tank |
| Touchdown | 1.6 m/s, 378 m from the landing point: 372 m short, 78 m to the side |
| Usable propellant after the landing | 10.3 t |

The predicted error was 35 m before the entry burn and 955 m after it. The
prediction of the entry burn used the start mass, thus its burn was 3 s too
long.

Corrections after that flight:

- The prediction of the entry burn uses the mean mass of the burn.
- The estimate of the fall is 6% longer.
- The steering in the atmosphere gives its full angle at 500 m of error, not at 1,500 m.

These corrections are not flown.

## Sixth flight

The sixth flight probably started before the corrections of the fifth flight
were on disk. The script was saved less than one minute before the lift-off,
and the result is the same as on the fifth flight.

| Item | Fifth flight | Sixth flight |
|---|---|---|
| Touchdown speed | 1.6 m/s | 1.5 m/s |
| Distance from the landing point | 378 m | 449 m |
| Short of the point | 372 m | 436 m |
| To the north of the point | 78 m | 107 m |
| Predicted error before and after the entry burn | 35 m, 955 m | 95 m, 949 m |
| Nitrogen at the landing | 51% | 57% |
| Usable propellant after the landing | 10.3 t | 10.4 t |

The two flights agree. If the next flight shows the same change of the
predicted error at the entry burn, the correction does not work.

## Roll with the grid fins

The video of the sixth flight shows that the booster rolls while the grid
fins steer, before the landing burn. The black box did not record roll, thus
the roll rate is not known.

The probable cause is the roll command. The fins got the command of the RCS,
which gives the full angle at a roll rate of 1.5° each second.

Corrections, not flown:

- The fins get a small roll command: full angle at 12° each second, with a limit of 0.4.
- If the roll rate increases against the command, the script changes the roll sign one time. If it increases again, the roll command is zero.
- The black box records `roll_rate` and `roll_cmd`.

## Propellant budget

The tool `tools/f9_budget.py` collates the black box files. These are the four
landings with a reserve of 20%. All values are usable kerolox in tonnes.

| Flight | At separation | Boostback | Entry | Landing | Left |
|---|---|---|---|---|---|
| 3 | 79.0 | 40.8 | 15.5 | 13.5 | 9.2 |
| 4 | 79.0 | 41.0 | 16.7 | 12.0 | 9.3 |
| 5 | 79.0 | 41.7 | 15.4 | 12.1 | 9.7 |
| 6 | 79.0 | 41.7 | 15.5 | 12.1 | 9.7 |

The mass ratios of the three burns are 1.67, 1.33 and 1.35. Their product is
3.0. Thus one tonne that lands costs three tonnes at the separation.

The 9.7 t that stay in the tanks cost about 29 t at the separation. A lower
reserve does not give all of that to stage 2: a later separation is faster
and farther away, thus the boostback burn and the entry burn become larger.

An estimate with these mass ratios, for 3 t of usable propellant at the
landing:

| Reserve | Estimated usable propellant at the landing |
|---|---|
| 20% | 9.7 t (measured) |
| 17% | About 5 t |
| 16% | About 3 t |

The estimate is not flown, and its error can be 3 t. `RESERVE_PCT` in
`f9_orbit.ks` is now 17. Go to 16 only after a flight at 17 confirms the
estimate.

## Seventh flight

The first flight with a reserve of 17%. The booster landed at 1.3 m/s, but
3,190 m from the landing point.

| Step | Result |
|---|---|
| Entry burn prediction | Error 194 m before the burn, 646 m after it. Better than 95 m and 949 m. |
| Grid fins, 30 km to 12 km | The predicted error decreased from 565 m to 148 m |
| 12 km, 79 kPa | The pointing error increased from 6° to 27° in 3 s |
| Sign change of the fins | Automatic, and wrong. The booster went out of control. |
| RCS | On again at 65 kPa. It used 500,000 units of nitrogen with no effect. |
| Path | The booster flew at 30° to its path and went 3 km past the point |
| Landing burn | From 3.8 km at 315 m/s, 6.3 t of propellant |
| Usable propellant after the landing | 10.1 t. The air did the work of a normal landing burn. |

Cause: the lighter booster starts the landing burn later, thus the fins steer
at a higher dynamic pressure. There, 10° of angle of attack moves the
predicted point 300 m each second. The error went through zero, and the
steering command changed by 20° in a short time. The script took that for a
wrong fin sign and changed the sign.

Corrections, not flown:

- No automatic sign change for pitch and yaw. Four flights proved the sign.
- Above 20 kPa the angle of attack decreases as 1/q. The side force stays the same.
- The steering offset has a time constant of 1.5 s.

This flight used the script from before the roll correction, thus the black
box has no roll data. A normal landing with this reserve leaves about 5 t.
That value is an estimate.

## Eighth flight

The first flight with roll data. The booster landed at 1.3 m/s, 974 m from
the landing point.

| Time | Dynamic pressure | Roll rate | Event |
|---|---|---|---|
| 280 s to 297 s | 3 to 32 kPa | Below 0.5° each second | The fins steer. The predicted error decreases from 599 m to 170 m. |
| 299.6 s | 42 kPa | 7° each second | The roll command is at its limit |
| 301.0 s | 50 kPa | 43° each second | Automatic roll sign change |
| 303.0 s | 62 kPa | 310° each second, opposite direction | The roll command becomes zero |
| 303 s to 316 s | 62 to 84 kPa | Decreases to 39° each second | The pointing error is 11° to 17° |

Cause: the roll control of the fins was unstable. The roll rate changed by
350° each second in 2 s at a command of 0.4. Thus a command of 1 gives about
8.5°/s² for each kPa. With the delay of the control loop, the command of the
seventh and eighth flight was 30 times too strong. The roll then came from
the control, not from the air. With no command, the air stopped the roll
with a time constant of about 6 s.

Corrections, not flown:

- The roll command is weak and decreases as 1/q. Its limit is 0.1.
- Above a roll rate of 15° each second, the fins get no roll command for the remaining flight.
- No automatic roll sign change.

The changes after the seventh flight were in this flight. The pointing error
stayed at 1° to 5° until the roll started.

## Coast attitude

After the boostback burn, the booster turns one time to a fixed attitude. The
top points against the horizontal velocity, 40° above the horizon
(`COAST_HOLD_PITCH`). The RCS is then quiet.

After the highest point, the retrograde direction rises from the horizon.
About 35 s later it arrives at the hold attitude. From there the top follows
the retrograde direction to the entry burn. The event list shows this moment.

Before this change, the booster held a level attitude and then followed the
retrograde direction from the horizon. This change is not flown.

## Ninth flight

The best flight until now. Reserve 17%.

| Item | Result |
|---|---|
| Touchdown | 0.9 m/s, 171 m from the landing point |
| Roll with the weak command | Below 1.2° each second in the full descent |
| Coast with the hold attitude | Correct. Nitrogen at the landing: 58%. |
| Usable propellant after the landing | 7.4 t |
| Pitch and yaw, 3 to 70 kPa | Pointing error 1.5° to 3.5°, no oscillation |
| Pitch and yaw, 70 to 90 kPa | Oscillation of about 5°, period about 1.5 s |
| Error at the touchdown | 180 m to the side, 40 m along the path |

The error to the side increased slowly in the full descent. In the landing
burn the steering angle was below 1°, thus it did not correct that error.

Corrections, not flown:

- The fin gain for pitch and yaw decreases as 1/q above 40 kPa (`FIN_Q_REF`).
- The landing burn gives its largest steering angle at 150 m of error, not at 500 m (`LAND_GAIN_DIST`).

## Known risks

- The engines have a limited number of ignitions. The centre engine uses four.
- TestFlight can cause an ignition failure. If the centre engine does not start in the landing burn, the script starts the two side engines.
- RealFuels keeps about 1% of the propellant as a residual. The engines stop before the tanks are empty.

## Three-engine landing burn

The tenth flight landed 49 m from the point at 1.4 m/s. Its landing burn
used one engine for 48 s from 16 km, and 11.5 t of propellant.

The landing burn now starts on three engines at full thrust. Below 150 m/s
the two side engines stop, and the centre engine lands the stage. The
simulation has the two parts, thus the ignition is much lower.

- If a side engine does not start, the simulation uses the engines that burn.
- If the centre engine alone cannot stop the stage, the side engines burn longer.
- `LAND_ENGINES` 1 gives the old burn on the centre engine.

A simple estimate gives an ignition near 4.5 km and about 3 t less
propellant. This change is not flown.

## Flight 11: first three-engine landing burn

The booster hit the roof of the VAB at about 44 m/s, 542 m west of the
landing point. The black box gave two causes.

| Cause | Data |
|---|---|
| Late thrust | The engines gave thrust 2.9 s after the command. The plan used 2 s. At 530 m/s that is 480 m. |
| Wrong impact prediction | The estimate of the fall was made for a landing burn from 16 km. At the ignition it was wrong by about 500 m. |

Corrections, not flown:

- `LAND_LEAD` is 3 s. The burn simulation also knows that the engines give no thrust in this time.
- The ignition is one check early. The centre engine part then uses less thrust. A late ignition has no correction.
- A new fall simulation with drag gives the impact point in the descent through the air. The drag curve is from flights 10 and 11.

## Flight 12: first landing with the three-engine burn

The booster landed at 1.4 m/s, 596 m from the landing point.

| Item | Value |
|---|---|
| Ignition | 4.6 km, 561 m/s |
| Three-engine part | 8 s, to 145 m/s at 1.5 km |
| Centre engine part | 21 s at 50 % to 68 % thrust |
| Predicted stop height | 0 m to 2 m in the last 1 km |
| Propellant left | 9 t (flight 10: 7 t) |

Cause of the 596 m: between 30 km and 21 km the stage flew at 10 deg angle
of attack to make the fall longer. Above 40 kPa the fins were too weak to
turn the stage back: it followed the command 6 to 7 deg late. The lift then
moved the landing point too far.

Corrections, not flown:

- The fin gain decreases as 1/sqrt(q) above 40 kPa, not as 1/q.
- The angle of attack decreases above 10 kPa, not above 20 kPa.

## Flight 13: one engine did not start

The booster touched down at 21 m/s, 918 m from the point, and fell over.

| Cause | Data |
|---|---|
| Engine failure | Only 2 of 3 engines started at 120 kPa. The stop simulation was 300 m to 480 m below the ground for the full burn. |
| Steering | The stage again stayed 6 to 7 deg from the command, from 20 kPa. The fin gain change of flight 12 had no effect. |

TestFlight makes an ignition less reliable at high dynamic pressure. The
Merlin 1D++ data gives 96.5 % at 75 kPa for one engine. The low ignition
is at the highest dynamic pressure of the descent, about 120 kPa.

Corrections, not flown:

- The ignition plan uses 70 % thrust for the three-engine part (`LAND_3_PLAN`). The burn starts higher, and the stage can stop on two engines.
- When the engines burn, the simulation uses their real thrust.
- An integral term moves the aim point in the descent until the stage is on the command (`AERO_INT`).

Each engine has 4 ignitions and a flight uses all 4: launch, boostback,
entry burn and landing burn.

## Landing burn 1 then 3 then 1

An ignition is less reliable at high dynamic pressure. Thus the centre
engine now starts first, when the dynamic pressure goes above 60 kPa (near
16 km). It burns at minimum thrust. The side engines start when a burn of
three engines stops the stage at the ground. Below 150 m/s they stop.

| Setting | Default | Function |
|---|---|---|
| `LAND_CENTRE_FIRST` | true | false gives 3 then 1 |
| `LAND_1_Q` | 60 | Dynamic pressure for the centre engine ignition, kPa |
| `LAND_3_PLAN` | 0.7 | Thrust fraction in the plan of the three-engine part |

The side engines still start at high dynamic pressure. The plan has margin
for one side engine that does not start. This sequence is not flown.

## Flight 14: first landing with 1 then 3 then 1

The booster landed at 2.4 m/s, 37 m from the landing point, with 6.8 t of
propellant. All three engines started.

| Step | Data |
|---|---|
| Centre engine on | 15.6 km, 792 m/s, 61 kPa |
| Side engines on | 4.6 km, 487 m/s, 88 kPa |
| Side engines off | 142 m/s at 2.2 km |
| Centre engine to the ground | 31 s at about 55 % thrust |

The integral term in the descent steering worked: the error was 70 m at 17 km.

The side engines stopped too high, thus the burn saved no propellant.
Correction, not flown: the side engines now stop when the centre engine
alone, at 80 % thrust, stops the stage at the ground (`LAND_ONE_H`). The
fixed switch speed is not used. Below 60 m/s the side engines always stop.

## Flight 15: tuned 1 then 3 then 1

The booster landed at 1.7 m/s with 8.9 t of propellant, 2.1 t more than
flight 14. It landed 210 m short of the point.

| Step | Data |
|---|---|
| Centre engine on | 15.3 km, 769 m/s. It burned 21 s alone at minimum thrust. |
| Side engines on | 3.5 km, 374 m/s, 58 kPa |
| Side engines off | 216 m/s at 2.2 km. Centre engine at 75 % to the ground. |

Cause of the 210 m: the prediction of the fall did not have the thrust of
the centre engine. In 21 s that thrust took 75 m/s from the horizontal speed.

Changes, not flown:

- The centre engine starts 5 s before the side engines (`LAND_1_LEAD`), not at a dynamic pressure limit. `LAND_1_Q` 60 gives the old rule back.
- With the old rule, the prediction of the fall has the thrust of the centre engine.
- With one engine on, the kOS steering gets no roll commands: one engine on the centre line has no roll authority.

## Landing zone

`LAND_ZONE` at the top of `f9_land.ks` sets the landing point.

| Value | Landing point |
|---|---|
| `PAD` | `LAND_NORTH` and `LAND_EAST` from the launch pad (default) |
| `LZ-1` | Landing Zone 1, Cape Canaveral: 28.4858 N, 80.5444 W |
| `LZ-2` | Landing Zone 2: 28.4879 N, 80.5429 W (approximate) |
| `LZ-40` | The landing zone at SLC-40: 28.5598 N, 80.5765 W (approximate) |
| `CUSTOM` | `LAND_LAT` and `LAND_LNG` |

`f9_orbit.ks` asks for the zone on the launch pad. Push `1` to `4`. With
`Enter` or no answer in 20 s, it uses the default (`ZONE_DEFAULT` in
`f9_orbit.ks`). The answer goes to the booster computer in the file
`f9_zone.json` on the archive. With no such file, the booster uses
`LAND_ZONE`.

The terrain of the game is not the real Cape. If the zone is in the water
or more than 60 km from the pad, the script reports it and uses `PAD`.
The launch pad of the game is at 28.549 N, 80.656 W, thus LZ-1 is about
13 km to the south-east. A landing at a zone is not flown.

## Flight 16: centre engine 5 s before the side engines

The booster landed at 1.7 m/s with 8.1 t of propellant, 493 m short.

| Step | Data |
|---|---|
| Centre engine on | 8.8 km, 695 m/s |
| Side engines on | 5.6 km, 589 m/s, 114 kPa. All three started. |
| Side engines off | 237 m/s at 2.8 km. Centre engine at 69 % for 23 s. |
| Roll rate in the boostback | 0 deg/s with the roll commands off |

Causes of the 493 m, with corrections that are not flown:

- The integral term of the pointing had no decay. After the command changed, the stage turned 4 deg to the wrong side from 13 km. The term now decays in 4 s (`AERO_INT_TAU`).
- The prediction used an ignition at 4 km and 0.9 of the straight-line travel. The flight gave 8.8 km and 0.79 (`LAND_IGN_EST`, `LAND_REACH_K`).

## Flight 17: 700 m long, on a roof

The booster stopped at 1.2 m/s on the roof of a building, 697 m west of the point, and fell.

- Above 60 kPa the top stayed 5 to 8 deg east of retrograde. The command was retrograde. The lift moved the stage 700 m to the west.
- On flight 16 the top went 4 deg to the west side, and the stage landed 493 m short.
- Thus the integral term of the pointing was too strong on flight 16 and too weak on flight 17. It now has its full strength, and it decays only while it pushes against the error.
- `LZ-1` was refused as "in the water". The real coordinates are not where the game has its landing zone models. `LZ-1` and `LZ-2` now use the positions of the CanaveralPads models, about 13 km south-east of the pad.

## Dogleg in the landing burn

The stage tilts from retrograde in the landing burn to move the landing point. The air pushes against the thrust: flights 16 and 17 gave about 25 kN for each radian and kPa (`LAND_AERO_K`). The stronger force gives the direction of the tilt.

| Setting | Value | Function |
|---|---|---|
| `LAND_DOG_TILT` | 15 deg | Largest tilt |
| `LAND_AOA_Q` | 150 kPa x deg | The tilt is not more than this divided by the dynamic pressure |
| `LAND_GAIN_DIST` | 150 m | Error that gives the largest tilt |

The dogleg corrects about 100 m. It is strong only below 10 kPa, in the last 900 m. The descent through the air must do the large corrections.

The black box has three new columns: `ctl_pitch`, `ctl_yaw` and `aoa`. These changes are not flown.

## Flight 18: 101 m from the point

The booster landed at 1.8 m/s with 8.3 t of propellant, 35 m west and 98 m south of the point. It then slid off the edge of the pad structure.

| Step | Data |
|---|---|
| Error at the landing burn start | 89 m (flight 17: 727 m) |
| Angle of attack above 60 kPa | About 1 deg. The integral term held the command. |
| Cross-track error | It grew from 35 m to 147 m between 306 s and 322 s. A pointing error of 4 deg at 112 kPa gave 10 m/s to the south. |
| Dogleg | 15 deg of tilt from 900 m. It moved the landing point about 50 m. |

The roll rate in the boostback on one engine was 1 deg/s, and the gimbal moved for roll. A large torque factor did not stop the roll controller of kOS: its integral part grew. `rollCtl(false)` now sets the three gains of the roll controller to zero. Not flown.

## Flight 19: 204 m from the point

The booster landed at 2.3 m/s with 8.9 t of propellant, 153 m short and 130 m north of the point. It landed on the edge of the pad structure and lost a grid fin.

| Fault | Data | Correction (not flown) |
|---|---|---|
| The error stayed at 300 m from 297 s to the ignition | The angle of attack limit was 1.3 deg at 78 kPa: about 1 m/s2 of side force | `AERO_Q_REF` 10 to 30: three times the side force |
| The top moved 5 deg above 100 kPa | The fin commands were at their limit on alternate sides | `FIN_Q_HIGH` 80: above it the fin gain decreases as 1/q |
| The top went 10 deg north at the ignition command | The kOS steering took the control 3 s before the thrust and moved the fins with its full gain. The lift gave 20 m/s across the track. | The fin controller keeps the control until the side engines start |

## Flight 20: 14 m from the point

The booster landed at 1.5 m/s with 7.9 t of propellant, 14 m from the point. This flight had the three corrections of flight 19.

| Item | Flight 19 | Flight 20 |
|---|---|---|
| Error at the landing burn start | 301 m | 59 m |
| Speed across the track at the ignition | 23 m/s | 0 m/s |
| Largest angle from retrograde at the ignition | 10.5 deg | 3.2 deg |
| Distance from the point | 204 m | 14 m |

## Flight 21: first landing at LZ-1, reserve 14 %

The booster landed on the edge of the LZ-1 pad, 81 m from the point, with 2.9 t of propellant.

| Item | Data |
|---|---|
| Propellant at the separation | 55.5 t (17 %: 67 t) |
| Propellant at the landing | 2.9 t. The estimate was 2 t to 3 t. |
| Error at the landing burn start | 65 m |
| Position of the zone | The point is at the centre of the pad model, to about 20 m |
| Cross-track error | The stage was 46 m north of the point at the ignition and 116 m north at 500 m. The dogleg brought it back to 74 m. |

The cause of the cross-track movement in the landing burn is not known. The black box now records the steering error (`pred_north`, `pred_east`).

The nozzles moved in small fast steps in the boostback. A settling time of 5 s for the kOS steering in the boostback (`BB_STEER_TS`) made the stage overshoot on flight 22. The value is 2 s again, the default.

## Flight 22: LZ-1 again, 91 m from the point

The booster landed on the edge of the pad model, 70 m north and 63 m west of the point, with 3.4 t of propellant. The black box recorded the steering error for the first time.

| Fault | Data | Correction (not flown) |
|---|---|---|
| A predicted error of 80 m stayed from 317 s to the ignition | The angle of attack was 0.5 deg: the gain used 500 m for the full angle | `AERO_GAIN_DIST` 500 to 150 |
| The prediction changed by 60 m at the ignition | The descent used an ignition height of 8.5 km. The ignition was at 5.2 km, because the stage is lighter with a reserve of 14 %. | The ignition height comes from the stop simulation |
| The dogleg removed 44 m of 138 m | The tilt was 14 deg only below 600 m | `LAND_GAIN_DIST` 150 to 80, `LAND_DOG_TILT` 15 to 18 |

The prediction in the landing burn was correct: it gave 104 m north and 90 m west, and the dogleg then removed a part of it.

## Flight 23: LZ-1, 68 m from the point

The booster landed on the pad model, 54 m north and 22 m west of the point, with 3.3 t of propellant. A picture of the pad shows the same offset from the centre of the pad. Thus the landing point is at the centre of the LZ-1 model.

| Fault | Data | Correction (not flown) |
|---|---|---|
| After the entry burn the stage was 830 m short | The entry burn decreases the horizontal speed. The simple estimate for the boostback and the entry burn gave a reach that was 6 to 12 % too long (flights 20 to 23). | `AERO_REACH_GAIN` 1.06 to 0.94 |
| The correction of 830 m went 300 m too far | The stage followed the command 17 deg late at 54 kPa | A smaller first error, from the line above |
| The stage moved 100 m north from the ignition command | The descent had the error at 40 m. The fin controller then used an integral term that did not change, for 5 s at 60 kPa. | The term follows the error in this phase |

The dogleg tilted 21 deg and removed about 60 m.

## Flight 24: LZ-1, 153 m from the point

The booster landed 154 m west and 39 m north of the point, off the pad model, with 3.1 t of propellant.

| Item | Data |
|---|---|
| Error after the entry burn | 6 m to 27 m (flight 23: 830 m). The shorter reach estimate is correct. |
| Movement across the track at the ignition | Below 30 m. The integral term that follows the error is correct. |
| Predicted error in the descent | It oscillated and grew: 0, +78, -124 and +173 m. The period was 20 s. |
| Dogleg | 22 deg of tilt. It removed about 30 m. |

The cause is the gain of flight 22 (`AERO_GAIN_DIST` 150) with a stage that follows the command 9 deg to 11 deg late. Corrections, not flown: `AERO_GAIN_DIST` 300, and the command uses the error that the prediction will have in 3 s (`AERO_LEAD`).

## Flight 25: LZ-1, 30 m from the point

The booster landed at 0.4 m/s on the centre circle of the LZ-1 pad model, 29 m west and 9 m south of the point, with 2.9 t of propellant. This flight had the lead term and the lower gain.

| Item | Flight 24 | Flight 25 |
|---|---|---|
| Largest predicted error in the descent | 173 m, with growth | 59 m, no growth |
| Error at the landing burn start | 194 m | 89 m |
| Distance from the point | 153 m | 30 m |

