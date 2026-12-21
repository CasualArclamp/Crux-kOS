# Crux GEO mission

`crux_geo.ks` is a full mission program. It puts a satellite into a
geostationary orbit and releases it. It uses `launch.ks` for the first part of
the flight.

## The Crux launchers

Crux is a family of hydrogen and oxygen launchers for a GEO satellite of about
2 t. The stage names are stars of the Southern Cross.

| Name | Part of the rocket | Engine |
|---|---|---|
| Acrux | Core stage, 5 m | RS-68K |
| Mimosa | Upper stage, 3.75 m | MB-60 |
| Gacrux | Liquid booster, 3 m | LE-7A |

| Version | Boosters | Boot file |
|---|---|---|
| Crux 0 | 0 | `boot/crux0_geo.ks` |
| Crux 2 | 2 | `boot/crux2_geo.ks` |
| Crux 4 | 4 | `boot/crux4_geo.ks` |

The craft files are in `craft/`. Refer to [Craft files](CRAFT.md).

## Start

Each boot file starts the program on the pad:

```
runpath("0:/crux_geo.ks", 1).
```

The parameter is the number of booster groups: 0 for Crux 0, 1 for Crux 2 and
Crux 4.

The program asks one question: the GEO longitude. Type it, for example `150E`
or `34.5W`, and push Enter. The countdown then starts. Push Enter with no
text to use the first opportunity. Refer to
[GEO longitude](MODES.md#geo-longitude) for the method and its accuracy.

## Sequence

| Step | Action | Script |
|---|---|---|
| 1 | Ascent to a 185 km parking orbit | `launch.ks` |
| 2 | Core at 58% thrust from T+50 s to the booster separation | `launch.ks` |
| 3 | Fairing release at 95 km | `launch.ks` |
| 4 | Wait in the parking orbit, if you typed a number | `launch.ks` |
| 5 | Burn to GTO at an equator crossing | `launch.ks` |
| 6 | Coast to the apogee | `crux_geo.ks` |
| 7 | Burn to a circular orbit at 0° inclination | `crux_geo.ks` |
| 8 | Antenna deployment and satellite release | `crux_geo.ks` |
| 9 | Stage disposal: 8 m/s prograde with RCS | `crux_geo.ks` |
| 10 | Stage computer off | `crux_geo.ks` |

Step 2 is only for Crux 2 and Crux 4.

## The GEO burn

1. The program calculates the velocity of a circular equatorial orbit at the apogee.
2. The burn vector is the difference between that velocity and the velocity at the apogee.
3. The stage points along the burn vector and warps to 10 s before the ullage.
4. The RCS pushes forward for 12 s.
5. The engine starts half the burn time before the apogee.
6. During the burn, the stage steers along the real velocity error.
7. The engine stops when the error is less than 0.5 m/s.

The program shows the velocity error after the burn. In the test flights it
was 0.7 m/s and 0.9 m/s.

## After the release

The stage does not trim the orbit. Trim it with the satellite:

- If the period is longer than 23 h 56 min 4 s, burn retrograde.
- If the period is shorter, burn prograde.
- About 0.7 m/s changes the period by 1 minute.

## GEO position

Each parking orbit that the stage waits moves the final position about 22° to
the west. Refer to [Modes of operation](MODES.md).

## Use the program with a different rocket

The program has no Crux data. It works with a different rocket if these items
are correct:

- Two launcher stages. The second stage has an engine that can start three times.
- RCS and a kOS processor on the second stage.
- One decoupler between the second stage and the satellite.
