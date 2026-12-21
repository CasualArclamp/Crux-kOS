// rcstest.ks: measures what each RCS command does on this vessel.
// It fires each command for 1 s, records the change of turn rate and of velocity,
// then fires the opposite command to stop the movement.
// The result goes to 0:/logs/rcstest_<time>.txt. Run it in orbit with no warp.
@lazyglobal off.
local outFile is "0:/logs/rcstest_" + round(time:seconds) + ".txt".
local mu is ship:body:mu.
function gravNow {
  local bp is ship:body:position.
  return bp:normalized * (mu / bp:sqrmagnitude).
}
function setCtl {
  parameter cp, cy, cr, cf, ct, cs.
  set ship:control:pitch to cp.
  set ship:control:yaw to cy.
  set ship:control:roll to cr.
  set ship:control:fore to cf.
  set ship:control:top to ct.
  set ship:control:starboard to cs.
}
function pulse {
  parameter label, cp, cy, cr, cf, ct, cs.
  local fc is ship:facing.
  local fv is fc:vector.
  local tp is fc:topvector.
  local st is fc:starvector.
  local w0 is ship:angularvel.
  local v0 is ship:velocity:orbit.
  local g0 is gravNow().
  local m0 is ship:mass.
  local t0 is time:seconds.
  setCtl(cp, cy, cr, cf, ct, cs).
  wait 1.
  setCtl(0, 0, 0, 0, 0, 0).
  wait 0.
  local dt is time:seconds - t0.
  local dw is (ship:angularvel - w0) * constant:radtodeg.
  local dv is ship:velocity:orbit - v0 - (g0 + gravNow()) * 0.5 * dt.
  local used is (m0 - ship:mass) * 1000.
  local txt is label + ": dt " + round(dt, 2)
    + " | turn rate change deg/s about star " + round(vdot(dw, st), 3) + " top " + round(vdot(dw, tp), 3) + " fore " + round(vdot(dw, fv), 3)
    + " | dv m/s fore " + round(vdot(dv, fv), 4) + " top " + round(vdot(dv, tp), 4) + " star " + round(vdot(dv, st), 4)
    + " | kg " + round(used, 3).
  print txt.
  log txt to outFile.
  // stop the movement with the opposite command
  setCtl(-cp, -cy, -cr, -cf, -ct, -cs).
  wait dt.
  setCtl(0, 0, 0, 0, 0, 0).
  wait 1.
}
clearscreen.
print "RCS test: about 40 s. Do not warp.".
kuniverse:timewarp:cancelwarp().
unlock steering.
sas off.
rcs on.
setCtl(0, 0, 0, 0, 0, 0).
wait 1.
log "Vessel " + ship:name + ", mass " + round(ship:mass, 4) + " t" to outFile.
pulse("no command   ", 0, 0, 0, 0, 0, 0).
pulse("pitch +1     ", 1, 0, 0, 0, 0, 0).
pulse("pitch +0.4   ", 0.4, 0, 0, 0, 0, 0).
pulse("pitch +0.1   ", 0.1, 0, 0, 0, 0, 0).
pulse("pitch -1     ", -1, 0, 0, 0, 0, 0).
pulse("yaw +1       ", 0, 1, 0, 0, 0, 0).
pulse("yaw -1       ", 0, -1, 0, 0, 0, 0).
pulse("roll +1      ", 0, 0, 1, 0, 0, 0).
pulse("fore +1      ", 0, 0, 0, 1, 0, 0).
pulse("fore +0.3    ", 0, 0, 0, 0.3, 0, 0).
pulse("fore -1      ", 0, 0, 0, -1, 0, 0).
pulse("top +1       ", 0, 0, 0, 0, 1, 0).
pulse("starboard +1 ", 0, 0, 0, 0, 0, 1).
set ship:control:neutralize to true.
rcs off.
log "Pulses complete." to outFile.
print "Pulses complete. Thruster list:".
// the thruster parts (this part can stop on an old kOS version: the pulses are then recorded already)
local rl is list().
list rcs in rl.
for th in rl {
  local rel is th:position.
  local txt is th:name + " | pos fore " + round(vdot(rel, ship:facing:vector), 2) + " top " + round(vdot(rel, ship:facing:topvector), 2) + " star " + round(vdot(rel, ship:facing:starvector), 2).
  log txt to outFile.
  for tv in th:thrustvectors {
    log "   nozzle thrust dir: fore " + round(vdot(tv, ship:facing:vector), 2) + " top " + round(vdot(tv, ship:facing:topvector), 2) + " star " + round(vdot(tv, ship:facing:starvector), 2) to outFile.
  }
}
log "Thruster list complete." to outFile.
print "Complete. File: " + outFile.
