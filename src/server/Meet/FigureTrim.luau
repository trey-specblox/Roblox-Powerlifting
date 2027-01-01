--!strict
--[[
	FigureTrim
	Server / Meet

	Takes off a freshly made computer figure what Roblox gives every body but only a real player's own game can use: the
	"Animate" script with its 27 animations and 31 value objects. About one in six of a figure's instances, sent to every
	player while the game loads (user 2027-01-01: the received data while loading), for nothing: our figures are moved by the
	game's own animations.
]]

local FigureTrim = {}

function FigureTrim.trim(figure: Model)
	local animate = figure:FindFirstChild("Animate")
	if animate and animate:IsA("LuaSourceContainer") then
		animate:Destroy()
	end
end

return FigureTrim
