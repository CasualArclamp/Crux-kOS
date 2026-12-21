// lib_splash.ks - start screen of Crux-OS for the kOS terminal (50 x 36).
//
// Use:  runoncepath("0:/lib_splash.ks").
//       cruxSplash().
// The screen shows one time for each start of the processor.
// Licence: GPL-3.0-or-later.

@lazyglobal off.

global cruxSplashDone is false.
global SPLASH_FRAMES is 9.        // number of glitch frames
global SPLASH_HOLD is 1.5.        // s: time that the complete screen stays

function splashNoise {
  // the text with a fraction of its characters replaced by noise
  parameter txt, frac.
  local glyphs is "#%$@/\_|<>=+01".
  local out is "".
  from { local k is 0. } until k >= txt:length step { set k to k + 1. } do {
    if txt[k] <> " " and random() < frac {
      set out to out + glyphs[floor(random() * glyphs:length)].
    } else {
      set out to out + txt[k].
    }
  }
  return out.
}
function cruxSplash {
  if cruxSplashDone { return. }
  set cruxSplashDone to true.
  local oldIpu is config:ipu.
  set config:ipu to 2000.
  set terminal:width to 50.
  set terminal:height to 36.
  clearscreen.
  local logo is list(
    "  _____ _____  __  ____   __      ____   _____",
    " / ___// __  \/ / / /\ \ / /_____/ __ \ / ___/",
    "/ /__ / /_/ _/ /_/ /  >   </____/ /_/ /_\__ \",
    "\___//_/ |_| \____/  /_/ \_\    \____//_____/").
  local scan is " _ _ __ ___ _  __ _ ___ __ _ _  ___ _ __ _ ___".
  local tagBad is "    C_R U X-  O S   //   CR_UX -O S   // CRUX".
  local tagGood is "    C R U X - O S   //   FLIGHT WARE   // v1.1".
  local top is 3.

  // glitch frames: the noise decreases to zero
  from { local fr is 0. } until fr >= SPLASH_FRAMES step { set fr to fr + 1. } do {
    local frac is 0.6 * (1 - fr / SPLASH_FRAMES).
    from { local k is 0. } until k >= logo:length step { set k to k + 1. } do {
      print splashNoise(logo[k], frac) at (1, top + k).
    }
    print splashNoise(scan, frac / 2) at (1, top + 4).
    if fr < SPLASH_FRAMES - 3 { print splashNoise(tagBad, frac / 2) at (1, top + 5). }
    else { print tagGood at (1, top + 5). }
    wait 0.12.
  }
  from { local k is 0. } until k >= logo:length step { set k to k + 1. } do {
    print logo[k] at (1, top + k).
  }
  print scan at (1, top + 4).
  print tagGood at (1, top + 5).

  // the two text lines appear one character at a time
  local lines is list(
    " >> WAKE UP, FLIGHT COMPUTER. WE HAVE AN ORBIT",
    " >> TO BURN.").
  from { local k is 0. } until k >= lines:length step { set k to k + 1. } do {
    from { local c is 1. } until c > lines[k]:length step { set c to c + 2. } do {
      print lines[k]:substring(0, min(c, lines[k]:length)) + "_" at (1, top + 7 + k).
      wait 0.02.
    }
    print lines[k] + " " at (1, top + 7 + k).
  }
  print " >> VESSEL: " + ship:name at (1, top + 10).
  wait SPLASH_HOLD.
  set config:ipu to oldIpu.
  clearscreen.
}
