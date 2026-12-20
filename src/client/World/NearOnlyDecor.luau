--!strict
--[[
	NearOnlyDecor
	Client / World

	Decoration that is only drawn for players near it (performance pass 2026-12-20). The server builds it once and
	keeps it in ReplicatedStorage.NearOnlyDecor (one Folder per area, e.g. StrongmanBeachDecor, with the attributes
	Middle (Vector3), ShowWithin and HideBeyond (studs)). When this player's camera comes within ShowWithin studs of an
	area's Middle, its own copy goes into the world; past HideBeyond it is taken away again (the gap stops it
	flickering in and out at the edge).

	Display only: these are decor pieces (no collision, no touch, no query; the blocks players can't walk through stay
	in the world on the server). Nothing here is game state.

	PERFORMANCE: one distance check per area every CHECK_SECONDS. A player in the gym never loads the beach filler's
	meshes and printed signs at all; once loaded, Roblox keeps a mesh cached for the session, so taking the copy away
	mainly saves parts and drawing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local NearOnlyDecor = {}

local CHECK_SECONDS = 1

local shown: { [Folder]: Instance } = {}

local function check(area: Folder, from: Vector3)
	local middle = area:GetAttribute("Middle")
	local showWithin = area:GetAttribute("ShowWithin")
	local hideBeyond = area:GetAttribute("HideBeyond")
	if typeof(middle) ~= "Vector3" or type(showWithin) ~= "number" or type(hideBeyond) ~= "number" then
		return
	end
	local distance = (from - middle).Magnitude
	local copy = shown[area]
	if copy == nil and distance <= showWithin then
		local fresh = area:Clone()
		fresh.Parent = Workspace
		shown[area] = fresh
	elseif copy ~= nil and distance > hideBeyond then
		copy:Destroy()
		shown[area] = nil
	end
end

function NearOnlyDecor.start()
	local store = ReplicatedStorage:WaitForChild("NearOnlyDecor", 120)
	if store == nil then
		return
	end
	while true do
		local camera = Workspace.CurrentCamera
		if camera then
			local from = camera.CFrame.Position
			for _, area in ipairs(store:GetChildren()) do
				if area:IsA("Folder") then
					check(area, from)
				end
			end
			-- an area the server rebuilt (its old folder gone): drop the old copy, the next check shows the new one
			for area, copy in pairs(shown) do
				if area.Parent ~= store then
					copy:Destroy()
					shown[area] = nil
				end
			end
		end
		task.wait(CHECK_SECONDS)
	end
end

return NearOnlyDecor
