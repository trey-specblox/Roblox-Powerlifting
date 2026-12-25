--!strict
--[[
	MeetAnimationPreload
	Client / Meet

	Downloads every meet animation in the background as the game starts, so the first time one plays it is already here.
	(Studio 2026-11-15: the first rerack of a session showed the standing idle pose for about a third of a second between
	the lift and the rerack, while the rerack was still downloading: the arms swung down and back up, the "elbows and
	shoulders doing a full 360" the user saw at the bar.) Animations are small files; this loads about a hundred of them
	a few at a time and never waits on any. Nothing is shown or sent anywhere.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local StationAnimationConfig = require(Config:WaitForChild("StationAnimationConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local CelebrationConfig = require(Config:WaitForChild("CelebrationConfig"))
local EntranceConfig = require(Config:WaitForChild("EntranceConfig"))
local ClothesConfig = require(Config:WaitForChild("ClothesConfig"))
local EmoteConfig = require(Config:WaitForChild("EmoteConfig"))
local CeremonyConfig = require(Config:WaitForChild("CeremonyConfig"))
local MuscleLiftAnimations = require(Config:WaitForChild("MuscleLiftAnimations"))
local MuscleMoveAnimations = require(Config:WaitForChild("MuscleMoveAnimations"))
local NationalsConfig = require(Config:WaitForChild("NationalsConfig"))

local MeetAnimationPreload = {}

-- How many load together.
local BATCH = 8

-- Every meet animation id, the ones a lift needs first (set-ups, lifts, reracks, fails) at the front.
local function allIds(): { string }
	local ids: { string } = {}
	local seen: { [string]: boolean } = {}
	local function add(id: string?)
		if typeof(id) == "string" and id ~= "" and not seen[id] then
			seen[id] = true
			table.insert(ids, id)
		end
	end
	for _, id in pairs(StationAnimationConfig.AnimationIds) do
		add(id)
	end
	for _, setup in pairs(StationAnimationConfig.Setups) do
		add(setup.id)
	end
	-- (the sumo deadlift, 2026-11-28)
	add(StationAnimationConfig.Sumo.animationId)
	for _, setup in ipairs(StationAnimationConfig.Sumo.setups) do
		add(setup.id)
	end
	for _, fails in pairs(StationAnimationConfig.Sumo.fails) do
		for _, fail in ipairs(fails) do
			add(fail.id)
		end
	end
	for _, rerack in pairs(StationAnimationConfig.Reracks) do
		add(rerack.id)
	end
	for _, fails in pairs(StationAnimationConfig.Fails) do
		for _, fail in ipairs(fails) do
			add(fail.id)
		end
	end
	for _, style in pairs(StationAnimationConfig.FailStyles) do
		for _, fails in pairs(style.fails) do
			for _, fail in ipairs(fails) do
				add(fail.id)
			end
		end
	end
	add(LocalMeetConfig.Chalk.LifterAnimationId)
	add(LocalMeetConfig.Chalk.CoachBackAnimationId)
	add(LocalMeetConfig.Chalk.CoachTalkAnimationId)
	for _, reaction in ipairs(CelebrationConfig.MissReactions) do
		add(reaction.animationId)
	end
	for _, entrance in pairs(EntranceConfig.Entrances) do
		add(entrance.walkAnimationId)
		add(entrance.hypeAnimationId)
	end
	add(EntranceConfig.QuickTouch.animationId)
	-- (Nationals: the flow state behind the curtain, and parting it.)
	add(NationalsConfig.FlowAnimationId)
	add(NationalsConfig.CurtainPartAnimationId)
	add(NationalsConfig.Opening.AnnounceAnimationId)
	-- (the sets' own have none: they are acted)
	for _, celebration in ipairs(CelebrationConfig.List) do
		add(celebration.animationId)
	end
	for _, emote in ipairs(EmoteConfig.List) do
		add(emote.animationId)
	end
	-- (user 2026-12-11, live game: "at awards there was a few akward pauses", the coach after the meet "delayed") the
	-- coach's after-meet pats and the awards' clips, each body's own version too: none was loaded ahead, so each one's
	-- first play stood still in its pose while it downloaded
	for _, group in ipairs({ LocalMeetConfig.MeetEnd.PatVersions, LocalMeetConfig.MeetEnd.WalkPatVersions }) do
		for _, version in pairs(group) do
			add(version.animationId)
		end
	end
	for _, id in pairs(CeremonyConfig.Animations) do
		add(id)
		local player = Players.LocalPlayer
		local character = if player then player.Character else nil
		if character then
			add(MuscleMoveAnimations.swap(character, id))
		end
	end
	return ids
end

local function load(ids: { string })
	local animations: { Instance } = {}
	for _, id in ipairs(ids) do
		local animation = Instance.new("Animation")
		animation.AnimationId = id
		table.insert(animations, animation)
	end
	for first = 1, #animations, BATCH do
		local batch = table.move(animations, first, math.min(#animations, first + BATCH - 1), 1, {})
		pcall(function()
			ContentProvider:PreloadAsync(batch)
		end)
	end
end

-- A MUSCLE BODY'S OWN LIFTS (2026-12-09), then its own celebrations, emotes and walk-outs (2026-12-10): only the set this
-- player's body uses (about 40 and 70), never all sixteen bodies'.
local lastLifts: any, lastMoves: any = nil, nil
local function loadOwnLifts(character: Model)
	local deadline = os.clock() + 30
	while character.Parent and os.clock() < deadline and character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true do
		task.wait(1)
	end
	local ids: { string } = {}
	local function add(list: { [any]: string })
		for _, id in pairs(list) do
			if id ~= "" then
				table.insert(ids, id)
			end
		end
	end
	local lifts = MuscleLiftAnimations.forCharacter(character)
	if lifts and lifts ~= lastLifts then
		lastLifts = lifts
		add(lifts.reps)
		add(lifts.setups)
		add(lifts.reracks)
		add(lifts.fails or {})
	end
	local moves = MuscleMoveAnimations.forCharacter(character)
	if moves and moves ~= lastMoves then
		lastMoves = moves
		add(moves.moves)
	end
	if #ids > 0 then
		load(ids)
	end
end

function MeetAnimationPreload.start()
	-- Again whenever the body moves on to another set (weight class, training). Only the set at joining was loaded, so the
	-- first lift after moving up showed gaps (Studio 2026-12-23).
	local player = Players.LocalPlayer
	local function watch(character: Model)
		task.spawn(loadOwnLifts, character)
		for _, name in ipairs({ ClothesConfig.MuscleClassAttribute, ClothesConfig.MuscleStatsAttribute }) do
			character:GetAttributeChangedSignal(name):Connect(function()
				task.spawn(loadOwnLifts, character)
			end)
		end
	end
	player.CharacterAdded:Connect(watch)
	if player.Character then
		watch(player.Character)
	end
	task.spawn(function()
		load(allIds())
	end)
end

return MeetAnimationPreload
