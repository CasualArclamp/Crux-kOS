// crux_geo.ks - full mission program for the Crux launcher with a GEO satellite.
//
// It runs on the kOS processor of the Mimosa upper stage. It does these steps:
//   1. Ascent to a 185 km parking orbit and the burn to GTO (launch.ks).
//   2. Coast to the apogee.
//   3. Burn to a circular orbit at 0 deg inclination with the Mimosa engine.
//   4. Deploy the satellite antennas and release the satellite.
//   5. Move the empty stage to a higher orbit.
//
// Use:  runpath("0:/crux_geo.ks", 0).   The parameter is the number of booster groups.

@lazyglobal off.
parameter boosterGroups is 0.

local GEO_ALT is 35786.           // km
local ULLAGE_TIME is 12.          // s of RCS ullage before the ignition
local DISPOSAL_DV is 8.           // m/s: RCS burn of the empty stage

runoncepath("0:/lib_splash.ks").
cruxSplash().
clearscreen.
print "=== Crux-OS: GEO mission ===".
print "Vessel: " + ship:name.
if ship:status = "PRELAUNCH" or ship:status = "LANDED" {
  // The stage waits in the parking orbit for the equator crossing that gives
  // the position nearest to this longitude. The steps are about 7 to 14 deg.
  print "GEO longitude, for example 150E or 34.5W".
  print "Type it (Enter only = first opportunity), then Enter starts the countdown.".
  local txt is "".
  until false {
    print "> " + txt + "_   " at (0, 4).
    local ch is terminal:input:getchar().
    if ch = terminal:input:enter { break. }
    else if ch = terminal:input:backspace {
      if txt:length > 0 { set txt to txt:substring(0, txt:length - 1). }
    }
    else { set txt to txt + ch. }
  }
  local answers is lexicon("stages", 2, "boosters", boosterGroups, "park", 185,
    "inc", round(abs(ship:latitude), 1), "finalap", GEO_ALT, "fair", 95, "gmax", 4.5).
  // with boosters: the core runs at its minimum thrust until the boosters separate
  if boosterGroups > 0 { answers:add("corethr", 58). }
  answers:add("waitorbits", 0).
  if txt:trim:length > 0 { answers:add("geolng", txt). }
  runpath("0:/launch.ks", answers).
}

// ---------------- helper functions ----------------
function clampN {
  parameter x, lo, hi.
  return max(lo, min(hi, x)).
}
function targetVel {
  // velocity of a circular equatorial orbit at this position
  parameter pos, velRef.
  local axis is body:angularvel:normalized.
  local eastV is vcrs(axis, pos:normalized):normalized.
  if vdot(eastV, velRef) < 0 { set eastV to -eastV. }
  return sqrt(body:mu / pos:mag) * eastV.
}
function errorNow {
  return targetVel(-body:position, ship:velocity:orbit) - ship:velocity:orbit.
}
function mainEngines {
  local out is list().
  local all is list().
  list engines in all.
  for e in all { if e:ignition and not e:flameout { out:add(e). } }
  return out.
}
function stableFuel {
  parameter es.
  for e in es { if e:fuelstability < 0.98 { return false. } }
  return true.
}
function thrustOf {
  parameter es.
  local f is 0.
  for e in es { set f to f + e:thrust. }
  return f.
}

set ship:control:neutralize to true.
set config:ipu to 2000.
runoncepath("0:/lib_display.ks").
runoncepath("0:/lib_point.ks").
runoncepath("0:/lib_blackbox.ks").
// black box: launch.ks started it on the pad; start it here after a restart in orbit
boxStart("crux_geo").
if not dispOn { dispInit(ship:name). }
dispTarget(0, GEO_ALT * 1000).
dispSet("A", "").
dispSet("B", "TARGET GEO " + GEO_ALT + " km").
dispPhase("COAST TO THE APOGEE").
local thr is 0.
lock throttle to thr.
sas off.

local released is false.
if ship:apoapsis < 20000000 {
  dispLog("The apogee is too low for the GEO burn. Program stopped.").
} else {
  // ---------------- burn plan ----------------
  local es is mainEngines().
  local fMax is 0.
  local mdot is 0.
  for e in es {
    set fMax to fMax + e:possiblethrust.
    if e:visp > 0 { set mdot to mdot + e:possiblethrust / (e:visp * constant:g0). }
  }
  local tAp is time:seconds + eta:apoapsis.
  local posAp is positionat(ship, tAp) - body:position.
  local dvVec is targetVel(posAp, velocityat(ship, tAp):orbit) - velocityat(ship, tAp):orbit.
  local tb is 0.
  if fMax > 0 and mdot > 0 {
    local ve is fMax / mdot.
    set tb to ship:mass * ve / fMax * (1 - constant:e ^ (-dvVec:mag / ve)).
  }
  dispLog("GEO burn: " + round(dvVec:mag) + " m/s, " + round(tb) + " s.").
  local tStart is tAp - tb / 2.

  // ---------------- warp and point ----------------
  local topRef is ship:facing:topvector.
  // slow response: the stage is light now and the RCS is strong
  set steeringmanager:maxstoppingtime to 2.
  set steeringmanager:pitchts to 8.
  set steeringmanager:yawts to 8.
  set steeringmanager:rollts to 12.
  set steeringmanager:torqueepsilonmin to 0.002.
  set steeringmanager:torqueepsilonmax to 0.01.
  set steeringmanager:rollcontrolanglerange to 2.
  local steerVec is dvVec.
  pointCoastStart().
  rcs on.
  local tPlan is 0.
  dispLog("Pointing.").
  until time:seconds >= tStart - ULLAGE_TIME {
    if time:seconds - tPlan > 1 {
      set tPlan to time:seconds.
      set posAp to positionat(ship, tAp) - body:position.
      set dvVec to targetVel(posAp, velocityat(ship, tAp):orbit) - velocityat(ship, tAp):orbit.
      set steerVec to dvVec.
      dispSet("A", "BURN IN " + round(tStart - time:seconds) + " s").
    }
    pointStep(steerVec, topRef).
    pointWarp(steerVec, tStart - ULLAGE_TIME).
    dispDraw().
    wait 0.
  }
  pointStop().
  lock steering to lookdirup(steerVec, topRef).

  // ---------------- main burn ----------------
  if fMax > 0 {
    set ship:control:fore to 1.
    wait until time:seconds >= tStart and (stableFuel(es) or time:seconds >= tStart + 5).
    set thr to 1.
    local t0 is time:seconds.
    wait until thrustOf(es) > 0 or time:seconds - t0 > 5.
    set ship:control:fore to 0.
    if thrustOf(es) <= 0 {
      dispLog("No ignition.").
    } else {
      dispLog("Ignition.").
      dispPhase("GEO BURN").
      local dir0 is steerVec:normalized.
      local zeroSince is -1.
      local burning is true.
      until not burning {
        local err is errorNow().
        if err:mag > 20 { set steerVec to err. }
        if err:mag < 0.5 or vdot(err, dir0) <= 0 { set burning to false. }
        if thrustOf(es) <= 0 {
          if zeroSince < 0 { set zeroSince to time:seconds. }
          if time:seconds - zeroSince > 0.5 { set burning to false. }
        } else { set zeroSince to -1. }
        dispSet("A", "VELOCITY ERROR " + round(err:mag) + " m/s").
        dispDraw().
        wait 0.
      }
      set thr to 0.
      dispLog("Burn complete after " + round(time:seconds - t0, 1) + " s.").
    }
  }
  set thr to 0.

  // No RCS trim by the stage. The user trims with the satellite after the release.
  dispLog("Velocity error " + round(errorNow():mag, 1) + " m/s. Trim it with the satellite.").
  dispLog("Orbit " + round(ship:periapsis / 1000) + " x " + round(ship:apoapsis / 1000) + " km, " + round(ship:orbit:inclination, 2) + " deg.").
  dispLog("Period " + round(ship:orbit:period) + " s. Earth rotation " + round(body:rotationperiod) + " s.").

  // ---------------- satellite release ----------------
  dispPhase("SATELLITE RELEASE").
  dispSet("A", "").
  wait 5.
  for m in ship:modulesnamed("ModuleDeployableAntenna") {
    if m:hasevent("extend antenna") { m:doevent("extend antenna"). }
  }
  rcs off.
  unlock steering.
  wait 5.
  set released to false.
  for m in ship:modulesnamed("ModuleDecouple") {
    if m:hasevent("decouple") {
      m:doevent("decouple").
      set released to true.
    }
  }
  if released { dispLog("Satellite released."). } else { dispLog("No decoupler. Release the satellite by hand."). }

  // ---------------- stage disposal ----------------
  if released {
    dispPhase("STAGE DISPOSAL").
    wait 60.
    dispLog("Stage disposal: " + DISPOSAL_DV + " m/s prograde with RCS.").
    set steerVec to ship:velocity:orbit.
    pointInit().
    rcs on.
    local t0 is time:seconds.
    until time:seconds - t0 > 60 { pointStep(ship:velocity:orbit, topRef). dispDraw(). wait 0. }
    local v0 is ship:velocity:orbit:mag.
    set t0 to time:seconds.
    set ship:control:fore to 1.
    until ship:velocity:orbit:mag - v0 >= DISPOSAL_DV or time:seconds - t0 > 600 { pointStep(ship:velocity:orbit, topRef). dispDraw(). wait 0. }
    pointStop().
    set ship:control:fore to 0.
    dispLog("Stage orbit " + round(ship:periapsis / 1000) + " x " + round(ship:apoapsis / 1000) + " km.").
  }
}

set ship:control:neutralize to true.
set ship:control:pilotmainthrottle to 0.
steeringmanager:resettodefault().
unlock steering.
unlock throttle.
rcs off.
dispPhase("MISSION COMPLETE").
dispLog("Mission program complete.").
// The satellite is free: the stage has no more work. Turn its computer off.
if released {
  dispLog("Stage power off.").
  set dispT to 0.
  dispDraw().
  sas off.
  wait 2.
  core:deactivate().
}
set dispT to 0.
dispDraw().
