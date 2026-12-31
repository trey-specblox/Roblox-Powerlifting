--!strict
--[[
	FarBodies
	Client / World

	Shows the LIGHT TWIN of everybody who is far from the camera (server Economy/FarBody: one mesh of a few thousand triangles in
	the same shape and colours, moving on the same joints) in place of their twenty-seven pieces and 80,000 triangles. On this
	player's screen only; nothing is sent. This player's own lifter is never swapped, nor whoever is lifting or acting out a
	scene near enough to be watched.

	NO GAP AND NO FLICKER: the twin is shown first and the pieces are taken out of sight a moment later (and the other way round);
	somebody goes over at one distance and comes back at a shorter one; a few people each step.
	THE PIECES ARE HIDDEN WITH LocalTransparencyModifier, which scenes use too: when a scene has changed it meanwhile this
	steps back, and what it hid itself never stays hidden (`owed`).
]]

local AssetService = game:GetService("AssetService")
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))
local AuraPace = require(script.Parent:WaitForChild("AuraPace"))

local FarBodies = {}

local STEP = 0.1
local FAR, FAR_TIGHT = 52, 30 -- studs from the camera (tight: a phone, or a picture that runs slowly)
local HERO, HERO_TIGHT = 130, 60 -- somebody lifting or acting
-- How many people are drawn in full at most, the nearest first and whoever lifts before the rest; nobody nearer than CLOSE is ever swapped.
local FULL, FULL_TIGHT = 14, 5
local CLOSE = 16
local BACK = 6 -- studs nearer before they are themselves again
local SWAPS = 5 -- people a step
local LOOK_AGAIN = 4 -- seconds between two looks at whether a twin that stands there can still be drawn
local OWED = 60 -- seconds what was hidden here is watched afterwards

type State = { twin: MeshPart, figure: Model, torso: BasePart, outfit: Instance?, mode: string, at: number, hidden: { Instance },
	ready: boolean, asking: boolean, nextAsk: number, owedTill: number, restTill: number, lookAt: number }
local states: { [MeshPart]: State } = {}

local function look(d: Instance): any
	return d
end

-- What a twin is made of: the body, the clothes, the hands. Anything else on somebody (hair, a referee's drawn head, a headset, a
-- clipboard, a medal) stays as it is. (Until 2026-12-30 everything but the head and the hair went: the staff's faces are a
-- piece of their own, "HeadShape", so spotters stood there with hair and no head.)
local STANDS_FOR: { [string]: boolean } = { [ClothesConfig.FolderName] = true, [ClothesConfig.OldFolderName] = true, HandShapes = true }
for _, name in ipairs({ "UpperTorso", "LowerTorso", "UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot" }) do
	if name:find("Torso") then
		STANDS_FOR[name] = true
	else
		STANDS_FOR["Left" .. name], STANDS_FOR["Right" .. name] = true, true
	end
end

-- Everything of the figure that the twin stands for.
local function pieces(state: State): { Instance }
	local keep: { [string]: boolean } = { Head = true, HumanoidRootPart = true }
	local names = state.twin:GetAttribute(ClothesConfig.FarBodyKeeps)
	if typeof(names) == "string" then
		for name in string.gmatch(names, "[^,]+") do
			keep[name] = true
		end
	end
	local list = {}
	local function add(from: Instance)
		for _, child in ipairs(from:GetChildren()) do
			if child == state.twin or child:IsA("Accessory") or keep[child.Name] or (from == state.figure and not STANDS_FOR[child.Name]) then
				continue
			end
			if child:IsA("BasePart") or child:IsA("Decal") then
				table.insert(list, child)
			end
			if child:IsA("BasePart") or child:IsA("Folder") then
				add(child)
			end
		end
	end
	add(state.figure)
	return list
end

local function showPieces(state: State)
	for _, d in ipairs(state.hidden) do
		if look(d).LocalTransparencyModifier == 1 then
			look(d).LocalTransparencyModifier = 0
		end
	end
end

local function near(state: State, now: number)
	if state.mode ~= "near" then
		if state.mode == "far" then
			showPieces(state)
			state.owedTill = now + OWED
		end
		state.mode, state.at = "leaving", now
	end
end

local function ask(state: State, now: number)
	if state.asking or now < state.nextAsk then
		return
	end
	state.asking = true
	task.spawn(function()
		local ok, mesh = pcall(function()
			return AssetService:CreateEditableMeshAsync(state.twin.MeshContent)
		end)
		if ok and mesh then
			mesh:Destroy()
			state.ready = true
		else
			state.ready = false
		end
		state.asking, state.nextAsk = false, os.clock() + 2
	end)
end

-- WHOSE BODY THIS SCREEN HAS LOST (MuscleWearGate): the twin is shown for them however near they are, this player's own lifter too,
-- until the server has made the body anew.
local standsIn: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
function FarBodies.standIn(figure: Instance, on: boolean)
	standsIn[figure] = if on then true else nil
end

local function step(now: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye = camera.CFrame.Position
	local tight = AuraPace.isTight()
	local own = Players.LocalPlayer.Character
	local swaps = 0
	-- who comes first
	local line: { { twin: MeshPart, d: number } } = {}
	for twin, state in pairs(states) do
		if twin.Parent == state.figure and state.figure ~= own and state.torso.Transparency < 1 and state.figure:IsDescendantOf(Workspace) then
			local d = (state.torso.Position - eye).Magnitude
			if state.figure:GetAttribute("MeetLift") ~= nil or state.figure:GetAttribute("ActedMove") ~= nil then
				d *= 0.5
			end
			-- (whoever is in full keeps their place against somebody only just nearer)
			table.insert(line, { twin = twin, d = if state.mode == "near" then d - BACK else d })
		end
	end
	table.sort(line, function(a, b)
		return a.d < b.d
	end)
	local place: { [MeshPart]: number } = {}
	for i, one in ipairs(line) do
		place[one.twin] = i
	end
	local full = if tight then FULL_TIGHT else FULL
	for twin, state in pairs(states) do
		local figure = state.figure
		if twin.Parent ~= figure or state.torso.Parent ~= figure then
			continue
		end
		if state.outfit == nil then
			state.outfit = figure:FindFirstChild(ClothesConfig.FolderName) -- (it can come after the twin)
		end
		local lost = standsIn[figure] == true
		local seen = (figure ~= own or lost) and figure:IsDescendantOf(Workspace) and state.torso.Transparency < 1
			and figure:FindFirstChild(ClothesConfig.FolderName) == state.outfit and twin.LocalTransparencyModifier < 1
		local away = (state.torso.Position - eye).Magnitude
		local hero = figure:GetAttribute("MeetLift") ~= nil or figure:GetAttribute("ActedMove") ~= nil
		local limit = if hero then (if tight then HERO_TIGHT else HERO) else (if tight then FAR_TIGHT else FAR)
		if state.mode ~= "near" then
			limit -= BACK
		end
		if (place[twin] or 0) > full then
			limit = math.min(limit, if state.mode == "near" then CLOSE else CLOSE - 3)
		end
		local far = seen and (away > limit or lost) and now > state.restTill
		if state.mode == "far" and now > state.lookAt then
			-- (a twin can be lost while it stands there too: then they are themselves again, 2026-12-30)
			state.lookAt = now + LOOK_AGAIN + math.random()
			state.nextAsk = 0
			ask(state, now)
		end
		if far and not state.ready then
			ask(state, now)
			far = false
		end
		if state.mode == "near" then
			if far and swaps < SWAPS and state.torso.LocalTransparencyModifier == 0 then
				swaps += 1
				state.hidden = pieces(state)
				state.mode, state.at = "coming", now
				twin.Transparency = 0
			elseif now < state.owedTill and state.torso.LocalTransparencyModifier == 1 and twin.LocalTransparencyModifier == 0 then
				-- (a scene put back what it had found while they were far)
				showPieces(state)
			end
		elseif state.mode == "coming" then
			if not far then
				near(state, now)
			elseif now - state.at >= STEP then
				state.mode = "far"
				for _, d in ipairs(state.hidden) do
					if d.Parent then
						look(d).LocalTransparencyModifier = 1
					end
				end
			end
		elseif state.mode == "far" then
			if twin.LocalTransparencyModifier == 1 then
				-- (a scene hides everybody: left as it is until it is over)
				continue
			elseif state.torso.LocalTransparencyModifier ~= 1 then
				state.restTill = now + 2
				near(state, now)
			elseif not far then
				near(state, now)
			end
		end
		if state.mode == "leaving" and now - state.at >= STEP * 0.9 then
			state.mode = "near"
			twin.Transparency = 1
		end
	end
end

local firsts: { [any]: MeshPart } = {}
local function add(twin: Instance)
	local figure = twin.Parent
	if not (twin:IsA("MeshPart") and figure and figure:IsA("Model")) or states[twin] then
		return
	end
	local torso = figure:FindFirstChild("UpperTorso")
	if not (torso and torso:IsA("BasePart")) then
		return
	end
	-- A COPY of somebody (a scene's giant, a celebration, a mirror) never has one: it is not made for another size, and the lava
	-- scene's giant, 4.6 times as big, was a brown block 129 studs high (user 2026-12-30).
	local number = twin:GetAttribute(ClothesConfig.FarBodyNumber)
	local first = if number ~= nil then firsts[number] else nil
	if (first ~= nil and first ~= twin and states[first] ~= nil) or math.abs(figure:GetScale() - 1) > 0.02 then
		twin.Transparency = 1
		task.defer(twin.Destroy, twin)
		return
	end
	if number ~= nil then
		firsts[number] = twin
	end
	twin.Transparency = 1 -- (a copy of somebody made while they were far)
	states[twin] = { twin = twin, figure = figure, torso = torso, outfit = figure:FindFirstChild(ClothesConfig.FolderName), mode = "near",
		at = 0, hidden = {}, ready = false, asking = false, nextAsk = 0, owedTill = 0, restTill = 0, lookAt = 0 }
end

local function remove(twin: Instance)
	local state = states[twin :: MeshPart]
	if state then
		states[twin :: MeshPart] = nil
		local number = twin:GetAttribute(ClothesConfig.FarBodyNumber)
		if number ~= nil and firsts[number] == twin then
			firsts[number] = nil
		end
		if state.mode == "far" then
			showPieces(state)
		end
	end
end

-- Whether their twin is what stands there now.
function FarBodies.isFar(figure: Instance): boolean
	for _, state in pairs(states) do
		if state.figure == figure then
			return state.mode == "far"
		end
	end
	return false
end

-- How many are swapped now, of how many who have a twin (the performance check asks).
function FarBodies.count(): (number, number)
	local far, all = 0, 0
	for _, state in pairs(states) do
		all += 1
		if state.mode == "far" then
			far += 1
		end
	end
	return far, all
end

local started = false
function FarBodies.start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(ClothesConfig.FarBodyTag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(ClothesConfig.FarBodyTag):Connect(remove)
	for _, twin in ipairs(CollectionService:GetTagged(ClothesConfig.FarBodyTag)) do
		add(twin)
	end
	task.spawn(function()
		while true do
			task.wait(STEP)
			step(os.clock())
		end
	end)
end

return FarBodies
