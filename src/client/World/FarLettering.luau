--!strict
--[[
	FarLettering
	Client / World

	Small 3D letters are only drawn where they can be read. The CENTRAL on 30 bar ends, 123 lamp banners and 36 booth signs
	are modelled letter by letter, and every one of them was drawn in full from the other end of the map: about 100,000
	triangles on a phone, for letters one or two pixels tall (measured in the play test of 2026-12-29). Each kind below has
	the distance from the camera at which its letters are about that small; past it they are left out.

	Looks only, on this player's own screen (LocalTransparencyModifier: the part itself is untouched).

	PERFORMANCE: a distance for some 190 parts twice a second, nothing every frame.
]]

local Workspace = game:GetService("Workspace")

local FarLettering = {}

-- Mesh name -> studs from the camera.
local READABLE: { [string]: number } = {
	Bar_EndCapLogos = 45,
	StreetLamp_BannerText = 130,
	TradeBooth_SignText = 150,
}
local STEP = 0.5
-- They come back a little nearer than they go, so standing on the line never makes them blink.
local SLACK = 6

local started = false

function FarLettering.start()
	if started then
		return
	end
	started = true
	local hidden: { [BasePart]: boolean } = {}
	local function add(thing: Instance)
		if READABLE[thing.Name] and thing:IsA("BasePart") then
			hidden[thing] = false
		end
	end
	Workspace.DescendantAdded:Connect(add)
	Workspace.DescendantRemoving:Connect(function(thing)
		if READABLE[thing.Name] and thing:IsA("BasePart") then
			hidden[thing] = nil
			thing.LocalTransparencyModifier = 0
		end
	end)
	for _, thing in ipairs(Workspace:GetDescendants()) do
		add(thing)
	end
	while true do
		local camera = Workspace.CurrentCamera
		if camera then
			local from = camera.CFrame.Position
			for part, away in pairs(hidden) do
				local limit = READABLE[part.Name] - (if away then SLACK else 0)
				local far = (part.Position - from).Magnitude > limit
				if far ~= away then
					hidden[part] = far
					part.LocalTransparencyModifier = if far then 1 else 0
				end
			end
		end
		task.wait(STEP)
	end
end

return FarLettering
