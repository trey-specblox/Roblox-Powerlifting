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
	"Bedroom", "BedBlanket", "BedHeap", "BedClock", "BedPhone", "BedDoor", "TitanCan" }

-- (Titan Fuel's can has no painted colours of its own: client Meet/ShowMoves)
local TITAN_CAN: { [string]: { colour: Color3, shine: number } } = {
	Body = { colour = Color3.fromRGB(236, 164, 34), shine = 0.25 }, Cap = { colour = Color3.fromRGB(236, 164, 34), shine = 0.25 },
	Frame = { colour = Color3.fromRGB(120, 66, 10), shine = 0.1 }, Edge = { colour = Color3.fromRGB(58, 30, 4), shine = 0 },
	Text = { colour = Color3.fromRGB(84, 44, 6), shine = 0 }, Fuel = { colour = Color3.fromRGB(255, 140, 16), shine = 0 },
	Arm = { colour = Color3.fromRGB(255, 206, 44), shine = 0.1 },
}

local GOLD_BELT = {
	Outer = { colour = Color3.fromRGB(226, 164, 40), material = Enum.Material.SmoothPlastic }, Lining = { colour = Color3.fromRGB(24, 20, 16), material = Enum.Material.Fabric },
	Stitch = { colour = Color3.fromRGB(255, 226, 140), material = Enum.Material.SmoothPlastic }, Lever = { colour = Color3.fromRGB(255, 214, 104), material = Enum.Material.Metal },
	Text = { colour = Color3.fromRGB(40, 26, 6), material = Enum.Material.SmoothPlastic },
}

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
			for short, piece in pairs(pieces) do
				piece.Anchored = true
				local look = if name == "TitanCan" then TITAN_CAN[short] else nil
				if look then
					piece.Color, piece.Reflectance, piece.TextureID = look.colour, look.shine, ""
				end
				piece:SetAttribute("Tuck", nil)
			end
			model.WorldPivot = CFrame.identity
			if next(pieces) then
				model.Parent = folder
			end
		end
		-- (premium's: the Shop's lever belt in gold, client Meet/ShowMoves)
		local templates = game:GetService("ServerStorage"):FindFirstChild("PropTemplates")
		local gear = templates and templates:FindFirstChild("ShopGear_01")
		local lever = gear and gear:FindFirstChild("LeverBelt")
		if lever and lever:IsA("Model") then
			local model = lever:Clone()
			model.Name = "GoldBelt"
			for _, piece in ipairs(model:GetDescendants()) do
				if piece:IsA("BasePart") then
					local look = GOLD_BELT[string.match(piece.Name, "_(%w+)$") or ""]
					piece.Anchored, piece.CanCollide, piece.CanQuery, piece.CanTouch = true, false, false, false
					if look then
						piece.Color, piece.Material = look.colour, look.material
					end
				end
			end
			local box = model:GetBoundingBox()
			model:PivotTo(model:GetPivot() * box:ToObjectSpace(CFrame.identity)) -- (its middle on zero)
			model.PrimaryPart = nil
			model.WorldPivot = CFrame.identity
			model.Parent = folder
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
