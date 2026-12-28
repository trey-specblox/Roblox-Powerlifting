--!strict
--[[
	MovementConfig
	Shared / Config

	How fast players walk (user 2026-12-26: "the base walk is too slow increase it"; Roblox's own is 16). The server gives it to
	every new character (init.server); scenes that hold a player still give back what they found.
]]

return {
	WalkSpeed = 22, -- studs a second
}
