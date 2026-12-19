# Install the necessary mods with CKAN

CKAN is the mod manager for Kerbal Space Program. It installs each mod and
the mods that it depends on.

The names and versions in this document are from the install that flew the
craft.

## Before you start

- Use a clean copy of Kerbal Space Program 1.12.5.
- Make sure that the copy has no `GameData` folders from other mods.
- Keep about 15 GB of free disk space for the mods and the textures.

## 1. Install CKAN

1. Download `ckan.exe` from the releases page of the `KSP-CKAN/CKAN` repository on GitHub.
2. Put `ckan.exe` in a folder of your selection.
3. Start `ckan.exe`.
4. Select **File**, then **Manage Game Instances**.
5. Add the folder of your KSP 1.12.5 copy.
6. Select that instance.

## 2. Permit the older game versions

Many Realism Overhaul mods have a label for an older KSP version. They work
in 1.12.5, but CKAN hides them until you permit those versions.

1. Select **Settings**, then **Compatible game versions**.
2. Select 1.8, 1.9, 1.10, 1.11 and 1.12.
3. Select **Accept**.
4. Select **Refresh**.

## 3. Install Realism Overhaul

1. Type `Express Install` in the filter box.
2. Select the mod with the identifier `RP-1-ExpressInstall`.
3. Select **Apply changes**.
4. CKAN shows a list of selections. Use the table below.
5. Select **Continue** until the download starts.

| Selection in CKAN | What to select |
|---|---|
| Career mode | `No Career for RO` for a sandbox game. Select `RP-1` only if you want the career. |
| Graphics | Your selection. `High Graphics` was in the test install. |
| Real Solar System textures | A size that your graphics card can hold. 16384 x 8192 was in the test install. |
| Recommended mods | Keep `RO Engines`, `RO Solar`, `Procedural Parts` and `Real Antennas` selected. |

This step installs most of the necessary mods as dependencies.

## 4. Install the other mods

Find each mod by its identifier and select it. Then select **Apply changes**.

| Identifier | Name | Why |
|---|---|---|
| `kOS` | kOS: Scriptable Autopilot System | It runs the scripts. |
| `ReStockPlus` | ReStock+ | RCS blocks and one antenna of the craft. |
| `MechJeb2` | MechJeb 2 | Optional. It shows the delta-v and the orbit data. |

## 5. Make sure that all necessary mods are there

Select the filter **Installed**. These mods must be in the list:

| Identifier | Version in the test install |
|---|---|
| `RealismOverhaul` | v18.0.0.0 |
| `RealSolarSystem` | v20.2.0.0 |
| `RealFuels` | v15.16.1.0 |
| `FerramAerospaceResearchContinued` | 0.17.0.0 |
| `ROEngines` | v2.16.1.0 |
| `ROSolar` | v2.1.2.0 |
| `ProceduralParts` | v2.8.0.0 |
| `ReStock` and `ReStockPlus` | 1.5.1 |
| `RealAntennas` | v2.13.1.0 |
| `kOS` | 1.6.0.1 |
| `ModuleManager` | 4.3.0 |

If a mod is absent, find it by its identifier and install it.

## 6. Command line alternative

CKAN can do step 3 and step 4 from a terminal. Do step 1 and step 2 first.
Run this command in the folder that has `ckan.exe`:

```powershell
.\ckan.exe install RP-1-ExpressInstall kOS ReStockPlus ROEngines ROSolar ProceduralParts RealAntennas
```

CKAN asks the same selections as in step 3.

## 7. First start

1. Start KSP. The first start takes some minutes, because ModuleManager builds its cache.
2. Start a new sandbox game.
3. Copy the scripts and the craft files. Refer to [Installation and first flight](INSTALL.md) and [Craft files](CRAFT.md).
4. Load `Crux 0 AUS 2A` in the VAB.

If KSP shows a message about an absent part, compare the part name with the
table in step 5.

## Notes

- The launch site in the test flights was Cape Canaveral. Realism Overhaul sets it as the default site.
- Newer versions of the mods can change part names. If a craft does not load, tell the author the part name in the message.
