// lib_point.ks - attitude control with RCS for a stage that coasts.
//
// The kOS steering overshoots with strong RCS on a light stage. This controller
// limits the turn rate and brakes before the target, thus it does not overshoot.
//
// Use:  runoncepath("0:/lib_point.ks").
//   pointInit().               Start. It unlocks the kOS steering.
//   pointStep(vec, topRef).    Call it in a loop with "wait 0.".
//   pointStop().               Stop. The rotation controls go to zero.
//   pointCoastStart().         Start a coast to a burn (in place of pointInit).
//   pointWarp(vec, tEnd).      Call it after pointStep. When the stage points within
//                              PT_WARP_ANGLE and does not turn, it warps to PT_WARP_LEAD s before tEnd.
//
// Safety: if the pointing error grows, the controller gives control to the kOS steering.

@lazyglobal off.

global PT_RATE is 4.      // deg/s: maximum turn rate
global PT_TAU is 5.       // s: time constant of the approach
global PT_BAND is 0.4.    // deg/s: rate error that gives full control
global PT_DEAD is 0.03.   // smallest control command; a larger value keeps the RCS quiet
global PT_WARP_ANGLE is 0.5.   // deg: pointing error that permits the warp
global PT_WARP_LEAD is 10.     // s: the warp stops this long before the end time
global PT_WARP_RATE is 0.1.    // deg/s: the stage must turn slower than this, on all axes
global PT_WARP_HOLD is 2.      // s: angle and rate must stay good for this long
global PT_PREWARP is 240.      // s: a long coast warps first to this time before the end
global ptWarped is false.
global ptPreWarped is false.
global ptGoodT is -1.
global ptCoastT0 is 0.
global ptPrevT is 0.
global ptPrevE is list(0, 0, 0).
global ptRate is list(0, 0, 0).
global ptStartT is 0.
global ptStartErr is -1.
global ptFallback is false.
global ptVec is ship:facing:vector.
global ptTop is ship:facing:topvector.

function pointInit {
  unlock steering.
  sas off.
  set ptPrevT to 0.
  set ptRate to list(0, 0, 0).
  set ptStartT to time:seconds.
  set ptStartErr to -1.
  set ptFallback to false.
}
function pointStop {
  set ship:control:pitch to 0.
  set ship:control:yaw to 0.
  set ship:control:roll to 0.
}
function ptAxis {
  // control command from the angle error (deg) and its rate (deg/s)
  parameter err, rate.
  // the rate dead band must be smaller than PT_WARP_RATE, or the stage never becomes still
  if abs(err) < 0.3 and abs(rate) < 0.012 { return 0. }
  local cmd is (max(-PT_RATE, min(PT_RATE, err / PT_TAU)) + rate) / PT_BAND.
  if abs(cmd) < PT_DEAD { return 0. }
  return max(-1, min(1, cmd)).
}
function pointStep {
  parameter vec, topRef.
  set ptVec to vec.
  set ptTop to topRef.
  if ptFallback { return. }
  local now is time:seconds.
  local dt is now - ptPrevT.
  if ptPrevT > 0 and dt <= 0 { return. }
  local fc is ship:facing.
  local tv is vec:normalized.
  local total is vang(tv, fc:vector).
  local ez is vdot(tv, fc:vector).
  local errs is list(
    arctan2(vdot(tv, fc:topvector), ez),
    arctan2(vdot(tv, fc:starvector), ez),
    arctan2(vdot(topRef, fc:starvector), vdot(topRef, fc:topvector))).
  from { local k is 0. } until k > 2 step { set k to k + 1. } do {
    if ptPrevT > 0 and dt < 1 and abs(errs[k] - ptPrevE[k]) < 90 {
      set ptRate[k] to 0.7 * ptRate[k] + 0.3 * (errs[k] - ptPrevE[k]) / dt.
    } else {
      set ptRate[k] to 0.
    }
  }
  set ptPrevT to now.
  set ptPrevE to errs.
  set ship:control:pitch to ptAxis(errs[0], ptRate[0]).
  set ship:control:yaw to ptAxis(errs[1], ptRate[1]).
  // far from the target: only stop the roll rate
  if total > 20 { set ship:control:roll to ptAxis(0, ptRate[2]). }
  else { set ship:control:roll to ptAxis(errs[2], ptRate[2]). }

  // safety: the error must not grow
  if ptStartErr < 0 { set ptStartErr to total. }
  if now - ptStartT > 25 and total > ptStartErr + 20 {
    set ptFallback to true.
    pointStop().
    lock steering to lookdirup(ptVec, ptTop).
  }
}
function pointCoastStart {
  set ptWarped to false.
  set ptPreWarped to false.
  set ptGoodT to -1.
  set ptCoastT0 to time:seconds.
  pointInit().
}
function pointWarp {
  parameter vec, tEnd.
  if ptWarped or tEnd - time:seconds < PT_WARP_LEAD + 30 { return. }
  // long coast: warp immediately, then point near the burn
  if not ptPreWarped {
    set ptPreWarped to true.
    if tEnd - time:seconds > PT_PREWARP + 300 {
      pointStop().
      dispLog("Warp to " + round(PT_PREWARP / 60) + " min before the burn.").
      kuniverse:timewarp:warpto(tEnd - PT_PREWARP).
      until time:seconds >= tEnd - PT_PREWARP { dispDraw(). wait 0.5. }
      wait until kuniverse:timewarp:issettled.
      set ptCoastT0 to time:seconds.
      set ptGoodT to -1.
      pointInit().
      return.
    }
  }
  local lead is PT_WARP_LEAD.
  // the real turn rate of the vessel, all axes together
  local spin is ship:angularvel:mag * constant:radtodeg.
  local good is vang(vec, ship:facing:vector) < PT_WARP_ANGLE and spin < PT_WARP_RATE.
  if not good { set ptGoodT to -1. }
  else if ptGoodT < 0 { set ptGoodT to time:seconds. }
  local ok is good and time:seconds - ptGoodT >= PT_WARP_HOLD.
  local errNow is vang(vec, ship:facing:vector).
  dispSet("A", "POINT " + round(errNow, 2) + " deg " + round(spin, 2) + " deg/s").
  // near the target for 45 s but the thrusters do not let it rest: warp
  if not ok and time:seconds - ptCoastT0 > 45 and errNow < 2 and spin < 0.5 { set ok to true. }
  // no stable pointing after 2 minutes: warp, but keep 2 minutes to point again
  if not ok and time:seconds - ptCoastT0 > 120 and tEnd - time:seconds > 180 {
    set ok to true.
    set lead to 120.
  }
  if not ok { return. }
  set ptWarped to true.
  pointStop().
  dispLog("Error " + round(vang(vec, ship:facing:vector), 2) + " deg, rate " + round(spin, 3) + " deg/s. Warp.").
  kuniverse:timewarp:warpto(tEnd - lead).
  until time:seconds >= tEnd - lead { dispDraw(). wait 0.5. }
  wait until kuniverse:timewarp:issettled.
  pointInit().
}
