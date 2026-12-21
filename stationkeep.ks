// stationkeep.ks - station keeping for a satellite in geostationary orbit.
//
// The script runs on the satellite. It moves the satellite to a slot on the
// equator and holds it there, with small RCS burns along the orbit.
//   1. You type the slot longitude, for example 150E.
//   2. Far from the slot, the script sets a drift rate to the slot.
//   3. Near the slot, it holds the longitude in the box.
//   4. Burns at the apogee and the perigee also make the orbit circular.
// It does not control the inclination.
// The display shows the slot box: longitude against latitude, with the path
// of the last day.
//
// Use:  switch to 0.  run stationkeep.      or  runpath("0:/stationkeep.ks", "150E").
// Keys: W warp to the next burn, S new slot, P pause, Q quit.
// Documents: docs/STATIONKEEP.md in the repository.
// Licence: GPL-3.0-or-later.

@lazyglobal off.
parameter slotArg is "".

// ---------------- settings ----------------
local BOX_DEG is 0.1.             // deg: half-width of the slot box
local DRIFT_MAX is 5.             // deg/day: largest drift rate on the way to the slot
local TAU_DAYS is 2.              // days: time constant of the approach to the slot
local DV_MIN is 0.02.             // m/s: no burn smaller than this
local DV_DRIFT is 0.1.            // m/s: no smaller burn while the satellite is more than 1 deg from the slot
local ENG_MIN_DV is 1.0.          // m/s: larger burns use the engines, if the satellite has engines
local ENG_TAIL is 0.3.            // m/s: the RCS thrusters make the end of an engine burn
local E_SMALL is 0.0002.          // below this the orbit is circular: the apsides have no stable position
local BURN_LEAD is 240.           // s: the warp stops this long before a burn
local AIM_OK is 2.                // deg: pointing error that permits thrust
local HIST_STEP is 600.           // s: time between two points of the path
local HIST_MAX is 144.            // points of the path: 144 x 600 s = one day
local PLOT_W is 29.               // columns of the plot
local PLOT_H is 9.                // rows of the plot

runoncepath("0:/lib_point.ks").
runoncepath("0:/lib_blackbox.ks").
set BOX_PERIOD to 600.            // black box: one line each 10 minutes
set config:ipu to 2000.

local mu is body:mu.
local tRot is body:rotationperiod.
local aGeo is (mu * (tRot / (2 * constant:pi)) ^ 2) ^ (1 / 3).

// ---------------- helper functions ----------------
function wrapDeg {
  parameter x.
  until x <= 180 { set x to x - 360. }
  until x > -180 { set x to x + 360. }
  return x.
}
function parseSlot {
  // "150E", "34.5W", "150" or "-34.5" to degrees east. 999 = not a longitude.
  parameter txt.
  local u is ("" + txt):trim:toupper.
  local sg is 1.
  if u:endswith("W") { set sg to -1. set u to u:substring(0, u:length - 1):trim. }
  else if u:endswith("E") { set u to u:substring(0, u:length - 1):trim. }
  if u:length = 0 { return 999. }
  local deg is u:tonumber(999).
  if abs(deg) > 360 { return 999. }
  return wrapDeg(sg * deg).
}
function fmtSlot {
  parameter x, dec.
  if x < 0 { return fmtNum(-x, dec) + " W". }
  return fmtNum(x, dec) + " E".
}
function fmtNum {
  // number with a fixed count of decimals
  parameter x, dec.
  // made from whole numbers: kOS shows a very small number as 1E-05
  local pow10 is 10 ^ dec.
  local n is round(abs(x) * pow10).
  local s is "" + floor(n / pow10).
  if dec > 0 { set s to s + "." + ("" + round(mod(n, pow10))):padleft(dec):replace(" ", "0"). }
  if x < 0 and n > 0 { set s to "-" + s. }
  return s.
}
function fmtSigned {
  parameter x, dec.
  if x >= 0 { return "+" + fmtNum(x, dec). }
  return fmtNum(x, dec).
}
function fmtTime {
  parameter secs.
  local s is max(0, round(secs)).
  local d is floor(s / 86400).
  local h is floor(mod(s, 86400) / 3600).
  local m is floor(mod(s, 3600) / 60).
  local hh is ("" + h):padleft(2):replace(" ", "0").
  local mm is ("" + m):padleft(2):replace(" ", "0").
  local ss is ("" + mod(s, 60)):padleft(2):replace(" ", "0").
  if d > 0 { return "" + d + "d " + hh + ":" + mm. }
  return hh + ":" + mm + ":" + ss.
}
function meanLng {
  // longitude without the daily movement that the eccentricity gives
  local o is ship:orbit.
  local ec is o:eccentricity.
  local nu is o:trueanomaly.
  local eAn is 2 * arctan2(sqrt(1 - ec) * sin(nu / 2), sqrt(1 + ec) * cos(nu / 2)).
  local mAn is eAn - ec * sin(eAn) * constant:radtodeg.
  return wrapDeg(ship:longitude - wrapDeg(nu - mAn)).
}
function driftRate {
  // deg/day to the east
  return (360 / ship:orbit:period - 360 / tRot) * 86400.
}
function hydrazine {
  for res in ship:resources { if res:name = "Hydrazine" { return res:amount. } }
  return 0.
}
function niceScale {
  parameter x.
  for s in list(0.1, 0.2, 0.5, 1, 2, 5, 10, 20, 45, 90, 180) { if x <= s { return s. } }
  return 180.
}

// ---------------- state ----------------
local slot is 0.
local paused is false.
local running is true.
local modeTxt is "START".
local planKind is 0.              // 0 = no burn, 1 = at an apsis, 2 = now
local tBurn is -1.
local burnDv is 0.
local burnTxt is "".
local tSkip is 0.                 // no apsis burn before this time
local tEval is 0.                 // no "now" burn before this time
local accEst is 0.1.              // m/s2: RCS acceleration, measured in each burn
local hist is list().
local tHist is 0.
local logLines is list().
local tStart is time:seconds.
local totalDv is 0.
local autoWarp is false.           // W: warp again after each burn, until the satellite is in the box
local tWarpTo is 0.
local burnStage is 0.             // 0 = no burn, 1 = the satellite points, 2 = thrust
local burnPlan is 0.              // m/s of the burn in work
local burnDone is 0.              // m/s done
local burnAim is 0.               // deg: pointing error
local burnGo is 0.                // time of the thrust start

function logMsg {
  parameter txt.
  logLines:add(fmtTime(time:seconds - tStart) + " " + txt).
  until logLines:length <= 5 { logLines:remove(0). }
  boxEvent(txt).
}

// ---------------- questions ----------------
clearscreen.
set terminal:width to 50.
set terminal:height to 32.
print "=== Crux-OS: station keeping ===".
print "Vessel: " + ship:name.
print "Longitude now: " + fmtSlot(ship:longitude, 2).
if abs(ship:orbit:period / tRot - 1) > 0.1 {
  print " ".
  print "This orbit is not near the geostationary orbit.".
  print "Period " + round(ship:orbit:period) + " s, necessary " + round(tRot) + " s.".
  print "No station keeping.".
  set running to false.
}
function askSlot {
  // returns the slot, or the longitude now if the text is empty or not correct
  print "Slot longitude, for example 150E or 34.5W".
  print "(Enter only = hold the longitude now)".
  local s is "".
  local rowN is 6.
  until false {
    print "> " + s + "_   " at (0, rowN).
    local c is terminal:input:getchar().
    if c = terminal:input:enter { break. }
    else if c = terminal:input:backspace {
      if s:length > 0 { set s to s:substring(0, s:length - 1). }
    }
    else { set s to s + c. }
  }
  local val is parseSlot(s).
  if val > 900 { set val to round(meanLng(), 2). }
  return val.
}
if running {
  if parseSlot(slotArg) < 900 { set slot to parseSlot(slotArg). }
  else {
    print " ".
    print " ".
    set slot to askSlot().
  }
  // stop commands that an earlier stopped run left on
  set ship:control:neutralize to true.
  rcs off.
  // a light satellite turns quickly: use a slow turn and a low gain
  set PT_RATE to 2.
  set PT_BAND to 1.5.
  // pulse mode: the thrusters are almost on or off and give about 3 deg/s2
  set PT_ACC to 3.
  set PT_RATE_DEAD to 0.2.
  // the turn rate reading of this satellite wobbles at about 2 Hz: measure across 0.6 s
  set PT_AVG to 0.6.
  set PT_SETTLE to 0.9.
  // stop a spin
  if ship:angularvel:mag * constant:radtodeg > 0.3 {
    print "The satellite turns. Stop the turn.".
    rcs on.
    pointInit().
    local holdVec is ship:facing:vector.
    local holdTop is ship:facing:topvector.
    local tSpin is time:seconds.
    until time:seconds - tSpin > 90 or (time:seconds - tSpin > 3 and ship:angularvel:mag * constant:radtodeg < 0.1) {
      pointStep(holdVec, holdTop).
      wait 0.
    }
    pointStop().
    unlock steering.
    set ship:control:neutralize to true.
    rcs off.
  }
  boxStart("stationkeep").
  boxEvent("PHASE STATION KEEPING").
  logMsg("Slot " + fmtSlot(slot, 2) + ". Error " + fmtSigned(wrapDeg(meanLng() - slot), 2) + " deg.").
  clearscreen.
}

// ---------------- plan ----------------
function planBurn {
  set tBurn to -1.
  set burnDv to 0.
  set planKind to 0.
  set burnTxt to "".
  if paused { return. }
  local o is ship:orbit.
  local sma is o:semimajoraxis.
  local ec is o:eccentricity.
  local vc is sqrt(mu / sma).
  local errL is wrapDeg(meanLng() - slot).
  local rate is driftRate().
  // the drift rate that brings the satellite to the slot
  local want is rate.
  if abs(errL) > 0.3 * BOX_DEG or abs(rate) > 0.3 * BOX_DEG / TAU_DAYS {
    set want to max(-DRIFT_MAX, min(DRIFT_MAX, -errL / TAU_DAYS)).
  }
  local nDes is 2 * constant:pi / tRot + want * constant:degtorad / 86400.
  local aDes is (mu / nDes ^ 2) ^ (1 / 3).
  local dvA is vc * (aDes - sma) / (2 * sma).
  local tNow is time:seconds.
  // far from the slot, a small error of the drift rate is not important
  local dvLimit is DV_MIN.
  if abs(errL) > 1 { set dvLimit to DV_DRIFT. }
  if ec > E_SMALL {
    // half of the correction at each apsis, plus the part that makes the orbit circular:
    // forward at the apogee, backward at the perigee
    local dvE is ec * vc / 4.
    local tA is tNow + eta:apoapsis.
    local tP is tNow + eta:periapsis.
    if tA < tSkip { set tA to tA + o:period. }
    if tP < tSkip { set tP to tP + o:period. }
    set planKind to 1.
    if tA < tP {
      set tBurn to tA.
      set burnDv to dvA / 2 + dvE.
      set burnTxt to "APOGEE".
    } else {
      set tBurn to tP.
      set burnDv to dvA / 2 - dvE.
      set burnTxt to "PERIGEE".
    }
  } else if abs(dvA) >= dvLimit and tNow >= tEval {
    set planKind to 2.
    set tBurn to tNow + BURN_LEAD + 10.
    set burnDv to dvA.
    set burnTxt to "NOW".
  }
}

// ---------------- burn ----------------
function doBurn {
  parameter dv.
  local o is ship:orbit.
  local sma0 is o:semimajoraxis.
  local vc is sqrt(mu / sma0).
  local aTarget is sma0 + 2 * sma0 * dv / vc.
  local sg is 1.
  if dv < 0 { set sg to -1. }
  // a forward burn makes the orbit larger: the satellite then drifts to the west
  local dirTxt is "FORWARD".
  if dv < 0 { set dirTxt to "BACKWARD". }
  set modeTxt to "BURN".
  logMsg("Burn " + fmtNum(abs(dv), 3) + " m/s " + dirTxt + " (" + burnTxt + ").").
  rcs on.
  pointInit().
  local topRef is ship:facing:topvector.
  // engines that point along the satellite axis make the large burns
  local engs is list().
  list engines in engs.
  local useEng is engs:length > 0 and abs(dv) >= ENG_MIN_DV.
  local engThr is 0.
  local accUse is accEst.
  if useEng {
    local engKn is 0.
    for en in engs {
      if not en:ignition { en:activate(). }
      set engKn to engKn + en:possiblethrust.
    }
    if engKn > 0 {
      set accUse to engKn / ship:mass.
      lock throttle to engThr.
      logMsg("Engines: " + engs:length + " with " + fmtNum(engKn, 2) + " kN.").
    } else {
      set useEng to false.
    }
  }
  // start so that the middle of the burn is at the planned time
  local tGo is tBurn - abs(dv) / accUse / 2.
  local tPoint is time:seconds.
  ptTrace:clear().
  set ptTraceOn to true.
  set ptSasSeen to 0.
  local tDraw is 0.
  // the black box records each second in a burn
  local boxSlow is BOX_PERIOD.
  set BOX_PERIOD to 1.
  local aimed is false.
  set burnStage to 1.
  set burnPlan to abs(dv).
  set burnDone to 0.
  set burnGo to tGo.
  until aimed {
    local aim is ship:velocity:orbit * sg.
    pointStep(aim, topRef).
    local angNow is vang(aim, ship:facing:vector).
    set burnAim to angNow.
    local spin is pointRate().
    if angNow < AIM_OK and spin < 0.3 and time:seconds >= tGo { set aimed to true. }
    if time:seconds - tPoint > 300 and time:seconds >= tGo { set aimed to true. }
    // let the command act for one physics step
    wait 0.
    // the display and the black box are slow: a turn command must not stay on while they run.
    // The thrusters give 3 deg/s2, thus a command that stays on for 0.2 s gives a kick of 0.6 deg/s.
    if time:seconds - tDraw > 0.5 {
      pointStop().
      boxStep().
      drawAll().
      set tDraw to time:seconds.
    }
  }
  local t0 is time:seconds.
  local tCheck is t0.
  local aCheck is ship:orbit:semimajoraxis.
  local ok is true.
  local burning is true.
  set burnStage to 2.
  until not burning {
    local aim is ship:velocity:orbit * sg.
    pointStep(aim, topRef).
    // the thrusters give no thrust in a warp
    if kuniverse:timewarp:rate > 1 { kuniverse:timewarp:cancelwarp(). }
    local aNow is ship:orbit:semimajoraxis.
    set burnDone to abs(aNow - sma0) * vc / (2 * sma0).
    set burnAim to vang(aim, ship:facing:vector).
    local dvLeft is sg * (aTarget - aNow) * vc / (2 * sma0).
    if vang(aim, ship:facing:vector) < 5 {
      if useEng and dvLeft > ENG_TAIL {
        set engThr to 1.
        set ship:control:fore to 0.
      } else {
        // less thrust near the end: a small burn then stops at the correct value
        set engThr to 0.
        // not below 30 %: the thrusters give no thrust for a very small command
        set ship:control:fore to max(0.3, min(1, dvLeft / accEst)).
      }
    }
    else {
      // no thrust while the satellite turns: do not count this time in the thrust check
      set engThr to 0.
      set ship:control:fore to 0.
      set tCheck to time:seconds.
      set aCheck to aNow.
    }
    // complete at the target, or 0.003 m/s before it
    if dvLeft <= 0.003 { set burning to false. }
    if time:seconds - tCheck > 20 {
      // the orbit must change, or the thrusters have no propellant or no thrust forward
      if sg * (aNow - aCheck) < 20 {
        set ok to false.
        set burning to false.
      }
      set tCheck to time:seconds.
      set aCheck to aNow.
    }
    if time:seconds - t0 > 3600 { set burning to false. }
    wait 0.
    if time:seconds - tDraw > 0.5 {
      pointStop().
      boxStep().
      drawAll().
      set tDraw to time:seconds.
    }
  }
  set ship:control:fore to 0.
  if useEng {
    set engThr to 0.
    unlock throttle.
    set ship:control:pilotmainthrottle to 0.
    for en in engs { en:shutdown(). }
  }
  pointStop().
  set ship:control:neutralize to true.
  rcs off.
  set BOX_PERIOD to boxSlow.
  set burnStage to 0.
  set ptTraceOn to false.
  if ptSasSeen > 0 { logMsg("The SAS was on " + ptSasSeen + " times. It works against the turn."). }
  pointTraceDump("0:/logs/point_" + round(time:seconds) + ".csv").
  local dvDone is abs(ship:orbit:semimajoraxis - sma0) * vc / (2 * sma0).
  local tUsed is time:seconds - t0.
  set totalDv to totalDv + dvDone.
  if not useEng and tUsed > 5 and dvDone > 1 { set accEst to dvDone / tUsed. }
  if ok {
    logMsg("Burn complete: " + fmtNum(dvDone, 3) + " m/s in " + round(tUsed, 1) + " s.").
  } else {
    set paused to true.
    logMsg("No thrust. Paused. Push P to continue.").
  }
  set tSkip to time:seconds + 900.
  set tEval to time:seconds + 6 * 3600.
  set planKind to 0.
}

// ---------------- display ----------------
function drawAll {
  local errL is wrapDeg(meanLng() - slot).
  local dl is wrapDeg(ship:longitude - slot).
  local la is ship:latitude.
  local rate is driftRate().
  local o is ship:orbit.
  print ("CRUX-OS STATION KEEPING"):padright(32) + ("T+ " + fmtTime(time:seconds - tStart)):padleft(17) at (0, 0).
  print ("SLOT " + fmtSlot(slot, 1) + "  BOX +-" + fmtNum(BOX_DEG, 2) + " deg"):padright(34) + ("MODE: " + modeTxt):padright(15) at (0, 1).

  // the plot: longitude error to the right (east), latitude up
  local xMax is BOX_DEG.
  local yMax is BOX_DEG.
  if abs(dl) > BOX_DEG { set xMax to niceScale(abs(dl) * 1.2). }
  if abs(la) > BOX_DEG { set yMax to niceScale(abs(la) * 1.2). }
  local grid is list().
  local midR is (PLOT_H - 1) / 2.
  local midC is (PLOT_W - 1) / 2.
  from { local rr is 0. } until rr >= PLOT_H step { set rr to rr + 1. } do {
    local cells is list().
    from { local cc is 0. } until cc >= PLOT_W step { set cc to cc + 1. } do {
      if rr = midR and mod(cc, 2) = 0 { cells:add("-"). } else { cells:add(" "). }
    }
    grid:add(cells).
  }
  // the limits of the box, when the plot is wider than the box
  if xMax > BOX_DEG {
    local cb is round(BOX_DEG / xMax * midC).
    if cb >= 1 {
      from { local rr is 0. } until rr >= PLOT_H step { set rr to rr + 1. } do {
        set grid[rr][midC - cb] to "|".
        set grid[rr][midC + cb] to "|".
      }
    }
  }
  set grid[midR][midC] to "+".
  for pt in hist {
    local cx is round((pt[0] / xMax + 1) / 2 * (PLOT_W - 1)).
    local ry is round((1 - pt[1] / yMax) / 2 * (PLOT_H - 1)).
    if cx >= 0 and cx < PLOT_W and ry >= 0 and ry < PLOT_H { set grid[ry][cx] to ".". }
  }
  local cs is max(0, min(PLOT_W - 1, round((dl / xMax + 1) / 2 * (PLOT_W - 1)))).
  local rs is max(0, min(PLOT_H - 1, round((1 - la / yMax) / 2 * (PLOT_H - 1)))).
  set grid[rs][cs] to "O".
  local dashes is "".
  until dashes:length >= PLOT_W { set dashes to dashes + "-". }
  local yDec is 2.
  if yMax >= 10 { set yDec to 0. } else if yMax >= 1 { set yDec to 1. }
  print ("LAT " + fmtSigned(yMax, yDec)):padleft(10) + " +" + dashes + "+" at (0, 3).
  from { local rr is 0. } until rr >= PLOT_H step { set rr to rr + 1. } do {
    local lab is "".
    if rr = midR { set lab to fmtNum(0, yDec). }
    print lab:padleft(10) + " |" + grid[rr]:join("") + "|" at (0, 4 + rr).
  }
  print fmtSigned(-yMax, yDec):padleft(10) + " +" + dashes + "+" at (0, 4 + PLOT_H).
  local xDec is 2.
  if xMax >= 10 { set xDec to 0. } else if xMax >= 1 { set xDec to 1. }
  local xl is fmtSlot(wrapDeg(slot - xMax), xDec).
  local xm is fmtSlot(slot, xDec).
  local xr is fmtSlot(wrapDeg(slot + xMax), xDec).
  local half is floor((PLOT_W + 2) / 2).
  print ("         " + xl:padright(half - floor(xm:length / 2)) + xm):padright(11 + PLOT_W + 2 - xr:length) + xr + "  " at (0, 5 + PLOT_H).

  local rw is 7 + PLOT_H.
  print ("LNG   " + fmtSlot(ship:longitude, 3)):padright(25) + ("DRIFT " + fmtSigned(rate, 3) + " deg/day"):padright(25) at (0, rw).
  print ("MEAN  " + fmtSlot(meanLng(), 3)):padright(25) + ("TO SLOT " + fmtSigned(-errL, 3) + " deg"):padright(25) at (0, rw + 1).
  print ("INC   " + fmtNum(o:inclination, 3) + " deg"):padright(25) + ("ECC   " + fmtNum(o:eccentricity, 5)):padright(25) at (0, rw + 2).
  print ("PERIOD ERR " + fmtSigned(o:period - tRot, 1) + " s"):padright(25) + ("HYDRAZINE " + round(hydrazine(), 1) + " L"):padright(25) at (0, rw + 3).
  local nb is "NEXT BURN  none".
  if burnStage = 1 {
    set nb to "POINTING  error " + fmtNum(burnAim, 1) + " deg  thrust in " + fmtTime(burnGo - time:seconds).
  } else if burnStage = 2 {
    // progress bar of the burn
    local frac is 0.
    if burnPlan > 0 { set frac to max(0, min(1, burnDone / burnPlan)). }
    local bar is "".
    local fill is round(frac * 20).
    until bar:length >= fill { set bar to bar + "#". }
    until bar:length >= 20 { set bar to bar + "-". }
    set nb to "BURN [" + bar + "] " + ("" + round(frac * 100)):padleft(3) + "% " + fmtNum(burnDone, 2) + "/" + fmtNum(burnPlan, 2) + " m/s".
  }
  else if paused { set nb to "PAUSED. Push P to continue.". }
  else if planKind > 0 {
    local dirTxt is "FORWARD".
    if burnDv < 0 { set dirTxt to "BACKWARD". }
    if abs(burnDv) >= DV_MIN { set nb to "NEXT BURN  " + fmtNum(abs(burnDv), 3) + " m/s " + dirTxt + " in " + fmtTime(tBurn - time:seconds). }
    else { set nb to "NEXT CHECK at the " + burnTxt + " in " + fmtTime(tBurn - time:seconds). }
  }
  print nb:padright(50) at (0, rw + 4).
  print ("USED " + fmtNum(totalDv, 2) + " m/s  W warp S slot P pause Q quit"):padright(49) at (0, rw + 5).
  from { local k is 0. } until k >= 5 step { set k to k + 1. } do {
    local s is "".
    if k < logLines:length { set s to logLines[k]. }
    if s:length > 50 { set s to s:substring(0, 50). }
    print s:padright(50) at (0, rw + 7 + k).
  }
}

// ---------------- main loop ----------------
until not running {
  local tNow is time:seconds.
  // the path of the last day
  if tNow - tHist >= HIST_STEP {
    set tHist to tNow.
    hist:add(list(wrapDeg(ship:longitude - slot), ship:latitude)).
    until hist:length <= HIST_MAX { hist:remove(0). }
  }
  if planKind <> 2 { planBurn(). }
  local errL is wrapDeg(meanLng() - slot).
  if paused { set modeTxt to "PAUSED". }
  else if abs(errL) > BOX_DEG { set modeTxt to "DRIFT". }
  else { set modeTxt to "HOLD". }

  // a burn or a check is near: stop the warp
  if planKind > 0 and not paused and tNow >= tBurn - BURN_LEAD {
    if kuniverse:timewarp:rate > 1 {
      kuniverse:timewarp:cancelwarp().
      wait until kuniverse:timewarp:issettled.
    }
    if planKind = 1 { planBurn(). }
    if planKind = 0 or tBurn - time:seconds > BURN_LEAD + 60 {
      // the new plan moved the burn point (the apsides move in an orbit that is almost circular)
      set tSkip to time:seconds + 900.
    } else if time:seconds > tBurn + 600 {
      // a manual warp went past the burn point
      logMsg("Burn point missed. The next one is used.").
      set tSkip to time:seconds + 900.
      set planKind to 0.
    } else if abs(burnDv) >= DV_MIN {
      doBurn(burnDv).
    } else {
      set tSkip to tBurn + 900.
      set tEval to time:seconds + 6 * 3600.
      set planKind to 0.
    }
  }

  // keys
  if terminal:input:haschar {
    local c is terminal:input:getchar():toupper.
    if c = "Q" { set running to false. }
    else if c = "P" {
      set paused to not paused.
      set planKind to 0.
      if paused { logMsg("Paused.").  } else { logMsg("Control on."). }
    }
    else if c = "S" {
      clearscreen.
      print "New slot. Longitude now: " + fmtSlot(ship:longitude, 2).
      print " ".
      print " ".
      print " ".
      set slot to askSlot().
      hist:clear().
      set planKind to 0.
      set tEval to 0.
      clearscreen.
      logMsg("Slot " + fmtSlot(slot, 2) + ". Error " + fmtSigned(wrapDeg(meanLng() - slot), 2) + " deg.").
    }
    else if c = "W" {
      set autoWarp to not autoWarp.
      set tWarpTo to 0.
      if autoWarp { logMsg("Auto warp on. Push W to stop it."). }
      else {
        kuniverse:timewarp:cancelwarp().
        logMsg("Auto warp off.").
      }
    }
  }
  // auto warp: to the next burn, or to the point where the satellite must start to slow down
  if autoWarp and not paused and kuniverse:timewarp:rate <= 1 and kuniverse:timewarp:issettled {
    if tWarpTo > 0 and time:seconds < tWarpTo - 120 {
      // the warp stopped before its end: you stopped it
      set autoWarp to false.
      set tWarpTo to 0.
      logMsg("Auto warp off.").
    } else if abs(errL) <= BOX_DEG and abs(driftRate()) < 0.05 and planKind = 0 {
      set autoWarp to false.
      set tWarpTo to 0.
      logMsg("In the box. Auto warp off.").
    } else {
      local tTo is time:seconds + 6 * 3600.
      if planKind > 0 { set tTo to tBurn - BURN_LEAD - 5. }
      else {
        local rt is driftRate().
        local far is abs(errL) - DRIFT_MAX * TAU_DAYS.
        if errL * rt < 0 and far > 0 and abs(rt) > 0.5 {
          set tTo to max(tTo, time:seconds + far / abs(rt) * 86400 - 3600).
        }
        set tTo to max(tTo, tEval + 5).
      }
      if tTo - time:seconds > 60 {
        set tWarpTo to tTo.
        kuniverse:timewarp:warpto(tTo).
        wait 1.
      } else { set tWarpTo to 0. }
    }
  }
  drawAll().
  boxStep().
  wait 0.25.
}
set ship:control:neutralize to true.
rcs off.
print " ".
print "Station keeping stopped.".
