--!strict
--[[
	SafeArrivalConfig
	Shared / Config

	The two names server World/SafeArrival and client World/Landing share: the player attribute with the spot a body was just put
	on (held still there), and the remote with which that player's own game says that it has the floor.
]]

return {
	Attribute = "LandingSpot",
	Remote = "Landed",
}
