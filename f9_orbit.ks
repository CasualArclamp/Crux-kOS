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
local RESERVE_PCT is 14.     // %: stage 1 propellant that stays for the landing (17 % left 7 to 9 t on flights 15 to 20)
local FAIRING_KM is 110.     // km: fairing release altitude
local G_MAX is 4.5.          // g: acceleration limit
local ZONE_DEFAULT is 1.     // landing zone with no answer: 1 PAD, 2 LZ-1, 3 LZ-2, 4 LZ-40
local ZONE_WAIT is 20.       // s: time for the answer

runoncepath("0:/lib_display.ks").
runoncepath("0:/lib_splash.ks").
cruxSplash().
clearscreen.
print "=== Crux-OS: Falcon 9 with booster landing ===".
print "Vessel: " + ship:name.
print " ".
print "Parking orbit:      " + PARK_KM + " km".
print "Stage 1 reserve:    " + RESERVE_PCT + " % of the propellant".
print " ".
// Landing zone of the booster. The answer goes to the booster computer in a
// file on the archive. With no answer in ZONE_WAIT seconds, the default is used.
local zoneNames is list("PAD", "LZ-1", "LZ-2", "LZ-40").
local zoneText is list("100 m west of the launch pad", "Landing Zone 1 model, 13 km south-east", "Landing Zone 2 model, 13 km south-east", "real LZ-40 position, if it is on land").
print "Landing zone of the booster:".
from { local zi is 0. } until zi > 3 step { set zi to zi + 1. } do {
  print "  " + (zi + 1) + "  " + zoneNames[zi]:padright(6) + zoneText[zi].
}
local zonePick is max(0, min(3, ZONE_DEFAULT - 1)).
local zoneT0 is time:seconds.
local zoneDone is false.
print "Push 1 to 4. Enter or no answer: " + zoneNames[zonePick] + ".".
terminal:input:clear().
until zoneDone or time:seconds - zoneT0 > ZONE_WAIT {
  if terminal:input:haschar {
    local zc is terminal:input:getchar().
    if zc = terminal:input:enter {
      set zoneDone to true.
    } else if zc = "1" or zc = "2" or zc = "3" or zc = "4" {
      set zonePick to zc:tonumber(1) - 1.
      set zoneDone to true.
    }
  }
  wait 0.1.
}
local zoneName is zoneNames[zonePick].
if homeconnection:isconnected {
  writejson(lexicon("zone", zoneName, "ut", time:seconds), "0:/f9_zone.json").
} else {
  print "No link to the archive: the booster uses the zone in f9_land.ks.".
}
print "Booster landing:    " + zoneName + ", " + zoneText[zonePick].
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
