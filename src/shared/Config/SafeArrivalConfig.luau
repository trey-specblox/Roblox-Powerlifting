--!strict
--[[
	SafeArrivalConfig
	Shared / Config

	The two names server World/SafeArrival and client World/Landing share: the player attribute with the spot a body was just put
	on (held still there), and the remote with which that player's own game says that it has the floor.
]]

return {
	-- The player attribute with the name of the place a trip goes to, from just before the body is moved (client World/TripCurtain).
	Trip = "TripTo",
	Attribute = "LandingSpot",
	Remote = "Landed",
}
