// apogee.ks - apogee stage script for Realism Overhaul (kOS 1.3 or later).
//
// Use it on a satellite in a transfer orbit, after the launcher released it.
// It does these steps:
//   1. Warp to the apogee.
//   2. Point the apogee engine for a circular orbit at the target inclination.
//   3. Optional: spin the satellite with RCS.
//   4. Fire all engines that are not ignited. A solid motor burns fully.
//      A liquid engine stops when the velocity is correct.
//   5. Trim the remaining velocity error with RCS.
//
// Use:  switch to 0.  run apogee.

@lazyglobal off.

// ---------------- settings that you can change ----------------
local ALIGN_TIME is 300.          // s before the burn: start to point
local SPIN_TIME is 100.           // s before the burn: start to spin
local ULLAGE_TIME is 10.          // s of RCS ullage for a liquid engine
local TRIM_DONE is 0.3.           // m/s: stop the trim below this error
local TRIM_MAX_TIME is 3600.      // s

// ---------------- terminal input ----------------
local row is 0.
function say {
  parameter txt.
  print txt at (0, row).
  set row to row + 1.
}
function ask {
  parameter prompt, def.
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

// Release controls that an earlier script left active.
set ship:control:neutralize to true.
unlock steering.
unlock throttle.
steeringmanager:resettodefault().

clearscreen.
say("=== Apogee stage script ===").
say("Vessel: " + ship:name + "   Mass: " + round(ship:mass, 3) + " t").
say("Orbit: " + round(ship:periapsis / 1000) + " x " + round(ship:apoapsis / 1000) + " km, " + round(ship:orbit:inclination, 2) + " deg").
say("Push Enter to accept the value in [ ].").
say(" ").
local tgtInc is ask("Target inclination, deg", 0).
local spinRpm is ask("Spin rate for the burn, rpm (0 = no spin)", 0).
local trimMax is ask("Maximum RCS trim, m/s (0 = no trim)", 150).
say(" ").

// ---------------- helper functions ----------------
local engs is list().
list engines in engs.
local burnEngs is list().
for e in engs { if not e:ignition { burnEngs:add(e). } }

function thrustNow {
  local f is 0.
  for e in burnEngs { set f to f + e:thrust. }
  return f.
}
function fuelStable {
  for e in burnEngs { if e:fuelstability < 0.98 { return false. } }
  return true.
}
function targetVel {
  // velocity of a circular orbit at this position, at the target inclination
  parameter pos, vel.
  local rhat is pos:normalized.
  local axis is body:angularvel:normalized.
  local eastV is vcrs(axis, rhat):normalized.
  if vdot(eastV, vel) < 0 { set eastV to -eastV. }
  local northV is vcrs(rhat, eastV):normalized.
  if vdot(northV, vel) < 0 { set northV to -northV. }
  return sqrt(body:mu / pos:mag) * (eastV * cos(tgtInc) + northV * sin(tgtInc)).
}
function errorNow {
  // velocity to add at this moment
  return targetVel(-body:position, ship:velocity:orbit) - ship:velocity:orbit.
}
function spinRate {
  return vdot(ship:angularvel, ship:facing:vector).
}

// ---------------- engine data ----------------
local fTotal is 0.
local mdot is 0.
local mProp is 0.
local canStop is true.
for e in burnEngs {
  local fe is e:possiblethrust.
  set fTotal to fTotal + fe.
  if e:visp > 0 { set mdot to mdot + fe / (e:visp * constant:g0). }
  if not e:allowshutdown { set canStop to false. }
  for res in e:resources { set mProp to mProp + res:amount * res:density. }
}
local hasEngine is burnEngs:length > 0 and fTotal > 0 and mdot > 0.
local ve is 0.
if hasEngine { set ve to fTotal / mdot. }

// ---------------- burn plan ----------------
local tAp is time:seconds + eta:apoapsis.
local posAp is positionat(ship, tAp) - body:position.
local velAp is velocityat(ship, tAp):orbit.
local dvVec is targetVel(posAp, velAp) - velAp.
local dvNeed is dvVec:mag.
local tb is 0.
if hasEngine {
  if canStop {
    set tb to ship:mass * ve / fTotal * (1 - constant:e ^ (-dvNeed / ve)).
    say("Liquid engine: " + round(dvNeed) + " m/s, " + round(tb) + " s.").
  } else {
    set tb to mProp / mdot.
    local dvFull is ve * ln(ship:mass / max(0.001, ship:mass - mProp)).
    say("Solid motor: it gives " + round(dvFull) + " m/s in " + round(tb, 1) + " s.").
    say("The orbit needs " + round(dvNeed) + " m/s. RCS trim: " + round(dvNeed - dvFull) + " m/s.").
    if dvFull > dvNeed + 30 { say("WARNING: the motor gives too much. The orbit will be too high."). }
  }
} else {
  say("No engine to fire. RCS trim only: " + round(dvNeed) + " m/s.").
}
if abs(ship:apoapsis - 35786000) > 100000 and body:name = "Earth" {
  say("NOTE: the apogee is not at the GEO altitude (35786 km).").
}
say(" ").
say("Push Enter to start. Ctrl+C stops the script.").
until terminal:input:getchar() = terminal:input:enter { }
clearscreen.

local tStart is tAp - tb / 2.
if tStart - time:seconds < 30 {
  // too near: use the next apogee
  set tAp to tAp + ship:orbit:period.
  set tStart to tAp - tb / 2.
  print "The apogee is too near. I use the next one.".
}

// ---------------- warp and point ----------------
runoncepath("0:/lib_point.ks").
runoncepath("0:/lib_blackbox.ks").
// black box: 0:/logs/apogee_<vessel>_<time>.csv
boxStart("apogee").
boxEvent("PHASE WARP TO THE APOGEE").
local thr is 0.
lock throttle to thr.
sas off.
if tStart - ALIGN_TIME - time:seconds > 60 {
  print "Warp to " + round(ALIGN_TIME) + " s before the burn.".
  kuniverse:timewarp:warpto(tStart - ALIGN_TIME).
  wait until time:seconds >= tStart - ALIGN_TIME.
  wait until kuniverse:timewarp:issettled.
}
// Gentle steering for a small satellite with RCS only: slow response,
// a fixed roll reference and a dead band. This prevents rapid RCS pulses.
local topRef is ship:facing:topvector.
set steeringmanager:pitchts to 8.
set steeringmanager:yawts to 8.
set steeringmanager:rollts to 12.
set steeringmanager:maxstoppingtime to 3.
set steeringmanager:torqueepsilonmin to 0.002.
set steeringmanager:torqueepsilonmax to 0.01.
set steeringmanager:rollcontrolanglerange to 2.
rcs on.
local steerVec is dvVec.
// own RCS controller while the satellite coasts: the kOS steering overshoots
pointInit().
print "Pointing.".
boxEvent("PHASE POINTING").
local spinStart is tStart.
if spinRpm > 0 { set spinStart to tStart - SPIN_TIME. }
local tPlan is 0.
until time:seconds >= spinStart - ULLAGE_TIME {
  // the plan is updated until the burn, because the frame can turn
  if time:seconds - tPlan > 1 {
    set tPlan to time:seconds.
    set posAp to positionat(ship, tAp) - body:position.
    set velAp to velocityat(ship, tAp):orbit.
    set dvVec to targetVel(posAp, velAp) - velAp.
    set steerVec to dvVec.
  }
  pointStep(steerVec, topRef).
  boxStep().
  wait 0.
}
pointStop().
// the kOS steering holds the direction for the burn
lock steering to lookdirup(steerVec, topRef).
print "Pointing error " + round(vang(ship:facing:vector, steerVec), 1) + " deg.".

// ---------------- spin ----------------
local spinSign is 0.
if spinRpm > 0 {
  wait until time:seconds >= spinStart.
  print "Spin-up.".
  boxEvent("PHASE SPIN-UP").
  local wTarget is spinRpm * 2 * constant:pi / 60.
  unlock steering.
  set ship:control:roll to 1.
  wait until abs(spinRate()) >= wTarget or time:seconds >= tStart - 2.
  set ship:control:roll to 0.
  if spinRate() > 0 { set spinSign to 1. } else { set spinSign to -1. }
  print "Spin " + round(abs(spinRate()) * 60 / (2 * constant:pi), 1) + " rpm.".
}

// ---------------- main burn ----------------
if hasEngine {
  if canStop and spinRpm = 0 {
    wait until time:seconds >= tStart - ULLAGE_TIME.
    set ship:control:fore to 1.
    wait until time:seconds >= tStart and (fuelStable() or time:seconds >= tStart + 5).
  } else {
    wait until time:seconds >= tStart.
  }
  set thr to 1.
  for e in burnEngs { if not e:ignition { e:activate(). } }
  local t0 is time:seconds.
  wait until thrustNow() > 0 or time:seconds - t0 > 5.
  set ship:control:fore to 0.
  if thrustNow() <= 0 {
    print "No ignition.".
  } else {
    print "Ignition.".
    boxEvent("PHASE APOGEE BURN").
    local dir0 is steerVec:normalized.
    local zeroSince is -1.
    local burning is true.
    until not burning {
      if canStop {
        local err is errorNow().
        if spinRpm = 0 { set steerVec to err. }
        if err:mag < 0.5 or vdot(err, dir0) <= 0 { set burning to false. }
      }
      if thrustNow() <= 0 {
        if zeroSince < 0 { set zeroSince to time:seconds. }
        if time:seconds - zeroSince > 0.5 { set burning to false. }
      } else {
        set zeroSince to -1.
      }
      boxStep().
      wait 0.
    }
    set thr to 0.
    print "Burn complete after " + round(time:seconds - t0, 1) + " s.".
    boxEvent("Burn complete after " + round(time:seconds - t0, 1) + " s").
  }
}
set thr to 0.

// ---------------- stop the spin ----------------
if spinSign <> 0 {
  print "Spin-down.".
  local t0 is time:seconds.
  set ship:control:roll to -1.
  wait until spinRate() * spinSign <= 0.02 or time:seconds - t0 > 300.
  set ship:control:roll to 0.
}

// ---------------- RCS trim ----------------
local err0 is errorNow():mag.
print "Velocity error " + round(err0, 1) + " m/s.".
boxEvent("Velocity error " + round(err0, 1) + " m/s").
if trimMax > 0 and err0 > TRIM_DONE {
  print "RCS trim.".
  boxEvent("PHASE RCS TRIM").
  set steerVec to errorNow().
  // own RCS controller for the turn to the error direction
  pointInit().
  local t0 is time:seconds.
  local checkTime is time:seconds.
  local checkErr is err0.
  local trimming is true.
  until not trimming {
    local err is errorNow().
    set steerVec to err.
    pointStep(err, topRef).
    if vang(ship:facing:vector, err) < 3 {
      set ship:control:fore to 1.
    } else {
      set ship:control:fore to 0.
      set checkTime to time:seconds.
      set checkErr to err:mag.
    }
    if err:mag < TRIM_DONE { set trimming to false. }
    if err0 - err:mag >= trimMax {
      print "Trim limit.".
      set trimming to false.
    }
    if time:seconds - t0 > TRIM_MAX_TIME {
      print "Trim time limit.".
      set trimming to false.
    }
    if time:seconds - checkTime > 60 {
      if checkErr - err:mag < 0.2 {
        print "No RCS thrust. Trim stopped.".
        set trimming to false.
      }
      set checkTime to time:seconds.
      set checkErr to err:mag.
    }
    boxStep().
    wait 0.
  }
  pointStop().
  set ship:control:fore to 0.
}

// ---------------- report ----------------
set ship:control:neutralize to true.
set ship:control:pilotmainthrottle to 0.
steeringmanager:resettodefault().
unlock steering.
unlock throttle.
rcs off.
wait 1.
print " ".
print "Orbit " + round(ship:periapsis / 1000, 1) + " x " + round(ship:apoapsis / 1000, 1) + " km.".
print "Inclination " + round(ship:orbit:inclination, 3) + " deg.".
print "Period " + round(ship:orbit:period, 1) + " s. Body rotation " + round(body:rotationperiod, 1) + " s.".
print "Remaining velocity error " + round(errorNow():mag, 2) + " m/s.".
boxEvent("PHASE COMPLETE").
boxEvent("Orbit " + round(ship:periapsis / 1000, 1) + " x " + round(ship:apoapsis / 1000, 1) + " km; inclination " + round(ship:orbit:inclination, 3) + " deg; error " + round(errorNow():mag, 2) + " m/s").
print "Script complete.".
