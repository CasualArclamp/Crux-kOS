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
global PT_MINCMD is 0.    // a command that is not zero is this large or larger (for thrusters that are on or off)
global PT_RATE_DEAD is 0. // deg/s: no command for a rate error smaller than this
global PT_ACC is 0.       // deg/s2: more than 0 sets the pulse mode, for strong thrusters that are on or off.
                          // The value is the turn acceleration at full command; the controller corrects it in use.
global PT_AVG is 0.        // s: more than 0: measure the turn rate across this time. Use it when the
                          // control part wobbles on the vessel: the wobble then has no effect.
global PT_SETTLE is 0.3.  // s: pulse mode: no new pulse on an axis for this long after a pulse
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
global ptF is ship:facing:vector.
global ptU is ship:facing:topvector.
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
  set ptPulseEnd to list(0, 0, 0).
  set ptQuiet to list(0, 0, 0).
  set ptPulseDur to list(0, 0, 0).
  ptHist:clear().
}
function pointRate {
  // deg/s: the measured turn rate, all axes
  return sqrt(ptRate[0] ^ 2 + ptRate[1] ^ 2 + ptRate[2] ^ 2).
}
function pointStop {
  set ship:control:pitch to 0.
  set ship:control:yaw to 0.
  set ship:control:roll to 0.
}
global ptBand is PT_BAND.
global ptHist is list().       // attitude samples for the average: list(time, nose vector, top vector)
global ptTrace is list().      // record of each control step, for a fault search
global ptTraceOn is false.
global ptSasSeen is 0.         // number of steps that found the SAS on
function pointTraceDump {
  // writes the record to a file, 40 steps in each write
  parameter fileName.
  log "t,dt,total,rate_pitch,rate_yaw,rate_roll,cmd_pitch,cmd_yaw,cmd_roll,spin,sas_seen" to fileName.
  local buf is "".
  local cnt is 0.
  for trLine in ptTrace {
    if cnt > 0 { set buf to buf + char(10). }
    set buf to buf + trLine.
    set cnt to cnt + 1.
    if cnt >= 40 {
      log buf to fileName.
      set buf to "".
      set cnt to 0.
    }
  }
  if cnt > 0 { log buf to fileName. }
  ptTrace:clear().
}
global ptPulseEnd is list(0, 0, 0).
global ptQuiet is list(0, 0, 0).
global ptSign is list(0, 0, 0).
global ptPulseW is list(0, 0, 0).
global ptPulseDur is list(0, 0, 0).
global ptAcc is list(0, 0, 0).
function ptPulse {
  // Pulse mode. A command acts one or two physics steps late. A controller that
  // corrects in each step then fires in both directions without end. This one
  // calculates the length of one full-thrust pulse, fires it, and waits.
  parameter k, want, wNow, errAbs.
  local now is time:seconds.
  if now < ptPulseEnd[k] { return ptSign[k]. }
  if now < ptQuiet[k] { return 0. }
  if ptAcc[k] <= 0 { set ptAcc[k] to PT_ACC. }
  // learn the acceleration from the last long pulse
  if ptPulseDur[k] >= 0.2 {
    local meas is abs(wNow - ptPulseW[k]) / ptPulseDur[k].
    set ptAcc[k] to max(0.3, min(40, 0.6 * ptAcc[k] + 0.4 * meas)).
  }
  set ptPulseDur[k] to 0.
  if errAbs < 0.3 and abs(wNow) < 0.03 { return 0. }
  local ee is want - wNow.
  if abs(ee) < PT_RATE_DEAD { return 0. }
  local dur is min(1, abs(ee) / ptAcc[k]).
  set ptSign[k] to 1.
  if ee < 0 { set ptSign[k] to -1. }
  set ptPulseEnd[k] to now + dur - 0.01.
  set ptQuiet[k] to now + dur + PT_SETTLE.
  set ptPulseW[k] to wNow.
  set ptPulseDur[k] to dur.
  return ptSign[k].
}
function ptCmd {
  // control command from the wanted turn rate and the turn rate now (deg/s)
  parameter want, wNow, errAbs, k is 0.
  if PT_ACC > 0 { return ptPulse(k, want, wNow, errAbs). }
  // the rate dead band must be smaller than PT_WARP_RATE, or the stage never becomes still
  if errAbs < 0.3 and abs(wNow) < 0.012 { return 0. }
  if abs(want - wNow) < PT_RATE_DEAD { return 0. }
  local cmd is (want - wNow) / ptBand.
  if abs(cmd) < PT_DEAD { return 0. }
  if abs(cmd) < PT_MINCMD {
    if cmd > 0 { return PT_MINCMD. }
    return -PT_MINCMD.
  }
  return max(-1, min(1, cmd)).
}
function pointStep {
  // Turn the nose to "vec" on the shortest way, at PT_RATE or less.
  // The turn rates come from the movement of the body axes between two calls:
  //   ptRate[0] the nose moves to the top side        (pitch up),   deg/s
  //   ptRate[1] the nose moves to the right side      (yaw right),  deg/s
  //   ptRate[2] the top side moves to the right side  (roll right), deg/s
  // An earlier version made the pitch and yaw errors with two arctan2 angles.
  // Those angles jump between +180 and -180 when the target is behind the
  // stage: on a 127 deg turn the stage reached 16 deg/s and tumbled.
  parameter vec, topRef.
  set ptVec to vec.
  set ptTop to topRef.
  if ptFallback { return. }
  local now is time:seconds.
  local dt is now - ptPrevT.
  if ptPrevT > 0 and dt <= 0 { return. }
  local fc is ship:facing.
  local fv is fc:vector.
  local tp is fc:topvector.
  local st is fc:starvector.
  // a slow loop gets less gain, or a light satellite oscillates
  set ptBand to PT_BAND.
  if ptPrevT > 0 and dt < 1 { set ptBand to PT_BAND * max(1, dt / 0.06). }
  if ptPrevT > 0 and dt < 1 {
    local dF is (fv - ptF) / dt.
    local dU is (tp - ptU) / dt.
    local kk is constant:radtodeg.
    set ptRate[0] to 0.5 * ptRate[0] + 0.5 * vdot(dF, tp) * kk.
    set ptRate[1] to 0.5 * ptRate[1] + 0.5 * vdot(dF, st) * kk.
    set ptRate[2] to 0.5 * ptRate[2] + 0.5 * vdot(dU, st) * kk.
  } else {
    set ptRate to list(0, 0, 0).
  }
  if PT_AVG > 0 {
    ptHist:add(list(now, fv, tp)).
    until ptHist:length < 3 or now - ptHist[1][0] < PT_AVG { ptHist:remove(0). }
    local span is now - ptHist[0][0].
    if span >= PT_AVG * 0.8 and span < PT_AVG * 3 {
      local kk2 is constant:radtodeg / span.
      local dF2 is fv - ptHist[0][1].
      set ptRate[0] to vdot(dF2, tp) * kk2.
      set ptRate[1] to vdot(dF2, st) * kk2.
      set ptRate[2] to vdot(tp - ptHist[0][2], st) * kk2.
    }
  }
  set ptPrevT to now.
  set ptF to fv.
  set ptU to tp.

  local tv is vec:normalized.
  local total is vang(tv, fv).
  // direction of the turn in the plane across the nose
  local ex is vdot(tv, st).
  local ey is vdot(tv, tp).
  local sn is sqrt(ex * ex + ey * ey).
  if total > 90 and sn < 0.05 {
    // the target is directly behind: all directions are equal, turn the nose to the top side
    set ex to 0.
    set ey to 1.
    set sn to 1.
  } else if sn < 0.000001 {
    // exactly on the target
    set ex to 0.
    set ey to 0.
    set sn to 1.
  }
  local wd is min(PT_RATE, total / PT_TAU).
  set ship:control:pitch to ptCmd(wd * ey / sn, ptRate[0], total * abs(ey) / sn, 0).
  set ship:control:yaw to ptCmd(wd * ex / sn, ptRate[1], total * abs(ex) / sn, 1).
  // roll: far from the target only stop the roll rate
  local errR is arctan2(vdot(topRef, st), vdot(topRef, tp)).
  if total > 20 { set ship:control:roll to ptCmd(0, ptRate[2], 0, 2). }
  else { set ship:control:roll to ptCmd(max(-PT_RATE, min(PT_RATE, errR / PT_TAU)), ptRate[2], abs(errR), 2). }

  // the SAS works against this controller: keep it off
  if sas {
    sas off.
    set ptSasSeen to ptSasSeen + 1.
  }
  if ptTraceOn and ptTrace:length < 6000 {
    ptTrace:add(round(now, 2) + "," + round(dt, 3) + "," + round(total, 2) + "," + round(ptRate[0], 3) + "," + round(ptRate[1], 3) + "," + round(ptRate[2], 3)
      + "," + ship:control:pitch + "," + ship:control:yaw + "," + ship:control:roll + "," + round(ship:angularvel:mag * constant:radtodeg, 3) + "," + ptSasSeen).
  }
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
