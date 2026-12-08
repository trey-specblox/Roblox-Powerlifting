--!strict
--[[
	HandShapeAnimator
	Client / Meet

	Hand-shape swaps (GAME_DESIGN.md §38.7, HandShapeConfig): the cartoon bodies' hands are OPEN; while a celebration
	or emote with a hand timeline plays they switch to the shape the moment needs (a fist pump, a finger to the sky,
	thumbs up) and back, and while they hold the bar in a lift (setGrip) they close. The server puts the hidden shapes
	on each body (LifterBodyService, folder HandShapeConfig.FolderName); every client runs this for every character it
	sees, from the animation's own playing time, so everyone sees the same hands at the same moment. Looks only, local changes: nothing is sent anywhere.

	The LIVE MUSCLE BODY (character attribute LifterMuscleBody, 2026-12-06) is the other way round: its own hands are
	FISTS (the Power Lifters look) and its shapes include "Open". It shows its fists normally; while a celebration, emote
	or entrance with a timeline plays, a hand the timeline leaves open shows the Open shape (Character Animation Quality
	rule 8: claps and slaps land with open hands), and a timeline "Fist" is just its own fist.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HandShapeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HandShapeConfig"))

local HandShapeAnimator = {}

type Watch = { character: Model, folder: Instance, shown: { [string]: string? }, tracks: { [AnimationTrack]: { HandShapeConfig.Span } } }

local watched: { [Model]: Watch } = {}
-- Characters whose hands grip something right now (the bar in a lift: StationPoseAnimator): when it was last said
-- (os.clock) and the grip's shape. StationPoseAnimator says it every frame while the lift lasts and simply stops when
-- the lift ends (MeetLiftAnimation.stop clears MeetLift / MeetBarHeld, so that character is no longer followed), so a
-- grip not said for GRIP_LAPSE seconds is over: before, the last "true" stuck and the fists showed all through the
-- next celebration.
local gripping: { [Model]: { at: number, shape: string } } = {}
-- Characters whose hands are open because they reach for the bar (setReaching), and when that was last said.
local reaching: { [Model]: number } = {}
local GRIP_LAPSE = 0.25
local SIDES = { "Left", "Right" }
-- The station / meet attributes that say which lift a character is doing (StationPoseAnimator's).
local POSE_ATTRIBUTE = "StationPose"
local MEET_LIFT_ATTRIBUTE = "MeetLift"
local MUSCLE_ATTRIBUTE = "LifterMuscleBody"       -- (ClothesConfig.MuscleBodyAttribute)
local OPEN = "Open"
local ALL_SHAPES = table.clone(HandShapeConfig.Shapes)
table.insert(ALL_SHAPES, OPEN)

-- Shows `shape` (nil = the open hand) on `side`.
local function show(watch: Watch, side: string, shape: string?)
	if watch.shown[side] == shape then
		return
	end
	watch.shown[side] = shape
	local hand = watch.character:FindFirstChild(side .. "Hand")
	if hand and hand:IsA("BasePart") then
		hand.Transparency = if shape then 1 else 0
	end
	for _, name in ipairs(ALL_SHAPES) do
		local part = watch.folder:FindFirstChild(name .. "_" .. side)
		if part and part:IsA("BasePart") then
			part.Transparency = if name == shape then 0 else 1
		end
	end
end

local function watch(character: Model, folder: Instance)
	if watched[character] then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		return
	end
	local w: Watch = { character = character, folder = folder, shown = {}, tracks = {} }
	watched[character] = w
	-- Tracks already playing (a celebration started before this character streamed in).
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		local spans = track.Animation and HandShapeConfig.timelineFor(track.Animation.AnimationId)
		if spans then
			w.tracks[track] = spans
		end
	end
	animator.AnimationPlayed:Connect(function(track: AnimationTrack)
		local spans = track.Animation and HandShapeConfig.timelineFor(track.Animation.AnimationId)
		if spans then
			w.tracks[track] = spans
		end
	end)
	character.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			watched[character] = nil
			gripping[character] = nil
		end
	end)
end

local function step()
	for character, w in pairs(watched) do
		if w.folder.Parent ~= character then
			watched[character] = nil
			gripping[character] = nil
			continue
		end
		local wanted: { [string]: string? } = {}
		local gesturing = false
		for track, spans in pairs(w.tracks) do
			if not track.IsPlaying then
				w.tracks[track] = nil
				continue
			end
			-- A faded-out track keeps playing a moment: its hands go back with it.
			if track.WeightCurrent < 0.5 then
				continue
			end
			gesturing = true
			for _, side in ipairs(SIDES) do
				wanted[side] = wanted[side] or HandShapeConfig.shapeAt(spans, track.TimePosition, side)
			end
		end
		local grip = gripping[character]
		if grip and os.clock() - grip.at > GRIP_LAPSE then
			gripping[character] = nil
			grip = nil
		end
		local muscle = character:GetAttribute(MUSCLE_ATTRIBUTE) == true
		local reach = reaching[character]
		if reach and os.clock() - reach > GRIP_LAPSE then
			reaching[character] = nil
			reach = nil
		end
		for _, side in ipairs(SIDES) do
			-- (a hand that holds something keeps its shape: the announcer's microphone)
			local held = character:GetAttribute(HandShapeConfig.HeldAttributes[side])
			local shape = wanted[side] or (if grip then grip.shape else nil) or (if typeof(held) == "string" then held else nil)
			if muscle then
				if shape == "Fist" then
					shape = nil                      -- (its own hand is the fist)
				elseif shape == nil and (gesturing or reach ~= nil) then
					shape = OPEN
				end
			end
			show(w, side, shape)
		end
	end
end

--[[
	Whether `character`'s hands grip something (the bar): they show the lift's grip (HandShapeConfig.gripFor: SquatGrip in
	the squat, Grip otherwise) while nothing else is shown. Say it every frame while it lasts: a grip not said for
	GRIP_LAPSE seconds lets go by itself.
]]
function HandShapeAnimator.setGrip(character: Model, on: boolean, lift: string?)
	if not on then
		gripping[character] = nil
		return
	end
	local which = lift or character:GetAttribute(MEET_LIFT_ATTRIBUTE) or character:GetAttribute(POSE_ATTRIBUTE)
	local shape = HandShapeConfig.gripFor(which, character:GetAttribute(MUSCLE_ATTRIBUTE) == true)
	-- (a body whose hands model has no such shape yet keeps the Grip: never an invisible hand)
	local folder = character:FindFirstChild(HandShapeConfig.FolderName)
	if folder and folder:FindFirstChild(shape .. "_Left") == nil then
		shape = HandShapeConfig.Grip
	end
	gripping[character] = { at = os.clock(), shape = shape }
end

--[[
	Whether `character`'s hands are open because they reach for something (the deadlift bar before the grip). Only the
	live muscle body needs it, whose own hand is a fist (the cartoon bodies' hands are open anyway). Say it every frame
	while it lasts, like setGrip; a grip or a gesture's own shape wins over it.
]]
function HandShapeAnimator.setReaching(character: Model, on: boolean)
	reaching[character] = if on then os.clock() else nil
end

function HandShapeAnimator.start()
	local function found(instance: Instance)
		if instance.Name == HandShapeConfig.FolderName and instance:IsA("Folder") then
			local character = instance.Parent
			if character and character:IsA("Model") then
				task.defer(watch, character, instance)
			end
		end
	end
	for _, d in ipairs(Workspace:GetDescendants()) do
		found(d)
	end
	Workspace.DescendantAdded:Connect(found)
	RunService.Heartbeat:Connect(step)
end

return HandShapeAnimator
