// f9_land.ks - return to the launch site and landing of a first stage.
// Made for the Falcon9-PEKKA craft in Realism Overhaul (kOS 1.3 or later).
//
// The script runs on the kOS processor of the first stage. It does these steps:
//   1. It waits for the stage separation.
//   2. Flip, then a boostback burn with three engines.
//   3. Coast with the grid fins out, engines first.
//   4. Entry burn with three engines.
//   5. Aerodynamic descent with steering to the landing point.
//   6. Landing burn with the centre engine, landing legs, touchdown.
//
// Use:  runpath("0:/f9_land.ks", 1).   1 = the booster becomes the active vessel
// Documents: docs/F9-LANDING.md in the repository.
// Licence: GPL-3.0-or-later.

@lazyglobal off.

parameter takeFocus is 1.

// ---------------- settings that you can change ----------------
local LAND_NORTH is 400.          // m: landing point, north of the pad
local LAND_EAST is 0.             // m: landing point, east of the pad
local LAND_VESSEL is "LZ-1".      // a landed vessel with this name is the landing point
local FOCUS_DELAY is 20.          // s after the separation: the booster becomes the active vessel
local FLIP_WAIT is 3.             // s after the separation: start of the flip
local FLIP_RATE is 8.             // deg/s: turn rate of the flip and of the coast
local FLIP_TAU is 6.              // s: approach time constant (larger = softer stop)
local BB_IGNITE_ANGLE is 30.      // deg: boostback ignition inside this pointing error
local BB_SKIP_DIST is 10000.      // m: no boostback if the impact error is smaller
local BB_OVERSHOOT is 3000.       // m: the vacuum impact point is this far behind the landing point
local BB_FINE_DIST is 15000.      // m: one engine at minimum thrust inside this error
local BB_DONE is 400.             // m: boostback cut-off inside this error
local BB_MIN_PROP is 20.          // t: boostback cut-off at this propellant mass
local ENTRY_ALT is 55000.         // m: start of the entry burn
local ENTRY_END_SPEED is 600.     // m/s: end of the entry burn
local ENTRY_MAX_TIME is 25.       // s: longest entry burn
local ENTRY_MIN_PROP is 10.       // t: entry burn cut-off at this propellant mass
local ENTRY_OVERSHOOT is 1000.    // m: same as BB_OVERSHOOT, for the entry burn
local ENTRY_TILT is 6.            // deg: largest steering angle in the entry burn
local AERO_AOA is 10.             // deg: largest angle of attack in the descent
local AERO_GAIN_DIST is 1500.     // m: error that gives the largest angle of attack
local LAND_PLAN is 0.8.           // planned thrust fraction of the landing burn
local LAND_LEAD is 2.0.           // s: ignition lead for the engine start
local LAND_TILT is 6.             // deg: largest steering angle in the landing burn
local LEG_ALT is 400.             // m above the ground: landing legs out
local TOUCHDOWN_SPEED is 1.5.     // m/s: descent rate in the last metres
local ENGINE_VAC_KN is 922.7.     // kN: vacuum thrust of one engine
local ULLAGE_TIME is 4.           // s: longest RCS ullage push

runoncepath("0:/lib_display.ks").
runoncepath("0:/lib_point.ks").

// ---------------- state ----------------
local padFile is "1:/f9pad.json".
local thr is 0.
local steerVec is ship:facing:vector.
local engs is list().
local ctrEng is 0.
local sideEngs is list().
local burnEngs is list().
local tgt is ship:geoposition.
local tgtAlt is 0.
local tSep is 0.
local focusDone is takeFocus = 0.
local vacOk is false.
local bnd is 0.
local go is true.

// ---------------- helper functions ----------------
function clampN {
  parameter x, lo, hi.
  return max(lo, min(hi, x)).
}
function horiz {
  parameter vec.
  return vxcl(ship:up:vector, vec).
}
function unit {
  // unit vector, or zero for a very short vector
  parameter vec.
  if vec:mag < 0.001 { return V(0, 0, 0). }
  return vec:normalized.
}
function retro {
  // engines first: the top of the stage points against the surface velocity
  local vs is ship:velocity:surface.
  if vs:mag < 1 { return ship:up:vector. }
  return -vs:normalized.
}
function propT {
  return ship:mass - ship:drymass.
}
function stackAttached {
  return ship:modulesnamed("kOSProcessor"):length > 1.
}
function engThrust {
  local f is 0.
  for e in engs { set f to f + e:thrust. }
  return f.
}
function lever {
  // RO: the throttle lever goes from the minimum thrust (0) to full thrust (1).
  // Lever 0 stops the engine, thus the lowest value is 0.02.
  parameter frac.
  local m0 is ctrEng:minthrottle.
  if m0 >= 0.99 { return 1. }
  return clampN((frac - m0) / (1 - m0), 0.02, 1).
}
function oneEngine {
  // thrust of one engine at this altitude, kN
  local k is 0.93.
  local pNow is body:atm:altitudepressure(ship:altitude).
  local i0 is ctrEng:ispat(0).
  if i0 > 1 { set k to clampN(ctrEng:ispat(pNow) / i0, 0.5, 1). }
  return ENGINE_VAC_KN * k.
}
function thrustAvail {
  // full thrust of the engines that burn, or of one engine before the ignition
  local f is ship:availablethrust.
  if f > 1 { return f. }
  return oneEngine().
}
function tgtVec {
  // vector from the stage to the landing point
  return tgt:altitudeposition(tgtAlt).
}
function pickTarget {
  local padLat is ship:latitude.
  local padLng is ship:longitude.
  if exists(padFile) {
    local pj is readjson(padFile).
    set padLat to pj["lat"].
    set padLng to pj["lng"].
  }
  local k is 180 / (constant:pi * body:radius).
  set tgt to latlng(padLat + LAND_NORTH * k, padLng + LAND_EAST * k / max(0.01, cos(padLat))).
  local tl is list().
  list targets in tl.
  for x in tl {
    if x:name = LAND_VESSEL and x:status = "LANDED" { set tgt to x:geoposition. }
  }
  set tgtAlt to max(0, tgt:terrainheight).
}
function pickEngines {
  // centre engine: the engine nearest to the long axis. Side engines: two opposite ones.
  list engines in engs.
  if engs:length = 0 { return. }
  local axis is ship:facing:vector.
  local best is 1000000.
  for e in engs {
    local offAxis is vxcl(axis, e:position - core:part:position):mag.
    if offAxis < best {
      set best to offAxis.
      set ctrEng to e.
    }
  }
  local outer is list().
  for e in engs { if e:uid <> ctrEng:uid { outer:add(e). } }
  if outer:length >= 2 {
    local e1 is outer[0].
    local e2 is outer[1].
    local dmax is 0.
    for e in outer {
      local dd is (e:position - e1:position):mag.
      if dd > dmax {
        set dmax to dd.
        set e2 to e.
      }
    }
    sideEngs:add(e1).
    sideEngs:add(e2).
  }
  burnEngs:add(ctrEng).
  for e in sideEngs { burnEngs:add(e). }
}
function shutAll {
  set thr to 0.
  for e in engs { if e:ignition { e:shutdown(). } }
}
function ignite {
  // RCS ullage, then ignition of the engines in the list
  parameter es, frac.
  rcs on.
  set ship:control:fore to 1.
  local t0 is time:seconds.
  wait 0.8.
  local stable is false.
  until stable or time:seconds - t0 > ULLAGE_TIME {
    set stable to true.
    for e in es { if e:fuelstability < 0.98 { set stable to false. } }
    wait 0.1.
  }
  if not stable { dispLog("WARNING: the propellant is not stable at the ignition."). }
  set thr to lever(frac).
  for e in es { if not e:ignition { e:activate(). } }
  set t0 to time:seconds.
  wait until engThrust() > 1 or time:seconds - t0 > 4.
  set ship:control:fore to 0.
}
function doPartEvent {
  // do a right-click event on all parts with this text in the name
  parameter frag, evName.
  local n is 0.
  for p in ship:parts {
    if p:name:contains(frag) {
      for mn in p:modules {
        local pm is p:getmodule(mn).
        if pm:hasevent(evName) {
          pm:doevent(evName).
          set n to n + 1.
        }
      }
    }
  }
  return n.
}
function focusCheck {
  // make the booster the active vessel, one time
  if focusDone { return. }
  if ag10 {
    set focusDone to true.
    dispLog("Action group 10 is on: no vessel change.").
    return.
  }
  if time:seconds - tSep > FOCUS_DELAY {
    set focusDone to true.
    if not (kuniverse:activevessel = ship) {
      kuniverse:forcesetactivevessel(ship).
      dispLog("The booster is now the active vessel.").
    }
  }
}
function vacImpactVec {
  // Vector from the stage to the point where the path with no atmosphere
  // crosses the altitude of the landing point. It includes the planet rotation.
  local rT is body:radius + tgtAlt.
  local t0 is time:seconds.
  local tLo is t0.
  if ship:verticalspeed > 0 and ship:orbit:eccentricity < 1 { set tLo to t0 + eta:apoapsis. }
  local tHi is tLo + 20.
  local n is 0.
  until (positionat(ship, tHi) - body:position):mag < rT or n >= 60 {
    set tLo to tHi.
    set tHi to tHi + 20.
    set n to n + 1.
  }
  if n >= 60 {
    set vacOk to false.
    return V(0, 0, 0).
  }
  from { local i is 0. } until i >= 10 step { set i to i + 1. } do {
    local mid is (tLo + tHi) / 2.
    if (positionat(ship, mid) - body:position):mag < rT { set tHi to mid. } else { set tLo to mid. }
  }
  local tI is (tLo + tHi) / 2.
  local gp is body:geopositionof(positionat(ship, tI)).
  local lngI is gp:lng - 360 * (tI - t0) / body:rotationperiod.
  until lngI > -180 { set lngI to lngI + 360. }
  set vacOk to true.
  return latlng(gp:lat, lngI):altitudeposition(tgtAlt).
}
function vacErr {
  // Horizontal vector from the vacuum impact point to the aim point.
  // The aim point is behind the landing point, because drag makes the path shorter.
  parameter over.
  local tv is tgtVec().
  local imp is vacImpactVec().
  if not vacOk { return horiz(tv). }
  return horiz(tv + unit(horiz(tv)) * over - imp).
}
function aeroErr {
  // Horizontal vector from the predicted landing point to the landing point.
  // Prediction with no thrust: the speed stays, gravity turns the path down.
  local vs is ship:velocity:surface.
  local vd is max(1, -ship:verticalspeed).
  local tFall is max(0, ship:altitude - tgtAlt) / vd.
  local tau is max(50, vs:mag) / 9.81.
  local reach is tau * (1 - constant:e ^ (-tFall / tau)).
  return horiz(tgtVec()) - horiz(vs) * reach.
}
function showErr {
  parameter ev.
  dispSet("A", "TARGET " + round(horiz(tgtVec()):mag / 1000, 1) + " km").
  dispSet("B", "ERROR " + round(ev:mag / 1000, 2) + " km").
  dispDraw().
}

// ---------------- start ----------------
local onGround is ship:status = "PRELAUNCH" or ship:status = "LANDED" or ship:status = "SPLASHED".
if onGround and not stackAttached() {
  print "The booster is on the ground. The landing script does not start.".
  set go to false.
}
if go and onGround {
  writejson(lexicon("lat", ship:latitude, "lng", ship:longitude), padFile).
}
if go and stackAttached() {
  clearscreen.
  print "=== Booster landing computer ===".
  print "I wait for the stage separation.".
  print "Landing point: " + LAND_NORTH + " m north, " + LAND_EAST + " m east of the pad.".
  print "A landed vessel with the name " + LAND_VESSEL + " replaces that point.".
  print "Action group 10 on: the booster does not become".
  print "the active vessel.".
  until not stackAttached() { wait 0.3. }
}
if go {
  set tSep to time:seconds.
  wait 0.5.
  core:part:controlfrom().
  set config:ipu to 2000.
  pickTarget().
  pickEngines().
  if engs:length = 0 {
    print "The stage has no engines. The landing script stops.".
    set go to false.
  }
}

if go {
  set dispPlotVmax to 2500.
  set dispPlotAmax to 150000.
  dispInit("F9 BOOSTER").
  dispPhase("FLIP").
  dispLog("Separation. Landing point at " + round(horiz(tgtVec()):mag / 1000) + " km.").
  if vdot(ship:facing:vector, ctrEng:position - core:part:position) > 0 {
    dispLog("WARNING: the control point looks at the engines.").
  }
  sas off.
  rcs on.
  lock throttle to thr.
  // With no thrust, the own RCS controller turns the stage: the kOS steering overshoots.
  // With thrust, the kOS steering and the engine gimbal do it.
  set PT_RATE to FLIP_RATE.
  set PT_TAU to FLIP_TAU.
  pointInit().
  for e in engs { if e:ignition { e:shutdown(). } }
  until time:seconds - tSep > FLIP_WAIT {
    pointStep(steerVec, ship:facing:topvector).
    focusCheck().
    wait 0.
  }
  pointInit().

  // ---------------- boostback burn ----------------
  local ev is vacErr(BB_OVERSHOOT).
  if ev:mag > BB_SKIP_DIST and ship:altitude > ENTRY_ALT and propT() > BB_MIN_PROP {
    set steerVec to unit(ev).
    local tF is time:seconds.
    until vang(ship:facing:vector, steerVec) < BB_IGNITE_ANGLE or time:seconds - tF > 60 {
      set ev to vacErr(BB_OVERSHOOT).
      if ev:mag > 1 { set steerVec to unit(ev). }
      pointStep(steerVec, ship:facing:topvector).
      dispSet("A", "ERROR " + round(ev:mag / 1000) + " km").
      dispSet("B", "POINT " + round(vang(ship:facing:vector, steerVec)) + " deg").
      dispDraw().
      focusCheck().
      wait 0.
    }
    pointStop().
    lock steering to lookdirup(steerVec, ship:facing:topvector).
    dispPhase("BOOSTBACK BURN").
    ignite(burnEngs, 1).
    local tIgn is time:seconds.
    dispLog("Boostback ignition. Impact error " + round(ev:mag / 1000) + " km.").
    local err0 is ev.
    local minErr is ev:mag.
    local fine is false.
    until false {
      set ev to vacErr(BB_OVERSHOOT).
      local em is ev:mag.
      if em < minErr { set minErr to em. }
      if em > 3000 { set steerVec to unit(ev). }
      if not fine and em < BB_FINE_DIST {
        set fine to true.
        for e in sideEngs { e:shutdown(). }
        set thr to lever(0).
        dispLog("Boostback: one engine at minimum thrust.").
      }
      if em < BB_DONE or vdot(ev, err0) < 0 or (fine and em > minErr + 200) { break. }
      if propT() < BB_MIN_PROP {
        dispLog("Boostback stops: propellant limit.").
        break.
      }
      if time:seconds - tIgn > 6 and engThrust() < 1 {
        dispLog("Boostback stops: no thrust.").
        break.
      }
      focusCheck().
      showErr(ev).
      wait 0.
    }
    shutAll().
    wait 0.5.
    dispLog("Boostback cut-off. Impact error " + round(vacErr(BB_OVERSHOOT):mag / 1000, 1) + " km.").
  } else {
    dispLog("No boostback burn. Impact error " + round(ev:mag / 1000, 1) + " km.").
  }

  // ---------------- coast ----------------
  if doPartEvent("gridfin", "deploy fin") = 0 { brakes on. }
  dispLog("Grid fins out.").
  dispPhase("COAST").
  pointInit().
  until ship:altitude < ENTRY_ALT and ship:verticalspeed < 0 {
    set steerVec to retro().
    pointStep(steerVec, ship:facing:topvector).
    focusCheck().
    showErr(vacErr(ENTRY_OVERSHOOT)).
    wait 0.
  }

  // ---------------- entry burn ----------------
  if ship:altitude > ENTRY_ALT - 15000 and propT() > ENTRY_MIN_PROP and ship:velocity:surface:mag > ENTRY_END_SPEED {
    dispPhase("ENTRY BURN").
    set steerVec to retro().
    pointStop().
    lock steering to lookdirup(steerVec, ship:facing:topvector).
    ignite(burnEngs, 1).
    local tE is time:seconds.
    dispLog("Entry burn at " + round(ship:altitude / 1000) + " km, " + round(ship:velocity:surface:mag) + " m/s.").
    until ship:velocity:surface:mag < ENTRY_END_SPEED or time:seconds - tE > ENTRY_MAX_TIME or propT() < ENTRY_MIN_PROP {
      // with thrust: tilt the top to the side where the impact point must go
      local ev2 is vacErr(ENTRY_OVERSHOOT).
      local k2 is clampN(ev2:mag / 2000, 0, 1) * tan(ENTRY_TILT).
      set steerVec to (retro() + unit(ev2) * k2):normalized.
      if time:seconds - tE > 6 and engThrust() < 1 { break. }
      focusCheck().
      showErr(ev2).
      wait 0.
    }
    shutAll().
    dispLog("Entry burn complete at " + round(ship:altitude / 1000) + " km, " + round(ship:velocity:surface:mag) + " m/s.").
  } else {
    dispLog("No entry burn.").
  }

  // ---------------- aerodynamic descent ----------------
  dispPhase("AERODYNAMIC DESCENT").
  pointInit().
  set bnd to ship:bounds.
  until false {
    // no thrust: the air pushes the stage away from the side where the top points
    local ev3 is aeroErr().
    local k3 is clampN(ev3:mag / AERO_GAIN_DIST, 0, 1) * tan(AERO_AOA).
    set steerVec to (retro() - unit(ev3) * k3):normalized.
    pointStep(steerVec, ship:facing:topvector).
    local vd is -ship:verticalspeed.
    local spd is ship:velocity:surface:mag.
    local aRef is LAND_PLAN * thrustAvail() / ship:mass - 9.81.
    if ship:altitude - tgtAlt < 20000 and aRef > 0.5 and vd > 5 {
      if bnd:bottomaltradar < vd * spd / (2 * aRef) + vd * LAND_LEAD { break. }
    }
    if ship:status = "LANDED" or ship:status = "SPLASHED" { break. }
    focusCheck().
    showErr(ev3).
    wait 0.
  }

  // ---------------- landing burn ----------------
  dispPhase("LANDING BURN").
  dispLog("Landing burn at " + round(bnd:bottomaltradar) + " m, " + round(ship:velocity:surface:mag) + " m/s, " + round(aeroErr():mag) + " m error.").
  pointStop().
  lock steering to lookdirup(steerVec, ship:facing:topvector).
  set thr to lever(LAND_PLAN).
  ctrEng:activate().
  local tL is time:seconds.
  local legsOut is false.
  local tLegs is 0.
  local spare is false.
  local tdSpeed is 0.
  until false {
    local hNow is max(0.1, bnd:bottomaltradar).
    local vs is ship:velocity:surface.
    local vd is -ship:verticalspeed.
    local spd is vs:mag.
    local cosT is max(0.5, vdot(ship:facing:vector, ship:up:vector)).

    // throttle: constant deceleration to zero speed at the ground
    local aNeed is vd * abs(vd) / (2 * max(0.5, hNow - 1)).
    if hNow < 4 { set aNeed to vd - TOUCHDOWN_SPEED. }
    set thr to lever(ship:mass * (aNeed + 9.81) / (thrustAvail() * cosT)).

    // the centre engine did not start: use the two side engines
    if not spare and time:seconds - tL > 3 and engThrust() < 1 {
      set spare to true.
      for e in sideEngs { e:activate(). }
      dispLog("WARNING: no thrust. Side engines on.").
    }

    // steering
    if spd > 60 and hNow > 150 {
      // straight-line prediction: tilt the thrust to move the landing point
      local ev4 is horiz(tgtVec()) - horiz(vs) * (hNow / max(1, vd)).
      local k4 is clampN(ev4:mag / 300, 0, 1) * tan(LAND_TILT).
      set steerVec to (retro() + unit(ev4) * k4):normalized.
    } else {
      // last part: stop the horizontal speed, small move to the landing point
      local pe is horiz(tgtVec()).
      if pe:mag > 30 { set pe to pe:normalized * 30. }
      if hNow < 8 { set pe to V(0, 0, 0). }
      local cmd is pe * 0.02 - horiz(vs) * 0.25.
      if cmd:mag > 1.4 { set cmd to cmd:normalized * 1.4. }
      set steerVec to (ship:up:vector * 9.81 + cmd):normalized.
    }

    // landing legs
    if not legsOut and hNow < LEG_ALT {
      set legsOut to true.
      set tLegs to time:seconds.
      if doPartEvent("landingleg", "deploy gear") = 0 { gear on. }
      dispLog("Landing legs out.").
    }
    if legsOut and tLegs > 0 and time:seconds - tLegs > 4.5 {
      set bnd to ship:bounds.
      set tLegs to 0.
    }

    // touchdown
    set tdSpeed to vd.
    if ship:status = "LANDED" or ship:status = "SPLASHED" or hNow < 0.4 { break. }
    if time:seconds - tL > 5 and vd < -0.5 and hNow < 6 { break. }
    showErr(horiz(tgtVec())).
    wait 0.
  }
  shutAll().
  set ship:control:pilotmainthrottle to 0.
  set steerVec to ship:up:vector.
  dispPhase("TOUCHDOWN").
  dispLog("Engine cut-off at " + round(tdSpeed, 1) + " m/s. Distance to the landing point " + round(horiz(tgtVec()):mag) + " m.").
  wait 5.
  unlock steering.
  unlock throttle.
  set ship:control:neutralize to true.
  rcs off.
  steeringmanager:resettodefault().
  dispPhase("LANDING SCRIPT COMPLETE").
  dispLog("Status: " + ship:status + ". Propellant " + round(propT(), 1) + " t.").
  set dispT to 0.
  dispDraw().
}
