# Flight sequence

This document gives the steps of `launch.ks` in the order of the flight. Refer to
[Guidance methods](GUIDANCE.md) for the mathematics.

## 1. Countdown and lift-off

1. The script calculates the launch azimuth. It includes the rotation of the Earth.
2. It counts from 3 to 0 and starts the first stage.
3. It releases the launch clamps when the engines have thrust.

## 2. Roll program

The rocket keeps its pad attitude until it is 150 m above the pad. It then
rolls until its top points away from the launch azimuth.

The pitch axis is then square to the flight direction. A rocket with two
boosters flies with the boosters side by side.

## 3. Pitch program

The rocket flies vertically until its speed is 50 m/s. It then follows a pitch
program that is a function of altitude. The pitch is 0° at 130 km.

While the dynamic pressure is high, the script limits the angle of attack to
4°. This keeps the loads on the rocket low.

## 4. Boosters and core throttle

The script separates a booster group when its engines are empty.

If you typed a core thrust below 100%, the sequence is:

| Time | Core engine | Boosters |
|---|---|---|
| Lift-off | 100% | 100% |
| T+50 s | The thrust that you typed | 100% |
| Booster separation | 100% | Released |

The script uses the thrust limiter of the core engine. In RO, the limiter is
a lever from the minimum thrust to full thrust. The script calculates the
lever position for the real thrust that you typed.

## 5. Climb-rate limit

A strong lower stage can climb above the target orbit. The limit prevents
that. It is active above 35 km.

- Permitted climb rate = (target altitude − altitude) ÷ 80 s.
- The permitted rate is zero at the target altitude.
- The script calculates the pitch that holds this rate. The pitch can be below the horizon.

If a lower stage gets to 98.5% of the orbital angular momentum, the script
stops its engines and separates it.

## 6. Staging

1. The script detects that the thrust is zero.
2. It separates the empty stage.
3. It pushes forward with RCS until the propellant is stable. The limit is 12 s.
4. It starts the next engine.

## 7. Closed-loop guidance on the last stage

The last launcher stage flies to a circular parking orbit. The guidance is a
numerical method:

1. The pitch law is sin(pitch) = a + b × time.
2. The script predicts the full burn with this law. The prediction uses the real thrust, mass and exhaust velocity.
3. The prediction stops when the orbit has the target angular momentum.
4. The script compares the predicted altitude and climb rate with the target.
5. It corrects a and b and calculates the prediction again.

The script makes a new solution every 2 s. The method also works for a stage
with a thrust-to-weight ratio below 1.

The yaw steering turns the velocity vector into the target plane. Thus the
inclination of the parking orbit is correct.

The engine stops when the real angular momentum is at the target value.

## 8. Coast to the transfer burn

The burn point is the next equator crossing. For the HEO mode it is the most
southern point of the orbit.

1. If the coast is long, the script warps to 4 minutes before the burn.
2. The stage points along the direction of the burn.
3. When the stage is still, the script warps to 10 s before the ullage.
4. The RCS pushes forward for ullage.
5. The engine starts.

Refer to "Attitude control in the coast" below for step 2 and step 3.

## 9. Transfer burn

The stage burns along the velocity vector. The engine stops when the apogee
is at the target altitude. It also stops if the propellant is empty.

## 10. Circular burn at the apogee

This step is for the MEO and GEO modes, and for the custom mode if you
selected it.

1. The script calculates the velocity of a circular orbit at the apogee.
2. For GEO, that velocity is in the plane of the equator.
3. The burn vector is the difference between that velocity and the real velocity.
4. The stage points along the burn vector and warps to the apogee.
5. The engine starts half the burn time before the apogee.
6. The engine stops when the velocity error is less than 0.5 m/s.

The stage does not trim with RCS after the burn. The terminal shows the
velocity error. Trim it with the satellite.

## Attitude control in the coast

The kOS steering overshoots many times with RO thrusters on a light stage.
Thus the coast phases use the controller in `lib_point.ks`.

- It limits the turn rate to 4° each second.
- It measures the real turn rate and brakes before the target.
- It has a dead band, thus the thrusters are quiet when the attitude is correct.

The warp starts only when both conditions are true for 2 s:

| Condition | Limit |
|---|---|
| Pointing error | Less than 0.5° |
| Turn rate of the vessel | Less than 0.1° each second |

If the pointing error grows by 20° in the first 25 s, the controller gives
control back to the kOS steering.

The kOS steering controls the rocket during all engine burns. The engine
gimbal gives it sufficient control then.

## Flight display

`lib_display.ks` draws a fixed display in the kOS terminal:

- The mission time and the flight phase.
- Altitude, speed, climb rate, apogee, perigee, inclination, pitch, heading, acceleration, mass, dynamic pressure and thrust.
- Bars for throttle, propellant, speed and apogee.
- A plot of altitude against orbital speed, with a mark for the target.
- The last 7 events with their mission time.
