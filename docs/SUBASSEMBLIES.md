# Satellite subassemblies

The folder `subassemblies/` has eight communication satellites for the VAB.
Each one is a payload for a launcher that you make or load.

## Installation

1. Copy the files to `saves/<your save>/Subassemblies` in the KSP folder.
2. Open the VAB and select the **Subassemblies** tab.
3. Attach the bottom node of the satellite to a decoupler on your launcher.

## Large bus, 1.3 t

The blocks of the top ring point their axial nozzle forward and those of
the bottom ring point it to the rear. Thus a turn gives no thrust along the
axis, and the satellite can thrust backward.

The large bus has eight RCS blocks in two rings, two 1 kN hydrazine engines
(SE-01K of EDBMods) and 125 L of hydrazine. The engines are on the +X and -X
faces and have no icon in the staging list: `stationkeep.ks` starts them. Use a 1.5 m
decoupler. Each satellite has a UHF whip for telemetry.

| File | Orbit | Solar power | Antennas |
|---|---|---|---|
| `Australis GEO Ku-Ka` | GEO | Two 4-panel wings | Two Ku side reflectors, Ka horn |
| `Australis GEO UHF-S-X` | GEO | Two 4-panel wings | S and X side reflectors, X horn, three UHF whips |
| `DEFCOM GEO X-UHF` | GEO | Eight body panels | Two X dishes, X horn, three UHF whips |
| `Tasman MEO S-Ku` | MEO, 10,000 km | Four short wings, four body panels | S dish, Ku horn |
| `Brolga HEO S-X` | Molniya or Tundra | Four short wings, five body panels | S side reflector, X horn |

The two Australis satellites have the layout of a commercial GEO satellite:
two long solar wings on opposite faces and two reflectors on the other faces.

## Small bus, 165 kg

The small bus has four hydrazine thrusters. Use a 0.9 m decoupler. It is the
satellite of `Falcon 1.craft`.

| File | Solar power | Antennas |
|---|---|---|
| `Lorikeet LEO UHF` | Two wings | One UHF whip |
| `Lorikeet LEO VHF` | Two wings | Turnstile of four VHF whips |
| `Lorikeet LEO S` | Four wings | S dish of 0.1 m, beam of 93° |

## Earth coverage

RealAntennas calculates the beam from the antenna diameter and the band. The
beam is about 70 × wavelength ÷ diameter, in degrees. Each antenna has a
diameter that gives full Earth coverage from its orbit.

| Orbit | Width of the Earth | S | X | Ku | Ka |
|---|---|---|---|---|---|
| GEO | 17.4° | 0.5 m | 0.14 m | 0.08 m | 0.036 m |
| MEO, 10,000 km | 45° | 0.21 m | – | 0.033 m | – |
| Molniya apogee | 15.8° | 0.55 m | 0.15 m | – | – |

The dish models are larger than these diameters. The diameter is a value in
the antenna settings of the part.

## Operation

- Extend the solar wings in orbit. Most of them cannot retract.
- A LEO satellite must extend its wings after the fairing separation.

## Necessary mods

The subassemblies use the mods of the craft files, and Near Future Solar for
the 4-panel wings. Refer to [Craft files](CRAFT.md).

## Test status

KSP loads all eight files in the VAB. No subassembly in this form is flown.
The two buses are flown: the large bus as AUS 2A, the small bus on the
Falcon 1.
