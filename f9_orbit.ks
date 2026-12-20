// f9_orbit.ks - ascent program of the Falcon9-PEKKA second stage computer.
//
// It starts launch.ks with fixed answers. Stage 1 stops early and keeps
// propellant for its landing. Then stage 2 flies to a low parking orbit.
// The booster computer runs f9_land.ks at the same time.
//
// Use:  runpath("0:/f9_orbit.ks").
// Licence: GPL-3.0-or-later.

@lazyglobal off.

// ---------------- settings that you can change ----------------
local PARK_KM is 200.        // km: altitude of the parking orbit
local RESERVE_PCT is 20.     // %: stage 1 propellant that stays for the landing
local FAIRING_KM is 110.     // km: fairing release altitude
local G_MAX is 4.5.          // g: acceleration limit

runoncepath("0:/lib_display.ks").
runoncepath("0:/lib_splash.ks").
cruxSplash().
clearscreen.
print "=== Crux-OS: Falcon 9 with booster landing ===".
print "Vessel: " + ship:name.
print " ".
print "Parking orbit:      " + PARK_KM + " km".
print "Stage 1 reserve:    " + RESERVE_PCT + " % of the propellant".
print "Booster landing:    back at the launch site".
print " ".
print "Push Enter to start the countdown.".
print "Ctrl+C stops the script.".
until terminal:input:getchar() = terminal:input:enter { }

runpath("0:/launch.ks", lexicon(
  "stages", 2,
  "boosters", 0,
  "reserve", RESERVE_PCT,
  "type", 1,
  "park", PARK_KM,
  "inc", abs(ship:latitude),
  "fair", FAIRING_KM,
  "gmax", G_MAX)).

dispLog("Stage 2 program complete. The payload is not released.").
