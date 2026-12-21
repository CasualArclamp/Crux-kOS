# Installation and first flight

## Installation

The release zip file has the same content as the repository. Download it
from the [releases page](https://github.com/CasualArclamp/Crux-kOS/releases/latest).

1. Copy all `.ks` files from the repository root to `Ships/Script` in the KSP folder.
2. Copy the files in `boot/` to `Ships/Script/boot`.
3. Start KSP.

The folder `Ships/Script` is the kOS archive. kOS shows it as volume 0.

## Rocket requirements

- A kOS processor on the last launcher stage.
- RCS on the last launcher stage. The script uses it for ullage and for attitude control.
- A radio link to the ground. kOS needs it to read the archive in RO.
- The staging order in the table below.

| Order | Stage content |
|---|---|
| First | All engines that burn at lift-off |
| Second | Launch clamps |
| Third | Booster decouplers, one stage for each booster group |
| Next | Decoupler and engine of each upper stage |
| Last | Payload decoupler |

The script releases a fairing by its part module. Thus the fairing can be in
any stage. An interstage fairing must be in the same stage as its decoupler.

## Automatic start with a boot file

1. Right-click the kOS processor in the VAB.
2. Set **Boot File** to `launch.ks`.
3. Save the craft.

The boot file opens the terminal and starts `launch.ks` when the vessel is on
the pad. It does nothing when the vessel is in flight.

## Manual start

Type these two lines in the kOS terminal:

```
switch to 0.
run launch.
```

## First flight

1. Put the rocket on the pad.
2. Answer the questions. Push Enter to accept the value in `[ ]`.
3. Push Enter to start the countdown.
4. Do not touch the controls.

Keep SAS off and MechJeb Smart A.S.S. on OFF. A second autopilot and the
script then do not fight each other.

## Stop a script

1. Click in the kOS terminal.
2. Press Ctrl+C.
3. Type `set ship:control:neutralize to true.`

Each script also releases old control inputs when it starts.
