# Modes of operation

`launch.ks` asks for the orbit type. The orbit type is the mode of operation.
It sets the default values of the questions that follow and the burns that the
script does.

## Summary

| Number | Mode | Burns | Result |
|---|---|---|---|
| 1 | LEO | Ascent | Circular low orbit |
| 2 | MEO | Ascent, transfer, circular | Circular medium orbit |
| 3 | HEO | Ascent, transfer | Elliptical orbit, apogee above the north |
| 4 | GTO | Ascent, transfer | Transfer orbit to GEO altitude |
| 5 | GEO | Ascent, transfer, circular with plane change | Geostationary orbit |
| 0 | Custom | Your selection | Your selection |

All modes start with the same ascent to a circular parking orbit. Refer to
[Flight sequence](FLIGHT-SEQUENCE.md) for that ascent.

## Mode 1: LEO

The script flies directly to a circular orbit and stops.

| Default | Value |
|---|---|
| Orbit altitude | 200 km |
| Inclination | Latitude of the launch site |

Sequence:

1. The lower stages fly the pitch program.
2. The last stage flies closed-loop guidance to the target altitude.
3. The engine stops when the orbit has the correct angular momentum.

## Mode 2: MEO

The script goes to a parking orbit. It then goes to a circular orbit at a
higher altitude. The inclination does not change.

| Default | Value |
|---|---|
| Parking orbit | 185 km |
| Circular orbit altitude | 20,200 km |
| Inclination | 55°, or the latitude if that is larger |

Sequence:

1. Ascent to the parking orbit.
2. Coast to the next equator crossing.
3. Transfer burn. It stops when the apogee is at the target altitude.
4. Coast to the apogee.
5. Circular burn along the local horizontal direction.

## Mode 3: HEO

The script goes to a parking orbit. It then lifts the apogee and stops. The
orbit stays elliptical.

| Default | Value |
|---|---|
| Parking orbit, also the perigee | 250 km |
| Apogee | 40,130 km |
| Inclination | 63.4°, or the latitude if that is larger |

These values give a 12 hour orbit of the Molniya type.

Sequence:

1. Ascent to the parking orbit.
2. Coast to the most southern point of the orbit.
3. Transfer burn. It stops when the apogee is at the target altitude.

The burn is at the most southern point. Thus the apogee is above the most
northern point, and the satellite stays above the north for most of each orbit.

## Mode 4: GTO

The script goes to a parking orbit. It then lifts the apogee to GEO altitude
and stops. The payload does the burn at the apogee.

| Default | Value |
|---|---|
| Parking orbit | 185 km |
| Apogee | 35,786 km |
| Inclination | Latitude of the launch site |

Sequence:

1. Ascent to the parking orbit.
2. Coast to the next equator crossing.
3. Transfer burn. It stops when the apogee is at the target altitude.

The burn is at an equator crossing. Thus the apogee is also above the equator.
A plane change at the apogee is then most effective.

## Mode 5: GEO

The script does the full flight to a geostationary orbit.

| Default | Value |
|---|---|
| Parking orbit | 185 km |
| Apogee | 35,786 km |
| Inclination of the launch | Latitude of the launch site |
| Final inclination | 0° |

Sequence:

1. Ascent to the parking orbit.
2. Coast to the next equator crossing.
3. Transfer burn to an apogee of 35,786 km.
4. Coast to the apogee. This takes about 5.25 hours.
5. One burn that makes the orbit circular and removes all the inclination.

From a 28.5° parking orbit, the burn at the apogee is about 1,840 m/s.

## Mode 0: Custom

The script asks for each value. You select the burn at the apogee:

| Answer | Burn at the apogee |
|---|---|
| 0 | No burn |
| 1 | Circular burn, the inclination does not change |
| 2 | Circular burn with a plane change to 0° |

## Options for all modes

### GEO longitude

The question is: "GEO longitude, for example 150E or 34.5W". The script asks
it for the GEO mode and for the custom mode with a circular burn at 0°.

- Type the longitude with `E` or `W`. A number with no letter is east, and a
  negative number is west.
- Push Enter with no text for no target. The script then asks for the parking
  orbits to wait.

The stage must start the transfer burn at an equator crossing. Each crossing
gives one position on the equator. The script calculates the position for
each crossing of the next 16 orbits and waits for the nearest one.

- The positions are 7° to 14.5° apart. Thus the largest error is about 7°.
- The longest wait is about 24 hours. Hydrogen boils off in that time.
- The flight log shows the position that the script selected.

Let the satellite drift to the exact longitude with its own thrusters.

### Parking orbits to wait

The question is: "Parking orbits to wait before the transfer burn". The script
stays in the parking orbit for that number of orbits. Steps of 0.5 are
possible.

The Earth turns while the stage waits. Each orbit at 185 km moves the final
position about 22° to the west. Use this option to select the GEO longitude.

### Apogee motor on the payload

The question shows for the modes with a circular burn. Type the delta-v of the
solid motor on the payload.

| Answer | What the launcher does at the apogee |
|---|---|
| 0 | The full circular burn |
| Less than the necessary delta-v | Only the difference |
| Equal or more | No burn |

The terminal shows the delta-v that remains for the motor. Fire the motor at
the same apogee with `apogee.ks`.

### Liquid boosters

Type the number of booster groups. The script separates each group when its
engines are empty.

The next question is the core engine thrust while the boosters burn. A value
below 100 makes the core engine run at low thrust from T+50 s to the booster
separation. The core then keeps more propellant for the time after the
separation.

### Fairing release

The script releases the payload fairing at the altitude that you type. The
default is 95 km. Type 0 to keep the fairing.

### Acceleration limit

The script decreases the throttle to stay below the limit. The default is
4.5 g. An engine that cannot throttle stays at full thrust.

## Answers from a program

A second script can start `launch.ks` with a lexicon of answers. `launch.ks`
then asks no questions.

```
runpath("0:/launch.ks", lexicon("stages", 2, "type", 4, "park", 185, "finalap", 35786)).
```

| Key | Meaning |
|---|---|
| `stages` | Number of launcher stages |
| `burnt` | Stages that are empty, for a start in flight |
| `boosters` | Number of booster groups |
| `corethr` | Core thrust while the boosters burn, % |
| `type` | Orbit type, 0 to 5 |
| `park` | Parking orbit altitude, km |
| `inc` | Inclination of the launch, degrees |
| `finalap` | Final apogee, km |
| `circ` | Burn at the apogee for the custom mode, 0 to 2 |
| `waitorbits` | Parking orbits to wait |
| `geolng` | GEO longitude, a number or text such as `150E` |
| `akm` | Delta-v of the apogee motor, m/s |
| `fair` | Fairing release altitude, km |
| `gmax` | Acceleration limit, g |
| `reserve` | Stage 1 propellant to keep for a landing, % |

If the `type` key is absent, the script uses the custom mode with no
questions.
