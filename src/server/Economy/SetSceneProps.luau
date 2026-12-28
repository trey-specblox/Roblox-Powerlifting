--!strict
--[[
	SetSceneProps
	Server / Economy

	Puts one copy of each prop the gear sets' own moves use (client Meet/SetMoves: Halden's oar, lantern, token, reeds) in
	ReplicatedStorage, so every player's game has them ready. The models are the ones players wear (WornPropConfig).

	PERFORMANCE: about 30,000 triangles held in storage, drawn only while a move plays.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WornProps = require(script.Parent:WaitForChild("WornProps"))

local SetSceneProps = {}

local NAMES = { "GlassOar", "BoundOar", "Lantern", "FerryToken", "ReedsOne", "ReedsTwo",
	"BigBeater", "DrumStick", "RopeDrum", "Cymbal", "GreatDrum", "SoundHoop",
	"InkOne", "InkTwo", "InkShroud", "NightDome", "NightCut", "ShadowBlade",
	"GaleBall", "GaleDome", "GaleCoil", "FloorWhirl", "GaleHair",
	"KingCloud", "KingStaff", "MonkeyFire", "KingGiant", "KingMountain", "MountainRocks", "FloorSlabs", "KingAura", "KingRing", "CloudCurl",
	"QueenShield", "QueenGate", "QueenFlames", "QueenStone", "QueenStrap", "QueenLash", "QueenBloom", "QueenPlume",
	"Bedroom", "BedBlanket", "BedHeap", "BedClock", "BedPhone", "BedDoor" }

function SetSceneProps.start()
	if ReplicatedStorage:FindFirstChild("SetSceneProps") then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "SetSceneProps"
	folder.Parent = ReplicatedStorage
	task.spawn(function()
		for _, name in ipairs(NAMES) do
			local model = Instance.new("Model")
			model.Name = name
			local pieces = WornProps.make(name, 1, nil, CFrame.identity, model)
			for _, piece in pairs(pieces) do
				piece.Anchored = true
				piece:SetAttribute("Tuck", nil)
			end
			model.WorldPivot = CFrame.identity
			if next(pieces) then
				model.Parent = folder
			end
		end
		-- (a man for a scene that needs more of them than the platform has spotters: client Meet/QueenKit)
		local MeetFigures = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("MeetFigures")) :: any
		local man = MeetFigures.buildSpotter(folder, Color3.fromRGB(176, 124, 92), Vector3.zero, Vector3.new(0, 0, -10))
		if man then
			man.Name = "QueenBearer"
		end
		-- (a loaded bar for a walk out that loads one, watched away from a platform)
		local StationVisuals = require(script.Parent.Parent:WaitForChild("Training"):WaitForChild("StationVisuals"))
		for _ = 1, 20 do
			local bar = StationVisuals.demoBar(180)
			if bar then
				bar.Parent = folder
				break
			end
			task.wait(3)
		end
	end)
end

return SetSceneProps
