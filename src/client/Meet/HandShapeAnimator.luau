--!strict
--[[
	HandShapeAnimator
	Client / Meet

	Hand-shape swaps (GAME_DESIGN.md §38.7, HandShapeConfig): the cartoon bodies' hands are OPEN; while a celebration
	or emote with a hand timeline plays they switch to the shape the moment needs (a fist pump, a finger to the sky,
	thumbs up) and back, and while they hold the bar in a lift (setGrip) they close. The server puts the hidden shapes
	on each body (LifterBodyService, folder HandShapeConfig.FolderName); every client runs this for every character it
	sees, from the animation's own playing time, so everyone sees the same hands at the same moment. Looks only, local changes: nothing is sent anywhere.

	The LIVE MUSCLE BODY (character attribute LifterMuscleBody, 2026-12-06) is built the other way round: its own hand
	pieces are FISTS (the Power Lifters look) and its shapes include "Open". AT REST ITS HAND IS THE OPEN SHAPE all the
	same (user, 2026-12-08, GAME_DESIGN.md §38.2: "make sure you inputting the open hand as its idle, i dont want
	everyone walking around with just balled up fist"): standing, walking, waiting, and through any animation that
	leaves the hand alone. The fist shows only where an animation's timeline asks for "Fist" (it is then the body's own
	hand piece), and the grips while the bar is held. A body whose hands model has no Open shape keeps its fist: never
	an invisible hand.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HandShapeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HandShapeConfig"))

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))

local HandShapeAnimator = {}

type Watch = { character: Model, folder: Instance, shown: { [string]: string? }, tracks: { [AnimationTrack]: { HandShapeConfig.Span } },
	played: RBXScriptConnection? }

local watched: { [Model]: Watch } = {}
-- Characters whose hands grip something right now (the bar in a lift: StationPoseAnimator): when it was last said
-- (os.clock) and the grip's shape. StationPoseAnimator says it every frame while the lift lasts and simply stops when
-- the lift ends (MeetLiftAnimation.stop clears MeetLift / MeetBarHeld, so that character is no longer followed), so a
-- grip not said for GRIP_LAPSE seconds is over: before, the last "true" stuck and the fists showed all through the
-- next celebration.
local gripping: { [Model]: { at: number, shape: string } } = {}
local GRIP_LAPSE = 0.25
local SIDES = { "Left", "Right" }
-- The station / meet attributes that say which lift a character is doing (StationPoseAnimator's).
local POSE_ATTRIBUTE = "StationPose"
local MEET_LIFT_ATTRIBUTE = "MeetLift"
local MUSCLE_ATTRIBUTE = "LifterMuscleBody"       -- (ClothesConfig.MuscleBodyAttribute)
local OPEN = "Open"
local ARRIVAL_SECONDS = 20
local ALL_SHAPES = table.clone(HandShapeConfig.Shapes)
table.insert(ALL_SHAPES, OPEN)
-- THE FIST OF A SLEEVED ARM (2026-12-27). Roblox draws a whole arm in its UPPER ARM's colour, whatever the hand's own
-- Color says. Under a long sleeve the arm's pieces take the shirt's colour (MuscleWear, which marks them), so the body's
-- own fist came out blue in a blue shirt. Such a body shows a copy of its fist that is no part of the arm.
local OWN_FIST = "OwnFist"
local TINTED_ATTRIBUTE = "MuscleWearSkin" -- (MuscleWear's SKIN: on a piece that wears the cloth's colour)
table.insert(ALL_SHAPES, OWN_FIST)

-- A hand piece on or off. A body kept out of sight until its clothes can be drawn (MuscleWearGate) stays so: the piece
-- only learns how it will look when it is shown. (Until 2026-12-23 both scripts wrote Transparency: hands floated without
-- a body for a moment, and the body then came back with its fists.)
local function setSeen(part: BasePart, seen: boolean)
	local value = if seen then 0 else 1
	if part:GetAttribute(ClothesConfig.HiddenWasAttribute) ~= nil then
		part:SetAttribute(ClothesConfig.HiddenWasAttribute, value)
	else
		part.Transparency = value
	end
end

-- The copy of the body's own fist on `side`, made the first time a sleeved arm needs it.
local function ownFist(watch: Watch, side: string): boolean
	local arm = watch.character:FindFirstChild(side .. "UpperArm")
	if arm == nil or arm:GetAttribute(TINTED_ATTRIBUTE) == nil then
		return false
	end
	local name = OWN_FIST .. "_" .. side
	if watch.folder:FindFirstChild(name) then
		return true
	end
	local hand = watch.character:FindFirstChild(side .. "Hand")
	if hand == nil or not hand:IsA("MeshPart") then
		return false
	end
	local fist = hand:Clone()
	fist:ClearAllChildren()
	fist.Name = name
	fist.Transparency = 1
	fist.Anchored = false
	fist.Massless = true
	fist.CanCollide, fist.CanTouch, fist.CanQuery = false, false, false
	for key in pairs(fist:GetAttributes()) do
		fist:SetAttribute(key, nil)
	end
	local weld = Instance.new("WeldConstraint")
	fist.CFrame = hand.CFrame
	weld.Part0, weld.Part1 = hand, fist
	weld.Parent = fist
	fist.Parent = watch.folder
	return true
end

-- Shows `shape` (nil = the open hand) on `side`.
local function show(watch: Watch, side: string, shape: string?)
	if shape and watch.folder:FindFirstChild(shape .. "_" .. side) == nil then
		shape = nil -- (that piece has not reached this player yet, or this body has none: the body's own hand meanwhile)
	end
	if shape == nil and ownFist(watch, side) then
		shape = OWN_FIST
	end
	if watch.shown[side] == shape then
		return
	end
	watch.shown[side] = shape
	local hand = watch.character:FindFirstChild(side .. "Hand")
	if hand and hand:IsA("BasePart") then
		setSeen(hand, shape == nil)
	end
	for _, name in ipairs(ALL_SHAPES) do
		local part = watch.folder:FindFirstChild(name .. "_" .. side)
		if part and part:IsA("BasePart") then
			setSeen(part, name == shape)
		end
	end
end

local function watch(character: Model, folder: Instance)
	local before = watched[character]
	if before and before.folder == folder then
		return
	end
	-- (a figure's Humanoid and Animator can reach this player after its hands do: until 2026-12-23 such a figure kept
	-- its fists for good, the coaches in the gym among them)
	local humanoid = character:WaitForChild("Humanoid", ARRIVAL_SECONDS)
	local animator = humanoid and humanoid:WaitForChild("Animator", ARRIVAL_SECONDS)
	if animator == nil or not animator:IsA("Animator") or folder.Parent ~= character then
		return
	end
	-- (a rebuilt body brings new hand pieces: they take over from the old ones)
	before = watched[character]
	if before then
		if before.folder == folder then
			return
		end
		if before.played then
			before.played:Disconnect()
		end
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
	w.played = animator.AnimationPlayed:Connect(function(track: AnimationTrack)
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

local frames = 0
local function step()
	-- (other people's hands are looked at every third frame, a third of the people each time: 2026-12-30)
	frames += 1
	local own = Players.LocalPlayer.Character
	local count = 0
	for character, w in pairs(watched) do
		count += 1
		if character ~= own and (count + frames) % 3 ~= 0 then
			continue
		end
		if w.folder.Parent ~= character then
			watched[character] = nil
			gripping[character] = nil
			continue
		end
		local wanted: { [string]: string? } = {}
		for track, spans in pairs(w.tracks) do
			if not track.IsPlaying then
				w.tracks[track] = nil
				continue
			end
			-- A faded-out track keeps playing a moment: its hands go back with it.
			if track.WeightCurrent < 0.5 then
				continue
			end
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
		for _, side in ipairs(SIDES) do
			-- (a hand that holds something keeps its shape: the announcer's microphone)
			local held = character:GetAttribute(HandShapeConfig.HeldAttributes[side])
			local shape = wanted[side] or (if grip then grip.shape else nil) or (if typeof(held) == "string" then held else nil)
			if muscle then
				if shape == "Fist" then
					shape = nil -- (its own hand piece is the fist)
				elseif shape == nil and w.folder:FindFirstChild(OPEN .. "_" .. side) ~= nil then
					shape = OPEN -- (at rest: the open hand)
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
	Whether `character`'s hands are open because they reach for something (the deadlift bar before the grip). Nothing
	to do since 2026-12-08: every body's hand is open whenever nothing else is asked for, the muscle body's too. Kept so
	that its callers (StationPoseAnimator) need not change.
]]
function HandShapeAnimator.setReaching(_character: Model, _on: boolean) end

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
