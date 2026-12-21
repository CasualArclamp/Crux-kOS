# Station keeping

`stationkeep.ks` runs on a satellite in geostationary orbit. It moves the
satellite to a slot on the equator and holds it there. It uses the RCS
thrusters of the satellite.

## Start

The satellite must have a kOS processor, RCS thrusters and hydrazine. The
satellites in `subassemblies/` have them.

1. Release the satellite from the launcher.
2. Open the kOS terminal of the satellite.
3. Type these two lines:

```
switch to 0.
run stationkeep.
```

4. Type the slot longitude, for example `150E` or `34.5W`, and push Enter.

Push Enter with no text to hold the longitude that the satellite has now.
You can also give the slot as a parameter: `runpath("0:/stationkeep.ks", "150E").`

The script stops if the orbit period is more than 10% different from one
rotation of the Earth.

## Display

```
CRUX-OS STATION KEEPING              T+ 2d 04:11
SLOT 150.0 E  BOX +-0.10 deg      MODE: HOLD

 LAT +0.10 +-----------------------------+
           |                             |
           |           . . .             |
      0.00 |- - - - - .- - + -.- - - - - |
           |           . .   O           |
           |                             |
     -0.10 +-----------------------------+
         149.90 E      150.00 E      150.10 E

LNG   150.031 E          DRIFT -0.012 deg/day
MEAN  150.028 E          TO SLOT -0.028 deg
INC   0.021 deg          ECC   0.00031
PERIOD ERR -1.4 s        HYDRAZINE 118.0 L
NEXT BURN  0.040 m/s FORWARD in 05:12:40
USED 0.46 m/s  W warp S slot P pause Q quit
```

| Item | Meaning |
|---|---|
| Plot | Longitude to the right (east) and latitude up. The frame is the slot box. |
| `+` | The slot |
| `O` | The satellite now |
| `.` | The path of the last day, one point each 10 minutes |
| `\|` | The limits of the box, when the plot shows a larger area |
| `LNG` | Longitude now |
| `MEAN` | Longitude without the daily movement that the eccentricity gives |
| `DRIFT` | Drift rate to the east |
| `MODE` | `DRIFT` on the way to the slot, `HOLD` in the box, `BURN`, or `PAUSED` |
| `NEXT BURN` | `FORWARD` makes the orbit larger, and the satellite then drifts west. `BACKWARD` makes it smaller, and the satellite drifts east. |

The plot shows a larger area while the satellite is not in the box.

In a burn, the `NEXT BURN` line shows the progress:

```
POINTING  error 12.3 deg  thrust in 00:00:45
BURN [############--------]  62% 5.57/8.98 m/s
```

## Keys

| Key | Function |
|---|---|
| `W` | Auto warp on or off. The script warps to each burn until the satellite is in the box. |
| `S` | Type a new slot |
| `P` | Pause or continue the control. The display continues. |
| `Q` | Stop the script |

If you warp with the KSP controls, the script stops the warp before a burn. A
very fast warp can go past the burn point. The script then uses the next one.

## Control method

A satellite above the geostationary altitude moves west, and one below it
moves east. Thus the script controls the longitude with the size of the orbit.

1. It calculates the drift rate that brings the satellite to the slot in
   about 2 days. The limit is 5° each day.
2. It calculates the change of the orbit size that gives this drift rate.
3. It makes half of the change at the apogee and half at the perigee.
4. It adds a forward burn at the apogee and a backward burn at the perigee.
   These two burns make the orbit circular.
5. When the orbit is almost circular, the apogee has no fixed place. The
   script then makes the burn immediately.

For each burn, the satellite points along the orbit with the RCS controller of
`lib_point.ks`. It then fires its thrusters forward until the orbit size is
correct. After the burn, the RCS is off.

If the satellite has engines, a burn of 1 m/s or more uses them. The engines
must point along the axis of the satellite. The RCS thrusters make the last
0.3 m/s of the burn, because the engines have no throttle control.

The script does not control the inclination. The display shows it.

## Propellant use

These values come from a simulation with a two-body model:

| Case | Time to the box | Delta-v |
|---|---|---|
| 7° from the slot, eccentricity 0.002 | 6.5 days | 18 m/s |
| 60° from the slot | 19 days | 29 m/s |
| 0.3° from the slot, circular orbit | 2.2 days | 1 m/s |

The large satellite bus has about 200 m/s of delta-v.

## Settings

The settings are at the top of `stationkeep.ks`.

| Name | Default | Function |
|---|---|---|
| `BOX_DEG` | 0.1° | Half-width of the slot box |
| `DRIFT_MAX` | 5°/day | Largest drift rate on the way to the slot |
| `TAU_DAYS` | 2 days | Time constant of the approach |
| `DV_MIN` | 0.004 m/s | The smallest burn |
| `BURN_LEAD` | 120 s | The warp stops this long before a burn |

## Black box

The script writes `Ships/Script/logs/stationkeep_<vessel>_<time>.csv`, one
line each 10 minutes and one line for each burn. Refer to
[Black box](BLACKBOX.md).

## Test status

The display and the burn plan are correct in a first flight. The burns are not flown.

## RCS test

`rcstest.ks` fires each RCS command for 1 s and records the change of turn
rate and of velocity. It also lists each thruster with its nozzle directions.
The result goes to `logs/rcstest_<time>.txt`. Use it when a satellite does not
turn as you expect.

The 1.3 t bus with one ring of four blocks gave these results:

- Each block has two side nozzles and one nozzle to the rear. No nozzle points forward.
- A pitch or yaw command gives 3 deg/s2. It also gives thrust forward, a third of a full forward command.
- A turn command of 0.4 gives the same thrust as a command of 1.
- A forward command is proportional. A backward command gives no thrust.

