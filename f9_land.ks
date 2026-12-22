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
// Steering: MechJeb Smart A.S.S. when the booster is the active vessel and the addon
// kOS.MechJeb2.Addon is installed. If not, the kOS steering in a burn and the RCS
// controller of lib_point.ks in a coast.
//
// Use:  runpath("0:/f9_land.ks", 1).   1 = the booster becomes the active vessel
// Documents: docs/F9-LANDING.md in the repository.
// Licence: GPL-3.0-or-later.

@lazyglobal off.

parameter takeFocus is 1.

// ---------------- settings that you can change ----------------
local LAND_ZONE is "PAD".         // landing zone: "PAD", "LZ-1", "LZ-2", "LZ-40" or "CUSTOM"
                                  //   PAD:    LAND_NORTH and LAND_EAST from the launch pad
                                  //   LZ-1, LZ-2: the landing zone models of the CanaveralPads mod (positions from its files)
                                  //   LZ-40:  the landing zone at SLC-40 (approximate coordinates)
                                  //   CUSTOM: LAND_LAT and LAND_LNG
local LAND_LAT is 28.4858.        // deg north, for CUSTOM
local LAND_LNG is -80.5444.       // deg east, for CUSTOM
local LAND_NORTH is 0.            // m: landing point, north of the pad
local LAND_EAST is -100.           // m: landing point, east of the pad
local LAND_VESSEL is "LZ-1".      // a landed vessel with this name is the landing point
local FOCUS_DELAY is 8.           // s after the separation: the booster becomes the active vessel (action group 10 on: no change)
local FLIP_WAIT is 3.             // s after the separation: start of the flip
// Smart A.S.S. steering needs MechJeb 2.16.0.0 Dev 2128 for the addon kOS.MechJeb2.Addon 0.0.5.
// With an older MechJeb the addon stops the script with "Unsupported MechJeb API".
// kOS cannot catch that error, thus the default is false.
local USE_SMARTASS is false.
local FLIP_RATE is 8.             // deg/s: turn rate of the flip and of the coast
local COAST_HOLD_PITCH is 40.      // deg above the horizon: the stage waits here for the retrograde direction
local COAST_RATE is 2.5.           // deg/s: turn rate after the boostback burn; a slow turn uses little nitrogen
local RCS_BAND is 1.5.             // deg/s: rate error that gives full RCS thrust
local RCS_DEAD is 0.12.            // no RCS thrust below this part of full thrust
local FLIP_TAU is 8.              // s: approach time constant (larger = softer stop)
local BB_IGNITE_ANGLE is 30.      // deg: boostback ignition inside this pointing error
local BB_SKIP_DIST is 10000.      // m: no boostback if the impact error is smaller
local BB_FINE_DIST is 15000.      // m: one engine at minimum thrust inside this error
local BB_DONE is 400.             // m: boostback cut-off inside this error
local BB_MIN_PROP is 16.          // t: boostback cut-off at this propellant mass
local ENTRY_ALT is 55000.         // m: start of the entry burn
local ENTRY_END_SPEED is 600.     // m/s: end of the entry burn
local ENTRY_MAX_TIME is 25.       // s: longest entry burn
local ENTRY_MIN_PROP is 6.        // t: entry burn cut-off at this propellant mass
local AERO_REACH_GAIN is 0.94.    // reach of the fall against the simple estimate. Flights 20 to 23: with 1.06 the stage was 0.6 to 1 km short after the entry burn.
local AERO_TAU_SPEED is 750.      // m/s: lowest speed in the path-turn estimate of the descent
local BLACK_BOX is true.           // record the flight in 0:/logs/f9_booster_<time>.csv
local BB_PERIOD is 0.5.           // s: time between two records
local RESIDUAL_T is 6.            // t: propellant that the engines cannot use, with the nitrogen
local ENTRY_TILT is 6.            // deg: largest steering angle in the entry burn
local BB_STEER_TS is 2.           // s: settling time of the kOS steering in the boostback (default 2). Flight 22: with 5 s the stage overshot.
local FIN_Q_ON is 3.              // kPa: above this dynamic pressure the grid fins steer and the RCS is off
local FIN_Q_OFF is 1.5.           // kPa: below this the RCS steers again
local FIN_GAIN is 0.6.
local FIN_Q_HIGH is 80.           // kPa: above this, the fin gain decreases faster
local FIN_Q_REF is 40.            // kPa: above this, the fin gain for pitch and yaw decreases as 1/q
local FIN_ROLL_K is 8.5.          // deg/s of roll for each kPa that gives a roll command of 1 (loop gain about 1 /s)
local FIN_ROLL_STOP is 15.        // deg/s: above this roll rate the fins get no roll command
local FIN_ROLL_MAX is 0.1.        // largest roll command to the fins
local AERO_AOA is 10.             // deg: largest angle of attack in the descent
local AERO_Q_REF is 30.           // kPa: above this, the angle of attack decreases as 1/q (same side force)
local AERO_SMOOTH is 1.5.         // s: time constant of the steering offset in the descent
local LAND_GAIN_DIST is 80.       // m: error that gives the largest angle in the landing burn above LAND_AERO_Q
local AERO_LEAD is 3.            // s: the descent steers on the error that the prediction will have after this time
local AERO_GAIN_DIST is 300.     // m: error that gives the largest angle of attack (flight 22: with 500 m, an error of 80 m stayed for 14 s)
local LAND_PLAN is 0.8.           // planned thrust fraction of the landing burn
local LAND_ENGINES is 3.          // engines at the start of the landing burn: 3, or 1 for a burn on the centre engine only
local LAND_SWITCH_SPEED is 150.   // m/s: below this speed the side engines stop and the centre engine lands the stage
local LAND_CENTRE_FIRST is true.  // true: 1 then 3 then 1. The centre engine starts first, at minimum thrust.
local LAND_1_LEAD is 5.           // s: the centre engine starts this long before the side engines.
                                  // Flight 15 used a dynamic pressure limit: the centre engine burned 21 s alone.
local LAND_1_Q is 999.            // kPa: if below 500, the centre engine also starts when the dynamic pressure
                                  // is above this. 60 gives a more reliable ignition (TestFlight) and a long burn.
local LAND_ONE_H is 20.           // m: the side engines stop when the centre engine alone, at LAND_PLAN, stops the stage above this height
local LAND_3_PLAN is 0.7.         // thrust fraction that the ignition plan uses for the three-engine part.
                                  // It is below 1, thus the stage can also stop if one engine does not start.
local AERO_INT is 0.3.            // 1/s: integral gain of the pointing in the descent through the air
local LAND_3_FRAC is 1.           // thrust fraction of the three-engine part
local LAND_LEAD is 3.0.           // s: time from the ignition command to thrust (measured: 2.9 s)
local LAND_IGN_EST is 8500.       // m: estimated height of the centre engine ignition, for the prediction of the fall (flight 16: 8.8 km)
local LAND_REACH_K is 0.77.       // horizontal travel in the landing burn, against a straight line (flight 16: 0.79)
local AERO_INT_TAU is 1.          // s: the integral term of the pointing decays with this time while it pushes against the error
local LAND_MAX_ALT is 25000.      // m above the landing point: no landing burn above this
local LAND_STOP_H is 30.          // m: ignition when the predicted stop height is below this
local LAND_AERO_Q is 25.           // kPa: above this the air is stronger than the tilted thrust in the landing burn
local LAND_DOG_TILT is 18.        // deg: largest tilt from retrograde in the landing burn (dogleg)
local LAND_AOA_Q is 150.          // kPa x deg: the tilt is not more than this divided by the dynamic pressure
local LAND_AERO_K is 25.          // kN of side force from the air for each radian of tilt and each kPa (flights 16 and 17)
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
local mjOn is false.
local ignEst is LAND_IGN_EST.     // m: estimated ignition height; the descent corrects it from the stop simulation
local bbEv is V(0, 0, 0).         // steering error of the descent and the landing burn, for the black box
local rollSaved is false.
local rollKp is 1.
local rollKi is 0.1.
local rollKd is 0.
local mjHdg is -999.
local mjPit is -999.
local dragA is 0.
local dragV is V(0, 0, 0).
local dragT is 0.
local bbFile is "".
local bbT is 0.
local hStop is 99999.
local entryDone is false.
local errC is V(0, 0, 0).
local errCT is 0.
local simReach is 0.
local fallImp is 0.             // predicted impact point of the fall (geoposition)
local fallOk is false.
local fallT is 0.
local land3Sim is LAND_3_PLAN.   // thrust fraction of the three-engine part in the simulation
local land1 is false.           // true: only the centre engine burns, before the three-engine part
local zoneName is "PAD".
local zoneNote is "".
local landN is 1.               // engines in the first part of the simulated landing burn
local rcPrevT is 0.
local rcF is V(0, 0, 0).
local rcU is V(0, 0, 0).
local rcW is list(0, 0, 0).
local finOn is false.
local finSign is 1.               // the third flight: the normal sign is correct
local finFlips is 0.
local coastTrack is false.
local finRollSign is 1.           // not known: the black box had no roll data until the sixth flight
local finFail is false.
local finChkT is 0.
local finChkErr is 0.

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
function coastAim {
  // Aim of the coast. After the boostback burn the stage turns one time to a
  // fixed attitude: the top against the horizontal velocity, COAST_HOLD_PITCH
  // above the horizon. It waits there with a quiet RCS. After the highest
  // point the retrograde direction rises. When it arrives at the hold
  // attitude, the top follows it to the entry burn.
  if coastTrack { return retro(). }
  local vh is horiz(ship:velocity:surface).
  if vh:mag < 20 { return ship:up:vector. }
  local retroPitch is 90 - vang(ship:up:vector, retro()).
  if ship:verticalspeed < 0 and retroPitch >= COAST_HOLD_PITCH {
    set coastTrack to true.
    evt("Retrograde at the hold attitude. The top follows it.").
    return retro().
  }
  return (-vh:normalized * cos(COAST_HOLD_PITCH) + ship:up:vector * sin(COAST_HOLD_PITCH)):normalized.
}
function propT {
  // usable propellant, t
  return max(0, ship:mass - ship:drymass - RESIDUAL_T).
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
  // f9_orbit.ks asks for the zone on the pad and writes the answer to the archive
  local zoneWant is LAND_ZONE.
  local zoneFile is "0:/f9_zone.json".
  if homeconnection:isconnected and exists(zoneFile) {
    local zj is readjson(zoneFile).
    if zj:haskey("zone") and zj:haskey("ut") and abs(time:seconds - zj["ut"]) < 3600 { set zoneWant to zj["zone"]. }
  }
  local k is 180 / (constant:pi * body:radius).
  local padTgt is latlng(padLat + LAND_NORTH * k, padLng + LAND_EAST * k / max(0.01, cos(padLat))).
  set tgt to padTgt.
  set zoneName to "PAD".
  local zones is lexicon(
    "LZ-1", latlng(28.4975, -80.5353),
    "LZ-2", latlng(28.4991, -80.5362),
    "LZ-40", latlng(28.5598, -80.5765),
    "CUSTOM", latlng(LAND_LAT, LAND_LNG)).
  if zones:haskey(zoneWant) {
    local zt is zones[zoneWant].
    // the zone must be on land and near the pad: the terrain of the game is not the real Cape
    // LZ-1 and LZ-2 are models on low terrain: no water check for them
    if zt:terrainheight < 1 and not (zoneWant = "LZ-1" or zoneWant = "LZ-2") {
      set zoneNote to zoneWant + " is in the water in this game. The landing point is at the pad.".
    } else if (zt:position - padTgt:position):mag > 60000 {
      set zoneNote to zoneWant + " is more than 60 km from the pad. The landing point is at the pad.".
    } else {
      set tgt to zt.
      set zoneName to zoneWant.
    }
  }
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
  // the vacuum thrust comes from the engine, thus a different engine type needs no edit
  local fVac is ctrEng:possiblethrustat(0).
  if fVac > 100 {
    set ENGINE_VAC_KN to fVac.
    evt("Engine: " + round(fVac, 1) + " kN in vacuum, minimum " + round(ctrEng:minthrottle * 100) + " %.").
  }
}
function rollCtl {
  // One engine on the centre line has no roll authority. The kOS steering
  // then moves the gimbal for roll with no effect. "false" stops the roll
  // commands of the kOS steering; "true" gives the first values back.
  // Flight 18: a large torque factor was not sufficient. The roll rate stayed
  // at 1 deg/s, and the integral part of the roll controller grew with time.
  // Thus the three gains of the roll controller go to zero.
  parameter rollOn.
  if not rollSaved {
    set rollSaved to true.
    set rollKp to steeringmanager:rollpid:kp.
    set rollKi to steeringmanager:rollpid:ki.
    set rollKd to steeringmanager:rollpid:kd.
  }
  if rollOn {
    set steeringmanager:rollcontrolanglerange to 5.
    set steeringmanager:rolltorquefactor to 1.
    set steeringmanager:rollpid:kp to rollKp.
    set steeringmanager:rollpid:ki to rollKi.
    set steeringmanager:rollpid:kd to rollKd.
  } else {
    set steeringmanager:rollcontrolanglerange to 0.
    set steeringmanager:rolltorquefactor to 1000.
    set steeringmanager:rollpid:kp to 0.
    set steeringmanager:rollpid:ki to 0.
    set steeringmanager:rollpid:kd to 0.
    steeringmanager:rollpid:reset().
  }
}
function shutAll {
  set thr to 0.
  for e in engs { if e:ignition { e:shutdown(). } }
}
function ignite {
  // RCS ullage, then ignition of the engines in the list
  parameter es, frac.
  local t0 is time:seconds.
  local stable is true.
  for e in es { if e:fuelstability < 0.98 { set stable to false. } }
  // no ullage push when the propellant is already stable, for example in a fall through the air
  if not stable {
    rcs on.
    set ship:control:fore to 1.
    wait 0.8.
  }
  until stable or time:seconds - t0 > ULLAGE_TIME {
    set stable to true.
    for e in es { if e:fuelstability < 0.98 { set stable to false. } }
    wait 0.1.
  }
  if not stable { evt("WARNING: the propellant is not stable at the ignition."). }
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
    evt("Action group 10 is on: no vessel change.").
    return.
  }
  if time:seconds - tSep > FOCUS_DELAY {
    set focusDone to true.
    if not (kuniverse:activevessel = ship) {
      kuniverse:forcesetactivevessel(ship).
      evt("The booster is now the active vessel.").
    }
  }
}
function unpoweredReach {
  // Horizontal distance of a fall with no thrust: the speed stays, gravity turns the path.
  parameter spd, vDown, vHor, hFall.
  local tFall is max(0, hFall) / max(1, vDown).
  local tau is max(AERO_TAU_SPEED, spd) / 9.81.
  return AERO_REACH_GAIN * vHor * tau * (1 - constant:e ^ (-tFall / tau)).
}
function landErr {
  // Horizontal vector from the predicted landing point to the landing point.
  // The prediction has three parts:
  //   1. the path with no atmosphere to the entry burn altitude,
  //   2. the entry burn against the velocity, down to ENTRY_END_SPEED,
  //   3. a fall with no thrust.
  // It includes the rotation of the planet.
  local t0 is time:seconds.
  local tE is t0.
  local rE is body:radius + ENTRY_ALT.
  local future is false.
  if ship:altitude > ENTRY_ALT {
    local tLo is t0.
    if ship:verticalspeed > 0 and ship:orbit:eccentricity < 1 { set tLo to t0 + eta:apoapsis. }
    local tHi is tLo + 20.
    local n is 0.
    until (positionat(ship, tHi) - body:position):mag < rE or n >= 60 {
      set tLo to tHi.
      set tHi to tHi + 20.
      set n to n + 1.
    }
    if n >= 60 {
      set vacOk to false.
      return horiz(tgtVec()).
    }
    from { local i is 0. } until i >= 10 step { set i to i + 1. } do {
      local mid is (tLo + tHi) / 2.
      if (positionat(ship, mid) - body:position):mag < rE { set tHi to mid. } else { set tLo to mid. }
    }
    set tE to (tLo + tHi) / 2.
    set future to true.
  }
  set vacOk to true.
  // state at the entry point, with the velocity against the surface
  local pE is V(0, 0, 0).
  local vS is ship:velocity:surface.
  if future {
    set pE to positionat(ship, tE).
    set vS to velocityat(ship, tE):orbit - vcrs(body:angularvel, pE - body:position).
  }
  local rVec is pE - body:position.
  local upE is rVec:normalized.
  local s0 is max(1, vS:mag).
  local dirV is vS / s0.
  local sinG is max(0.05, -vdot(dirV, upE)).
  local cosG is vxcl(upE, dirV):mag.
  local horDir is unit(vxcl(upE, dirV)).
  // entry burn
  local s1 is s0.
  local tB is 0.
  local dB is 0.
  local hB is rVec:mag - body:radius.
  if s0 > ENTRY_END_SPEED and not entryDone {
    set s1 to ENTRY_END_SPEED.
    // thrust of the burn engines at the mass of this moment, less gravity along the path
    // The mass decreases in the burn. With the start mass, the fifth flight
    // predicted a burn that was 3 s too long and a point 0.9 km too far.
    local fE is burnEngs:length * ENGINE_VAC_KN.
    local flowE is fE / (max(100, ctrEng:ispat(0)) * 9.80665).
    local aE is max(5, fE / ship:mass - 9.81 * sinG).
    set tB to (s0 - s1) / aE.
    from { local k is 0. } until k >= 2 step { set k to k + 1. } do {
      local mMean is max(ship:drymass, ship:mass - flowE * tB / 2).
      set aE to max(5, fE / mMean - 9.81 * sinG).
      set tB to (s0 - s1) / aE.
    }
    set dB to (s0 + s1) / 2 * tB.
    set hB to hB - dB * sinG.
  }
  // fall with no thrust
  local hFall is hB - tgtAlt.
  local reach is unpoweredReach(s1, s1 * sinG, s1 * cosG, hFall).
  local pL is pE + horDir * (dB * cosG + reach).
  local gp is body:geopositionof(pL).
  // The planet turns only under the first part, which is in the fixed frame.
  // The burn and the fall use the velocity against the surface.
  local lngL is gp:lng - 360 * (tE - t0) / body:rotationperiod.
  until lngL > -180 { set lngL to lngL + 360. }
  return horiz(tgtVec() - latlng(gp:lat, lngL):altitudeposition(tgtAlt)).
}
function sonic {
  // speed of sound at an altitude, m/s
  parameter altM.
  return max(295, 340 - 0.0041 * altM).
}
function cdRel {
  // Drag coefficient against its supersonic value, from the Mach number.
  // The table is from the black box of the second flight: the drag of the
  // stage decreases much below Mach 1.
  parameter mach.
  local ms is list(0.6, 0.65, 0.74, 0.83, 0.92, 1.02, 1.15).
  local cs is list(0.08, 0.11, 0.35, 0.64, 0.84, 0.95, 1.0).
  if mach <= ms[0] { return cs[0]. }
  from { local k is 1. } until k > 6 step { set k to k + 1. } do {
    if mach <= ms[k] { return cs[k - 1] + (cs[k] - cs[k - 1]) * (mach - ms[k - 1]) / (ms[k] - ms[k - 1]). }
  }
  return 1.
}
function landStopHeight {
  // Height above the ground where the speed becomes zero, if one engine burns
  // at the thrust fraction "frac" after "lead" seconds. A negative value means
  // that the stage cannot stop above the ground.
  // If landN is more than 1, landN engines burn at LAND_3_FRAC first, until the
  // speed is below LAND_SWITCH_SPEED. Then one engine burns at "frac".
  // The simulation has gravity and the drag. The drag follows air pressure x
  // speed x speed x cdRel, with the factor from the measured drag.
  parameter frac, lead.
  local vsNow is ship:velocity:surface.
  local hS is bnd:bottomaltradar.
  local altOff is ship:altitude - hS.
  local vDn is -ship:verticalspeed.
  local vHz is horiz(vsNow):mag.
  local sNow is max(1, vsNow:mag).
  local pNow is body:atm:altitudepressure(ship:altitude).
  local kD is 0.
  if pNow > 0.0001 { set kD to dragA / (pNow * sNow * sNow * cdRel(sNow / sonic(ship:altitude))). }
  // thrust at sea level: the lowest value, thus the ignition is not late
  local i0 is ctrEng:ispat(0).
  local i1 is ctrEng:ispat(1).
  local fT is frac * ENGINE_VAC_KN * 0.93.
  if i0 > 1 and i1 > 1 { set fT to frac * ENGINE_VAC_KN * i1 / i0. }
  local flow is fT / (max(100, i1) * 9.80665).
  local fT3 is 0.
  if frac > 0.001 { set fT3 to fT / frac * land3Sim * landN. }
  local flow3 is fT3 / (max(100, i1) * 9.80665).
  local mS is ship:mass.
  local tS is 0.
  local dtS is 0.5.
  if landN > 1 { set dtS to 0.25. }
  local reachS is 0.
  until tS > 120 {
    local sS is max(0.1, sqrt(vDn * vDn + vHz * vHz)).
    local altS is hS + altOff.
    local aAll is kD * body:atm:altitudepressure(altS) * sS * sS * cdRel(sS / sonic(altS)).
    if tS >= lead {
      if landN > 1 and sS <= LAND_SWITCH_SPEED { set dtS to 0.5. }
      if landN > 1 and sS > LAND_SWITCH_SPEED {
        set aAll to aAll + fT3 / mS.
        set mS to max(ship:drymass, mS - flow3 * dtS).
      } else {
        set aAll to aAll + fT / mS.
        set mS to max(ship:drymass, mS - flow * dtS).
      }
    }
    local vHzNew is max(0, vHz - aAll * vHz / sS * dtS).
    set reachS to reachS + (vHz + vHzNew) / 2 * dtS.
    set vHz to vHzNew.
    local vNew is vDn + (9.81 - aAll * vDn / sS) * dtS.
    set hS to hS - (vDn + vNew) / 2 * dtS.
    set vDn to vNew.
    if vDn <= 0 or hS < -4000 { break. }
    set tS to tS + dtS.
  }
  set simReach to reachS.
  return hS.
}
function landErrSlow {
  // landErr() is a long calculation. With no thrust, one result each second is
  // sufficient, and the RCS controller then runs many times each second.
  // A slow control loop makes the RCS fire against itself.
  if time:seconds - errCT > 1 {
    set errC to landErr().
    set errCT to time:seconds.
  }
  return errC.
}
function dragUpdate {
  // Deceleration by the air, m/s2, from the change of the velocity.
  local tN is time:seconds.
  if dragT > 0 and tN - dragT < 0.05 { return. }
  local vN is ship:velocity:surface.
  if dragT > 0 and tN - dragT < 2 {
    local acc is (vN - dragV) / (tN - dragT) + ship:up:vector * 9.81 - ship:facing:vector * (engThrust() / ship:mass).
    local dNow is 0.
    if vN:mag > 1 { set dNow to max(0, -vdot(acc, vN:normalized)). }
    set dragA to 0.8 * dragA + 0.2 * dNow.
  }
  set dragV to vN.
  set dragT to tN.
}
function fallMach {
  // Drag coefficient against its value at Mach 3, from the black box of
  // flights 10 and 11 (grid fins out).
  parameter mach.
  local ms is list(1.2, 1.5, 1.86, 2.1, 2.3, 2.5, 2.7, 3.0).
  local cs is list(0.62, 0.66, 0.71, 0.75, 0.80, 0.87, 0.95, 1.0).
  if mach <= ms[0] { return cs[0]. }
  from { local k is 1. } until k > 7 step { set k to k + 1. } do {
    if mach <= ms[k] { return cs[k - 1] + (cs[k] - cs[k - 1]) * (mach - ms[k - 1]) / (ms[k] - ms[k - 1]). }
  }
  return 1.
}
function fallUpdate {
  // Predicted impact point of a fall with drag and no lift, down to the
  // estimated ignition height. Below that height the path is a straight line:
  // the thrust is along the path. The old estimate (constant speed) was made
  // for a landing burn from 16 km. On flight 11 it was wrong by 500 m.
  if time:seconds - fallT < 0.7 { return. }
  set fallT to time:seconds.
  local vsN is ship:velocity:surface.
  local vHzV is horiz(vsN).
  local vHz is vHzV:mag.
  local vDn is -ship:verticalspeed.
  if vDn < 50 or vHz < 0.5 { return. }
  local hS is ship:altitude - tgtAlt.
  local sN is max(1, vsN:mag).
  local pN is body:atm:altitudepressure(ship:altitude).
  local kRef is 0.000245.
  local kD is kRef.
  if ship:q * constant:atmtokpa > 5 and dragA > 0.5 {
    set kD to clampN(dragA / (pN * sN * sN * fallMach(sN / sonic(ship:altitude))), 0.6 * kRef, 1.6 * kRef).
  }
  local reachF is 0.
  local nF is 0.
  // 1 then 3 then 1: the centre engine burns at minimum thrust from the
  // moment that the dynamic pressure is above LAND_1_Q. Flight 15 landed
  // 210 m short, because the prediction did not have this thrust.
  local aCtr is ctrEng:minthrottle * ENGINE_VAC_KN * 0.93 / ship:mass.
  local tSimF is 0.
  local tCtr is 99999.
  if land1 { set tCtr to 0. }
  local planCtr is LAND_CENTRE_FIRST and landN > 1 and not land1 and LAND_1_Q < 500.
  until hS <= ignEst or nF > 150 or vDn <= 1 {
    local dtF is 0.5.
    if hS > 12000 { set dtF to 1. }
    local sS is max(1, sqrt(vDn * vDn + vHz * vHz)).
    local altS is hS + tgtAlt.
    local pS is body:atm:altitudepressure(altS).
    local machS is sS / sonic(altS).
    local aD is kD * pS * sS * sS * fallMach(machS).
    if planCtr and tCtr > 99000 and 0.7 * pS * 101.325 * machS * machS > LAND_1_Q { set tCtr to tSimF + LAND_LEAD. }
    if tSimF >= tCtr { set aD to aD + aCtr. }
    set tSimF to tSimF + dtF.
    local vHzNew is max(0, vHz - aD * vHz / sS * dtF).
    local vDnNew is vDn + (9.81 - aD * vDn / sS) * dtF.
    set reachF to reachF + (vHz + vHzNew) / 2 * dtF.
    set hS to hS - (vDn + vDnNew) / 2 * dtF.
    set vHz to vHzNew.
    set vDn to vDnNew.
    set nF to nF + 1.
  }
  set reachF to reachF + LAND_REACH_K * max(0, hS) * vHz / max(1, vDn).
  set fallImp to body:geopositionof(ship:position + unit(vHzV) * reachF).
  set fallOk to true.
}
function aeroErr {
  // Horizontal vector from the predicted landing point to the landing point.
  // Prediction with no thrust: the speed stays, gravity turns the path down.
  local vs is ship:velocity:surface.
  local vh is horiz(vs).
  local reach is unpoweredReach(vs:mag, -ship:verticalspeed, vh:mag, ship:altitude - tgtAlt).
  // in the descent through the air, the fall simulation gives the impact point
  if fallOk and time:seconds - fallT < 3 { return horiz(tgtVec()) - horiz(fallImp:position). }
  // near the ignition of the landing burn, the simulation gives a better value
  if hStop < 3000 and simReach > 0 { set reach to simReach. }
  return horiz(tgtVec()) - unit(vh) * reach.
}
function mjTry {
  // Give the steering to MechJeb Smart A.S.S. (addon kOS.MechJeb2.Addon).
  // The addon commands the MechJeb of the active vessel, thus the booster must be that vessel.
  if mjOn { return true. }
  if not USE_SMARTASS { return false. }
  if not (kuniverse:activevessel = ship) { return false. }
  if not addons:hasaddon("MJ") { return false. }
  if not addons:mj:available { return false. }
  local sa is addons:mj:smartass.
  if sa:otherusers or sa:techlocked or sa:controlsuspended { return false. }
  unlock steering.
  pointStop().
  set mjOn to true.
  set mjHdg to -999.
  evt("Steering: MechJeb Smart A.S.S.").
  return true.
}
function mjPoint {
  // send the steering vector to Smart A.S.S. as surface heading and pitch
  local pit is 90 - vang(ship:up:vector, steerVec).
  local east is vcrs(ship:up:vector, ship:north:vector).
  local hdg is arctan2(vdot(steerVec, east), vdot(steerVec, ship:north:vector)).
  if hdg < 0 { set hdg to hdg + 360. }
  // almost vertical: the heading has no meaning, keep the last one
  if pit > 85 and mjHdg > -900 { set hdg to mjHdg. }
  local sa is addons:mj:smartass.
  if mjHdg < -900 {
    sa:setsurface(hdg, pit, 0).
    set sa:forceroll to false.
    set mjHdg to hdg.
    set mjPit to pit.
  } else if abs(hdg - mjHdg) > 0.2 or abs(pit - mjPit) > 0.2 {
    set sa:heading to hdg.
    set sa:pitch to pit.
    set mjHdg to hdg.
    set mjPit to pit.
  }
}
function overTop {
  // A large turn goes with the top through the sky, not through the ground.
  // Above 60 deg of error, the aim moves to the up direction. The aim comes
  // back to the target while the error decreases.
  parameter tgtDir.
  local ang is vang(ship:facing:vector, tgtDir).
  if ang < 60 { return tgtDir. }
  local w is clampN((ang - 60) / 60, 0, 1.5).
  return (tgtDir:normalized + ship:up:vector * w):normalized.
}
function finSteer {
  // In the atmosphere the grid fins steer and the RCS is off, to keep the nitrogen.
  // Call it after pointStep: it changes the control commands for the fins.
  // The script does not know the control direction of the fins for sure. If the
  // pointing error grows, it changes the sign one time. If the error grows
  // again, the RCS steers for the remaining flight.
  if finFail { return. }
  local qK is ship:q * constant:atmtokpa.
  local errNow is vang(ship:facing:vector, steerVec).
  if not finOn {
    if qK > FIN_Q_ON {
      set finOn to true.
      rcs off.
      set finChkT to time:seconds.
      set finChkErr to errNow.
      evt("Grid fins steer. RCS off.").
    }
    return.
  }
  if qK < FIN_Q_OFF {
    set finOn to false.
    rcs on.
    return.
  }
  // The fins become stronger with the dynamic pressure. On the ninth flight
  // pitch and yaw oscillated by 5 deg above 70 kPa with a constant gain.
  // Flight 12: with a gain that decreased as 1/q, the stage followed the
  // command 6 to 7 deg late above 40 kPa, and the lift moved the landing
  // point 600 m. The gain now decreases as 1/sqrt(q).
  // Flight 19: above 100 kPa the fin commands were at their limit on
  // alternate sides and the top moved 5 deg. Above FIN_Q_HIGH the gain
  // decreases as 1/q.
  local fg is FIN_GAIN * min(1, sqrt(FIN_Q_REF / max(1, qK))) * min(1, FIN_Q_HIGH / max(1, qK)).
  set ship:control:pitch to finSign * fg * ship:control:pitch.
  set ship:control:yaw to finSign * fg * ship:control:yaw.
  // Roll. The eighth flight measured the fins: a roll command of 1 gives about
  // 8.5 deg/s2 for each kPa. The control loop has a delay of about 0.15 s, thus
  // a strong command makes the roll oscillate and grow (310 deg/s on that
  // flight). The command is weak, and it decreases with the dynamic pressure.
  // The air stops a roll without help in about 6 s. Thus above FIN_ROLL_STOP
  // the fins get no roll command for the remaining flight.
  if abs(rcW[2]) > FIN_ROLL_STOP and finRollSign <> 0 {
    set finRollSign to 0.
    evt("Grid fins: roll " + round(rcW[2], 1) + " deg/s. No roll command.").
  }
  set ship:control:roll to finRollSign * max(-FIN_ROLL_MAX, min(FIN_ROLL_MAX, -rcW[2] / (FIN_ROLL_K * max(1, qK)))).
  // No automatic sign change for pitch and yaw: four flights proved the sign.
  // On the seventh flight a fast change of the steering command looked like a
  // wrong sign. The sign change then made the booster go out of control.
}
function rcCmd {
  // control command with a dead band
  parameter x.
  if abs(x) < PT_DEAD { return 0. }
  return clampN(x, -1, 1).
}
function rcsStep {
  // RCS controller of the booster. It turns the top to "aim" on the shortest
  // way, at PT_RATE or less, and it stops the roll.
  // The turn rates come from the movement of the body axes between two calls:
  //   rcW[0] top of the nose moves to the top side   (pitch up),   deg/s
  //   rcW[1] the nose moves to the right side        (yaw right),  deg/s
  //   rcW[2] the top side moves to the right side    (roll right), deg/s
  // The controller of lib_point.ks cannot measure the roll rate here. On the
  // fourth flight the stage rolled at 77 deg/s and did not find the target.
  parameter aim.
  local fc is ship:facing.
  local fv is fc:vector.
  local tp is fc:topvector.
  local st is fc:starvector.
  local tNow is time:seconds.
  local dt is tNow - rcPrevT.
  if rcPrevT > 0 and dt <= 0 { return. }
  if rcPrevT > 0 and dt < 0.5 {
    local dF is (fv - rcF) / dt.
    local dU is (tp - rcU) / dt.
    local kk is constant:radtodeg.
    set rcW[0] to 0.5 * rcW[0] + 0.5 * vdot(dF, tp) * kk.
    set rcW[1] to 0.5 * rcW[1] + 0.5 * vdot(dF, st) * kk.
    set rcW[2] to 0.5 * rcW[2] + 0.5 * vdot(dU, st) * kk.
  } else {
    set rcW to list(0, 0, 0).
  }
  set rcPrevT to tNow.
  set rcF to fv.
  set rcU to tp.

  local tv is aim:normalized.
  local ang is vang(fv, tv).
  local ex is vdot(tv, st).
  local ey is vdot(tv, tp).
  local sn is sqrt(ex * ex + ey * ey).
  if ang > 90 and sn < 0.05 {
    // the aim is directly behind: turn through the sky
    set ex to vdot(ship:up:vector, st).
    set ey to vdot(ship:up:vector, tp).
    set sn to sqrt(ex * ex + ey * ey).
    if sn < 0.05 {
      set ex to 0.
      set ey to 1.
      set sn to 1.
    }
  }
  local wd is min(PT_RATE, ang / PT_TAU).
  if sn < 0.000001 {
    set wd to 0.
    set sn to 1.
  }
  // quiet hold
  if ang < 0.3 and abs(rcW[0]) < 0.03 and abs(rcW[1]) < 0.03 and abs(rcW[2]) < 0.05 {
    set ship:control:pitch to 0.
    set ship:control:yaw to 0.
    set ship:control:roll to 0.
    return.
  }
  set ship:control:pitch to rcCmd((wd * ey / sn - rcW[0]) / PT_BAND).
  set ship:control:yaw to rcCmd((wd * ex / sn - rcW[1]) / PT_BAND).
  set ship:control:roll to rcCmd(-rcW[2] / PT_BAND).
}
function steerTick {
  // Call it in each loop. burn = true while the engines burn.
  // Order: Smart A.S.S., or else the kOS steering in a burn and the own RCS controller in a coast.
  parameter burn.
  dragUpdate().
  if mjTry() {
    mjPoint().
    return.
  }
  if not burn {
    rcsStep(overTop(steerVec)).
    finSteer().
  }
}
function gasNow {
  // nitrogen for the RCS, in the units of the game
  for res in ship:resources {
    if res:name = "Nitrogen" { return res:amount. }
  }
  return 0.
}
function bbOk {
  // the archive needs a radio link
  return BLACK_BOX and bbFile:length > 0 and homeconnection:isconnected.
}
function bbStart {
  if not BLACK_BOX or not homeconnection:isconnected { return. }
  if not exists("0:/logs") { createdir("0:/logs"). }
  set bbFile to "0:/logs/f9_booster_" + round(time:seconds) + ".csv".
  log "t,phase,alt,radar,vspd,hspd,spd,pitch,hdg,point_err,mass,prop,thrust,thr,q_kpa,drag,err,tgt_dist,mj,stop_h,fin,rcs_gas,tgt_north,tgt_east,roll_rate,roll_cmd,ctl_pitch,ctl_yaw,aoa,pred_north,pred_east,event" to bbFile.
}
function bbRow {
  parameter errM, txt.
  if not bbOk() { return. }
  local vs is ship:velocity:surface.
  local east is vcrs(ship:up:vector, ship:north:vector).
  local hdg is arctan2(vdot(ship:facing:vector, east), vdot(ship:facing:vector, ship:north:vector)).
  if hdg < 0 { set hdg to hdg + 360. }
  local mj is 0.
  if mjOn { set mj to 1. }
  local finTxt is 0.
  if finOn { set finTxt to finSign. }
  log "" + round(time:seconds - tSep, 2) + "," + dispPhaseTxt + "," + round(ship:altitude) + "," + round(alt:radar)
    + "," + round(ship:verticalspeed, 1) + "," + round(horiz(vs):mag, 1) + "," + round(vs:mag, 1)
    + "," + round(90 - vang(ship:up:vector, ship:facing:vector), 1) + "," + round(hdg, 1)
    + "," + round(vang(ship:facing:vector, steerVec), 1) + "," + round(ship:mass, 2) + "," + round(propT(), 2)
    + "," + round(engThrust()) + "," + round(thr, 2) + "," + round(ship:q * constant:atmtokpa, 2)
    + "," + round(dragA, 2) + "," + round(errM) + "," + round(horiz(tgtVec()):mag) + "," + mj + "," + round(hStop) + "," + finTxt + "," + round(gasNow()) + "," + round(vdot(tgtVec(), ship:north:vector)) + "," + round(vdot(tgtVec(), east)) + "," + round(rcW[2], 1) + "," + round(ship:control:roll, 2) + "," + round(ship:control:pitch, 2) + "," + round(ship:control:yaw, 2) + "," + round(vang(ship:facing:vector, retro()), 1) + "," + round(vdot(bbEv, ship:north:vector)) + "," + round(vdot(bbEv, east)) + "," + txt to bbFile.
}
function evt {
  // event: to the display and to the black box
  parameter txt.
  dispLog(txt).
  bbRow(-1, txt:replace(",", ";")).
}
// ---------------- landing display ----------------
// Rows 0 to 27 of the terminal. The event list of lib_display.ks stays below.
local MAP_TOP is 14.
local MAP_COL is 1.
local mapOld is list().
local landT is 0.
local prop0 is 1.
function fmtDist {
  // distance with a fixed width: metres below 2 km
  parameter m.
  if abs(m) < 2000 { return dispPad(m, 0, 7) + " m ". }
  return dispPad(m / 1000, 2, 7) + " km".
}
function landRow {
  parameter row, lblA, valA, lblB, valB.
  print (lblA:padright(10) + valA:padright(12) + "  " + lblB:padright(12) + valB):padright(dispW) at (0, row).
}
function landInit {
  local blank is "":padleft(dispW).
  local line is blank:replace(" ", "-").
  from { local k is 3. } until k > 27 step { set k to k + 1. } do { print blank at (0, k). }
  print line at (0, 8).
  print line at (0, 12).
  print "TOP VIEW, NORTH UP" at (MAP_COL, 13).
  print "+ LANDING POINT" at (30, MAP_TOP + 2).
  print "o PREDICTED" at (30, MAP_TOP + 4).
  print "^ BOOSTER" at (30, MAP_TOP + 6).
  print "X ON THE POINT" at (30, MAP_TOP + 8).
  set prop0 to max(1, propT()).
  set mapOld to list().
  set landT to 0.
}
function mapCell {
  // screen cell of a horizontal vector from the landing point; one row = two columns
  parameter vecH, rng.
  local east is vcrs(ship:up:vector, ship:north:vector).
  local c is clampN(round(vdot(vecH, east) / rng * 12), -12, 12).
  local rw is clampN(round(vdot(vecH, ship:north:vector) / rng * 6), -6, 6).
  return list(MAP_COL + 12 + c, MAP_TOP + 6 - rw).
}
function landDraw {
  // ev: horizontal vector from the predicted landing point to the landing point
  parameter ev.
  if time:seconds - landT < 0.5 { return. }
  set landT to time:seconds.
  local vs is ship:velocity:surface.
  local vd is -ship:verticalspeed.
  local spd is vs:mag.
  local toT is horiz(tgtVec()).
  local f is engThrust().
  local steerTxt is "OWN".
  if mjOn { set steerTxt to "SMART A.S.S.". }

  print dispClock():padleft(11) at (dispW - 11, 0).
  print (("PHASE: " + dispPhaseTxt):padright(29) + "STEER: " + steerTxt):padright(dispW) at (0, 1).
  local stopTxt is "     -- m ".
  local ignTxt is "     -- s".
  if hStop < 90000 {
    set stopTxt to fmtDist(hStop).
    if f > 1 { set ignTxt to "   BURN". }
    else if vd > 5 { set ignTxt to dispPad(max(0, (hStop - LAND_STOP_H) / vd), 1, 7) + " s". }
  }
  landRow(3, "RADAR ALT", fmtDist(alt:radar), "TO TARGET", fmtDist(toT:mag)).
  landRow(4, "V SPEED", dispPad(ship:verticalspeed, 0, 7) + " m/s", "PREDICT ERR", fmtDist(ev:mag)).
  landRow(5, "H SPEED", dispPad(horiz(vs):mag, 0, 7) + " m/s", "STOP HEIGHT", stopTxt).
  landRow(6, "G LOAD", dispPad((f / ship:mass + dragA) / 9.81, 2, 7) + " g", "IGNITION IN", ignTxt).
  landRow(7, "Q", dispPad(ship:q * constant:atmtokpa, 1, 7) + " kPa", "POINT ERR", dispPad(vang(ship:facing:vector, steerVec), 1, 7) + " deg").

  // propellant for the landing burn: an estimate from the speed, 320 m/s at most
  local dv is 1.4 * min(spd, 320).
  local need is ship:mass * (1 - constant:e ^ (-dv / (296 * 9.81))).
  local pNow is propT().
  local fMax is ship:availablethrust.
  local thrFrac is 0.
  if fMax > 0.1 { set thrFrac to f / fMax. }
  print "THROTTLE    " + dispBar(thrFrac, 27) + dispPad(thrFrac * 100, 0, 5) + " %" at (0, 9).
  print "PROP USABLE " + dispBar(pNow / prop0, 27) + dispPad(pNow, 1, 5) + " t" at (0, 10).
  print "LAND NEEDS  " + dispBar(need / prop0, 27) + dispPad(need, 1, 5) + " t" at (0, 11).

  // top view
  local rng is 100.
  for x in list(200, 500, 1000, 2000, 5000, 10000, 20000, 50000, 100000, 200000, 500000, 1000000) {
    if rng < toT:mag * 1.05 { set rng to x. }
  }
  local rngTxt is "" + round(rng) + " m".
  if rng >= 1000 { set rngTxt to "" + round(rng / 1000) + " km". }
  print ("EDGE: " + rngTxt):padright(17) at (30, MAP_TOP).
  for c in mapOld { print " " at (c[0], c[1]). }
  local cT is list(MAP_COL + 12, MAP_TOP + 6).
  local cB is mapCell(-toT, rng).
  local cP is mapCell(-ev, rng).
  print "+" at (cT[0], cT[1]).
  print "^" at (cB[0], cB[1]).
  if cP[0] = cT[0] and cP[1] = cT[1] { print "X" at (cP[0], cP[1]). }
  else { print "o" at (cP[0], cP[1]). }
  set mapOld to list(cB, cP).
}
function showErr {
  parameter ev.
  if time:seconds - bbT >= BB_PERIOD {
    set bbT to time:seconds.
    bbRow(ev:mag, "").
  }
  landDraw(ev).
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
  print "Landing zone setting: " + LAND_ZONE + ".".
  print "PAD is " + LAND_NORTH + " m north, " + LAND_EAST + " m east of the pad.".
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
  landInit().
  bbStart().
  dispPhase("FLIP").
  evt("Separation. Landing zone " + zoneName + " at " + round(horiz(tgtVec()):mag / 1000) + " km.").
  if zoneNote:length > 0 { evt("WARNING: " + zoneNote). }
  if vdot(ship:facing:vector, ctrEng:position - core:part:position) > 0 {
    evt("WARNING: the control point looks at the engines.").
  }
  sas off.
  rcs on.
  lock throttle to thr.
  // With no thrust, the own RCS controller turns the stage: the kOS steering overshoots.
  // With thrust, the kOS steering and the engine gimbal do it.
  set PT_RATE to FLIP_RATE.
  set PT_TAU to FLIP_TAU.
  set PT_BAND to RCS_BAND.
  set PT_DEAD to RCS_DEAD.
  pointInit().
  for e in engs { if e:ignition { e:shutdown(). } }
  until time:seconds - tSep > FLIP_WAIT {
    steerTick(false).
    focusCheck().
    wait 0.
  }
  if not mjOn { pointInit(). }

  // ---------------- boostback burn ----------------
  local ev is landErr().
  if ev:mag > BB_SKIP_DIST and ship:altitude > ENTRY_ALT and propT() > BB_MIN_PROP {
    set steerVec to unit(ev).
    local tF is time:seconds.
    until vang(ship:facing:vector, steerVec) < BB_IGNITE_ANGLE or time:seconds - tF > 60 {
      set ev to landErrSlow().
      if ev:mag > 1 { set steerVec to unit(ev). }
      steerTick(false).
      if time:seconds - bbT >= BB_PERIOD {
        set bbT to time:seconds.
        bbRow(ev:mag, "").
      }
      landDraw(ev).
      focusCheck().
      wait 0.
    }
    if not mjTry() {
      pointStop().
      rollCtl(true).
      lock steering to lookdirup(steerVec, ship:facing:topvector).
    }
    dispPhase("BOOSTBACK BURN").
    ignite(burnEngs, 1).
    rcs off.
    // The nozzles moved in small fast steps in the boostback (flight 21).
    // A longer settling time makes the kOS steering gentler. The other
    // burns keep the default of 2 s.
    set steeringmanager:pitchts to BB_STEER_TS.
    set steeringmanager:yawts to BB_STEER_TS.
    local tIgn is time:seconds.
    evt("Boostback ignition. Impact error " + round(ev:mag / 1000) + " km.").
    local err0 is ev.
    local minErr is ev:mag.
    local fine is false.
    until false {
      set ev to landErr().
      local em is ev:mag.
      if em < minErr { set minErr to em. }
      if em > 3000 { set steerVec to unit(ev). }
      if not fine and em < BB_FINE_DIST {
        set fine to true.
        for e in sideEngs { e:shutdown(). }
        set thr to lever(0).
        rollCtl(false).
        evt("Boostback: one engine at minimum thrust.").
      }
      if em < BB_DONE or vdot(ev, err0) < 0 or (fine and em > minErr + 200) { break. }
      if propT() < BB_MIN_PROP {
        evt("Boostback stops: propellant limit.").
        break.
      }
      if time:seconds - tIgn > 6 and engThrust() < 1 {
        evt("Boostback stops: no thrust.").
        break.
      }
      focusCheck().
      steerTick(true).
      showErr(ev).
      wait 0.
    }
    shutAll().
    set steeringmanager:pitchts to 2.
    set steeringmanager:yawts to 2.
    wait 0.5.
    evt("Boostback cut-off. Impact error " + round(landErr():mag / 1000, 1) + " km.").
  } else {
    evt("No boostback burn. Impact error " + round(ev:mag / 1000, 1) + " km.").
  }

  // ---------------- coast ----------------
  if doPartEvent("gridfin", "deploy fin") = 0 { brakes on. }
  evt("Grid fins out.").
  dispPhase("COAST").
  rcs on.
  set PT_RATE to COAST_RATE.
  if not mjOn { pointInit(). }
  until ship:altitude < ENTRY_ALT and ship:verticalspeed < 0 {
    set steerVec to coastAim().
    steerTick(false).
    focusCheck().
    showErr(landErrSlow()).
    wait 0.
  }

  // ---------------- entry burn ----------------
  if ship:altitude > ENTRY_ALT - 15000 and propT() > ENTRY_MIN_PROP and ship:velocity:surface:mag > ENTRY_END_SPEED {
    dispPhase("ENTRY BURN").
    set steerVec to retro().
    if not mjTry() {
      pointStop().
      rollCtl(true).
      lock steering to lookdirup(steerVec, ship:facing:topvector).
    }
    ignite(burnEngs, 1).
    rcs off.
    local tE is time:seconds.
    evt("Entry burn at " + round(ship:altitude / 1000) + " km, " + round(ship:velocity:surface:mag) + " m/s.").
    until ship:velocity:surface:mag < ENTRY_END_SPEED or time:seconds - tE > ENTRY_MAX_TIME or propT() < ENTRY_MIN_PROP {
      // with thrust: tilt the top to the side where the impact point must go
      local ev2 is landErr().
      local k2 is clampN(ev2:mag / 2000, 0, 1) * tan(ENTRY_TILT).
      set steerVec to (retro() + unit(ev2) * k2):normalized.
      if time:seconds - tE > 6 and engThrust() < 1 { break. }
      focusCheck().
      steerTick(true).
      showErr(ev2).
      wait 0.
    }
    shutAll().
    set entryDone to true.
    evt("Entry burn complete at " + round(ship:altitude / 1000) + " km, " + round(ship:velocity:surface:mag) + " m/s.").
  } else {
    set entryDone to true.
    evt("No entry burn.").
  }

  // ---------------- aerodynamic descent ----------------
  dispPhase("AERODYNAMIC DESCENT").
  if not finOn { rcs on. }
  set PT_RATE to 4.
  if not mjOn { pointInit(). }
  set bnd to ship:bounds.
  local tChk is 0.
  if LAND_ENGINES >= 3 and sideEngs:length = 2 { set landN to 3. }
  local aeroOff is V(0, 0, 0).
  local aeroOffT is time:seconds.
  local aeroInt is V(0, 0, 0).
  local aeroIntT is time:seconds.
  local evRate is V(0, 0, 0).
  local evLast is V(0, 0, 0).
  local evLeadT is 0.
  until false {
    // no thrust: the air pushes the stage away from the side where the top points
    fallUpdate().
    local ev3 is aeroErr().
    set bbEv to ev3.
    local aoa3 is AERO_AOA * min(1, AERO_Q_REF / max(1, ship:q * constant:atmtokpa)).
    // Flight 24: the predicted error went from 0 to +78, -124 and +173 m.
    // The stage follows the command some seconds late, thus a command from
    // the error alone oscillates. The command now uses the error that the
    // prediction will have in AERO_LEAD seconds.
    if fallT <> evLeadT {
      if evLeadT > 0 and fallT - evLeadT < 3 {
        set evRate to evRate * 0.5 + (ev3 - evLast) / (fallT - evLeadT) * 0.5.
      }
      set evLast to ev3.
      set evLeadT to fallT.
    }
    local evC is ev3 + evRate * AERO_LEAD.
    local k3 is clampN(evC:mag / AERO_GAIN_DIST, 0, 1) * tan(aoa3).
    local tNow3 is time:seconds.
    set aeroOff to aeroOff + (-unit(evC) * k3 - aeroOff) * min(1, (tNow3 - aeroOffT) / AERO_SMOOTH).
    set aeroOffT to tNow3.
    // Flights 12 and 13: above 20 kPa the stage stayed 6 to 7 deg from the
    // command, with a constant fin command. An integral term moves the aim
    // point until the stage is on the command.
    local aimVec is (retro() + aeroOff):normalized.
    if finOn {
      // Flight 16: with no decay the term stayed large after the command
      // changed, and the stage turned 4 deg to the wrong side.
      local dtI is min(0.5, tNow3 - aeroIntT).
      // Flight 17: with a decay at all times the term was too weak. Above
      // 60 kPa the stage stayed 5 to 8 deg from the command and flew 700 m long.
      // Now the term decays only while it pushes against the error.
      local eI is aimVec - ship:facing:vector.
      if vdot(aeroInt, eI) < 0 { set aeroInt to aeroInt * max(0, 1 - dtI / AERO_INT_TAU). }
      set aeroInt to aeroInt + eI * AERO_INT * dtI.
      if aeroInt:mag > 0.2 { set aeroInt to aeroInt:normalized * 0.2. }
    }
    set aeroIntT to tNow3.
    set steerVec to (aimVec + aeroInt):normalized.
    steerTick(false).
    // Hover slam: the engine cannot hold a hover, thus an early ignition stops
    // the stage above the ground. The ignition is at the last possible moment:
    // when a simulated burn at LAND_PLAN stops the stage at the ground.
    // Far from that moment, one check each 0.5 s is sufficient.
    if ship:altitude - tgtAlt < LAND_MAX_ALT and -ship:verticalspeed > 5 {
      if hStop < 1500 or time:seconds - tChk > 0.5 {
        // The stop height decreases by some hundred metres between two checks.
        // Thus the ignition is one check early: the centre engine part then
        // uses less thrust. A late ignition has no correction.
        local hPrev is hStop.
        local tPrev is tChk.
        set tChk to time:seconds.
        local leadA is LAND_LEAD.
        if LAND_CENTRE_FIRST and landN > 1 { set leadA to LAND_LEAD + LAND_1_LEAD. }
        set hStop to landStopHeight(LAND_PLAN, leadA).
        // Ignition height. Flights 19 to 22: it is the height now, minus 1.6
        // times the stop height. With a reserve of 14 % the ignition is at
        // 5 km, not at 8.5 km, and the fixed value gave an error of 60 m.
        if hStop < 20000 and hStop > 0 { set ignEst to clampN(ship:altitude - tgtAlt - 1.6 * hStop, 1500, 14000). }
        local hDrop is 0.
        if tChk - tPrev < 1.5 and hPrev < 50000 { set hDrop to clampN(hPrev - hStop, 0, 800). }
        if hStop - hDrop < LAND_STOP_H {
          if LAND_CENTRE_FIRST and landN > 1 { set land1 to true. }
          break.
        }
      }
    }
    if LAND_CENTRE_FIRST and landN > 1 and LAND_1_Q < 500 and ship:q * constant:atmtokpa > LAND_1_Q
       and ship:altitude - tgtAlt < LAND_MAX_ALT and -ship:verticalspeed > 5 {
      set land1 to true.
      break.
    }
    if ship:status = "LANDED" or ship:status = "SPLASHED" { break. }
    focusCheck().
    showErr(ev3).
    wait 0.
  }

  // ---------------- landing burn ----------------
  dispPhase("LANDING BURN").
  if not land1 { set fallOk to false. }
  evt("Landing burn " + round(bnd:bottomaltradar) + " m " + round(ship:velocity:surface:mag) + " m/s err " + round(aeroErr():mag) + " m.").
  // Flight 19: the kOS steering took the control at the ignition command,
  // 3 s before the thrust. It moved the grid fins with its full gain at
  // 106 kPa, the top went 10 deg to the side, and the lift gave 20 m/s across
  // the track. Thus the fin controller of the descent keeps the control while
  // the centre engine is at minimum thrust.
  local ownSteer is land1 and not mjOn.
  if not ownSteer and not mjTry() {
    pointStop().
    rollCtl(not (land1 or landN = 1)).
    lock steering to lookdirup(steerVec, ship:facing:topvector).
  }
  if land1 {
    set thr to 0.02.
    ctrEng:activate().
    evt("Centre engine first, at minimum thrust. Then three engines, then the centre engine.").
  } else if landN > 1 {
    set thr to lever(LAND_3_FRAC).
    for e in burnEngs { e:activate(). }
    evt("Three engines to " + LAND_SWITCH_SPEED + " m/s, then the centre engine.").
  } else {
    set thr to lever(LAND_PLAN).
    ctrEng:activate().
  }
  rcs off.
  local tL is time:seconds.
  local tL3 is tL.
  local tChk1 is 0.
  local oneOk is false.
  if land1 { set hStop to 99999. }
  local legsOut is false.
  local tLegs is 0.
  local spare is false.
  local tdSpeed is 0.
  local fPlan is LAND_PLAN.
  local fMin is ctrEng:minthrottle.
  until false {
    local hNow is max(0.1, bnd:bottomaltradar).
    local vs is ship:velocity:surface.
    local vd is -ship:verticalspeed.
    local spd is vs:mag.
    local cosT is max(0.5, vdot(ship:facing:vector, ship:up:vector)).

    // Throttle. High and fast: the simulation gives the stop height for the
    // planned thrust. The plan changes until the stop height is zero. The
    // drag is large there and it changes much near Mach 1, thus a simple
    // formula is not sufficient.
    // Low and slow: constant deceleration to zero speed at the ground.
    if land1 {
      // Centre engine at minimum thrust. The side engines start when a burn
      // of three engines stops the stage at the ground. The check is one step
      // early, as for the ignition with no engine on.
      set thr to 0.02.
      local hDrop1 is 0.
      if hStop < 1500 or time:seconds - tChk1 > 0.5 {
        local hPrev1 is hStop.
        set tChk1 to time:seconds.
        set hStop to landStopHeight(LAND_PLAN, LAND_LEAD).
        if hPrev1 < 50000 { set hDrop1 to clampN(hPrev1 - hStop, 0, 800). }
      }
      if hStop - hDrop1 < LAND_STOP_H or hNow < 1500 {
        set land1 to false.
        set tL3 to time:seconds.
        set thr to lever(LAND_3_FRAC).
        for e in sideEngs { e:activate(). }
        set fallOk to false.
        if ownSteer {
          set ownSteer to false.
          pointStop().
          lock steering to lookdirup(steerVec, ship:facing:topvector).
        }
        rollCtl(true).
        evt("Side engines on at " + round(hNow) + " m; " + round(spd) + " m/s; " + round(ship:q * constant:atmtokpa) + " kPa.").
      }
    } else if landN > 1 and hNow > 80 and vd > 25 and time:seconds - tL3 > LAND_LEAD + 0.7 {
      // Three engines burn. Flight 14: with a fixed switch speed the side
      // engines stopped at 2.2 km, and the centre engine then burned 31 s at
      // low thrust. Now the side engines stop when the centre engine alone,
      // at the planned thrust, stops the stage at the ground.
      set thr to lever(LAND_3_FRAC).
      local nKeep is landN.
      set landN to 1.
      set hStop to landStopHeight(LAND_PLAN, 0).
      set landN to nKeep.
      set oneOk to hStop > LAND_ONE_H.
      if oneOk { set fPlan to LAND_PLAN. }
    } else if hNow > 80 and vd > 25 {
      // the engines give no thrust for LAND_LEAD seconds after the command
      local leadL is 0.
      if engThrust() < 100 or (landN > 1 and engThrust() < 1.5 * oneEngine()) { set leadL to max(0, LAND_LEAD - (time:seconds - tL3)). }
      set hStop to landStopHeight(fPlan, leadL).
      local aSim is vd * vd / (2 * max(1, hNow - hStop)).
      local aWant is vd * vd / (2 * max(1, hNow - 2)).
      set fPlan to clampN(fPlan + 0.7 * (aWant - aSim) * ship:mass / max(1, thrustAvail()), fMin, 1).
      if landN > 1 { set thr to lever(LAND_3_FRAC). } else { set thr to lever(fPlan). }
    } else {
      local aNeed is vd * abs(vd) / (2 * max(0.5, hNow - 2.5)).
      if hNow < 4 { set aNeed to vd - TOUCHDOWN_SPEED. }
      set thr to lever(ship:mass * (aNeed + 9.81) / (thrustAvail() * cosT)).
    }

    // Three-engine part. A side engine that did not start: the simulation uses
    // the number of engines that burn. End of the part: below the switch speed.
    // If the centre engine alone cannot stop the stage, the side engines burn longer.
    if landN > 1 and not land1 {
      if time:seconds - tL3 > LAND_LEAD + 0.7 {
        local nOn is 0.
        for e in burnEngs { if e:thrust > 1 { set nOn to nOn + 1. } }
        if nOn >= 1 and nOn < landN {
          set landN to nOn.
          evt("WARNING: only " + nOn + " of 3 engines burn.").
        }
        // the engines burn: the simulation now uses their real thrust
        if nOn >= 1 { set land3Sim to LAND_3_FRAC. }
      }
      local lowNow is hNow <= 80 or vd <= 25.
      if landN = 1 or lowNow or oneOk or spd < 60 {
        set landN to 1.
        if ctrEng:thrust > 1 {
          for e in sideEngs { if e:ignition { e:shutdown(). } }
        }
        set thr to lever(fPlan).
        if ctrEng:thrust > 1 { rollCtl(false). }
        evt("Side engines off at " + round(spd) + " m/s; " + round(hNow) + " m. Centre engine at " + round(fPlan * 100) + " %.").
      }
    }

    // the centre engine did not start: use the two side engines
    if not spare and time:seconds - tL > 4.5 and engThrust() < 1 {
      set spare to true.
      if land1 {
        set land1 to false.
        set tL3 to time:seconds.
      }
      if ownSteer {
        set ownSteer to false.
        pointStop().
        lock steering to lookdirup(steerVec, ship:facing:topvector).
      }
      for e in sideEngs { e:activate(). }
      evt("WARNING: no thrust. Side engines on.").
    }

    // steering
    if spd > 60 and hNow > 150 {
      // Tilt the thrust to move the landing point. The simulation gives the
      // horizontal travel. A straight line was wrong by 1.7 km on the third flight.
      local ev4 is horiz(tgtVec()) - unit(horiz(vs)) * simReach.
      // centre engine only: the fall simulation with its thrust gives the landing point
      if land1 {
        fallUpdate().
        set ev4 to aeroErr().
      }
      // A tilted stage gets two side forces: the thrust pushes to the side of the
      // top, and the air pushes to the opposite side. At high dynamic pressure
      // the air is the stronger one (fourth flight: the tilt to the target made
      // the stage fall 2 km short). Between the two limits there is no tilt.
      // Dogleg. A tilted stage gets two side forces: the thrust pushes to the
      // side of the top, and the air pushes to the opposite side. Flights 16
      // and 17 measured the air: about LAND_AERO_K kN for each radian and kPa.
      // The stronger force gives the direction of the tilt. With three engines
      // the thrust is the stronger one below about 100 kPa; with the centre
      // engine, below about 25 kPa.
      set bbEv to ev4.
      local qK is max(0.1, ship:q * constant:atmtokpa).
      local fT is engThrust().
      local fA is LAND_AERO_K * qK.
      local eff is (fT - fA) / max(1, max(fT, fA)).
      local tiltMax is min(LAND_DOG_TILT, LAND_AOA_Q / qK).
      if abs(eff) < 0.2 {
        set steerVec to retro().
      } else {
        local k4 is clampN(ev4:mag / LAND_GAIN_DIST, 0, 1) * tan(tiltMax).
        if eff < 0 { set k4 to -k4. }
        set steerVec to (retro() + unit(ev4) * k4):normalized.
      }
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
      evt("Landing legs out.").
    }
    if legsOut and tLegs > 0 and time:seconds - tLegs > 4.5 {
      set bnd to ship:bounds.
      set tLegs to 0.
    }

    // touchdown
    set tdSpeed to vd.
    if ship:status = "LANDED" or ship:status = "SPLASHED" or hNow < 0.4 { break. }
    if time:seconds - tL > 5 and vd < -0.5 and hNow < 6 { break. }
    // The fin controller keeps the integral term of the descent. Flights 21
    // to 23: a term that did not change pushed the stage 100 m across the
    // track in 5 s. Thus the term follows the error, as in the descent.
    if ownSteer {
      local tNowI is time:seconds.
      local dtI2 is min(0.5, tNowI - aeroIntT).
      local eI2 is steerVec - ship:facing:vector.
      if vdot(aeroInt, eI2) < 0 { set aeroInt to aeroInt * max(0, 1 - dtI2 / AERO_INT_TAU). }
      set aeroInt to aeroInt + eI2 * AERO_INT * dtI2.
      if aeroInt:mag > 0.2 { set aeroInt to aeroInt:normalized * 0.2. }
      set aeroIntT to tNowI.
      set steerVec to (steerVec + aeroInt):normalized.
    }
    steerTick(not ownSteer).
    showErr(horiz(tgtVec())).
    wait 0.
  }
  shutAll().
  set ship:control:pilotmainthrottle to 0.
  set steerVec to ship:up:vector.
  steerTick(true).
  dispPhase("TOUCHDOWN").
  evt("Cut-off at " + round(tdSpeed, 1) + " m/s, " + round(horiz(tgtVec()):mag) + " m from the point.").
  wait 5.
  if mjOn { addons:mj:smartass:off(). }
  unlock steering.
  unlock throttle.
  set ship:control:neutralize to true.
  rcs off.
  steeringmanager:resettodefault().
  dispPhase("LANDING SCRIPT COMPLETE").
  evt("Status: " + ship:status + ". Propellant " + round(propT(), 1) + " t.").
  set landT to 0.
  landDraw(horiz(tgtVec())).
  // A key that stays in the input buffer gives a syntax error ("EOF") in
  // the terminal after the script ends (flight 19).
  terminal:input:clear().
}
