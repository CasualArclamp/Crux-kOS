// launch.ks - generic ascent script for Realism Overhaul (kOS 1.3 or later).
//
// The script asks for the launcher data and for the orbit type:
// LEO, MEO, HEO, GTO, GEO or custom. It does these steps:
//   1. Lift-off, roll program, pitch program with a limit on the angle of attack.
//   2. Booster separation. Optional: low core thrust while the boosters burn.
//   3. Climb-rate limit, so that a strong lower stage does not climb above the target.
//   4. Staging with RCS ullage before each ignition. Optional: an early cut-off
//      of stage 1 that keeps propellant for a landing.
//   5. Closed-loop guidance on the last launcher stage to a circular parking orbit.
//   6. Optional: a transfer burn that lifts the apogee.
//   7. Optional: a circular burn at the apogee, with or without a plane change.
// The script does not release the payload.
//
// Use:  switch to 0.  run launch.
// Documents: docs/ in the repository.
// Licence: GPL-3.0-or-later.

@lazyglobal off.

// Optional: a lexicon with answers. Then the script asks no questions.
// Keys: stages, burnt, boosters, corethr, type, park, inc, finalap, circ,
//       waitorbits, akm, fair, gmax, reserve.
parameter preset is lexicon().

// ---------------- settings that you can change ----------------
local TURN_START_SPEED is 50.     // m/s: vertical flight below this speed
local TURN_END_ALT is 130000.     // m: the pitch program gets to 0 deg here
local TURN_SHAPE is 0.45.         // smaller = earlier turn
local TURN_SHAPE_RETURN is 0.65.  // the same, when stage 1 keeps propellant for a landing
local MAX_AOA is 4.               // deg: limit while the dynamic pressure is high
local HIGH_Q is 0.03.             // atm: above this value the limit is active
local PEG_MIN_ALT is 45000.       // m: no closed-loop guidance below this altitude
local ULLAGE_MAX_TIME is 12.      // s: longest RCS ullage push
local PEG_CYCLE is 2.0.           // s: time between guidance solutions
local CLIMB_LIM_ALT is 35000.      // m: the climb-rate limit works above this altitude
local CLIMB_LIM_TAU is 80.         // s: permitted climb rate = (target altitude - altitude) / this
local ROLL_ALT is 150.            // m above the pad: start of the roll program
local PEG_STEPS is 40.            // steps of the trajectory prediction

// ---------------- terminal input ----------------
local row is 0.
function say {
  parameter txt.
  print txt at (0, row).
  set row to row + 1.
}
function ask {
  parameter prompt, def, key.
  if preset:haskey(key) {
    say(prompt + ": " + preset[key]).
    return preset[key].
  }
  say(prompt + " [" + def + "]").
  local s is "".
  until false {
    print "> " + s + "_   " at (0, row).
    local c is terminal:input:getchar().
    if c = terminal:input:enter { break. }
    else if c = terminal:input:backspace {
      if s:length > 0 { set s to s:substring(0, s:length - 1). }
    }
    else { set s to s + c. }
  }
  local val is def.
  if s:length > 0 { set val to s:tonumber(def). }
  print "> " + val + "        " at (0, row).
  set row to row + 1.
  return val.
}
function wrapLng {
  // longitude in the range -180 to 180 deg
  parameter x.
  until x <= 180 { set x to x - 360. }
  until x > -180 { set x to x + 360. }
  return x.
}
function parseLng {
  // "150E", "34.5W", "150" or "-34.5" to degrees east. 999 = no target.
  parameter txt.
  local u is ("" + txt):trim:toupper.
  local sg is 1.
  if u:endswith("W") { set sg to -1. set u to u:substring(0, u:length - 1):trim. }
  else if u:endswith("E") { set u to u:substring(0, u:length - 1):trim. }
  if u:length = 0 { return 999. }
  local deg is u:tonumber(999).
  if abs(deg) > 360 { return 999. }
  return wrapLng(sg * deg).
}
function fmtLng {
  parameter x.
  if x < 0 { return round(-x, 1) + " W". }
  return round(x, 1) + " E".
}
function askLng {
  parameter prompt, key.
  if preset:haskey(key) {
    local pv is parseLng(preset[key]).
    if pv < 900 { say(prompt + ": " + fmtLng(pv)). }
    return pv.
  }
  say(prompt).
  local s is "".
  until false {
    print "> " + s + "_   " at (0, row).
    local c is terminal:input:getchar().
    if c = terminal:input:enter { break. }
    else if c = terminal:input:backspace {
      if s:length > 0 { set s to s:substring(0, s:length - 1). }
    }
    else { set s to s + c. }
  }
  local val is parseLng(s).
  if val < 900 { print "> " + fmtLng(val) + "        " at (0, row). }
  else { print "> no target        " at (0, row). }
  set row to row + 1.
  return val.
}
function clamp {
  parameter x, lo, hi.
  return max(lo, min(hi, x)).
}

// Release controls that an earlier script left active.
set ship:control:neutralize to true.
unlock steering.
unlock throttle.
steeringmanager:resettodefault().

// start screen, only for a start by hand or from the boot file
if preset:length = 0 {
  runoncepath("0:/lib_splash.ks").
  cruxSplash().
}
clearscreen.
say("=== Crux-OS: generic RO launch script ===").
say("Vessel: " + ship:name).
say("Push Enter to accept the value in [ ].").
say(" ").
local inFlight is ship:status <> "PRELAUNCH" and ship:status <> "LANDED".
local nStages is round(ask("Number of launcher stages (not the payload)", 2, "stages")).
local stagesBurnt is 0.
if inFlight {
  say("The vessel is in flight. The script continues the ascent.").
  set stagesBurnt to round(ask("Launcher stages that are empty now", 1, "burnt")).
}
local nBoosters is round(ask("Strap-on booster groups that separate during stage 1", 0, "boosters")).
// Liquid boosters: the core engine can run at low thrust until the boosters separate.
local corePct is 100.
local coreAfter is 50.
if nBoosters > 0 and (preset:length = 0 or preset:haskey("corethr")) {
  set corePct to clamp(ask("Core engine thrust while the boosters burn, % (100 = full)", 100, "corethr"), 1, 100).
}
// Reusable stage 1: the engines stop when this part of the propellant remains.
local reservePct is 0.
if preset:length = 0 or preset:haskey("reserve") {
  set reservePct to clamp(ask("Stage 1 propellant to keep for a landing, % (0 = none)", 0, "reserve"), 0, 60).
  // a steeper ascent: stage 1 has less horizontal speed to cancel on its way back
  if reservePct > 0 { set TURN_SHAPE to TURN_SHAPE_RETURN. }
}
// Orbit type. It sets the defaults of the next questions.
//   circMode: 0 = no burn at the apogee, 1 = circular, same inclination, 2 = circular at 0 deg
local orbType is 0.
if preset:length = 0 or preset:haskey("type") {
  say("Orbit type: 1 LEO  2 MEO  3 HEO  4 GTO  5 GEO  0 custom").
  set orbType to round(ask("Orbit type", 1, "type")).
}
local defInc is round(abs(ship:latitude), 1).
local defPark is 185.
local defAp is 0.
local circMode is 0.
local typeName is "CUSTOM".
if orbType = 1 { set typeName to "LEO". set defPark to 200. }
if orbType = 2 { set typeName to "MEO". set defAp to 20200. set defInc to max(defInc, 55). set circMode to 1. }
if orbType = 3 { set typeName to "HEO". set defPark to 250. set defAp to 40130. set defInc to max(defInc, 63.4). }
if orbType = 4 { set typeName to "GTO". set defAp to 35786. }
if orbType = 5 { set typeName to "GEO". set defAp to 35786. set circMode to 2. }
local parkAlt is 1000 * ask("Parking orbit altitude, km", defPark, "park").
local tgtInc is ask("Inclination of the launch, deg", defInc, "inc").
local finalAp is 0.
if orbType = 2 { set finalAp to 1000 * ask("Altitude of the circular orbit, km", defAp, "finalap"). }
else if orbType <> 1 { set finalAp to 1000 * ask("Final apogee, km (0 = stay in the parking orbit)", defAp, "finalap"). }
if orbType = 0 and finalAp > 0 { set circMode to round(ask("At the apogee: 0 no burn, 1 circular, 2 circular at 0 deg", 0, "circ")). }
// Position on the equator for an orbit of the GEO type. 999 = no target.
local GEO_MAX_WAIT is 16.         // parking orbits: the longest wait for the position
local geoLng is 999.
// crux_geo.ks makes the circular burn itself: it gives the longitude with circ mode 0
if finalAp > 0 and ((circMode = 2 and preset:length = 0) or preset:haskey("geolng")) {
  set geoLng to askLng("GEO longitude, for example 150E or 34.5W (Enter = none)", "geolng").
}
// Extra time in the parking orbit. It moves the final position along the equator.
local waitOrbits is 0.
if finalAp > 0 and geoLng > 900 and (preset:length = 0 or preset:haskey("waitorbits")) {
  set waitOrbits to max(0, ask("Parking orbits to wait before the transfer burn (0.5 steps)", 0, "waitorbits")).
  set waitOrbits to round(waitOrbits * 2) / 2.
  if orbType = 3 { set waitOrbits to round(waitOrbits). }
}
// Apogee motor on the payload. The launcher leaves this delta-v to the motor.
local akmDv is 0.
if circMode > 0 and (preset:length = 0 or preset:haskey("akm")) {
  set akmDv to max(0, ask("Apogee motor (SRB) on the payload: delta-v, m/s (0 = none)", 0, "akm")).
}
local fairAlt is 1000 * ask("Fairing release altitude, km (0 = do not release)", 95, "fair").
local gMax is ask("Maximum acceleration, g (throttle limit)", 4.5, "gmax").
say(" ").
if abs(tgtInc) < abs(ship:latitude) {
  set tgtInc to abs(ship:latitude).
  say("Inclination is less than the latitude. I use " + round(tgtInc, 2) + " deg.").
}
if preset:length = 0 {
  if inFlight { say("Push Enter to continue the ascent. Ctrl+C stops the script."). }
  else { say("Push Enter to start the countdown. Ctrl+C stops the script."). }
  until terminal:input:getchar() = terminal:input:enter { }
}

// ---------------- constants of the target ----------------
local mu is body:mu.
local rPark is body:radius + parkAlt.
local vPark is sqrt(mu / rPark).
local hPark is rPark * vPark.          // target angular momentum

// ---------------- helper functions ----------------
local engs is list().
function refreshEngines { list engines in engs. }

function thrustNow {
  local f is 0.
  for e in engs { set f to f + e:thrust. }
  return f.
}
function exhaustVelocity {
  local f is 0.
  local mdot is 0.
  for e in engs {
    if e:thrust > 0 and e:isp > 0 {
      set f to f + e:thrust.
      set mdot to mdot + e:thrust / (e:isp * constant:g0).
    }
  }
  if mdot > 0 { return f / mdot. }
  return 0.
}
function anyBurning {
  for e in engs { if e:ignition and not e:flameout { return true. } }
  return false.
}
function boosterFlameout {
  // true when an ignited engine is empty while other engines have thrust
  for e in engs { if e:ignition and e:flameout { return true. } }
  return false.
}
function nextEngines {
  // engines that are not ignited, with the highest stage number
  local best is -1.
  for e in engs { if not e:ignition and e:stage > best { set best to e:stage. } }
  local out is list().
  for e in engs { if not e:ignition and e:stage = best { out:add(e). } }
  return out.
}
function litAny {
  parameter es.
  for e in es { if e:ignition { return true. } }
  return false.
}
function fuelStable {
  parameter es.
  for e in es { if e:fuelstability < 0.98 { return false. } }
  return true.
}
function ullagePush {
  // RCS forward until the propellant is stable
  parameter es.
  rcs on.
  set ship:control:fore to 1.
  local t0 is time:seconds.
  wait 1.5.
  until fuelStable(es) or time:seconds - t0 > ULLAGE_MAX_TIME { wait 0.1. }
}
function setCoreLimit {
  // thrust limit of the core engines: the engines that separate last
  parameter pct.
  local lo is 9999.
  for e in engs { if e:ignition and not e:flameout { set lo to min(lo, e:decoupledin). } }
  for e in engs {
    if e:ignition and not e:flameout and e:decoupledin = lo {
      // RO: the limiter is a lever from the minimum thrust (0) to full thrust (100).
      // Real thrust fraction = m + (1 - m) * lever. Never use lever 0: it stops the engine.
      local m is e:minthrottle.
      if pct >= 100 or m >= 0.99 { set e:thrustlimit to 100. }
      else { set e:thrustlimit to clamp(100 * (pct / 100 - m) / (1 - m), 1, 100). }
    }
  }
}
local coreTanks is list().
function coreProp {
  // propellant fraction of the tanks that feed the core engines (1 = full)
  if coreTanks:length = 0 {
    local lo is 9999.
    for e in engs { if e:ignition { set lo to min(lo, e:decoupledin). } }
    for e in engs {
      if e:ignition and e:decoupledin = lo {
        local p is e.
        until p:wetmass - p:drymass > 1 or not p:hasparent { set p to p:parent. }
        if p:wetmass - p:drymass > 1 and not coreTanks:contains(p) { coreTanks:add(p). }
      }
    }
  }
  local cur is 0.
  local cap is 0.
  for p in coreTanks {
    set cur to cur + p:mass - p:drymass.
    set cap to cap + p:wetmass - p:drymass.
  }
  if cap < 0.001 { return 1. }
  return cur / cap.
}
function doStage {
  wait until stage:ready.
  stage.
  wait 0.6.
  refreshEngines().
}
function igniteNextStage {
  // separate, then ullage, then ignite. Stops when an engine burns.
  local tries is 0.
  doStage().
  if not anyBurning() {
    local target is nextEngines().
    until litAny(target) or tries >= 4 {
      ullagePush(target).
      doStage().
      set tries to tries + 1.
    }
  }
  local t0 is time:seconds.
  wait until thrustNow() > 0 or time:seconds - t0 > 5.
  set ship:control:fore to 0.
}
function releaseFairings {
  // An interstage is a fairing in the same stage as a decoupler. It stays.
  local sepStages is list().
  for dm in ship:modulesnamed("ModuleDecouple") { sepStages:add(dm:part:stage). }
  for dm in ship:modulesnamed("ModuleAnchoredDecoupler") { sepStages:add(dm:part:stage). }
  for m in ship:modulesnamed("ModuleProceduralFairing") {
    if not sepStages:contains(m:part:stage) and m:hasevent("deploy") { m:doevent("deploy"). }
  }
  for m in ship:modulesnamed("ProceduralFairingDecoupler") {
    if m:hasevent("jettison fairing") { m:doevent("jettison fairing"). }
  }
  // A fairing part with its own decoupler and no fairing module (PEKKA parts).
  // Part events work also when this vessel is not the active vessel.
  for p in ship:parts {
    if p:name:contains("fairing") and p:hasmodule("ModuleDecouple") {
      for mn in p:modules {
        if mn:contains("ModuleEngines") {
          local em is p:getmodule(mn).
          if em:hasevent("activate engine") { em:doevent("activate engine"). }
        }
      }
      local dm is p:getmodule("ModuleDecouple").
      if dm:hasevent("decouple") { dm:doevent("decouple"). }
    }
  }
}
function compassOf {
  // compass direction (deg) of a vector
  parameter vec.
  local east is vcrs(ship:up:vector, ship:north:vector).
  local a is arctan2(vdot(vec, east), vdot(vec, ship:north:vector)).
  if a < 0 { set a to a + 360. }
  return a.
}
function planeAzimuth {
  // Inertial azimuth that keeps the target inclination at this latitude.
  // There are two solutions: to the north-east and to the south-east.
  // The function gives the solution that is nearer to the parameter.
  parameter azNow.
  local x is clamp(cos(tgtInc) / max(0.01, cos(ship:latitude)), -1, 1).
  local a is arcsin(x).
  if abs(azNow - (180 - a)) < abs(azNow - a) { return 180 - a. }
  return a.
}
function limitAoA {
  // keep the steering vector near the surface velocity vector
  parameter want.
  local srf is ship:velocity:surface:normalized.
  if vang(want, srf) <= MAX_AOA { return want. }
  local side is (want - srf * vdot(want, srf)):normalized.
  return (srf * cos(MAX_AOA) + side * sin(MAX_AOA)):normalized.
}

// ---------------- launch azimuth (with the rotation of the planet) ----------------
local azInertial is planeAzimuth(0).
local vEq is 2 * constant:pi * body:radius / body:rotationperiod * cos(ship:latitude).
local launchAz is arctan2(vPark * sin(azInertial) - vEq, vPark * cos(azInertial)).
if launchAz < 0 { set launchAz to launchAz + 360. }

// ---------------- countdown and lift-off ----------------
runoncepath("0:/lib_display.ks").
runoncepath("0:/lib_point.ks").
runoncepath("0:/lib_blackbox.ks").
set config:ipu to 2000.
// black box: 0:/logs/launch_<vessel>_<time>.csv
boxStart("launch").
dispInit(ship:name).
dispTarget(vPark, parkAlt).
dispPhase("COUNTDOWN").
dispLog("Launch azimuth " + round(launchAz, 1) + " deg. Parking orbit " + round(parkAlt / 1000) + " km, " + round(tgtInc, 1) + " deg.").
sas off.
rcs off.
local thr is 1.
local steerVec is ship:up:vector.
lock throttle to thr.
// roll reference: the pad attitude until the tower is clear, then the roll program
local rollVec is ship:facing:topvector.
local rolled is false.
lock steering to lookdirup(steerVec, rollVec).
local alt0 is 0.
if not inFlight {
  from { local n is 3. } until n = 0 step { set n to n - 1. } do {
    dispLog("T-" + n).
    wait 1.
  }
  set alt0 to ship:altitude.
  doStage().
  dispLog("Ignition.").
  local clamps is ship:modulesnamed("LaunchClamp"):length + ship:modulesnamed("ModuleRestockLaunchClamp"):length.
  if clamps > 0 {
    local t0 is time:seconds.
    wait until thrustNow() > 1.03 * ship:mass * constant:g0 or time:seconds - t0 > 8.
    doStage().
    dispLog("Clamps released.").
  }
  local tIgn is time:seconds.
  wait until thrustNow() > 0 or time:seconds - tIgn > 10.
  dispLog("Lift-off.").
  dispPhase("STAGE 1 ASCENT").
} else {
  refreshEngines().
  dispLog("Ascent continues.").
}

// ---------------- PEG state ----------------
local pegOn is false.
local pegA is 0.
local pegB is 0.
local pegT is 0.
local pegTime is 0.       // time of the last solution
local pegFrozen is false.
local lastF is 0.
local lastVe is 0.

local pegOk is true.

function pegSim {
  // Predict the burn with the steering law sin(pitch) = a + b * t.
  // It stops at the angular momentum of the target orbit.
  // Result: list(time, radius, vertical speed, target reached).
  parameter r0, vr0, vt0, acc0, tau, a, b, tGuess.
  local dt is clamp(tGuess / PEG_STEPS, 1, 20).
  local tmax is 0.97 * tau.
  local t is 0.
  local rad is r0.
  local vr is vr0.
  local vt is vt0.
  until t >= tmax {
    local h0 is rad * vt.
    local s is clamp(a + b * t, -1, 1).
    local acc is acc0 / max(0.02, 1 - t / tau).
    local k1v is acc * s - mu / (rad * rad) + vt * vt / rad.
    local k1t is acc * sqrt(1 - s * s) - vr * vt / rad.
    local tm is t + dt / 2.
    local radM is rad + vr * dt / 2.
    local vrm is vr + k1v * dt / 2.
    local vtm is vt + k1t * dt / 2.
    set s to clamp(a + b * tm, -1, 1).
    set acc to acc0 / max(0.02, 1 - tm / tau).
    local k2v is acc * s - mu / (radM * radM) + vtm * vtm / radM.
    local k2t is acc * sqrt(1 - s * s) - vrm * vtm / radM.
    local r2 is rad + vrm * dt.
    local vr2 is vr + k2v * dt.
    local vt2 is vt + k2t * dt.
    local h1 is r2 * vt2.
    if h1 >= hPark {
      local x is (hPark - h0) / (h1 - h0).
      return list(t + x * dt, rad + (r2 - rad) * x, vr + (vr2 - vr) * x, true).
    }
    set rad to r2.
    set vr to vr2.
    set vt to vt2.
    set t to t + dt.
  }
  return list(t, rad, vr, false).
}

function pegSolve {
  // One Newton step: change pegA and pegB so that the predicted burn ends
  // at the target radius with zero vertical speed.
  parameter acc, ve.
  local rVec is -body:position.
  local rad is rVec:mag.
  local vr is ship:verticalspeed.
  local vt is vcrs(rVec, ship:velocity:orbit):mag / rad.
  local tau is ve / acc.
  local tg is max(pegT, 20).

  local base is pegSim(rad, vr, vt, acc, tau, pegA, pegB, tg).
  local errR is (base[1] - rPark) / 1000.
  local errV is base[2] / 10.
  local dA is 0.01.
  local dB is 0.01 / max(base[0], 50).
  local sa is pegSim(rad, vr, vt, acc, tau, pegA + dA, pegB, tg).
  local sb is pegSim(rad, vr, vt, acc, tau, pegA, pegB + dB, tg).
  local j11 is ((sa[1] - rPark) / 1000 - errR) / dA.
  local j21 is (sa[2] / 10 - errV) / dA.
  local j12 is ((sb[1] - rPark) / 1000 - errR) / dB.
  local j22 is (sb[2] / 10 - errV) / dB.
  local det is j11 * j22 - j12 * j21.
  if abs(det) > 0.000000001 {
    local stepA is -(j22 * errR - j12 * errV) / det.
    local stepB is -(j11 * errV - j21 * errR) / det.
    local lim is max(1, max(abs(stepA) / 0.15, abs(stepB) / (0.15 / max(base[0], 50)))).
    set pegA to clamp(pegA + stepA / lim, -1, 1).
    set pegB to pegB + stepB / lim.
  }
  set pegT to base[0].
  set pegOk to base[3].
  set pegTime to time:seconds.
  return abs(errR) + abs(errV).
}

// ---------------- ascent loop ----------------
local stagesDone is 0.
if inFlight {
  // a stage that is empty but still attached is counted by the loop
  refreshEngines().
  set stagesDone to stagesBurnt.
  if thrustNow() < 0.5 and stagesDone > 0 { set stagesDone to stagesDone - 1. }
}
local fairingsOff is fairAlt <= 0.
local boosterHandled is false.
local coreLimited is false.
local capLogged is false.
local earlyCut is false.
local zeroSince is -1.
local litSince is time:seconds.
if inFlight { set litSince to time:seconds - 3. }
local done is false.
local reached is false.
local lastPrint is 0.
refreshEngines().

until done {
  local f is thrustNow().
  if f < 0.5 { set f to 0. }
  local m is ship:mass.
  local altNow is ship:altitude.

  // --- roll program: 90 deg after the tower is clear ---
  // The top of the rocket then points away from the launch azimuth, thus the
  // pitch axis is square to the flight direction and the boosters are side by side.
  if not rolled and (inFlight or altNow > alt0 + ROLL_ALT) {
    set rolled to true.
    set steeringmanager:rollcontrolanglerange to 30.
    if not inFlight { dispLog("Tower clear. Roll program."). }
  }
  if rolled { set rollVec to ship:up:vector - heading(launchAz, 0):vector. }

  // --- throttle: acceleration limit (not in the last seconds of PEG) ---
  if ship:availablethrust > 1 and not pegFrozen {
    // RO: the throttle lever goes from the minimum thrust of the engine to 100%.
    // Lever 0.05 is thus the real minimum throttle, not 5% thrust.
    local minT is 1.
    for e in engs { if e:ignition and not e:flameout { set minT to min(minT, e:minthrottle). } }
    local want is gMax * constant:g0 * m / ship:availablethrust.
    if minT >= 0.99 { set thr to 1. }
    else { set thr to clamp((want - minT) / (1 - minT), 0.05, 1). }
  }

  // --- fairing ---
  if not fairingsOff and altNow > fairAlt {
    releaseFairings().
    set fairingsOff to true.
    dispLog("Fairing released at " + round(altNow / 1000) + " km.").
  }

  // --- staging ---
  if f > 0 {
    set zeroSince to -1.
    if corePct < 100 and nBoosters > 0 and stagesDone = 0 and not coreLimited and missiontime > coreAfter {
      setCoreLimit(corePct).
      set coreLimited to true.
      dispLog("Core engine throttle down to " + round(corePct) + " %.").
    }
    if reservePct > 0 and stagesDone = 0 and not earlyCut and not inFlight and coreProp() <= reservePct / 100 {
      set earlyCut to true.
      dispLog("Stage 1 cut-off: " + round(reservePct) + " % of the propellant stays for the landing.").
      for e in engs { if e:ignition and not e:flameout { e:shutdown(). } }
    }
    if nBoosters > 0 and stagesDone = 0 and boosterFlameout() and not boosterHandled {
      dispLog("Booster burn-out. Separation.").
      doStage().
      set nBoosters to nBoosters - 1.
      if nBoosters = 0 and coreLimited {
        setCoreLimit(100).
        set coreLimited to false.
        dispLog("Core engine to full thrust.").
      }
      set boosterHandled to not boosterFlameout().
    }
  } else {
    if zeroSince < 0 { set zeroSince to time:seconds. }
    if time:seconds - zeroSince > 0.4 and time:seconds - litSince > 2 {
      set stagesDone to stagesDone + 1.
      dispLog("Stage " + stagesDone + " burn-out at " + round(altNow / 1000) + " km, " + round(ship:velocity:orbit:mag) + " m/s.").
      if stagesDone >= nStages {
        set done to true.
      } else {
        set pegOn to false.
        igniteNextStage().
        set litSince to time:seconds.
        set zeroSince to -1.
        set boosterHandled to false.
        dispLog("Stage " + (stagesDone + 1) + " ignition.").
        dispPhase("STAGE " + (stagesDone + 1) + " ASCENT").
      }
    }
  }

  // --- guidance ---
  if not done {
    local lastStage is stagesDone = nStages - 1.
    if lastStage and f > 0 {
      set lastF to f.
      set lastVe to exhaustVelocity().
    }
    if lastStage and not pegOn and f > 0 and altNow > PEG_MIN_ALT and time:seconds - litSince > 3 and lastVe > 0 {
      // start the closed loop: iterate until the time-to-go is stable
      set config:ipu to 2000.
      set pegA to 0.4.
      set pegB to 0.
      set pegT to (lastVe / (f / m)) * (1 - constant:e ^ (-max(vPark - ship:velocity:orbit:mag, 100) / lastVe)).
      local i is 0.
      local miss is 1000.
      until i >= 15 or miss < 0.2 {
        set miss to pegSolve(f / m, lastVe).
        set i to i + 1.
      }
      if not pegOk { dispLog("WARNING: the stage cannot get to the target orbit."). }
      set pegOn to true.
      rcs on.
      dispLog("Closed-loop guidance on. Time to go " + round(pegT) + " s.").
      dispPhase("STAGE " + (stagesDone + 1) + " CLOSED-LOOP GUIDANCE").
    }

    if pegOn and f > 0 {
      local acc is f / m.
      local dt is time:seconds - pegTime.
      if not pegFrozen and dt >= PEG_CYCLE {
        set pegA to pegA + pegB * dt.
        set pegT to pegT - dt.
        if pegT < 8 {
          set pegFrozen to true.
          set pegTime to time:seconds.
        } else {
          pegSolve(acc, lastVe).
        }
        set dt to 0.
      }
      local h is vcrs(-body:position, ship:velocity:orbit):mag.
      local pitch is arcsin(clamp(pegA + pegB * dt, -0.98, 0.98)).
      // yaw: turn the orbital velocity to the azimuth of the target plane
      local azV is compassOf(ship:velocity:orbit).
      if azV > 180 { set azV to azV - 360. }
      local azT is planeAzimuth(azV).
      local az is azT + clamp(2 * (azT - azV), -8, 8).
      set steerVec to heading(az, pitch):vector.

      // cut-off: the angular momentum of the target orbit
      if h >= hPark {
        set thr to 0.
        set reached to true.
        set done to true.
      }
    } else {
      // open loop: pitch program on altitude
      local pitch is 90.
      if ship:velocity:surface:mag > TURN_START_SPEED {
        local x is clamp((altNow - alt0) / TURN_END_ALT, 0, 1).
        set pitch to 90 * (1 - x ^ TURN_SHAPE).
      }
      // climb-rate limit: a strong lower stage must not climb above the target orbit.
      // The permitted climb rate goes to zero at the target altitude. The pitch is
      // the angle that brings the real climb rate to the permitted one.
      if altNow > CLIMB_LIM_ALT and f > 1 {
        local rNow is body:radius + altNow.
        local vH is vxcl(ship:up:vector, ship:velocity:orbit):mag.
        local gEff is mu / rNow ^ 2 - vH ^ 2 / rNow.
        local vrMax is max(0, (parkAlt - altNow) / CLIMB_LIM_TAU).
        if ship:verticalspeed > vrMax - 50 {
          local aV is (vrMax - ship:verticalspeed) / 15.
          local lim is arcsin(clamp((aV + gEff) / (f / m), -0.6, 1)).
          if lim < pitch {
            set pitch to lim.
            if not capLogged {
              set capLogged to true.
              dispLog("Climb-rate limit active at " + round(altNow / 1000) + " km.").
            }
          }
        }
      }
      // the lower stage has almost orbital speed: stop it, the next stage does the rest
      if stagesDone < nStages - 1 and not earlyCut and vcrs(-body:position, ship:velocity:orbit):mag > 0.985 * hPark {
        set earlyCut to true.
        dispLog("Stage " + (stagesDone + 1) + " early cut-off: almost orbital speed.").
        for e in engs { if e:ignition and not e:flameout { e:shutdown(). } }
      }
      local want is heading(launchAz, pitch):vector.
      if ship:q > HIGH_Q and ship:velocity:surface:mag > 100 { set want to limitAoA(want). }
      set steerVec to want.
    }
  }

  if pegOn { dispSet("A", "TIME TO GO " + round(max(0, pegT - (time:seconds - pegTime))) + " s"). }
  dispSet("B", "TARGET " + round(parkAlt / 1000) + " km").
  dispDraw().
  wait 0.
}

set thr to 0.
set ship:control:fore to 0.
set ship:control:pilotmainthrottle to 0.
wait 1.
if reached {
  dispLog("Engine cut-off. Orbit " + round(ship:periapsis / 1000, 1) + " x " + round(ship:apoapsis / 1000, 1) + " km, " + round(ship:orbit:inclination, 2) + " deg.").
} else {
  dispLog("The launcher stages are empty before the target orbit.").
  dispLog("Orbit " + round(ship:periapsis / 1000, 1) + " x " + round(ship:apoapsis / 1000, 1) + " km.").
}

// ---------------- apogee-raise burn at the equator ----------------
function latAt {
  parameter t.
  return body:geopositionof(positionat(ship, t)):lat.
}
function nextEquatorCrossing {
  parameter tStart.
  local t is tStart.
  local la is latAt(t).
  local tEnd is tStart + ship:orbit:period.
  until t > tEnd {
    local lb is latAt(t + 20).
    if la * lb <= 0 {
      local lo is t.
      local hi is t + 20.
      from { local i is 0. } until i >= 12 step { set i to i + 1. } do {
        local mid is (lo + hi) / 2.
        if latAt(mid) * la <= 0 { set hi to mid. } else { set lo to mid. }
      }
      return (lo + hi) / 2.
    }
    set t to t + 20.
    set la to lb.
  }
  return -1.
}

function nextSouthPoint {
  // time of the lowest latitude: the apogee is then above the north
  parameter tStart.
  local best is tStart.
  local bestLat is 999.
  local t is tStart.
  until t > tStart + ship:orbit:period {
    local la is latAt(t).
    if la < bestLat { set bestLat to la. set best to t. }
    set t to t + 10.
  }
  return best.
}
function nextBurnPoint {
  parameter tStart.
  if orbType = 3 { return nextSouthPoint(tStart). }
  return nextEquatorCrossing(tStart).
}
function circTarget {
  // velocity of the circular orbit at this position
  parameter pos, velRef.
  local dirV is vxcl(pos, velRef):normalized.
  if circMode = 2 {
    set dirV to vcrs(body:angularvel:normalized, pos:normalized):normalized.
    if vdot(dirV, velRef) < 0 { set dirV to -dirV. }
  }
  return sqrt(mu / pos:mag) * dirV.
}
function circError {
  return circTarget(-body:position, ship:velocity:orbit) - ship:velocity:orbit.
}

local raised is false.
if reached and finalAp > ship:apoapsis + 1000 and lastF > 0 {
  local where is "the equator".
  if orbType = 3 { set where to "the most southern point". }
  dispLog(typeName + ": apogee-raise burn to " + round(finalAp / 1000) + " km at " + where + ".").
  dispPhase("COAST TO THE BURN POINT").
  dispSet("A", "").
  dispSet("B", "TARGET APO " + round(finalAp / 1000) + " km").
  dispTarget(0, finalAp).
  // slow response and a fixed roll reference: the stage is light and has no engine thrust
  set steeringmanager:maxstoppingtime to 2.
  set steeringmanager:pitchts to 8.
  set steeringmanager:yawts to 8.
  set steeringmanager:rollts to 12.
  set steeringmanager:torqueepsilonmin to 0.002.
  set steeringmanager:torqueepsilonmax to 0.01.
  set steeringmanager:rollcontrolanglerange to 2.
  local coastTop is ship:facing:topvector.
  // own RCS controller in the coast: the kOS steering overshoots
  pointInit().
  rcs on.
  local tn is nextBurnPoint(time:seconds + 30).
  if geoLng < 900 and tn > 0 {
    // Each equator crossing gives one position on the equator. The crossings
    // repeat each orbit, and the position moves west by the turn of the Earth.
    local per is ship:orbit:period.
    local bestErr is 999.
    local bestLng is 0.
    local bestT is tn.
    for tc in list(tn, nextBurnPoint(tn + 120)) {
      if tc > 0 {
        local pb is positionat(ship, tc) - body:position.
        local aT is (pb:mag + body:radius + finalAp) / 2.
        local tHalf is constant:pi * sqrt(aT ^ 3 / mu).
        local apPos is body:position - pb:normalized * (body:radius + finalAp).
        local lng0 is body:geopositionof(apPos):lng - 360 * (tc + tHalf - time:seconds) / body:rotationperiod.
        from { local k is 0. } until k > GEO_MAX_WAIT step { set k to k + 1. } do {
          local lk is wrapLng(lng0 - 360 * k * per / body:rotationperiod).
          local ek is abs(wrapLng(lk - geoLng)).
          if tc + k * per - time:seconds > 700 and ek < bestErr {
            set bestErr to ek.
            set bestLng to lk.
            set bestT to tc + k * per.
          }
        }
      }
    }
    set tn to bestT.
    dispLog("GEO " + fmtLng(bestLng) + ", wanted " + fmtLng(geoLng) + ".").
    dispLog("Wait " + round((tn - time:seconds) / per, 1) + " orbits for this position.").
  }
  if waitOrbits > 0 and tn > 0 {
    set tn to nextBurnPoint(tn + waitOrbits * ship:orbit:period - 200).
    local west is 360 * waitOrbits * ship:orbit:period / body:rotationperiod.
    dispLog("Wait " + waitOrbits + " orbits: final position " + round(west) + " deg more to the west.").
  }
  local tb is 0.
  local dv is 0.
  local tries is 0.
  until tries >= 2 or tn < 0 {
    local rn is (positionat(ship, tn) - body:position):mag.
    local vn is velocityat(ship, tn):orbit:mag.
    local aNew is (rn + body:radius + finalAp) / 2.
    set dv to sqrt(mu * (2 / rn - 1 / aNew)) - vn.
    set tb to ship:mass * lastVe / lastF * (1 - constant:e ^ (-dv / lastVe)).
    if tn - tb / 2 - time:seconds > 150 { break. }
    // too near: use the crossing after this one
    set tn to nextBurnPoint(tn + 120).
    set tries to tries + 1.
  }
  if tn < 0 {
    dispLog("No burn point found. No burn.").
  } else {
    local tStart is tn - tb / 2.
    dispLog("Burn " + round(dv) + " m/s, " + round(tb) + " s, in " + round((tStart - time:seconds) / 60, 1) + " min.").
    // point along the burn direction first, then warp
    pointCoastStart().
    local coastVec is velocityat(ship, tn):orbit.
    until time:seconds >= tStart - ULLAGE_MAX_TIME {
      pointStep(coastVec, coastTop).
      pointWarp(coastVec, tStart - ULLAGE_MAX_TIME).
      dispDraw().
      wait 0.
    }
    pointStop().
    lock steering to lookdirup(ship:velocity:orbit, coastTop).
    dispPhase("APOGEE-RAISE BURN").
    refreshEngines().
    local burnEngs is list().
    for e in engs { if e:ignition { burnEngs:add(e). } }
    set ship:control:fore to 1.
    wait until time:seconds >= tStart - 0.5 and (fuelStable(burnEngs) or time:seconds >= tStart + 5).
    set thr to 1.
    local t0 is time:seconds.
    wait until thrustNow() > 0 or time:seconds - t0 > 5.
    set ship:control:fore to 0.
    if thrustNow() <= 0 {
      dispLog("No ignition. Burn stopped.").
    } else {
      until ship:apoapsis >= finalAp or thrustNow() <= 0 { dispDraw(). wait 0. }
      if ship:apoapsis < finalAp { dispLog("The stage is empty before the target apogee."). }
      else { set raised to true. }
    }
    set thr to 0.
    wait 1.
    dispLog("Orbit " + round(ship:periapsis / 1000, 1) + " x " + round(ship:apoapsis / 1000, 1) + " km, " + round(ship:orbit:inclination, 2) + " deg.").
  }
}

// ---------------- circular burn at the apogee (MEO and GEO) ----------------
if circMode > 0 and finalAp > 0 and not raised {
  dispLog("The apogee is not at the target. No circular burn.").
}
if circMode > 0 and raised {
  local tAp is time:seconds + eta:apoapsis.
  local posAp is positionat(ship, tAp) - body:position.
  local velAp is velocityat(ship, tAp):orbit.
  local dvVec is circTarget(posAp, velAp) - velAp.
  local part is dvVec:mag - akmDv.
  if akmDv > 0 {
    dispLog("Circular orbit needs " + round(dvVec:mag) + " m/s. Apogee motor " + round(akmDv) + " m/s.").
    if part < 5 {
      dispLog("The apogee motor does the full burn. No launcher burn.").
      if part < -20 { dispLog("The motor has " + round(-part) + " m/s too much. Point it off the vector."). }
    }
  }
  if part >= 5 {
  local tb is ship:mass * lastVe / lastF * (1 - constant:e ^ (-part / lastVe)).
  local tStart is tAp - tb / 2.
  dispLog(typeName + ": launcher burn at the apogee " + round(part) + " m/s, " + round(tb) + " s.").
  dispPhase("COAST TO THE APOGEE").
  dispSet("A", "").
  // slow response: the stage is light now
  set steeringmanager:maxstoppingtime to 2.
  set steeringmanager:pitchts to 8.
  set steeringmanager:yawts to 8.
  set steeringmanager:rollts to 12.
  set steeringmanager:torqueepsilonmin to 0.002.
  set steeringmanager:torqueepsilonmax to 0.01.
  local circTop is ship:facing:topvector.
  local circVec is dvVec.
  pointCoastStart().
  rcs on.
  local tPlan is 0.
  until time:seconds >= tStart - ULLAGE_MAX_TIME {
    if time:seconds - tPlan > 1 {
      set tPlan to time:seconds.
      set posAp to positionat(ship, tAp) - body:position.
      set velAp to velocityat(ship, tAp):orbit.
      set circVec to circTarget(posAp, velAp) - velAp.
      dispSet("A", "BURN IN " + round(tStart - time:seconds) + " s").
    }
    pointStep(circVec, circTop).
    pointWarp(circVec, tStart - ULLAGE_MAX_TIME).
    dispDraw().
    wait 0.
  }
  pointStop().
  lock steering to lookdirup(circVec, circTop).
  dispPhase("CIRCULAR BURN").
  refreshEngines().
  local burnEngs is list().
  for e in engs { if e:ignition { burnEngs:add(e). } }
  set ship:control:fore to 1.
  wait until time:seconds >= tStart - 0.5 and (fuelStable(burnEngs) or time:seconds >= tStart + 5).
  set thr to 1.
  local t0 is time:seconds.
  wait until thrustNow() > 0 or time:seconds - t0 > 5.
  set ship:control:fore to 0.
  if thrustNow() <= 0 {
    dispLog("No ignition. Burn stopped.").
  } else {
    local dir0 is circVec:normalized.
    local burning is true.
    until not burning {
      local err is circError().
      if err:mag > 20 { set circVec to err. }
      if err:mag < max(0.5, akmDv) or vdot(err, dir0) <= 0 or thrustNow() <= 0 { set burning to false. }
      dispSet("A", "VELOCITY ERROR " + round(err:mag) + " m/s").
      dispDraw().
      wait 0.
    }
    set thr to 0.
    if circError():mag > akmDv + 5 { dispLog("The stage is empty before the target."). }
    // No RCS trim by the stage. The user trims with the satellite.
    if akmDv = 0 { dispLog("Velocity error " + round(circError():mag, 1) + " m/s. Trim it with the satellite."). }
  }
  set thr to 0.
  dispSet("A", "").
  dispLog("Orbit " + round(ship:periapsis / 1000) + " x " + round(ship:apoapsis / 1000) + " km, " + round(ship:orbit:inclination, 2) + " deg.").
  if akmDv > 0 { dispLog("Remainder for the apogee motor: " + round(circError():mag) + " m/s."). }
  steeringmanager:resettodefault().
  }
}

set ship:control:neutralize to true.
set ship:control:pilotmainthrottle to 0.
unlock steering.
unlock throttle.
rcs off.
dispPhase("LAUNCH SCRIPT COMPLETE").
if preset:length = 0 { dispLog("Script complete. The payload is not released."). }
set dispT to 0.
dispDraw().
