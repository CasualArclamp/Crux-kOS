"""Collate the black box files of the Falcon 9 booster into one propellant budget.

Use:  python tools/f9_budget.py "<KSP>/Ships/Script/logs"

One line for each flight that has a landing burn. All masses are in tonnes.
The propellant is the usable kerolox: the mass above the dry mass, less the
residual of the script (RESIDUAL_T) and less the nitrogen.
"""
import csv
import glob
import os
import sys

N2_T_PER_UNIT = 1.2506e-6  # from a tank refill in the black box


def flight(path):
    rows = list(csv.reader(open(path, encoding="utf-8", errors="replace")))
    head, rows = rows[0], rows[1:]
    col = {n: i for i, n in enumerate(head)}
    if "rcs_gas" not in col:
        return None
    data = [r for r in rows if not r[-1]]
    events = [r[-1] for r in rows if r[-1]]
    phase = {}
    for r in data:
        phase.setdefault(r[1], []).append(r)
    need = ("FLIP", "BOOSTBACK BURN", "COAST", "ENTRY BURN", "AERODYNAMIC DESCENT", "LANDING BURN")
    if any(p not in phase for p in need):
        return None

    def prop(r):
        return float(r[col["prop"]]) - float(r[col["rcs_gas"]]) * N2_T_PER_UNIT

    def num(r, name):
        return float(r[col[name]])

    sep = phase["FLIP"][0]
    bb = phase["BOOSTBACK BURN"]
    en = phase["ENTRY BURN"]
    ld = phase["LANDING BURN"]
    cut = [e for e in events if e.startswith("Cut-off at")]
    return {
        "file": os.path.basename(path),
        "sep_speed": num(sep, "spd"),
        "sep_mass": num(sep, "mass"),
        "at_sep": prop(sep),
        "boostback": prop(bb[0]) - prop(bb[-1]),
        "entry": prop(en[0]) - prop(phase["AERODYNAMIC DESCENT"][0]),
        "landing": prop(ld[0]) - prop(data[-1]),
        "left": prop(data[-1]),
        "land_alt": num(ld[0], "alt"),
        "land_mass": num(ld[0], "mass"),
        "max_q": max(num(r, "q_kpa") for r in data),
        "gas_left": num(data[-1], "rcs_gas"),
        "result": cut[-1] if cut else "no touchdown",
    }


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else "."
    flights = [f for f in (flight(p) for p in sorted(glob.glob(os.path.join(folder, "f9_booster_*.csv")), key=os.path.getmtime)) if f]
    print("| File | At separation | Boostback | Entry | Landing | Left | Landing burn from | Max q | Result |")
    print("|---|---|---|---|---|---|---|---|---|")
    for f in flights:
        print("| %s | %.1f | %.1f | %.1f | %.1f | %.1f | %.1f km, %.1f t | %.0f kPa | %s |" % (
            f["file"], f["at_sep"], f["boostback"], f["entry"], f["landing"], f["left"],
            f["land_alt"] / 1000, f["land_mass"], f["max_q"], f["result"]))
    if flights:
        last = flights[-1]
        end = last["land_mass"] - last["landing"]
        r_land = last["land_mass"] / end
        r_entry = (last["land_mass"] + last["entry"]) / last["land_mass"]
        r_bb = last["sep_mass"] / (last["sep_mass"] - last["boostback"])
        print()
        print("Mass ratios of the last flight: boostback %.3f, entry %.3f, landing %.3f, product %.2f" % (
            r_bb, r_entry, r_land, r_bb * r_entry * r_land))
        print("One tonne that lands costs %.1f t at the separation." % (r_bb * r_entry * r_land))


if __name__ == "__main__":
    main()
