// lib_display.ks - fixed flight display for the kOS terminal (50 x 36).
//
// Use:  runoncepath("0:/lib_display.ks").
//   dispInit(title).        Draw the frame.
//   dispPhase(text).        Set the flight phase line.
//   dispLog(text).          Add a line to the event list.
//   dispSet(key, text).     Set one of the two free fields: "A" or "B".
//   dispTarget(v, alt).     Set the target mark in the plot (m/s, m).
//   dispDraw().             Update the display. Call it often.

@lazyglobal off.

global dispOn is false.
global dispT is 0.
global dispLines is list().
global dispPhaseTxt is "".
global dispFree is lexicon("A", "", "B", "").
global dispTgtV is 0.
global dispTgtAlt is 0.
// 49: a print to the last column of the bottom row makes the screen scroll
global dispW is 49.
global dispPlotTop is 17.
global dispPlotRows is 10.
global dispPlotCol is 5.
global dispPlotCols is 44.
global dispPlotVmax is 8000.
global dispPlotAmax is 300000.
global dispLogTop is 29.
global dispLogRows is 7.

function dispPad {
  // number with a fixed width, right aligned
  parameter x, dec, width.
  local s is "" + round(x, dec).
  return s:padleft(width).
}
function dispBar {
  parameter frac, width.
  local n is round(max(0, min(1, frac)) * width).
  local s is "".
  from { local k is 0. } until k >= width step { set k to k + 1. } do {
    if k < n { set s to s + "#". } else { set s to s + ".". }
  }
  return "[" + s + "]".
}
function dispClock {
  local t is round(missiontime).
  local h is floor(t / 3600).
  local m is floor((t - h * 3600) / 60).
  local s is t - h * 3600 - m * 60.
  return "T+" + ("" + h):padleft(2):replace(" ", "0") + ":" + ("" + m):padleft(2):replace(" ", "0") + ":" + ("" + s):padleft(2):replace(" ", "0").
}
function dispPlotCell {
  // screen position of a point (speed, altitude); list(col, row) or empty list
  parameter spd, altM.
  if spd < 0 or spd > dispPlotVmax or altM < 0 or altM > dispPlotAmax { return list(). }
  local col is dispPlotCol + round(spd / dispPlotVmax * (dispPlotCols - 1)).
  local row is dispPlotTop + dispPlotRows - 1 - round(altM / dispPlotAmax * (dispPlotRows - 1)).
  return list(col, row).
}
function dispInit {
  parameter title.
  set terminal:width to 50.
  set terminal:height to 36.
  clearscreen.
  set dispOn to true.
  set dispLines to list().
  local line is "":padleft(dispW):replace(" ", "-").
  print ("== " + title + " =="):padright(dispW - 11) at (0, 0).
  print line at (0, 2).
  print line at (0, 10).
  print "ALTITUDE (km) AGAINST ORBITAL SPEED (m/s)" at (dispPlotCol, 15).
  print line at (0, 16).
  print ("" + round(dispPlotAmax / 1000)):padleft(4) + "|" at (0, dispPlotTop).
  print ("" + round(dispPlotAmax / 2000)):padleft(4) + "|" at (0, dispPlotTop + floor(dispPlotRows / 2)).
  print "   0|" at (0, dispPlotTop + dispPlotRows - 1).
  from { local k is 1. } until k >= dispPlotRows - 1 step { set k to k + 1. } do {
    if k <> floor(dispPlotRows / 2) { print "    |" at (0, dispPlotTop + k). }
  }
  print "    0" + ("" + round(dispPlotVmax / 2)):padleft(22) + ("" + dispPlotVmax):padleft(22) at (0, dispPlotTop + dispPlotRows).
  print line at (0, dispLogTop - 1).
  set dispT to 0.
}
function dispPhase {
  parameter txt.
  set dispPhaseTxt to txt.
  // black box, if lib_blackbox.ks is loaded
  if defined boxOn { boxEvent("PHASE " + txt). }
}
function dispSet {
  parameter key, txt.
  set dispFree[key] to txt.
}
function dispTarget {
  parameter spd, altM.
  set dispTgtV to spd.
  set dispTgtAlt to altM.
  local cell is dispPlotCell(spd, altM).
  if dispOn and cell:length = 2 { print "+" at (cell[0], cell[1]). }
}
function dispLog {
  parameter txt.
  if defined boxOn { boxEvent(txt). }
  if not dispOn {
    print txt.
    return.
  }
  dispLines:add(dispClock() + " " + txt).
  until dispLines:length <= dispLogRows { dispLines:remove(0). }
  from { local k is 0. } until k >= dispLogRows step { set k to k + 1. } do {
    local s is "".
    if k < dispLines:length { set s to dispLines[k]. }
    if s:length > dispW { set s to s:substring(0, dispW). }
    print s:padright(dispW) at (0, dispLogTop + k).
  }
}
function dispDraw {
  if defined boxOn { boxStep(). }
  if not dispOn { return. }
  if time:seconds - dispT < 0.5 { return. }
  set dispT to time:seconds.
  local vOrb is ship:velocity:orbit:mag.
  local altNow is ship:altitude.
  local pitchNow is 90 - vang(ship:up:vector, ship:facing:vector).
  local east is vcrs(ship:up:vector, ship:north:vector).
  local hdg is arctan2(vdot(ship:facing:vector, east), vdot(ship:facing:vector, ship:north:vector)).
  if hdg < 0 { set hdg to hdg + 360. }
  local f is ship:thrust.
  local fMax is ship:availablethrust.
  local thrFrac is 0.
  if fMax > 0.1 { set thrFrac to f / fMax. }
  local gNow is f / max(0.001, ship:mass) / constant:g0.
  local propFrac is 0.
  if ship:wetmass - ship:drymass > 0.001 { set propFrac to (ship:mass - ship:drymass) / (ship:wetmass - ship:drymass). }

  print dispClock():padleft(11) at (dispW - 11, 0).
  print ("PHASE: " + dispPhaseTxt):padright(dispW) at (0, 1).
  print "ALT  " + dispPad(altNow / 1000, 1, 9) + " km   APO  " + dispPad(ship:apoapsis / 1000, 1, 9) + " km " at (0, 3).
  print "VEL  " + dispPad(vOrb, 0, 9) + " m/s  PER  " + dispPad(ship:periapsis / 1000, 1, 9) + " km " at (0, 4).
  print "VSPD " + dispPad(ship:verticalspeed, 0, 9) + " m/s  INC  " + dispPad(ship:orbit:inclination, 2, 9) + " deg" at (0, 5).
  print "PITCH" + dispPad(pitchNow, 1, 9) + " deg  HDG  " + dispPad(hdg, 1, 9) + " deg" at (0, 6).
  print "ACC  " + dispPad(gNow, 2, 9) + " g    MASS " + dispPad(ship:mass, 2, 9) + " t  " at (0, 7).
  print "Q    " + dispPad(ship:q * constant:atmtokpa, 1, 9) + " kPa  THRUST" + dispPad(f, 0, 8) + " kN " at (0, 8).
  print (dispFree["A"]:padright(25) + dispFree["B"]):padright(dispW) at (0, 9).
  print "THROTTLE   " + dispBar(thrFrac, 30) + dispPad(thrFrac * 100, 0, 4) + " %" at (0, 11).
  print "PROPELLANT " + dispBar(propFrac, 30) + dispPad(propFrac * 100, 0, 4) + " %" at (0, 12).
  if dispTgtV > 0 {
    print "SPEED      " + dispBar(vOrb / dispTgtV, 30) + dispPad(vOrb / dispTgtV * 100, 0, 4) + " %" at (0, 13).
  }
  if dispTgtAlt > 0 {
    print "APOGEE     " + dispBar(ship:apoapsis / dispTgtAlt, 30) + dispPad(min(999, ship:apoapsis / dispTgtAlt * 100), 0, 4) + " %" at (0, 14).
  }
  local cell is dispPlotCell(vOrb, altNow).
  if cell:length = 2 { print "*" at (cell[0], cell[1]). }
}
