// Boot file of the Falcon9-PEKKA second stage.
wait until ship:unpacked.
set ship:control:neutralize to true.
if homeconnection:isconnected { switch to 0. }
if ship:status = "PRELAUNCH" or ship:status = "LANDED"
{
	local proc is core:part:getmodule("kOSProcessor").
	if proc:hasevent("Open Terminal") { proc:doevent("Open Terminal"). }
	wait 1.
	runpath("0:/f9_orbit.ks").
}
