# Guidance methods

This document names the guidance method of each flight phase. It also compares
the method of the last stage with PEG and PVG.

## Summary

| Phase | Method | Type |
|---|---|---|
| Lower stages in the atmosphere | Pitch program on altitude, with a limit on the angle of attack | Open loop |
| Lower stages above 35 km | Climb-rate limit | Closed loop on the climb rate |
| Last launcher stage | Linear-sine steering law, solved by numerical shooting | Closed loop, predictor-corrector |
| Plane of the orbit | Proportional yaw steering to the target plane | Closed loop |
| Transfer burn | Prograde burn, cut-off on the apogee | Closed loop on the cut-off only |
| Burn at the apogee | Velocity-to-be-gained steering | Closed loop |
| Coast | Rate-limited attitude controller with RCS | Closed loop |

The scripts do not use PEG or PVG. The names `PEG_CYCLE`, `pegSim` and
`pegSolve` in `launch.ks` are from the first version, which used the PEG
equations.

## Lower stages: pitch program

The pitch is a function of altitude only:

    pitch = 90° × (1 − x^0.45),  x = altitude ÷ 130 km

The rocket does not look at the target orbit in this phase. This is the usual
method in the atmosphere, because the loads on the rocket set the path there.

While the dynamic pressure is above 0.03 atm, the script holds the nose within
4° of the surface velocity vector.

## Lower stages: climb-rate limit

Above 35 km, a feedback law limits the climb rate:

    permitted climb rate = (target altitude − altitude) ÷ 80 s

The script calculates the vertical acceleration that brings the real climb
rate to the permitted one in 15 s. It then calculates the pitch from the
thrust, the mass, gravity and the centrifugal term:

    sin(pitch) = (vertical acceleration + g − v² ÷ r) ÷ (thrust ÷ mass)

Here v is the horizontal speed and r is the distance from the centre of the
Earth. The limit only decreases the pitch of the pitch program.

## Last stage: linear-sine law with numerical shooting

### Steering law

The pitch above the horizon follows this law:

    sin(pitch) = a + b × t

The values a and b are the two unknowns. The time t starts at the last
solution.

### Target

The target is a circular orbit. That gives three conditions at the cut-off:

| Condition | Value | How the script gets it |
|---|---|---|
| Radius | Target radius | Unknown a and b |
| Vertical speed | 0 | Unknown a and b |
| Angular momentum | Radius × circular speed | Cut-off time |

### Predictor

The script integrates the equations of motion in the orbit plane with the
steering law. The state is the radius, the vertical speed and the horizontal
speed.

- The method is Runge-Kutta of order 2 with 40 steps.
- The thrust acceleration is a0 ÷ (1 − t ÷ τ), where τ = exhaust velocity ÷ a0.
- Gravity and the centrifugal term are exact in each step.
- The integration stops when the angular momentum is at the target value.

The result is the predicted radius and vertical speed at the cut-off.

### Corrector

The script changes a and b with one Newton step:

1. It calculates the prediction with a and b.
2. It calculates the prediction with a small change of a, and with a small change of b.
3. These three results give a 2 × 2 matrix of sensitivities.
4. It solves the matrix for the change of a and b that makes both errors zero.
5. It limits the size of the step, thus the solution stays stable.

At the start, the script does up to 15 steps. In flight, it does one step
every 2 s. It holds the last solution in the final 8 s before the cut-off.

### Cut-off

The engine stops when the real angular momentum is at the target value. The
script does not use the predicted time for the cut-off.

## Comparison with PEG and PVG

| Item | This script | PEG | PVG |
|---|---|---|---|
| Full name | Linear-sine law with shooting | Powered Explicit Guidance | Primer Vector Guidance |
| Known use | These scripts | Space Shuttle | MechJeb, as an example |
| Steering law | sin(pitch) = a + b × t | Linear tangent law | Optimal thrust direction from the primer vector |
| Solution | Numerical prediction and a Newton step | Analytic thrust integrals | Boundary value problem of optimal control |
| Gravity in the solution | Exact, in each prediction step | Approximate, as an average | Exact |
| Optimal for propellant | Near optimal | Near optimal | Optimal |
| Coast phases in the solution | No | No | Yes |
| Stages in the solution | Last stage only | One or more | All |
| Low thrust-to-weight ratio | Works, flown at 0.47 | The simple form failed in these scripts | Works |

The steering law is in the same family as the Iterative Guidance Mode of the
Saturn V. That method also uses a pitch law that is linear in time.

### Why not PEG

The first version used the simple PEG equations. They estimate the effect of
gravity as an average over the burn. With a thrust-to-weight ratio of 0.47 the
burn is long, and that estimate was wrong. The stage pitched up too much and
the time-to-go was wrong.

The numerical prediction has no such estimate. It costs more calculation time,
thus the script sets the kOS processor to 2,000 instructions for each update.

### Limits against PVG

- The guidance starts only on the last launcher stage.
- The lower stages do not know the target, apart from the climb-rate limit.
- The transfer burn and the burn at the apogee are separate problems. The script does not optimise the full flight as one problem.

## Plane of the orbit

The launch azimuth includes the rotation of the Earth. In flight, the script
compares the azimuth of the velocity vector with the azimuth of the target
plane at the current latitude.

    commanded azimuth = plane azimuth + 2 × (plane azimuth − velocity azimuth)

The correction has a limit of 8°. The script selects the correct branch of the
plane azimuth before and after the most northern point.

## Transfer burn

The stage burns along the velocity vector at an equator crossing. The script
calculates the delta-v and the burn time from the vis-viva equation. It puts
the centre of the burn on the crossing.

The engine stops when the real apogee is at the target. Thus an error in the
calculated delta-v has no effect on the result.

## Burn at the apogee: velocity to be gained

1. The required velocity is that of a circular orbit at the current position.
2. For GEO, the required velocity is in the plane of the equator.
3. The velocity to be gained is the required velocity minus the real velocity.
4. The stage points along the velocity to be gained.
5. The script calculates the vector again in each update.
6. The engine stops when the vector is shorter than 0.5 m/s.

One vector gives the circular burn and the plane change together. This is the
most efficient way to do both.

Below 20 m/s, the script holds the attitude. The direction of a very short
vector changes quickly and is not good for steering.

## Coast: attitude controller

`lib_point.ks` controls the attitude with RCS. It is a rate-limited controller
for each axis:

    wanted rate = angle error ÷ 5 s, with a limit of 4° each second
    command = (wanted rate − real rate) ÷ 0.4° each second

The controller gets the real rate from the change of the angle error. It does
not use an estimate of the torque. Thus it works with thrusters of any size.
