// lib_blackbox.ks - black box recorder for a flight script.
//
// It writes one CSV line each second to 0:/logs/<tag>_<vessel>_<time>.csv.
// It also writes a line for each event, with the event text in the last column.
// It writes only while the vessel has a connection to the archive.
//
// Use:  runoncepath("0:/lib_blackbox.ks").
//   boxStart("launch").     Start a new file. Call it one time.
//   boxStep().              Call it in each loop. It writes at most one line each BOX_PERIOD.
//   boxEvent("text").       Write a line now, with this text.
// lib_display.ks calls boxStep and boxEvent from dispDraw, dispPhase and dispLog.
// Licence: GPL-3.0-or-later.

@lazyglobal off.

global BOX_PERIOD is 1.       // s between two lines
global boxOn is false.
global boxFile is "".
global boxT0 is 0.
global boxLast is 0.
global boxPhase is "".

function boxOk {
  return boxOn and boxFile:length > 0 and homeconnection:isconnected.
}
function boxStart {
  parameter tag.
  if boxOn { return. }
  if not homeconnection:isconnected { return. }
  set boxFile to "0:/logs/" + tag + "_" + ship:name:replace(" ", "_") + "_" + round(time:seconds) + ".csv".
  set boxT0 to time:seconds.
  set boxOn to true.
  log "t,ut,phase,status,stage,alt_m,apo_km,per_km,inc,lat,lng,v_orb,v_srf,vspd,pitch,hdg,aim_err,spin_dps,ctl_pitch,ctl_yaw,ctl_roll,ctl_fore,rcs,mass_t,thrust_kn,avail_kn,q_kpa,warp,ec,event" to boxFile.
  boxRow("Recorder start: " + ship:name:replace(",", ";")).
}
function boxRow {
  parameter evTxt.
  if not boxOk() { return. }
  local fc is ship:facing.
  local upV is ship:up:vector.
  local eastV is vcrs(upV, ship:north:vector).
  local hdgNow is arctan2(vdot(fc:vector, eastV), vdot(fc:vector, ship:north:vector)).
  if hdgNow < 0 { set hdgNow to hdgNow + 360. }
  // angle to the last direction that lib_point.ks got; -1 = that library is not in use
  local aimErr is -1.
  if defined ptVec { set aimErr to vang(ptVec, fc:vector). }
  local rcsTxt is 0.
  if rcs { set rcsTxt to 1. }
  local ctl is ship:control.
  log "" + round(time:seconds - boxT0, 1) + "," + round(time:seconds) + "," + boxPhase + "," + ship:status + "," + stage:number
    + "," + round(ship:altitude) + "," + round(ship:apoapsis / 1000, 2) + "," + round(ship:periapsis / 1000, 2)
    + "," + round(ship:orbit:inclination, 3) + "," + round(ship:latitude, 3) + "," + round(ship:longitude, 3)
    + "," + round(ship:velocity:orbit:mag, 1) + "," + round(ship:velocity:surface:mag, 1) + "," + round(ship:verticalspeed, 1)
    + "," + round(90 - vang(upV, fc:vector), 2) + "," + round(hdgNow, 2) + "," + round(aimErr, 2)
    + "," + round(ship:angularvel:mag * constant:radtodeg, 3)
    + "," + round(ctl:pitch, 2) + "," + round(ctl:yaw, 2) + "," + round(ctl:roll, 2) + "," + round(ctl:fore, 2) + "," + rcsTxt
    + "," + round(ship:mass, 3) + "," + round(ship:thrust, 1) + "," + round(ship:availablethrust, 1)
    + "," + round(ship:q * constant:atmtokpa, 2) + "," + kuniverse:timewarp:rate + "," + round(ship:electriccharge)
    + "," + evTxt to boxFile.
}
function boxStep {
  if not boxOn { return. }
  if time:seconds - boxLast < BOX_PERIOD { return. }
  set boxLast to time:seconds.
  boxRow("").
}
function boxEvent {
  parameter txt.
  if not boxOn { return. }
  local clean is ("" + txt):replace(",", ";").
  if clean:startswith("PHASE ") { set boxPhase to clean:substring(6, clean:length - 6). }
  boxRow(clean).
}
