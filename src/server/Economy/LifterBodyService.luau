--!strict
--[[
	LifterBodyService
	Server / Economy

	Puts the realistic lifter body and the player's clothes on their character (GAME_DESIGN.md §38.5-38.6;
	ClothesConfig). GearService runs it in its one dressing pipeline: prepare (the body, once per character) before the
	worn gear is fitted, dressOutfit (the clothes) after. The remotes (ClothesRemotes) save the outfit and the gear toggle
	and ask GearService to dress again.

	The body swap (tested in Studio 2026-11-12, tools/studio/LifterBody01_SwapTest.luau):
	- clothes made for normal Roblox bodies (Shirt, Pants, layered clothing, body accessories) come off: they can't fit;
	  accessories on the head (hats, hair) stay
	- the 14 body parts are replaced (the head stays, shrunk to ClothesConfig.HeadScale) and every joint mark moved to
	  the new body's joints, its hidden OriginalPosition too (Roblox's automatic scaling puts marks back there)
	- RequiresNeck is off during the swap (replacing the torso breaks the neck for a moment, which would kill them)
	- HipHeight is the new legs' (ClothesConfig.HipHeight)

	Clothes: each piece of the build's clothes model (ClothesConfig.Bodies[build].clothesAssetId, "<Item>__<Part>") is welded on its body part where it sat on the
	body in Blender, and bends with the body (it is skinned to the same skeleton). Looks only: no mass, collision,
	touch or query.
]]

local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))
local GearSkinConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearSkinConfig"))
local HandShapeConfig = require(Shared:WaitForChild("Config"):WaitForChild("HandShapeConfig"))
local CoachLookConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachLookConfig"))
local CoachBodyConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachBodyConfig"))
local ClothesRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("ClothesRemotes"))
local LifterBuild = require(Shared:WaitForChild("Economy"):WaitForChild("LifterBuild"))
local WeightClass = require(Shared:WaitForChild("Progression"):WaitForChild("WeightClass"))

local PlayerDataService = require(script.Parent.Parent:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))
local DreamBody = require(script.Parent:WaitForChild("DreamBody"))
local MuscleBody = require(script.Parent:WaitForChild("MuscleBody"))
local MuscleWear = require(script.Parent:WaitForChild("MuscleWear"))
local MuscleOutfit = require(script.Parent:WaitForChild("MuscleOutfit"))
local CelebrationConfig = require(Shared:WaitForChild("Config"):WaitForChild("CelebrationConfig"))
local ShopConfig = require(Shared:WaitForChild("Config"):WaitForChild("ShopConfig"))
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local MockMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MockMeetConfig"))

local LifterBodyService = {}

local TEMPLATES_FOLDER = "LifterBodyTemplates"
local TOO_FAST_SECONDS = 0.25
local MUSCLE_STAFF = Color3.fromRGB(24, 24, 27)

-- The Humanoid body scales that leave a part at exactly its own size (swapBody sets them).
local NEUTRAL_SCALES: { [string]: number } = { BodyWidthScale = 1, BodyDepthScale = 1, BodyHeightScale = 1,
	BodyTypeScale = 0, BodyProportionScale = 0 }

-- R15 part -> the joint whose mark it carries towards its parent.
local JOINT_OF: { [string]: string } = { LowerTorso = "Root", UpperTorso = "Waist" }
for _, side in ipairs({ "Left", "Right" }) do
	JOINT_OF[side .. "UpperArm"] = side .. "Shoulder"
	JOINT_OF[side .. "LowerArm"] = side .. "Elbow"
	JOINT_OF[side .. "Hand"] = side .. "Wrist"
	JOINT_OF[side .. "UpperLeg"] = side .. "Hip"
	JOINT_OF[side .. "LowerLeg"] = side .. "Knee"
	JOINT_OF[side .. "Foot"] = side .. "Ankle"
end

type Joint = { parent: string, inParent: Vector3, inChild: Vector3 }
-- One build's body (ClothesConfig.Bodies), loaded once.
type Templates = {
	body: Model,
	joints: { [string]: Joint },
	-- Each body part's resting place (the body and the clothes share one frame: the import's RootPart at the origin).
	rest: { [string]: CFrame },
	neckMark: Vector3,
	-- ClothesConfig.Bodies[build].bodyScale (1, 1, 1 = as modelled): every part, mark, clothes piece and hand shape
	-- stretched by it in the part's own axes (the parts and the clothes all rest unturned, so that is the body's axes).
	scale: Vector3,
}

local templates: { [string]: Templates } = {}
local loadFailed: { [string]: boolean } = {}
local loading: { [string]: boolean } = {}
-- One clothes model per build (the pieces are shaped over that build's body), and the hand shapes.
local clothesModels: { [string]: Model } = {}
local clothesTried: { [string]: boolean } = {}
-- Builds whose clothes model is loading right now (getClothes).
local clothesLoading: { [string]: boolean } = {}
local handsModel: Model? = nil
local handsTried = false
local redress: ((Player) -> ())? = nil
local lastAsked: { [Player]: number } = {}
local UNDRESSED_LOOK_SECONDS, UNDRESSED_LOOKS = 3, 4

-- (defined further down)
local swapBody: (Model, string, string, MuscleBody.Templates?) -> boolean
local dress: (Model, string, (string) -> (ClothesConfig.Item?, Color3?)) -> Folder?
local dressAll: (Model, string, (string) -> Color3) -> Folder?
local attach: (Folder, Model, Templates, MeshPart, string, Color3) -> ()

-- STUDIO: a test body picked in an earlier test is saved with the place, and then every player there is a fully trained lifter from
-- the first minute (user 2026-12-27: "make sure this is not the beginner body its too strong looking"). Every Play starts without
-- it: a test picks its body while it runs.
if RunService:IsStudio() and RunService:IsRunning() then
	for _, attribute in ipairs({ ClothesConfig.MuscleStatsAttribute, ClothesConfig.MuscleClassAttribute }) do
		Workspace:SetAttribute(attribute, nil)
	end
end

local function log(message: string, ...: any)
	print("[LifterBodyService] " .. string.format(message, ...))
end

-- Whether characters get the lifter body: off in the live game until the lift animations fit it (ClothesConfig).
function LifterBodyService.enabled(): boolean
	if RunService:IsStudio() then
		local override = Workspace:GetAttribute(ClothesConfig.StudioAttribute)
		if typeof(override) == "boolean" then
			return override
		end
		return ClothesConfig.StudioEnabled
	end
	return ClothesConfig.LiveEnabled
end

local function loadModel(assetId: number): Model?
	local ok, result = pcall(function()
		return InsertService:LoadAsset(assetId)
	end)
	if not ok then
		warn("[LifterBodyService] could not load asset " .. assetId .. ": " .. tostring(result))
		return nil
	end
	local model = (result :: Instance):FindFirstChildWhichIsA("Model")
	return model
end

local function templatesFolder(): Folder
	local folder = ServerStorage:FindFirstChild(TEMPLATES_FOLDER)
	if folder and folder:IsA("Folder") then
		return folder
	end
	local made = Instance.new("Folder")
	made.Name = TEMPLATES_FOLDER
	made.Parent = ServerStorage
	return made
end

-- Which build a player's character gets (§38.1, LifterBuild): their bodyweight and their active class's Competition
-- Numbers. In Studio the workspace attribute ClothesConfig.StudioBuildAttribute picks one for a test.
function LifterBodyService.buildFor(player: Player): string
	if RunService:IsStudio() then
		local picked = Workspace:GetAttribute(ClothesConfig.StudioBuildAttribute)
		if typeof(picked) == "string" and ClothesConfig.Bodies[LifterBuild.current(picked)] then
			return LifterBuild.current(picked)
		end
	end
	local data = PlayerDataService.getData(player)
	local bodyweight = data and (data :: any).bodyweight
	local kg = if typeof(bodyweight) == "table" then bodyweight.currentKg else nil
	if typeof(kg) ~= "number" then
		return ClothesConfig.DefaultBuild
	end
	local numbers: { [string]: number } = {}
	for _, lift in ipairs({ "Squat", "Bench", "Deadlift" }) do
		local cn = PlayerDataService.getCompetitionNumber(player, lift)
		if cn then
			numbers[lift] = cn
		end
	end
	local build = LifterBuild.forNumbers(kg, numbers)
	return if ClothesConfig.Bodies[build] then build else ClothesConfig.DefaultBuild
end

-- One build's body model, loaded once into ServerStorage. Nil when it can't load (characters keep their bodies).
local function getTemplates(build: string): Templates?
	local spec = ClothesConfig.Bodies[build]
	if spec == nil then
		return nil
	end
	if templates[build] or loadFailed[build] then
		return templates[build]
	end
	while loading[build] do
		task.wait(0.1)
	end
	if templates[build] or loadFailed[build] then
		return templates[build]
	end
	loading[build] = true
	local body = loadModel(spec.assetId)
	if body == nil then
		loadFailed[build] = true
		loading[build] = false
		return nil
	end
	body.Name = "Body_" .. build
	body.Parent = templatesFolder()
	-- The importer joins the parts with Motor6Ds: C0 = the joint in the parent part, C1 = in the child part.
	local joints: { [string]: Joint } = {}
	local rest: { [string]: CFrame } = {}
	for _, d in ipairs(body:GetDescendants()) do
		if d:IsA("Motor6D") and d.Part1 and JOINT_OF[d.Part1.Name] and d.Part0 then
			joints[JOINT_OF[d.Part1.Name]] = { parent = d.Part0.Name, inParent = d.C0.Position, inChild = d.C1.Position }
		end
	end
	for partName in pairs(JOINT_OF) do
		local part = body:FindFirstChild(partName)
		if part and part:IsA("BasePart") then
			rest[partName] = part.CFrame
		end
	end
	templates[build] = { body = body, joints = joints, rest = rest, neckMark = spec.neckMark,
		scale = spec.bodyScale or Vector3.one }
	loading[build] = false
	log("%s body loaded", build)
	return templates[build]
end

-- `build`'s clothes model (only while ClothesConfig.ClothesShown). A figure dressed while another is still loading
-- them waits for that load, like getHands (Studio 2026-11-19: the gym's three quest coaches were built at server start
-- alongside the Mock Meet's coach, got nil during that first load and stood there with no clothes).
local function getClothes(build: string): Model?
	while clothesLoading[build] do
		task.wait(0.1)
	end
	local spec = ClothesConfig.Bodies[build]
	if clothesModels[build] or clothesTried[build] or not ClothesConfig.ClothesShown or spec == nil
		or spec.clothesAssetId == 0 then
		return clothesModels[build]
	end
	clothesTried[build] = true
	clothesLoading[build] = true
	local model = loadModel(spec.clothesAssetId)
	clothesLoading[build] = false
	if model then
		model.Name = "Clothes_" .. build
		model.Parent = templatesFolder()
		clothesModels[build] = model
	end
	return model
end

-- The hand shapes model (HandShapeConfig), once. A body built while another is still loading it waits for that load
-- (Studio 2026-11-15: the coach and the player were built together, the player's call came back empty during the
-- first load and that player had no hand shapes all session, so their hands never opened or closed).
local handsLoading = false
local function getHands(): Model?
	while handsLoading do
		task.wait(0.1)
	end
	if handsModel or handsTried or HandShapeConfig.AssetId == 0 then
		return handsModel
	end
	handsTried = true
	handsLoading = true
	handsModel = loadModel(HandShapeConfig.AssetId)
	handsLoading = false
	if handsModel then
		handsModel.Name = "HandShapes"
		handsModel.Parent = templatesFolder()
	end
	return handsModel
end

--[[
	Puts the hidden hand shapes on the body (HandShapeConfig): each one welded where the fist is, sized to the build,
	the skin's colour. Every client's HandShapeAnimator shows one in place of the fist while a celebration needs it.
]]
local function addHandShapes(character: Model, build: string, skin: Color3, bodyScale: Vector3)
	local hands = getHands()
	local old = character:FindFirstChild(HandShapeConfig.FolderName)
	if old then
		old:Destroy()
	end
	if hands == nil then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = HandShapeConfig.FolderName
	local scale = HandShapeConfig.HandSize[build] or 1
	for _, side in ipairs({ "Left", "Right" }) do
		local hand = character:FindFirstChild(side .. "Hand")
		if hand == nil or not hand:IsA("BasePart") then
			continue
		end
		for _, shape in ipairs(HandShapeConfig.Shapes) do
			local template = hands:FindFirstChild(shape .. "_" .. side, true)
			if template == nil or not template:IsA("MeshPart") then
				continue
			end
			local part = template:Clone()
			for _, d in ipairs(part:GetChildren()) do
				d:Destroy()
			end
			part.Size = template.Size * scale * bodyScale
			part.Color = skin
			part.Transparency = 1
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Massless = true
			local offset = CFrame.new(HandShapeConfig.offset(build, shape, side) * bodyScale)
			part.CFrame = hand.CFrame * offset
			local weld = Instance.new("Weld")
			weld.Part0 = hand
			weld.Part1 = part
			weld.C0 = offset
			weld.Parent = part
			part.Parent = folder
		end
	end
	folder.Parent = character
end

--[[
	The live muscle body's hand shapes (MuscleBody: Open, Grip, SquatGrip, BenchGrip, Point, ThumbsUp per side, made with
	the body at its fist size and class size), hidden and welded where they sit on the fist, the skin's colour; each
	carries its bar point (BarPoint, in its own frame) for the grips. Same folder and names as the cartoon shapes, so
	HandShapeAnimator and StationPoseAnimator find them.
]]
local function addMuscleHandShapes(character: Model, muscle: MuscleBody.Templates, skin: Color3)
	local old = character:FindFirstChild(HandShapeConfig.FolderName)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = HandShapeConfig.FolderName
	for name, shape in pairs(muscle.shapes) do
		local side = string.match(name, "_(%a+)$")
		local hand = side and character:FindFirstChild(side .. "Hand")
		if hand == nil or not hand:IsA("BasePart") then
			continue
		end
		local part = shape.part:Clone()
		part.Color = skin
		part.Transparency = 1
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Massless = true
		part:SetAttribute("BarPoint", shape.hole)
		local offset = CFrame.new(shape.offset)
		part.CFrame = hand.CFrame * offset
		local weld = Instance.new("Weld")
		weld.Part0 = hand
		weld.Part1 = part
		weld.C0 = offset
		weld.Parent = part
		part.Parent = folder
	end
	folder.Parent = character
end

local function place(mark: Attachment, position: Vector3)
	mark.Position = position
	local original = mark:FindFirstChild("OriginalPosition")
	if original and original:IsA("Vector3Value") then
		original.Value = position
	end
end

-- Each body part's resting place for `build` (the frame its clothes and gear models share), or nil.
function LifterBodyService.restFor(build: string): { [string]: CFrame }?
	local t = getTemplates(build)
	return if t then t.rest else nil
end

-- Whether characters get the LIVE MUSCLE BODY (ClothesConfig.MuscleLiveEnabled; in Studio the workspace attribute
-- ClothesConfig.MuscleBodyAttribute) and its key shapes are in the game.
function LifterBodyService.muscleEnabled(): boolean
	if not MuscleBody.available() then
		return false
	end
	if RunService:IsStudio() and Workspace:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true then
		return true
	end
	return ClothesConfig.MuscleLiveEnabled
end

--[[
	ADMIN BODY PREVIEW (the admin panel's BODY page, user 2026-12-16: "how do i check all builds can you build me a build
	selector, or a slider"): an admin's own muscle body shown at a chosen weight class and training levels. Only the look:
	nothing is saved and the admin's real bodyweight and lifts are untouched. It wins over everything else (also the
	Studio test attributes) until it is cleared (nil) or the admin leaves. Set only by AdminService, which checks the
	account; BodyRefreshService then grows the body in place.
]]
local preview: { [Player]: { classKg: number, levels: Vector3 } } = {}
local previewCleanup: RBXScriptConnection? = nil

function LifterBodyService.setPreview(player: Player, classKg: number?, levels: Vector3?)
	if previewCleanup == nil then
		previewCleanup = Players.PlayerRemoving:Connect(function(leaving)
			preview[leaving] = nil
		end)
	end
	if classKg == nil or levels == nil then
		preview[player] = nil
		return
	end
	preview[player] = {
		classKg = math.clamp(classKg, 53, 120),
		levels = Vector3.new(math.clamp(levels.X, 0, 1), math.clamp(levels.Y, 0, 1), math.clamp(levels.Z, 0, 1)),
	}
end

-- The admin's body preview now ({ classKg, levels = squat, deadlift, bench }), or nil when they wear their own body.
function LifterBodyService.getPreview(player: Player): { classKg: number, levels: Vector3 }?
	return preview[player]
end

-- The player's muscle levels (squat, deadlift, bench; each 0..1): each lift's PP (LifterBuild.liftProximity) over
-- ClothesConfig.MuscleFullAtPP. In Studio the workspace attribute ClothesConfig.MuscleStatsAttribute picks them. `own`: their
-- real ones, also while they dream of their future self.
function LifterBodyService.muscleLevels(player: Player, own: boolean?): (number, number, number)
	local shown = preview[player] or (if own then nil else DreamBody.of(player))
	if shown then
		return shown.levels.X, shown.levels.Y, shown.levels.Z
	end
	if RunService:IsStudio() then
		local picked = Workspace:GetAttribute(ClothesConfig.MuscleStatsAttribute)
		if typeof(picked) == "Vector3" then
			return math.clamp(picked.X, 0, 1), math.clamp(picked.Y, 0, 1), math.clamp(picked.Z, 0, 1)
		end
	end
	local data = PlayerDataService.getData(player)
	local bodyweight = data and (data :: any).bodyweight
	local kg = if typeof(bodyweight) == "table" then bodyweight.currentKg else nil
	if typeof(kg) ~= "number" then
		return 0, 0, 0
	end
	local numbers: { [string]: number } = {}
	for _, lift in ipairs({ "Squat", "Bench", "Deadlift" }) do
		local cn = PlayerDataService.getCompetitionNumber(player, lift)
		if cn then
			numbers[lift] = cn
		end
	end
	local pp = LifterBuild.liftProximity(kg, numbers)
	local full = ClothesConfig.MuscleFullAtPP
	local function level(lift: string): number
		return math.clamp((pp[lift] or 0) / full, 0, 1)
	end
	return level("Squat"), level("Deadlift"), level("Bench")
end

--[[
	The body a player should wear now, as one comparable text: "<build>" for a build's body, "<build>|M sq dl bn" for the
	live muscle body at its rounded levels (MuscleBody.rounded). BodyRefreshService remakes the character when this
	differs from wornLook: a build change, or the muscle body growing a step (MuscleBody STEP) with the lift numbers.
]]
local function lookText(build: string, levels: Vector3?, classKg: number?): string
	return if levels then string.format("%s|M %.2f %.2f %.2f %d", build, levels.X, levels.Y, levels.Z, classKg or 59)
		else build
end

function LifterBodyService.wantedLook(player: Player): string
	local build = LifterBodyService.buildFor(player)
	if LifterBodyService.muscleEnabled() then
		return lookText(build, MuscleBody.rounded(LifterBodyService.muscleLevels(player)), LifterBodyService.muscleClass(player))
	end
	return build
end

-- The body this character wears now (see wantedLook), or nil when it has no lifter body.
function LifterBodyService.wornLook(character: Model?): string?
	local build = character and character:GetAttribute(ClothesConfig.BodyAttribute .. "Build")
	if character == nil or typeof(build) ~= "string" then
		return nil
	end
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	local classKg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	return lookText(build, if typeof(levels) == "Vector3" then levels else nil,
		if typeof(classKg) == "number" then classKg else nil)
end

-- The weight class the player's muscle body is sized for (GAME_DESIGN §38.2): its kg (59, 66 ... 120; 120+ = 120). In
-- Studio the workspace attribute ClothesConfig.MuscleClassAttribute (a number) picks one.
function LifterBodyService.muscleClass(player: Player, own: boolean?): number
	local shown = preview[player] or (if own then nil else DreamBody.of(player))
	if shown then
		return shown.classKg
	end
	if RunService:IsStudio() then
		local picked = Workspace:GetAttribute(ClothesConfig.MuscleClassAttribute)
		if typeof(picked) == "number" and picked == picked then
			return math.clamp(picked, 53, 120)
		end
	end
	local data = PlayerDataService.getData(player)
	local bodyweight = data and (data :: any).bodyweight
	local kg = if typeof(bodyweight) == "table" then bodyweight.currentKg else nil
	if typeof(kg) ~= "number" or kg ~= kg or kg <= 0 then
		return 59
	end
	-- (the 53 kg starter is the smallest body, user 2026-12-07: below 59 kg the body follows the lifter's own bodyweight,
	-- MuscleBody.classSize; from 59 kg up it is the class's size)
	return LifterBodyService.classForKg(kg)
end

-- The muscle body's weight class for a bodyweight `kg` (muscleClass; computer lifters use it too).
function LifterBodyService.classForKg(kg: number): number
	if kg < 59 then
		return math.clamp(math.floor(kg + 0.5), 53, 59)
	end
	return math.clamp(WeightClass.resolve(kg).maximumBodyweight or 120, 59, 120)
end

-- Whether this character has the lifter body.
function LifterBodyService.hasBody(character: Model?): boolean
	return character ~= nil and character:GetAttribute(ClothesConfig.BodyAttribute) == true
end

--[[
	Gives the character the lifter body (once). Returns whether it has it. Call after the avatar has loaded (else Roblox
	puts the avatar's own parts back).
]]
function LifterBodyService.prepare(player: Player, character: Model): boolean
	if LifterBodyService.hasBody(character) then
		return true
	end
	if not LifterBodyService.enabled() then
		return false
	end
	local build = LifterBodyService.buildFor(player)
	if LifterBodyService.muscleEnabled() then
		-- (the build stays the character's build, so everything keyed by it keeps working; only the pieces are live)
		-- (MUSCLE BODIES ONLY, user 2026-12-16: "i dont want any more progression with the cartoon body i just want the
		--  muscle bodies". A failed build (Roblox refusing a mesh when memory is full) is tried twice more before the
		--  old cartoon body is used as the very last resort)
		local sq, dl, bn = LifterBodyService.muscleLevels(player)
		for try = 1, 3 do
			-- (ahead of every other body being built: MuscleBody.rush)
			MuscleBody.rush()
			local made, muscle = pcall(MuscleBody.templatesFor, sq, dl, bn, LifterBodyService.muscleClass(player), nil, nil,
				nil, true)
			MuscleBody.rushDone()
			if not made then
				warn("[LifterBody] " .. tostring(muscle))
				muscle = nil
			end
			if muscle and swapBody(character, build, player.Name, muscle) then
				return true
			end
			if player.Character ~= character or character.Parent == nil then
				return false
			end
			warn(string.format("[LifterBody] muscle body for %s failed (try %d of 3)", player.Name, try))
			task.wait(1)
		end
	end
	return swapBody(character, build, player.Name)
end

--[[
	GROWS THE MUSCLE BODY IN PLACE (user 2026-12-14: "I hope its possible that it can be live progression and players
	dont have to just reset to see their change"): the character the player is playing keeps going (no LoadCharacter,
	no respawn, no camera reset); only its body pieces are swapped for the body its lifts and weight class call for now
	(swapBody uses Humanoid:ReplaceBodyPartR15 and rebuilds the joints), then its clothes and gear are fitted again
	(the redress callback: GearService). Returns whether it grew. Yields while a body is built for the first time.
	`newClothes`: the clothes change with the body, so today's are not made for the new one (waking from the dream made the
	Golden King's whole set for a beginner's body first, and threw it away: 6 to 16 s, 2026-12-28).
	`anew`: the same body with new meshes (their screen has lost the old ones: BodyRefreshService.again).
]]
function LifterBodyService.regrow(player: Player, newClothes: boolean?, anew: boolean?): boolean
	local character = player.Character
	if character == nil or character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true
		or not LifterBodyService.muscleEnabled() then
		return false
	end
	local build = LifterBodyService.buildFor(player)
	if character:GetAttribute(ClothesConfig.BodyAttribute .. "Build") ~= build then
		return false -- (a different build: that still needs the full remake)
	end
	local sq, dl, bn = LifterBodyService.muscleLevels(player)
	local classKg = LifterBodyService.muscleClass(player)
	local muscle = MuscleBody.templatesFor(sq, dl, bn, classKg)
	if anew and muscle then
		MuscleBody.forget(muscle)
		-- (ahead of every other body being made: they stand there without one)
		MuscleBody.rush()
		local made, fresh = pcall(MuscleBody.templatesFor, sq, dl, bn, classKg, nil, nil, nil, true)
		MuscleBody.rushDone()
		muscle = if made then fresh else nil
	end
	if muscle == nil or player.Character ~= character or character.Parent == nil then
		return false
	end
	-- (THE NEW BODY'S CLOTHES ARE MADE FIRST, while the lifter still stands in the old body and the old clothes: a first
	--  fit takes seconds, and between the swap and its clothes the body is kept out of sight on every screen
	--  (MuscleWear, user 2026-12-22: never seen half dressed). Made ahead, that is only the moment the new pieces take
	--  to draw.)
	if not newClothes then
		MuscleWear.warm(character, muscle, classKg)
	end
	if player.Character ~= character or character.Parent == nil then
		return false
	end
	-- (the old clothes off and any dressing under way cancelled first: they belong to the old pieces; redress below)
	MuscleWear.clear(character)
	if player.Character ~= character or character.Parent == nil then
		return false
	end
	if not swapBody(character, build, player.Name, muscle) then
		return false
	end
	if redress then
		redress(player)
	end
	return true
end

--[[
	A computer lifter's or a spotter's figure (§38.1: they get the same bodies): the `build` body, its skin from its
	head, dressed in `outfit` (kind -> { item = ClothesConfig item id, colour = Color3 }). Returns whether it has it.
	(Their singlets come with the computer lifters' random gear, GAME_DESIGN §38.4 step 4; a tank top stands in.)
]]
function LifterBodyService.prepareFigure(figure: Model, build: string, outfit: { [string]: { item: string, colour: Color3 } }): boolean
	if not LifterBodyService.enabled() then
		return false
	end
	-- A COACH ON HIS OWN MUSCLE BODY (CoachBodyConfig, user 2026-12-11), dressed by MuscleWear in his colours until his
	-- own outfit is made for this body. Falls back to his cartoon body if the muscle body cannot be made.
	local coachSpec = CoachBodyConfig.Bodies[build]
	if coachSpec and CoachBodyConfig.Enabled and MuscleBody.available() and not LifterBodyService.hasBody(figure) then
		local first = figure:GetAttribute(ClothesConfig.FirstAttribute) == true
		if first then
			MuscleBody.rush()
		end
		local own = MuscleBody.coachTemplates(build, first) -- (it never throws)
		if first then
			MuscleBody.rushDone()
		end
		if own and swapBody(figure, build, figure.Name, own) then
			local wear = coachSpec.wear
			local want = { cut = wear.cut, main = wear.main, panel = wear.panel, piping = wear.piping, belt = wear.belt,
				top = wear.top, shoes = wear.shoes, knees = wear.knees, wrists = wear.wrists }
			-- (tried again until they are on: as a server starts, with everything being built at once, a garment now and then
			-- isn't made, and the gym owner stood without his shorts all server long, Studio 2026-12-20)
			task.spawn(function()
				for try = 1, 8 do
					if MuscleWear.dress(figure, want) then
						return
					end
					task.wait(2 * try)
					if figure.Parent == nil or figure:FindFirstChild(ClothesConfig.FolderName) then
						return
					end
				end
				warn("[LifterBodyService] " .. build .. " could not be dressed")
			end)
			return true
		end
	end
	if not LifterBodyService.hasBody(figure) and not swapBody(figure, build, figure.Name) then
		return false
	end
	local coachLook = CoachLookConfig.Looks[build]
	local folder = if coachLook
		then dressAll(figure, build, function(item)
			return coachLook.colours[item] or CoachLookConfig.FallbackColour
		end)
		else dress(figure, build, function(kind)
			local choice = outfit[kind]
			return if choice then ClothesConfig.item(choice.item) else nil, if choice then choice.colour else nil
		end)
	if folder then
		for _, part in ipairs(folder:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CastShadow = false
				-- (a coach's CENTRAL print: its texture on that one piece, CoachLookConfig.prints)
				local print = coachLook and coachLook.prints and coachLook.prints[part.Name]
				if print and part:IsA("MeshPart") then
					part.TextureID = "rbxassetid://" .. print
				end
			end
		end
	end
	return true
end

--[[
	THE MEET STAFF ON MUSCLE BODIES IN THEIR JOB'S CLOTHES (user 2026-12-19: "all NPCs ... muscle bodies instead of the
	old ones, and real clothes for their job"; the referees' suits, liked 2026-12-21). `staff` names the outfit
	(MuscleOutfit) and the body it was fitted on. Skin from the figure's head. Returns false, nothing changed, when the
	muscle body is off or the outfit or the body cannot be made: the caller then gives the figure its old body.
]]
-- `hide`: the body parts the outfit covers (nil = a whole suit's: only the head and the hands show). `colours`: some of its
-- garments in another colour (the gym's staff: each job its own polo).
export type Staff = { outfit: string, classKg: number, level: number, hide: { string }?, colours: { [string]: Color3 }? }
-- (the body parts a whole suit covers: only the head and the hands show)
local UNDER_A_SUIT = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
	"LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" }
function LifterBodyService.prepareStaff(figure: Model, build: string, staff: Staff): boolean
	if not (LifterBodyService.enabled() and LifterBodyService.muscleEnabled()) or LifterBodyService.hasBody(figure)
		or not MuscleOutfit.has(staff.outfit) then
		return false
	end
	local body = MuscleOutfit.staffBody(staff.classKg, staff.level)
	if body == nil or not swapBody(figure, build, figure.Name, body) then
		return false
	end
	if not MuscleOutfit.wear(figure, staff.outfit, body.rest, ClothesConfig.FolderName, staff.hide or UNDER_A_SUIT,
		staff.colours) then
		-- (never a bare referee: a plain singlet stands in, once the figure is in the world)
		task.spawn(function()
			local deadline = os.clock() + 30
			while figure.Parent == nil and os.clock() < deadline do
				task.wait(0.1)
			end
			MuscleWear.dress(figure, { cut = "singlet", main = MUSCLE_STAFF, panel = MUSCLE_STAFF, piping = MUSCLE_STAFF })
		end)
	end
	return true
end

--[[
	A gym member (GymPeople, user 2026-12-23): `figure`, not yet in the world, on the muscle body of a weight class and
	training level, wearing `want` (MuscleWear) as soon as it is in the world; out of sight on every screen until then
	(MuscleWear marks it bare). Returns false, nothing changed, when the muscle body is off or cannot be made.
]]
function LifterBodyService.prepareMember(figure: Model, build: string, classKg: number, level: number, want: MuscleWear.Want): boolean
	if not (LifterBodyService.enabled() and LifterBodyService.muscleEnabled()) or LifterBodyService.hasBody(figure) then
		return false
	end
	local muscle = MuscleBody.templatesFor(level, level, level, classKg, nil, nil, nil, figure:GetAttribute(ClothesConfig.FirstAttribute) == true)
	if muscle == nil or not swapBody(figure, build, figure.Name, muscle) then
		return false
	end
	task.spawn(function()
		local deadline = os.clock() + 30
		while figure.Parent == nil and os.clock() < deadline do
			task.wait(0.1)
		end
		-- (tried again until they are on, like the coaches': prepareFigure)
		for try = 1, 6 do
			if figure.Parent == nil or MuscleWear.dress(figure, want) then
				return
			end
			task.wait(2 * try)
		end
		warn("[LifterBodyService] " .. figure.Name .. " could not be dressed")
	end)
	return true
end

-- Builds a staff body and outfit ahead, in the background, so the first figure does not wait for them.
function LifterBodyService.warmStaff(staff: Staff)
	if LifterBodyService.enabled() and LifterBodyService.muscleEnabled() and MuscleOutfit.has(staff.outfit) then
		task.spawn(function()
			local body = MuscleOutfit.staffBody(staff.classKg, staff.level)
			if body then
				MuscleOutfit.warm(staff.outfit, body.rest)
			end
		end)
	end
end

--[[
	COMPUTER LIFTERS ON THE LIVE MUSCLE BODY (2026-12-15; everyone spawns on it since 2026-12-08 and the cartoon bodies
	are retired). A computer lifter gets the body its own numbers call for, like a player: the weight class of its
	bodyweight and a training level from its lifts' PP (muscleLevels), in its random meet gear (singlet, lever belt,
	knee sleeves, wrist wraps) fitted by MuscleWear like a player's.
	PERFORMANCE: every different body is built once (2-4 s on the server, about 25 MB in Studio) and kept in
	MuscleBody's cache of 12, shared with the players. So a computer lifter's three lifts share ONE level, the average
	of the three, rounded to FIGURE_LEVEL_STEP: a meet's computer lifters are planned from its real lifters (x0.85 to
	x1.1), so a meet needs one or two bodies, built while the meet starts (warmFigureBodies), never one per lifter.
]]
local FIGURE_LEVEL_STEP = 0.25

-- A computer lifter's muscle body: its training level (all three lifts) and weight class.
function LifterBodyService.figureMuscle(bodyweightKg: number, numbers: { [string]: number }): (number, number)
	local pp = LifterBuild.liftProximity(bodyweightKg, numbers)
	local full = ClothesConfig.MuscleFullAtPP
	local sum = 0
	for _, lift in ipairs({ "Squat", "Bench", "Deadlift" }) do
		sum += math.clamp((pp[lift] or 0) / full, 0, 1)
	end
	local level = math.clamp(math.floor(sum / 3 / FIGURE_LEVEL_STEP + 0.5) * FIGURE_LEVEL_STEP, 0, 1)
	return level, LifterBodyService.classForKg(bodyweightKg)
end

-- Starts building (in the background) the bodies these computer lifters will need, once each.
function LifterBodyService.warmFigureBodies(figures: { { bodyweightKg: number, competitionNumber: { [string]: number } } })
	if not (LifterBodyService.enabled() and LifterBodyService.muscleEnabled()) then
		return
	end
	local started: { [string]: boolean } = {}
	for _, figure in ipairs(figures) do
		local level, classKg = LifterBodyService.figureMuscle(figure.bodyweightKg, figure.competitionNumber)
		local key = string.format("%.2f|%d", level, classKg)
		if not started[key] then
			started[key] = true
			task.spawn(MuscleBody.templatesFor, level, level, level, classKg)
		end
	end
end

-- The body swap itself (see prepare). `label` names the character in warnings.
function swapBody(character: Model, build: string, label: string, muscle: MuscleBody.Templates?): boolean
	-- (the live muscle body brings its own pieces, joints and rest places: the same shape as a build's templates)
	local t: Templates? = if muscle then (muscle :: any) :: Templates else getTemplates(build)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local head = character:FindFirstChild("Head")
	if t == nil or humanoid == nil or humanoid.RigType ~= Enum.HumanoidRigType.R15 or head == nil or not head:IsA("BasePart") then
		return false
	end
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	-- The body keeps exactly its build's size: the clothes and gear are shaped for it. Roblox otherwise rescales the new
	-- parts by the avatar's body scales (a HumanoidDescription's defaults are BodyType 0.3 / Proportion 1, and the
	-- computer lifters had Width up to 1.25): Studio 2026-11-16, NPC bodies 15-20% bigger than their clothes, coming
	-- through them. The build itself says how big a lifter is (LifterBuild).
	for name, value in pairs(NEUTRAL_SCALES) do
		local scale = humanoid:FindFirstChild(name)
		if scale and scale:IsA("NumberValue") then
			scale.Value = value
		end
	end
	local skin = head.Color
	for _, child in ipairs(character:GetChildren()) do
		if child:IsA("Shirt") or child:IsA("Pants") or child:IsA("ShirtGraphic") or child:IsA("BodyColors") then
			child:Destroy()
		elseif child:IsA("Accessory") then
			local handle = child:FindFirstChild("Handle")
			local mark = handle and handle:FindFirstChildOfClass("Attachment")
			local onHead = mark ~= nil and head:FindFirstChild(mark.Name) ~= nil
			-- (hair of the newer kind wraps round the head it is on, and the head stays the avatar's own: it fits. Until 2026-12-29
			-- everything that wraps was taken off, so 20 of the computer lifters' 29 hairs were never seen, and a player with such
			-- hair was bald. All 20 looked at on a muscle body in Studio. Clothes that wrap still go: the body has no cage for them.)
			local wraps = handle ~= nil and handle:FindFirstChildOfClass("WrapLayer") ~= nil
			if not onHead or (wraps and head:FindFirstChildOfClass("WrapTarget") == nil) then
				child:Destroy()
			end
		end
	end
	for partName, jointName in pairs(JOINT_OF) do
		local old = character:FindFirstChild(partName)
		local template = t.body:FindFirstChild(partName)
		local joint = t.joints[jointName]
		if old == nil or not old:IsA("BasePart") or template == nil or joint == nil then
			warn("[LifterBodyService] missing " .. partName .. " for " .. label)
			continue
		end
		local new = template:Clone() :: MeshPart
		for _, d in ipairs(new:GetChildren()) do
			d:Destroy()
		end
		new.Size = template.Size * t.scale
		-- Every mark comes along: rig marks to the new joints, the rest (accessory marks) scaled to the new size.
		for _, mark in ipairs(old:GetChildren()) do
			if mark:IsA("Attachment") then
				local copy = mark:Clone()
				copy.Parent = new
				place(copy, mark.Position * (new.Size / (old :: BasePart).Size))
			end
		end
		local own = new:FindFirstChild(jointName .. "RigAttachment")
		if own and own:IsA("Attachment") then
			place(own, joint.inChild * t.scale)
		end
		-- The avatar's own skin shade (its head's colour) on every part: the shade the player picked is what shows. (The
		-- live muscle body's pieces read their own Color exactly since 2026-12-08: MuscleBody.buildPiece, "SKIN COLOUR".)
		new.Color = skin
		new.Anchored = false
		new.CanCollide = (old :: BasePart).CanCollide
		local originalSize = Instance.new("Vector3Value")
		originalSize.Name = "OriginalSize"
		originalSize.Value = new.Size
		originalSize.Parent = new
		humanoid:ReplaceBodyPartR15(Enum.BodyPartR15[partName], new)
	end
	for jointName, joint in pairs(t.joints) do
		local parent = character:FindFirstChild(joint.parent)
		local mark = parent and parent:FindFirstChild(jointName .. "RigAttachment")
		if mark and mark:IsA("Attachment") then
			place(mark, joint.inParent * t.scale)
		end
	end
	local upper = character:FindFirstChild("UpperTorso")
	for _, name in ipairs({ "NeckRigAttachment", "NeckAttachment" }) do
		local mark = upper and upper:FindFirstChild(name)
		if mark and mark:IsA("Attachment") then
			place(mark, t.neckMark * t.scale)
		end
	end
	humanoid:BuildRigFromAttachments()
	local headScale = humanoid:FindFirstChild("HeadScale")
	if headScale and headScale:IsA("NumberValue") then
		-- (a muscle body's head grows with its weight class's height, user 2026-12-11: MuscleBody.headScale)
		headScale.Value = (ClothesConfig.Bodies[build].headScale or ClothesConfig.HeadScale)
			* (if muscle and not muscle.coach then MuscleBody.headScale(muscle.classKg) else 1)
	end
	-- (a coach's body stands on his own skeleton: ClothesConfig.Bodies[build].hipHeight)
	humanoid.HipHeight = (ClothesConfig.Bodies[build].hipHeight or ClothesConfig.HipHeight) * t.scale.Y
	local root = character:FindFirstChild("HumanoidRootPart")
	if muscle and root and root:IsA("BasePart") then
		-- (its own skeleton: the root node's height over the soles, less half the root part)
		humanoid.HipHeight = muscle.rootAboveSoles - root.Size.Y / 2
	end
	if muscle then
		addMuscleHandShapes(character, muscle, skin)
	else
		addHandShapes(character, build, skin, t.scale)
	end
	character:SetAttribute(ClothesConfig.BodyAttribute, true)
	character:SetAttribute(ClothesConfig.BodyAttribute .. "Build", build)
	character:SetAttribute(ClothesConfig.MuscleBodyAttribute, if muscle then true else nil)
	character:SetAttribute(ClothesConfig.MuscleStatsAttribute, if muscle then muscle.levels else nil)
	character:SetAttribute(ClothesConfig.MuscleClassAttribute, if muscle then muscle.classKg else nil)
	character:SetAttribute(CoachBodyConfig.Attribute, if muscle then muscle.coach else nil)
	return true
end

--[[
	The live muscle body's clothes (GAME_DESIGN §38.8): SHORTS ARE ALWAYS ON, in the outfit's bottom colour; a worn
	singlet or suit (gear toggle on) replaces them, in its shop colours; a worn belt goes over either. The garments are
	fitted to the body by the game (MuscleWear), and so are worn knee sleeves / knee wraps and wrist wraps
	(MuscleGearLimbs, 2026-12-12), and the bench shirt (MuscleGearFit.benchShirt + MuscleGearLimbs.shirtSleeve). Since
	2026-12-22 the CLOTHES page's plain clothes too: the outfit's shirt (T-shirt, long sleeve, tank top or none), joggers
	in place of the shorts, and sneakers (MuscleGearFit.top, MuscleGearLimbs.sleeve / knee "pant" / shoe).

	AT A MEET A SINGLET IS REQUIRED (§38.8), whatever the gear toggle says: while the lifter is in a running meet
	(the meets' own player attributes below) the saved singlet or suit goes on even with gear off, and a lifter with
	none wears a plain one in their shorts' colour (a look only: it is no gear item and gives nothing). The rest of
	the gear still follows the toggle. LifterBodyService.start redresses the lifter when a meet starts and ends.
]]
local MUSCLE_SHORTS_COLOUR = Color3.fromRGB(24, 24, 27)
local MEET_ATTRIBUTES = { LocalMeetConfig.PlatformAttribute, MockMeetConfig.SlotAttribute }
local function atMeet(player: Player): boolean
	for _, attribute in ipairs(MEET_ATTRIBUTES) do
		if player:GetAttribute(attribute) ~= nil then
			return true
		end
	end
	return false
end
-- A singlet's or suit's shop colours as muscle-body cloth (Black / Red / Trim or Body / Panel / Trim: main, side
-- panel, edges).
local function singletWant(singlet: any): MuscleWear.Want
	local c = singlet.colours
	local main = c.Black or c.Body or MUSCLE_SHORTS_COLOUR
	local panel = c.Red or c.Panel or main
	return { cut = "singlet", main = main, panel = panel, piping = c.Trim or panel,
		print = if singlet.print and singlet.print.image ~= "rbxassetid://0" then singlet.print else nil,
		skins = if singlet.skin then { Singlet = singlet.skin } else nil }
end

-- The worn limb and waist gear onto `want` (`worn`: slot -> ShopConfig id, only what is worn): the lever belt, knee
-- sleeves or knee wraps (refitted to the muscle body 2026-12-12), wrist wraps, the bench shirt.
local function addMuscleGear(want: MuscleWear.Want, worn: { [string]: string })
	local belt = if worn.Belt then ShopConfig.find(worn.Belt) else nil
	want.belt = if belt then belt.colours else nil
	local knees = if worn.KneeSleeves then ShopConfig.find(worn.KneeSleeves) else nil
	want.knees = if knees then { kind = if knees.category == "KNEE WRAPS" then "wrap" else "sleeve", colours = knees.colours }
		else nil
	local wrists = if worn.WristWraps then ShopConfig.find(worn.WristWraps) else nil
	want.wrists = if wrists then wrists.colours else nil
	local benchShirt = if worn.BenchShirt then ShopConfig.find(worn.BenchShirt) else nil
	want.benchShirt = if benchShirt then benchShirt.colours else nil
	-- (skins: the Lava set, GearSkinConfig)
	local skins = want.skins or {}
	skins.Belt = if belt then belt.skin else nil
	skins.Knees = if knees then knees.skin else nil
	skins.Wrists = if wrists then wrists.skin else nil
	want.skins = if next(skins) then skins else nil
end

-- The worn accessory and outfit onto the `want` of a figure of the game's (as muscleWant does for a player). `meet`: the
-- outfit is worn out of sight, for the set's own celebration to show.
local function addExtras(figure: Model, want: MuscleWear.Want, worn: { [string]: string }, meet: boolean)
	local accessory = if worn.Accessory then ShopConfig.find(worn.Accessory) else nil
	local over = if worn.Outfit then ShopConfig.find(worn.Outfit) else nil
	if accessory == nil and over == nil then
		return
	end
	local props: { string } = {}
	for _, item in ipairs({ accessory or false, over or false } :: { any }) do
		for _, prop in ipairs(if item and item.props then item.props else {}) do
			table.insert(props, prop)
		end
	end
	if over then
		figure:SetAttribute("OutfitTucked", if meet then true else nil)
		figure:SetAttribute("OutfitAway", if meet then true else nil)
		if over.coat then
			want.coat = { main = over.coat.main, lining = over.coat.lining, rope = over.coat.rope, skin = over.skin, cut = over.coat.cut }
		end
	end
	want.props = props
end

-- `want` as it is in `lift`'s mode: the skins, and the singlet's plain colours under them.
local MODE_LIFTS = { "Squat", "Bench", "Deadlift" }
local function inMode(want: MuscleWear.Want, lift: any): MuscleWear.Want
	if lift == GearSkinConfig.AsleepMode and want.skins then
		-- (what changes with the lift is gone: a plain singlet, no belt, sleeves or wraps of that set. Anything else stays on)
		local out = table.clone(want)
		local left: { [string]: string } = {}
		for kind, name in pairs(want.skins) do
			if not GearSkinConfig.hasModes({ [kind] = name }) then
				left[kind] = name
			elseif kind == "Singlet" then
				local cloth = GearSkinConfig.AsleepCloth
				out.main, out.panel, out.piping = cloth.main, cloth.main, cloth.piping
			elseif kind == "Belt" then
				out.belt = nil
			elseif kind == "Knees" then
				out.knees = nil
			elseif kind == "Wrists" then
				out.wrists = nil
			end
		end
		out.skins = left
		return out
	end
	local skins = GearSkinConfig.inMode(want.skins, if typeof(lift) == "string" then lift else nil)
	if skins == want.skins then
		return want
	end
	local out = table.clone(want)
	out.skins = skins
	local skin = GearSkinConfig.find(if skins then skins.Singlet else nil)
	if skin and want.skins and skins and skins.Singlet ~= want.skins.Singlet then
		out.main, out.panel, out.piping = skin.plain.Singlet, skin.plain.Singlet, skin.plain.Cloth
	end
	return out
end
-- The plain shirt in the colour its singlet's skin asks for (GearSkinConfig `shirt`), if it does: grey sleeves beside Brunhild's
-- gear looked like the Golden King's shoulder pads (user 2026-12-25).
local function matchShirt(want: MuscleWear.Want): MuscleWear.Want
	local skin = GearSkinConfig.find(if want.skins then want.skins.Singlet else nil)
	local gown = if skin then skin.gown else nil
	if skin and gown then
		-- (a dress comes with its own blouse and its boots, whatever else is picked)
		local out = table.clone(want)
		if want.benchShirt == nil then
			out.top = { style = if gown.sleeves == "Long" then "LongSleeve" else "Tee", main = gown.blouse.main, trim = gown.blouse.trim }
		end
		out.shoes = want.shoes or {}
		return out
	end
	if skin == nil or skin.shirt == nil or want.top == nil then
		return want
	end
	local out = table.clone(want)
	out.top = { style = want.top.style, main = skin.shirt.main, trim = skin.shirt.trim }
	return out
end

-- What `worn` and the saved clothes come to on this character's muscle body.
-- (`stage`: for a copy of the player the admin films, Admin/FilmStudio: "Gym" or "Meet" says how it is dressed, in just `worn`)
local function muscleWant(player: Player, character: Model, worn: { [string]: string }, stage: string?): MuscleWear.Want
	local gearOn = stage ~= nil or PlayerDataService.getGearOn(player) ~= false
	local meet = if stage then stage == "Meet" else atMeet(player)
	local saved = if meet then PlayerDataService.getWorn(player) else nil
	local singletId = if gearOn then worn.Singlet elseif saved then saved.Singlet else nil
	local singlet = if singletId then ShopConfig.find(singletId) else nil
	local outfit = PlayerDataService.getOutfit(player)
	-- (a trim a shade off the cloth, lighter on dark cloth and darker on light: waistbands, hems, collars, cuffs)
	local function shade(main: Color3): Color3
		local grey = main.R * 0.3 + main.G * 0.59 + main.B * 0.11
		return if grey < 0.25 then main:Lerp(Color3.new(1, 1, 1), 0.16) else main:Lerp(Color3.new(0, 0, 0), 0.28)
	end
	-- (one piece of the saved outfit: its item and its colour, or nil)
	local function picked(kind: string): (ClothesConfig.Item?, Color3?)
		local choice = if outfit then outfit[kind] else nil
		local colour = if choice then ClothesConfig.colour(choice.colour) else nil
		return if choice then ClothesConfig.item(choice.item) else nil, if colour then colour.colour else nil
	end
	local want: MuscleWear.Want
	if singlet then
		want = singletWant(singlet)
	else
		local bottom, colour = picked("Bottom")
		local main = colour or MUSCLE_SHORTS_COLOUR
		-- (joggers in place of the shorts, the player's pick; at a meet the plain singlet stands in for either)
		local cut = if meet then "singlet" elseif bottom and bottom.id == "Joggers" then "joggers" else "shorts"
		want = { cut = cut, main = main, panel = main, piping = shade(main) }
	end
	-- (the belt and limb gear only with the gear toggle on)
	addMuscleGear(want, if gearOn then worn else {})
	-- (2026-12-24) The worn accessory (always), and the outfit: a long coat and what is carried with it. The coat stays
	-- off at a meet: the referees have to see the singlet, and the bar is there. (With the set's own celebration in a slot
	-- it is worn there out of sight, "OutfitAway", for the celebration to show: client Meet/FerryMoves.)
	local props: { string } = {}
	local accessory = if gearOn and worn.Accessory then ShopConfig.find(worn.Accessory) else nil
	for _, prop in ipairs(if accessory and accessory.props then accessory.props else {}) do
		table.insert(props, prop)
	end
	local over = if gearOn and worn.Outfit then ShopConfig.find(worn.Outfit) else nil
	if over and meet then
		local needed = stage ~= nil
		for attempt = 1, 3 do
			local celebration = CelebrationConfig.get(PlayerDataService.getCelebration(player, attempt))
			needed = needed or (celebration ~= nil and celebration.showsOutfit == true)
		end
		if needed then
			character:SetAttribute("OutfitTucked", true)
		else
			over = nil
		end
	end
	character:SetAttribute("OutfitAway", if over and meet then true else nil)
	if over then
		for _, prop in ipairs(over.props or {}) do
			table.insert(props, prop)
		end
		if over.coat then
			want.coat = { main = over.coat.main, lining = over.coat.lining, rope = over.coat.rope, skin = over.skin, cut = over.coat.cut }
		end
	end
	want.props = props
	-- THE PLAIN SHIRT AND THE SHOES (2026-12-22, GAME_DESIGN §38.8: the shirt is the player's choice, also under the
	-- meet's singlet): the outfit's shirt unless it is "no shirt" or a bench shirt is worn (the bench shirt replaces
	-- it, user 2026-11-29); the outfit's shoes always.
	-- (the black aura takes whatever is under it into its own black: shirt and shoes)
	-- (`under`: a glow over a colour of its own, the Gold Gale's gold over black)
	local taken = if over and over.under then over.under elseif want.coat and want.coat.cut == "Aura" then want.coat.main else nil
	local shirt, shirtColour = picked("Shirt")
	if shirt and not shirt.none and want.benchShirt == nil then
		-- (a crate fit's own shirt colour, GearSkinConfig.crateFit, while the shirt is still the grey everyone starts in)
		local fit = GearSkinConfig.find(if want.skins then want.skins.Singlet else nil)
		local plain = ClothesConfig.colour(ClothesConfig.Default.Shirt.colour)
		if fit and fit.shirt and plain and (shirtColour == nil or shirtColour == plain.colour) then
			shirtColour = fit.shirt.main
		end
		local main = taken or shirtColour or Color3.fromRGB(128, 131, 138)
		want.top = { style = shirt.id, main = main, trim = shade(main) }
	end
	local shoes, shoeColour = picked("Shoes")
	if shoes then
		local upper = taken or shoeColour or Color3.fromRGB(232, 232, 228)
		want.shoes = { Upper = upper, Trim = shade(upper), Lace = taken, Sole = if taken then taken elseif shoes.fixed then shoes.fixed.SneakersSole else nil }
	end
	return want
end

local function dressMuscle(player: Player, character: Model, worn: { [string]: string })
	local want = muscleWant(player, character, worn)
	-- GEAR WITH MODES (Brunhild's set): in the lift it is worn for now, or its default one; the others are made while nothing
	-- waits for them, so the change at the bar is quick.
	if GearSkinConfig.hasModes(want.skins) then
		local base = want
		character:SetAttribute("GearHasModes", true)
		want = matchShirt(inMode(base, character:GetAttribute(GearSkinConfig.ModeAttribute)))
		task.spawn(function()
			if MuscleWear.dress(character, want) then
				-- (her plain singlet first, and sent ahead: a miss needs it at one moment)
				MuscleWear.sendAhead(character, matchShirt(inMode(base, GearSkinConfig.AsleepMode)))
				for _, lift in ipairs(MODE_LIFTS) do
					MuscleWear.prepare(character, matchShirt(inMode(base, lift)))
				end
			end
		end)
		return
	end
	character:SetAttribute("GearHasModes", nil)
	-- (a first fit for a body takes a few hundred milliseconds: never hold up whoever asked)
	task.spawn(MuscleWear.dress, character, want)
end

--[[
	Puts a computer lifter's `figure` (an R15 model, not yet in the world) on its muscle body, `build` kept as its build
	(as for a player), and dresses it in `worn` (slot -> ShopConfig id). A meet singlet is always on: with none worn,
	a plain one in `plain`. Returns false (nothing changed) when the muscle body is off or cannot be made; the caller
	then gives it the cartoon body. Yields while its body is built for the first time.
]]
function LifterBodyService.prepareMuscleFigure(figure: Model, build: string, bodyweightKg: number,
	numbers: { [string]: number }, worn: { [string]: string }, plain: Color3): boolean
	if not (LifterBodyService.enabled() and LifterBodyService.muscleEnabled()) or LifterBodyService.hasBody(figure) then
		return false
	end
	local level, classKg = LifterBodyService.figureMuscle(bodyweightKg, numbers)
	local muscle = MuscleBody.templatesFor(level, level, level, classKg)
	if muscle == nil or not swapBody(figure, build, figure.Name, muscle) then
		return false
	end
	MuscleWear.markBare(figure) -- (before it is in the world: it was seen bare for a frame or two on arriving, 2026-12-30)
	local singlet = if worn.Singlet then ShopConfig.find(worn.Singlet) else nil
	local want: MuscleWear.Want = if singlet then singletWant(singlet)
		else { cut = "singlet", main = plain, panel = plain, piping = plain:Lerp(Color3.new(1, 1, 1), 0.5) }
	addMuscleGear(want, worn)
	addExtras(figure, want, worn, true)
	-- (MuscleWear dresses only a figure in the world, and the caller puts it there next: with the fit already made the
	--  dress ran before that and gave up, a computer lifter in no clothes at all, Studio 2026-12-15)
	task.spawn(function()
		-- (2026-12-30: it gave up when the figure was not in the world within 30 seconds, and tried only once. With 20 lifters
		--  made at the same time some took longer, and those stood there with no clothes: user, "some npcs spawned with no
		--  cloths". Now it waits as long as it takes, and tries again until the clothes are on)
		local deadline = os.clock() + 600
		while figure.Parent == nil and os.clock() < deadline do
			task.wait(0.1)
		end
		for try = 1, 12 do
			if figure.Parent == nil or LifterBodyService.dressFigure(figure, want)
				or figure:FindFirstChild(ClothesConfig.FolderName) ~= nil then
				return
			end
			task.wait(math.min(0.5 * try, 4))
		end
		warn("[LifterBodyService] could not dress " .. figure.Name)
	end)
	return true
end

--[[
	Rebuilds the character's clothes from the save. `worn` is the gear actually being worn (GearService): with the gear
	toggle on and a singlet or suit worn, the bottom comes off so the legs show; the shirt stays, except under a bench
	shirt (gear v15, 2026-11-29: the bench shirt is skin-tight and covers the whole shirt, whose stiffened cuffs came
	through it; an exception to the 2026-11-16 "gear never removes anything under it", approved by the user
	2026-11-29).
]]
function LifterBodyService.dressOutfit(player: Player, character: Model, worn: { [string]: string })
	if character:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true then
		dressMuscle(player, character, worn)
		return
	end
	local old = character:FindFirstChild(ClothesConfig.FolderName)
	if old then
		old:Destroy()
	end
	if not LifterBodyService.hasBody(character) then
		return
	end
	local build = character:GetAttribute(ClothesConfig.BodyAttribute .. "Build")
	local outfit = PlayerDataService.getOutfit(player)
	if typeof(build) ~= "string" or outfit == nil then
		return
	end
	local gearOn = PlayerDataService.getGearOn(player) ~= false
	dress(character, build, function(kind)
		local choice = outfit[kind]
		local colour = choice and ClothesConfig.colour(choice.colour)
		if choice == nil or colour == nil or (kind == "Bottom" and gearOn and worn.Singlet ~= nil)
			or (kind == "Shirt" and gearOn and worn.BenchShirt ~= nil) then
			return nil, nil
		end
		return ClothesConfig.item(choice.item), colour.colour
	end)
end

--[[
	Puts clothes on a character with the lifter body: for each kind, `pick(kind)` says the item and its colour (nil =
	none). Returns the new folder, or nil.
]]
function dress(character: Model, build: string, pick: (string) -> (ClothesConfig.Item?, Color3?)): Folder?
	local old = character:FindFirstChild(ClothesConfig.FolderName)
	if old then
		old:Destroy()
	end
	if character:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true then
		return nil            -- (the build's clothes are shaped for its own body, not the live muscle body: none yet)
	end
	local t = getTemplates(build)
	local clothes = getClothes(build)
	if t == nil or clothes == nil then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = ClothesConfig.FolderName
	for _, kind in ipairs(ClothesConfig.Kinds) do
		local item, colour = pick(kind)
		if item == nil or colour == nil then
			continue
		end
		for _, piece in ipairs(clothes:GetChildren()) do
			local prefix, partName = string.match(piece.Name, "^(.-)__(.+)$")
			if prefix == nil or not piece:IsA("MeshPart") then
				continue
			end
			local fixed = item.fixed and item.fixed[prefix]
			if prefix ~= item.id and fixed == nil then
				continue
			end
			attach(folder, character, t, piece :: MeshPart, partName :: string, (fixed or colour) :: Color3)
		end
	end
	folder.Parent = character
	return folder
end

-- One clothes piece onto the body part it is worn over, in `colour`.
function attach(folder: Folder, character: Model, t: Templates, piece: MeshPart, partName: string, colour: Color3)
	local bodyPart = character:FindFirstChild(partName)
	local rest = t.rest[partName]
	if bodyPart == nil or not bodyPart:IsA("BasePart") or rest == nil then
		return
	end
	local copy = piece:Clone() :: MeshPart
	for _, d in ipairs(copy:GetChildren()) do
		d:Destroy()
	end
	copy.Color = colour
	copy.Anchored = false
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.Massless = true
	-- A Weld with the offset written out, never a WeldConstraint: a WeldConstraint keeps wherever the parts
	-- happen to be, and a computer lifter's / staff figure is dressed before it is parented, while its new
	-- body parts still sit where the swap left them (Studio 2026-11-16: their clothes floated up to 3+ studs
	-- off the body once the rig came together; the player, dressed in the workspace, was exact).
	local offset = rest:ToObjectSpace(piece.CFrame)
	if t.scale ~= Vector3.one then
		-- (a stretched body, ClothesConfig bodyScale: the piece stretched with it, and its place on the part)
		copy.Size = piece.Size * t.scale
		offset = CFrame.new(offset.Position * t.scale) * offset.Rotation
	end
	copy.CFrame = bodyPart.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = bodyPart
	weld.Part1 = copy
	weld.C0 = offset
	weld.Parent = copy
	copy.Parent = folder
end

--[[
	A COACH'S OWN OUTFIT (CoachLookConfig, user 2026-12-01): every piece of his clothes model, each in the colour
	`colourFor(item)` gives (the coaches' garments are their own: a tank and lever belt, a towel, a track jacket ...,
	not the players' shirt / bottom / shoes). Returns the new folder, or nil.
]]
function dressAll(character: Model, build: string, colourFor: (string) -> Color3): Folder?
	local old = character:FindFirstChild(ClothesConfig.FolderName)
	if old then
		old:Destroy()
	end
	local t = getTemplates(build)
	local clothes = getClothes(build)
	if t == nil or clothes == nil then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = ClothesConfig.FolderName
	for _, piece in ipairs(clothes:GetChildren()) do
		local item, partName = string.match(piece.Name, "^(.-)__(.+)$")
		if item and partName and piece:IsA("MeshPart") then
			attach(folder, character, t, piece :: MeshPart, partName, colourFor(item))
		end
	end
	folder.Parent = character
	return folder
end

local function viewFor(player: Player): ClothesRemotes.ClothesView?
	local outfit = PlayerDataService.getOutfit(player)
	local gearOn = PlayerDataService.getGearOn(player)
	local data = PlayerDataService.getData(player)
	if outfit == nil or gearOn == nil or data == nil then
		return nil
	end
	local owned = {}
	for _, item in ipairs(ClothesConfig.Items) do
		if item.free or (typeof((data :: any).inventory) == "table" and typeof((data :: any).inventory.clothes) == "table"
			and (data :: any).inventory.clothes[item.id] == true) then
			table.insert(owned, item.id)
		end
	end
	return { outfit = outfit, owned = owned, gearOn = gearOn, lifterBody = LifterBodyService.hasBody(player.Character) }
end

local function tooFast(player: Player): boolean
	local now = os.clock()
	if lastAsked[player] and now - lastAsked[player] < TOO_FAST_SECONDS then
		return true
	end
	lastAsked[player] = now
	return false
end

-- `worn` (slot -> ShopConfig id) made ahead for the body the player has now, and sent to their game, so that putting it on later
-- takes a moment instead of seconds (the dream's change of clothes, World/TutorialDream). Nothing changes on anyone. Yields.
function LifterBodyService.makeAhead(player: Player, worn: { [string]: string })
	local character = player.Character
	if character and character:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true then
		MuscleWear.sendAhead(character, muscleWant(player, character, worn))
	end
end

-- What a figure of the game's wears in the gear `worn` (slot -> ShopConfig id), over a plain singlet when there is none.
function LifterBodyService.figureWant(figure: Model, worn: { [string]: string }, plain: Color3, meet: boolean): MuscleWear.Want
	local singlet = if worn.Singlet then ShopConfig.find(worn.Singlet) else nil
	local want: MuscleWear.Want = if singlet then singletWant(singlet)
		else { cut = "singlet", main = plain, panel = plain, piping = plain:Lerp(Color3.new(1, 1, 1), 0.5) }
	addMuscleGear(want, worn)
	addExtras(figure, want, worn, meet)
	return want
end

-- Dresses a figure of the game's (already in the world) in `want`. Gear with modes (Brunhild's set) changes with its lift, as a
-- player's does. False when it could not be dressed. Yields.
function LifterBodyService.dressFigure(figure: Model, want: MuscleWear.Want): boolean
	if not GearSkinConfig.hasModes(want.skins) then
		return MuscleWear.dress(figure, want)
	end
	local function now(): MuscleWear.Want
		return matchShirt(inMode(want, figure:GetAttribute(GearSkinConfig.ModeAttribute)))
	end
	figure:SetAttribute("GearHasModes", true)
	if not MuscleWear.dress(figure, now()) then
		return false
	end
	require(script.Parent:WaitForChild("GearModes") :: any).watchFigure(figure, function()
		task.spawn(MuscleWear.dress, figure, now())
	end)
	task.spawn(function()
		MuscleWear.sendAhead(figure, matchShirt(inMode(want, GearSkinConfig.AsleepMode)))
		for _, lift in ipairs(MODE_LIFTS) do
			MuscleWear.prepare(figure, matchShirt(inMode(want, lift)))
		end
	end)
	return true
end

--[[
	A stand-in of the player as they really are (their own body, the clothes and gear of their save), put into `holder` and dressed
	there, while they themselves still wear the dream's body: the waking-up scene has it at once (client World/DreamScene), and the
	body and clothes it needed are ready for regrow. Nil when it could not be made. Yields.
	`film`: a copy for the admin's camera (Admin/FilmStudio), in the gear `worn` instead of what they wear, for "Gym" or "Meet";
	or (`big`) for Titan Fuel's scene, at another class and other levels in what they wear now (Economy/TitanBody).
]]
function LifterBodyService.ownFigure(player: Player, holder: Instance, film: { worn: { [string]: string }?, stage: string?, big: { classKg: number, levels: Vector3 }? }?): Model?
	local character = player.Character
	local build = character and character:GetAttribute(ClothesConfig.BodyAttribute .. "Build")
	if character == nil or typeof(build) ~= "string" or character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return nil
	end
	local squat, deadlift, bench = LifterBodyService.muscleLevels(player, film == nil)
	local class = LifterBodyService.muscleClass(player, film == nil)
	local big = if film then film.big else nil
	if big then
		squat, deadlift, bench, class = big.levels.X, big.levels.Y, big.levels.Z, big.classKg
	end
	local muscle = MuscleBody.templatesFor(squat, deadlift, bench, class)
	if muscle == nil or player.Character ~= character or holder.Parent == nil then
		return nil
	end
	local was = character.Archivable
	character.Archivable = true
	local figure = character:Clone()
	character.Archivable = was
	for _, d in ipairs(figure:GetDescendants()) do
		if d.Name == ClothesConfig.FolderName or d.Name == ClothesConfig.OldFolderName or d:IsA("BaseScript") or d:IsA("Sound") or d:IsA("BillboardGui")
			or d:IsA("ProximityPrompt") or d:IsA("ForceField") or d:IsA("Tool") then
			d:Destroy()
		end
	end
	figure.Name = "Self"
	if not swapBody(figure, build, player.Name, muscle) then
		figure:Destroy()
		return nil
	end
	figure:SetAttribute(ClothesConfig.BareAttribute, true)
	figure.Parent = holder
	local want
	if film then
		-- (nothing of what the player was in the middle of comes along)
		for name in pairs(figure:GetAttributes()) do
			if string.find(name, "^Acted") or string.find(name, "^SetTheme") or name == "MeetLift" or name == "StationPose" or name == GearSkinConfig.ModeAttribute then
				figure:SetAttribute(name, nil)
			end
		end
		want = muscleWant(player, figure, if big and PlayerDataService.getGearOn(player) == false then {} else film.worn or PlayerDataService.getWorn(player) or {}, film.stage)
	else
		want = muscleWant(player, figure, if PlayerDataService.getGearOn(player) == false then {} else PlayerDataService.getWorn(player) or {})
		if GearSkinConfig.hasModes(want.skins) then
			want = matchShirt(inMode(want, nil))
		end
	end
	for _ = 1, 3 do
		if (if film then LifterBodyService.dressFigure(figure, want) else MuscleWear.dress(figure, want)) then
			return figure
		elseif figure.Parent == nil then
			return nil
		end
		task.wait(1)
	end
	figure:Destroy()
	return nil
end

-- GearService hands over its dressing (worn gear, then these clothes), so a change here redresses the whole character.
function LifterBodyService.setRedress(callback: (Player) -> ())
	redress = callback
end

function LifterBodyService.start()
	local remotes = ClothesRemotes.createOnServer(ReplicatedStorage)
	remotes.get.OnServerInvoke = function(player: Player): ClothesRemotes.ClothesView?
		if tooFast(player) then
			return nil
		end
		return viewFor(player)
	end
	remotes.set.OnServerInvoke = function(player: Player, kind: any, itemId: any, colourId: any)
		if tooFast(player) then
			return false, "One moment...", nil
		end
		if typeof(kind) ~= "string" or typeof(itemId) ~= "string" or typeof(colourId) ~= "string" then
			return false, "Unknown clothing.", nil
		end
		local ok, message = PlayerDataService.setOutfitPiece(player, kind, itemId, colourId)
		if ok and redress then
			redress(player)
		end
		return ok, message, viewFor(player)
	end
	remotes.gear.OnServerInvoke = function(player: Player, on: any)
		if tooFast(player) then
			return false, "One moment...", nil
		end
		if typeof(on) ~= "boolean" then
			return false, "On or off?", nil
		end
		local ok = PlayerDataService.setGearOn(player, on)
		if ok and redress then
			redress(player)
		end
		return ok, if not ok then "Your save hasn't loaded yet." elseif on then "Gear on." else "Gear off.", viewFor(player)
	end
	-- Pieces that never reached somebody's screen are made anew (MuscleWear.again). Looks only.
	-- (each figure on its own: with one question a second for all of them, a player's was thrown away when several figures' came
	--  together, and he stood there without clothes)
	local lastMissing: { [Player]: { [Instance]: number } } = {}
	remotes.missing.OnServerEvent:Connect(function(player: Player, figure: any, names: any, isAhead: any)
		if typeof(figure) ~= "Instance" or not figure:IsA("Model") or typeof(names) ~= "table" then
			return
		end
		-- (the scenes' own figures wait in ReplicatedStorage: the lava's giant)
		if not figure:IsDescendantOf(workspace) and not figure:IsDescendantOf(ReplicatedStorage) then
			return
		end
		local now = os.clock()
		local mine = lastMissing[player]
		if mine == nil then
			mine = {}
			lastMissing[player] = mine
		end
		for other, at in pairs(mine) do
			if now - at > 1 then
				mine[other] = nil
			end
		end
		if mine[figure] then
			return
		end
		mine[figure] = now
		local asked: { string } = {}
		for i = 1, 20 do
			local name = names[i]
			if typeof(name) ~= "string" then
				break
			end
			table.insert(asked, name)
		end
		if isAhead == true then
			-- (only for the player's own lifter)
			if player.Character == figure then
				MuscleWear.aheadAgain(figure, asked)
			end
			return
		end
		MuscleWear.again(figure, asked)
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastMissing[player] = nil
		lastAsked[player] = nil
	end)
	-- A muscle body's clothes change when its meet starts and ends (dressMuscle: a singlet is required at a meet).
	local function watchMeets(player: Player)
		for _, attribute in ipairs(MEET_ATTRIBUTES) do
			player:GetAttributeChangedSignal(attribute):Connect(function()
				local character = player.Character
				if redress and character and character:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true then
					redress(player)
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(watchMeets)
	for _, player in ipairs(Players:GetPlayers()) do
		watchMeets(player)
	end
	if LifterBodyService.enabled() then
		task.spawn(getTemplates, ClothesConfig.DefaultBuild)
	end
	-- NEVER WITHOUT CLOTHES (user 2026-12-28): a lifter whose dressing failed (nothing on at all, look after look) is dressed again.
	task.spawn(function()
		local bare: { [Player]: number } = {}
		while true do
			task.wait(UNDRESSED_LOOK_SECONDS)
			for _, player in ipairs(Players:GetPlayers()) do
				local character = player.Character
				local without = character ~= nil and character:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true
					and character:FindFirstChild(ClothesConfig.FolderName) == nil
				bare[player] = if without then (bare[player] or 0) + 1 else nil
				if (bare[player] or 0) >= UNDRESSED_LOOKS and redress then
					bare[player] = nil
					warn("[LifterBodyService] " .. player.Name .. " had no clothes on: dressed again")
					redress(player)
				end
			end
			for player in pairs(bare) do
				if player.Parent == nil then
					bare[player] = nil
				end
			end
		end
	end)
end

return LifterBodyService
