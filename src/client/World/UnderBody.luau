--!strict
--[[
	UnderBody
	Client / World

	NOBODY IS EVER INVISIBLE (user 2026-12-30, on a phone in the tutorial: "I see that I'm just invisible, and a lot of characters are
	just invisible, make sure this never happens"). A lifter's body and clothes are meshes the server makes while the game runs, and
	each player's game gets them over the internet: on a slow phone they can take a long time, or be lost on the way. This is what
	stands there until then: an ordinary plain Roblox figure, as big as the body, in the colours of its skin and clothes, moving
	as it does. Every shape in it is built into Roblox itself, so it can always be drawn. The real head is over it.
	(Rounded tubes until 2027-01-01: "his body gets all round and unattached".)

	World/MuscleWearGate decides who needs one (`set`) and takes it away the moment the real body can be drawn. Where a game cannot
	tell whether the body is there (`sure` = false), the figure is thinner and stays INSIDE the body: seen only if that is missing.

	PERFORMANCE: nothing at all while everybody is whole; 15 plain parts for each one who is not.
]]

local Workspace = game:GetService("Workspace")

local ClothesConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))

local UnderBody = {}

local CLOTH = Color3.fromRGB(26, 26, 30)
-- { body piece, middle (shares of the piece's size), size (shares), what it is }
type Shape = { on: string, at: Vector3, size: Vector3, kind: string }
local V = Vector3.new
local SHAPES: { Shape } = {
	{ on = "UpperTorso", at = V(0, -0.06, 0), size = V(0.84, 0.76, 0.78), kind = "top" },
	{ on = "LowerTorso", at = V(0, 0, 0), size = V(0.86, 1, 0.8), kind = "legs" },
}
for _, side in ipairs({ "Left", "Right" }) do
	for _, one in ipairs({ { "UpperArm", 0.85, 1, "sleeve" }, { "LowerArm", 0.8, 1, "forearm" }, { "Hand", 0.8, 0.9, "skin" }, { "UpperLeg", 1, 1, "legs" },
		{ "LowerLeg", 0.85, 1, "shin" }, { "Foot", 0.9, 1, "shoe" } }) do
		table.insert(SHAPES, { on = side .. one[1] :: string, at = Vector3.zero, size = V(one[2] :: number, one[3] :: number, one[2] :: number), kind = one[4] :: string })
	end
end
local THIN = 0.62 -- (as wide as this while the body may be there after all)
local LEG_WIDE = 0.4 -- (a thigh is at least this wide, of the hips: the piece itself is cut narrow under the clothes)

type One = { figure: Instance, folder: Folder, parts: { { part: BasePart, on: BasePart, at: CFrame } }, sure: boolean, shown: boolean }
local all: { [Instance]: One } = {}

-- A judge's suit: one piece from the collar to the ankles (server MuscleOutfit).
local function suitOf(outfit: Instance?): Instance?
	for _, p in ipairs(if outfit then outfit:GetChildren() else {}) do
		if p:GetAttribute(ClothesConfig.WholeOutfitAttribute) == true then
			return p
		end
	end
	return nil
end

-- The colour of the first of these garments that has a plain one.
local function clothOf(figure: Instance, names: { string }): Color3?
	local outfit = figure:FindFirstChild(ClothesConfig.FolderName) or figure:FindFirstChild(ClothesConfig.OldFolderName)
	for _, name in ipairs(names) do
		local piece: Instance? = outfit and outfit:FindFirstChild(name)
		if piece == nil and outfit then -- (a judge's suit is all of these at once)
			piece = suitOf(outfit)
		end
		if piece and piece:IsA("MeshPart") then
			local colour = piece:GetAttribute("ClothColour") -- (server MuscleGear)
			return if typeof(colour) == "Color3" then colour else CLOTH
		end
	end
	return nil
end

function UnderBody.set(figure: Instance, on: boolean, sure: boolean?)
	local one = all[figure]
	if one and (not on or one.sure ~= (sure == true)) then
		all[figure] = nil
		one.folder:Destroy()
		one = nil
	end
	if not on or one then
		return
	end
	local head = figure:FindFirstChild("Head")
	local skin = if head and head:IsA("BasePart") then head.Color else Color3.fromRGB(226, 180, 150)
	local top = clothOf(figure, { "MuscleTop", "MuscleBenchShirt", "MuscleCoat", "MuscleGown" })
	local colours: { [string]: Color3 } = {
		skin = skin, sleeve = top or skin, top = top or clothOf(figure, { "MuscleSinglet" }) or CLOTH,
		legs = clothOf(figure, { "MuscleSinglet", "MuscleShorts", "MuscleJoggers" }) or CLOTH, shoe = Color3.fromRGB(40, 40, 44),
	}
	local suited = suitOf(figure:FindFirstChild(ClothesConfig.FolderName)) ~= nil
	colours.forearm = if suited then colours.sleeve else skin
	colours.shin = if suited then colours.legs else skin
	local folder = Instance.new("Folder")
	folder.Name = "UnderBody"
	local made: One = { figure = figure, folder = folder, parts = {}, sure = sure == true, shown = true }
	local wide = if sure then 1 else THIN
	for _, shape in ipairs(SHAPES) do
		local piece = figure:FindFirstChild(shape.on)
		if piece and piece:IsA("BasePart") then
			local part = Instance.new("Part")
			part.Name = shape.on
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
			part.Color, part.Material = colours[shape.kind], Enum.Material.SmoothPlastic
			local size = piece.Size
			local hips = figure:FindFirstChild("LowerTorso")
			if shape.kind == "legs" and shape.on ~= "LowerTorso" and hips and hips:IsA("BasePart") then
				size = V(math.max(size.X, hips.Size.X * LEG_WIDE), size.Y, size.Z)
			end
			part.Size = size * shape.size * V(wide, 1, wide)
			part.CFrame = piece.CFrame
			part.Parent = folder
			table.insert(made.parts, { part = part, on = piece, at = CFrame.new(shape.at * piece.Size) })
		end
	end
	folder.Parent = Workspace
	all[figure] = made
end

function UnderBody.has(figure: Instance): boolean
	return all[figure] ~= nil
end

-- Before every frame.
function UnderBody.step()
	for figure, one in pairs(all) do
		if not figure:IsDescendantOf(Workspace) then
			UnderBody.set(figure, false)
			continue
		end
		local chest = figure:FindFirstChild("UpperTorso")
		local shown = chest ~= nil and chest:IsA("BasePart") and chest.LocalTransparencyModifier < 1
		if shown ~= one.shown then
			one.shown = shown
			for _, p in ipairs(one.parts) do
				p.part.Transparency = if shown then 0 else 1
			end
		end
		if shown then
			for _, p in ipairs(one.parts) do
				local on = if p.on.Parent == figure then p.on else figure:FindFirstChild(p.on.Name)
				if on and on:IsA("BasePart") then
					p.on = on
					p.part.CFrame = on.CFrame * p.at
				end
			end
		end
	end
end

return UnderBody
