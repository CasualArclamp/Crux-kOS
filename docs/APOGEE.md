# Apogee script

`apogee.ks` is for a satellite that has its own apogee motor. Use it after the
launcher released the satellite into a transfer orbit.

## Start

The script is on the archive. Type this line in the kOS terminal of the
satellite:

```
runpath("0:/apogee.ks").
```

## Questions

| Question | Default | Meaning |
|---|---|---|
| Target inclination, deg | 0 | Inclination after the burn |
| Spin rate for the burn, rpm | 0 | Spin for a solid motor. 0 is no spin. |
| Maximum RCS trim, m/s | 150 | Limit of the RCS trim. 0 is no trim. |

## Sequence

1. The script warps to the apogee.
2. It points the motor along the burn vector. The RCS controller of
   `lib_point.ks` makes this turn, because the kOS steering overshoots on a
   light satellite.
3. If you typed a spin rate, it spins the satellite with RCS.
4. It starts all engines that are not started.
5. A solid motor burns until it is empty.
6. A liquid engine stops when the velocity is correct.
7. The script stops the spin.
8. It trims the velocity error with RCS.

## Burn vector

The burn vector is the difference between two velocities:

- The velocity of a circular orbit at the apogee, at the target inclination.
- The real velocity at the apogee.

Thus one burn makes the orbit circular and changes the inclination. For a
transfer from a 28.5° orbit to GEO, the vector is about 1,840 m/s.

## Solid motor with a different delta-v

A solid motor cannot stop early.

- If the motor gives less than the burn vector, the RCS trim gives the remainder.
- If the motor gives more, the orbit after the burn is not circular.

The launcher can do part of the burn at the apogee. Refer to "Apogee motor on
the payload" in [Modes of operation](MODES.md).

## Conditions

- The apogee must be near an equator crossing for a plane change to 0°.
- The satellite must have RCS for attitude control.
- An engine that is already started does not start again with this script.
