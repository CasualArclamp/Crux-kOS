// Boot file of the Falcon9-PEKKA first stage (booster).
// It also starts in flight, thus the landing continues after a scene change.
wait until ship:unpacked.
if homeconnection:isconnected { switch to 0. }
if ship:status = "PRELAUNCH" or ship:status = "LANDED"
{
	local proc is core:part:getmodule("kOSProcessor").
	if proc:hasevent("Open Terminal") { proc:doevent("Open Terminal"). }
	wait 2.
}
runpath("0:/f9_land.ks", 1).
