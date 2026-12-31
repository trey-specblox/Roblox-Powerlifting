--!strict
--[[
	StationPoseAnimator
	Client / Training

	Makes the station poses move (GAME_DESIGN.md §34.12 decision 15: slow
	repeating reps). Visual only: it sends nothing to the server and changes no
	game state.

	  1. YOUR character: when the server marks it with StationPose (the lift),
	     this plays that lift's rep animation (StationAnimationConfig) looped at
	     Action priority, and stops it when the mark goes. Roblox replicates
	     animations a player plays on their own character, so everyone sees it.
	  2. EVERY lifter's bar: while a lifter's rep animation plays, the barbell of
	     their rack (StationRack) follows the midpoint of their hands, level and
	     along the rack, whenever the bar is held (StationAnimationConfig
	     BarHeldWindows); otherwise it sits at the rest spot the server published
	     (the Barbell's RestCFrame attribute). These moves are local to each
	     player's screen; the server's barbell never moves. Meet lifters too
	     (GAME_DESIGN §37.5): players and computer lifters marked MeetLift with a
	     MeetRack, whose lift the server animates (MeetLiftAnimation). On a
	     meet miss the attribute MeetBarHeld says when the bar leaves the
	     hands; a let-go bar glides back to its rest (the spotters lift it).

	A lift without a published animation ID plays nothing and leaves the bar
	where the server put it. R6 characters are skipped (the reps are R15).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local StationAnimationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StationAnimationConfig"))
local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))
local HandShapeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HandShapeConfig"))
local MuscleLiftAnimations = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("MuscleLiftAnimations"))
-- The cartoon bodies' open hands close while they hold the bar (GAME_DESIGN §38.7).
local HandShapeAnimator = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("HandShapeAnimator"))

--[[
	Where the held bar goes on a cartoon body (GAME_DESIGN §38.7), from `handsMid`, where the hands hold it. The lift
	animations were made for the thinner block body: the squat bar rests on the build's upper back (at the hands'
	height and across), neither inside it nor floating above it; the bench bar comes down to the chest but never into
	it. The deadlift keeps the hands.
]]
local function barSpot(character: Model, lift: string, handsMid: Vector3): Vector3
	if lift ~= "Squat" and lift ~= "Bench" then
		return handsMid
	end
	local build = character:GetAttribute("LifterBodyBuild")
	local body = if typeof(build) == "string" then ClothesConfig.Bodies[build] else nil
	local upper = character:FindFirstChild("UpperTorso")
	if body == nil or upper == nil or not upper:IsA("BasePart") then
		return handsMid
	end
	local inTorso = upper.CFrame:PointToObjectSpace(handsMid)
	if lift == "Squat" then
		-- ON the upper back, at the body's own bar spot (user 2026-11-15: "there is a huge gap inbetween the bar and the
		-- lifter"): a fixed height and the build's back depth, centred, never the hands' height.
		return upper.CFrame:PointToWorldSpace(Vector3.new(0, StationAnimationConfig.SquatBarOnBackY,
			body.squatBarRest + ClothesConfig.BarThicker))
	end
	local z = math.min(inTorso.Z, -(body.benchBarClear + ClothesConfig.BarThicker))
	return upper.CFrame:PointToWorldSpace(Vector3.new(inTorso.X, inTorso.Y, z))
end

--[[
	Where a cartoon body's hand holds the BENCH bar: the hole of the BenchGrip hand swap (the bar low in the palm, fingers
	and thumb wrapped round it), not the hand's centre (user 2026-11-30: "hands and fingers need to be fully around the
	bar"; the Grip held it "too high"). Taken from the grip shape's own part (HandShapeConfig.Holes, at the build's hand
	size; the shape is welded to the hand, so it moves with it). A body whose hands model has no BenchGrip yet holds it
	in the Grip's hole (HandShapeAnimator shows the Grip then). Other bodies: the hand's centre.
]]
local GRIP_HAND_SIZE = 1.22 -- (the middle build's, Fit; HandShapeConfig.HandSize)
local function benchGrip(character: Model, hand: BasePart, side: number): Vector3
	local build = character:GetAttribute("LifterBodyBuild")
	if typeof(build) ~= "string" or ClothesConfig.Bodies[build] == nil then
		return hand.Position
	end
	local size = HandShapeConfig.HandSize[build] or GRIP_HAND_SIZE
	local shapes = character:FindFirstChild(HandShapeConfig.FolderName)
	local sideName = if side > 0 then "Left" else "Right"
	local shape = if shapes and shapes:FindFirstChild(HandShapeConfig.BenchGrip .. "_" .. sideName)
		then HandShapeConfig.BenchGrip
		else HandShapeConfig.Grip
	local part = shapes and shapes:FindFirstChild(shape .. "_" .. sideName)
	local hole = HandShapeConfig.Holes[shape]
	if part == nil or not part:IsA("BasePart") or hole == nil then
		return hand.Position
	end
	return part.CFrame:PointToWorldSpace(Vector3.new(side * hole.X, hole.Y, hole.Z) * size)
end

--[[
	Where a LIVE MUSCLE BODY's hand holds the bar (2026-12-06): the bar point of its grip shape for this lift (MuscleBody
	builds each shape with its BarPoint attribute, in the shape's own frame; the shape is welded to the hand, so it moves
	with it even while hidden). Nil when the body has no such shape (a cartoon body).
]]
local function muscleGrip(character: Model, lift: string, sideName: string): Vector3?
	if character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return nil
	end
	local shapes = character:FindFirstChild(HandShapeConfig.FolderName)
	local part = shapes and shapes:FindFirstChild(HandShapeConfig.gripFor(lift, true) .. "_" .. sideName)
	local point = part and part:GetAttribute("BarPoint")
	if part == nil or not part:IsA("BasePart") or typeof(point) ~= "Vector3" then
		return nil
	end
	return part.CFrame:PointToWorldSpace(point)
end

--[[
	THE LIVE MUSCLE BODY'S OWN REP, STUDIO PROOF ONLY (2026-12-08, user: "You can start with the deadlift"). The muscle
	body stands on its own skeleton and its lifts are solved for each body (art/scripts/station_animations.py with
	LIFTER_RIG=v2); none of them is uploaded yet, so the published game has no ids for them. In a Studio play test this
	plays them from KeyframeSequences instead (KeyframeSequenceProvider, Studio only, as CrateOpening's preview does):
	ReplicatedStorage.Shared.MuscleLiftAnimsTest.<kg>_<plain|max>.Station_<Lift>, a TEMPORARY Rojo folder that exists
	only while a test is set up (src/shared/MuscleLiftAnimsTest; it must never be in a published place). The set of the
	nearest solved class is used, "max" when the body's three levels average a half or more. Without the folder, outside
	Studio, or on a cartoon body this returns nil and everything is as before.
]]
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local MUSCLE_TEST_FOLDER = "MuscleLiftAnimsTest"
local muscleTestAnimations: { [string]: Animation } = {}
local muscleTestIds: { [string]: boolean } = {}

local function muscleTestAnimation(character: Model, lift: string): Animation?
	if not RunService:IsStudio() or character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return nil
	end
	local shared = ReplicatedStorage:FindFirstChild("Shared")
	local folder = shared and shared:FindFirstChild(MUSCLE_TEST_FOLDER)
	if folder == nil then
		return nil
	end
	local kg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	local wantKg: number = if typeof(kg) == "number" then kg else 59
	local trained = typeof(levels) == "Vector3" and (levels.X + levels.Y + levels.Z) / 3 >= 0.5
	local suffix = if trained then "_max" else "_plain"
	local best: Instance? = nil
	local bestGap = math.huge
	for _, set in ipairs(folder:GetChildren()) do
		local setKg = tonumber(string.match(set.Name, "^(%d+)" .. suffix .. "$"))
		if setKg and math.abs(setKg - wantKg) < bestGap and set:FindFirstChild("Station_" .. lift) then
			best, bestGap = set, math.abs(setKg - wantKg)
		end
	end
	local sequence = best and best:FindFirstChild("Station_" .. lift)
	if best == nil or sequence == nil or not sequence:IsA("KeyframeSequence") then
		return nil
	end
	local key = best.Name .. "/" .. lift
	local cached: Animation? = muscleTestAnimations[key]
	if cached then
		return cached
	end
	local ok, id = pcall(function()
		return KeyframeSequenceProvider:RegisterKeyframeSequence(sequence)
	end)
	if not ok or typeof(id) ~= "string" or id == "" then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.Name = "StationMuscle" .. lift
	animation.AnimationId = id
	muscleTestAnimations[key] = animation
	muscleTestIds[id] = true
	print(string.format("[StationPoseAnimator] muscle body test rep: %s (Studio only)", key))
	return animation
end

local StationPoseAnimator = {}

local POSE_ATTRIBUTE = "StationPose"
local RACK_ATTRIBUTE = "StationRack"
local RACKS_FOLDER = "GymRacks"
-- Meet lifters (MeetLiftAnimation): the lift attribute, the rack's ObjectValue, and the computer lifters' folder.
local MEET_LIFT_ATTRIBUTE = "MeetLift"
local MEET_RACK_VALUE = "MeetRack"
local MEET_BAR_HELD_ATTRIBUTE = "MeetBarHeld"
local LIFTER_FOLDERS = { "LocalMeetComputerLifters", "FilmActors" }
local FADE_SECONDS = 0.2

local localPlayer = Players.LocalPlayer
local started = false

-- ---------------------------------------------------------------- your own character

local animations: { [string]: Animation } = {}
local currentTrack: AnimationTrack? = nil
local currentLift: string? = nil

-- (2026-11-28) A player who pulls SUMO (the player attribute DeadliftStyle, set by the server's CoachingService from
-- the save) trains the deadlift in the sumo rep too (StationAnimationConfig.Sumo: the same 6 s loop and bar windows).
local DEADLIFT_STYLE_ATTRIBUTE = "DeadliftStyle"

local function animationFor(lift: string): Animation?
	local sumo = lift == "Deadlift" and localPlayer:GetAttribute(DEADLIFT_STYLE_ATTRIBUTE) == "Sumo"
		and StationAnimationConfig.Sumo.animationId ~= ""
	local id = if sumo then StationAnimationConfig.Sumo.animationId else StationAnimationConfig.AnimationIds[lift]
	if id == nil or id == "" then
		return nil
	end
	local key = if sumo then lift .. "Sumo" else lift
	local cached: Animation? = animations[key]
	if cached then
		return cached
	end
	local animation = Instance.new("Animation")
	animation.Name = "Station" .. key
	animation.AnimationId = id
	animations[key] = animation
	return animation
end

-- A LIVE MUSCLE BODY'S OWN REP (MuscleLiftAnimations: solved for its weight class, uploaded 2026-12-09), or nil for
-- any other body or a rep that is not uploaded. A sumo puller gets the body's own sumo rep; where that is not
-- uploaded, its conventional rep, which fits its skeleton, rather than the cartoon body's sumo rep, which does not.
local muscleAnimations: { [string]: Animation } = {}
local function muscleAnimationFor(character: Model, lift: string): Animation?
	local sumo = lift == "Deadlift" and localPlayer:GetAttribute(DEADLIFT_STYLE_ATTRIBUTE) == "Sumo"
	local id = (if sumo then MuscleLiftAnimations.repFor(character, "DeadliftSumo") else nil)
		or MuscleLiftAnimations.repFor(character, lift)
	if id == nil then
		return nil
	end
	local cached: Animation? = muscleAnimations[id]
	if cached then
		return cached
	end
	local animation = Instance.new("Animation")
	animation.Name = "StationMuscle" .. lift
	animation.AnimationId = id
	muscleAnimations[id] = animation
	return animation
end

local function stopOwnTrack()
	local track = currentTrack
	currentTrack = nil
	currentLift = nil
	if track then
		track:Stop(FADE_SECONDS)
	end
end

local function r15Animator(character: Model): Animator?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return nil
	end
	return humanoid:FindFirstChildOfClass("Animator")
end

local function applyOwnPose(character: Model)
	local value = character:GetAttribute(POSE_ATTRIBUTE)
	local lift: string? = if typeof(value) == "string" then value else nil
	if lift == currentLift then
		return
	end
	stopOwnTrack()
	if lift == nil then
		return
	end
	currentLift = lift
	local animator = r15Animator(character)
	-- (a live muscle body in a Studio test plays its own solved rep, when the test folder is there)
	local animation = muscleTestAnimation(character, lift) or muscleAnimationFor(character, lift) or animationFor(lift)
	if animator == nil or animation == nil then
		return
	end
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action
	track.Looped = true
	track:Play(FADE_SECONDS)
	currentTrack = track
end

local function watchOwnCharacter(character: Model)
	stopOwnTrack()
	character:GetAttributeChangedSignal(POSE_ATTRIBUTE):Connect(function()
		applyOwnPose(character)
	end)
	applyOwnPose(character)
end

-- ---------------------------------------------------------------- every lifter's bar

type BarState = {
	barbell: Instance,
	-- Each barbell part with its place relative to Bar_Shaft (the bar's centre), told by the server (BarOffset).
	parts: { { part: BasePart, offset: CFrame } },
	-- The server changed the plates on it (StationVisuals.loadBar): read the parts again before moving them.
	changed: boolean,
	moved: boolean,
	-- Where the bar is drawn now. A bar let go of glides back to its rest instead of jumping (a meet's spotters
	-- lifting it back to the J-cups, GAME_DESIGN §37.5).
	shown: CFrame?,
	-- Whether the bar was held last frame, and a grab under way: the bar glides from its rest into the hands (a
	-- meet's unrack and bench hand-off, user 2026-11-08), instead of jumping to wherever the hands are.
	wasHeld: boolean?,
	grabFrom: CFrame?,
	grabAt: number?,
}
local BAR_OFFSET_ATTRIBUTE = "BarOffset"
local GRAB_SECONDS = 0.3
-- How fast a let-go bar glides to its rest (per second; about 0.5 s to get there).
local GLIDE_RATE = 7

-- An ordinary (strong) table, not a weak one: Roblox may drop an Instance key
-- from a weak table while the barbell still exists (same fix as the server's
-- StationVisuals, 2026-10-19). The entry is removed when the barbell is destroyed.
local bars: { [Instance]: BarState } = {}

local function barStateOf(barbell: Instance): BarState?
	local state = bars[barbell]
	if state then
		return state
	end
	local shaft = barbell:FindFirstChild("Bar_Shaft")
	if shaft == nil or not shaft:IsA("BasePart") then
		return nil
	end
	local newState: BarState = { barbell = barbell, parts = {}, changed = true, moved = false }
	bars[barbell] = newState
	local function changed()
		newState.changed = true
	end
	barbell.DescendantAdded:Connect(changed)
	barbell.DescendantRemoving:Connect(changed)
	barbell.Destroying:Connect(function()
		bars[barbell] = nil
	end)
	return newState
end

local function placeBar(state: BarState, centre: CFrame)
	state.shown = centre
	if state.changed then
		state.changed = false
		table.clear(state.parts)
		for _, part in ipairs(state.barbell:GetDescendants()) do
			local offset = part:GetAttribute(BAR_OFFSET_ATTRIBUTE)
			if part:IsA("BasePart") and typeof(offset) == "CFrame" then
				table.insert(state.parts, { part = part, offset = offset })
			end
		end
	end
	for _, entry in ipairs(state.parts) do
		entry.part.CFrame = centre * entry.offset
	end
end

-- Moves a let-go bar a step of `dt` seconds toward `rest` (straight there when it is close or was never drawn).
local function glideBar(state: BarState, rest: CFrame, dt: number)
	local shown = state.shown
	if shown == nil or (shown.Position - rest.Position).Magnitude < 0.02 then
		placeBar(state, rest)
		return
	end
	placeBar(state, shown:Lerp(rest, 1 - math.exp(-GLIDE_RATE * dt)))
end

local function restOf(barbell: Instance): CFrame?
	local rest = barbell:GetAttribute("RestCFrame")
	return if typeof(rest) == "CFrame" then rest else nil
end

--[[
	Whether the lifter holds the bar now, or nil when nothing says. A meet's
	missed lift says it outright (the attribute MeetBarHeld, MeetLiftAnimation:
	held until the spotters take it or it is set down, GAME_DESIGN §37.5);
	otherwise the playing rep animation does (BarHeldWindows).
]]
local function holdingBar(character: Model, lift: string): boolean?
	local told = character:GetAttribute(MEET_BAR_HELD_ATTRIBUTE)
	if typeof(told) == "boolean" then
		return told
	end
	-- (the deadlift's conventional or sumo rep, 2026-11-28: the same bar-held windows)
	local ids = StationAnimationConfig.repIdsFor(lift)
	local animator = r15Animator(character)
	if #ids == 0 or animator == nil then
		return nil
	end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		-- (or a muscle body's own test rep, registered on this client in a Studio play test: the same bar windows)
		local animation = track.Animation
		if animation and (table.find(ids, animation.AnimationId) or muscleTestIds[animation.AnimationId]) then
			return StationAnimationConfig.isBarHeld(lift, track.TimePosition)
		end
	end
	-- (a meet lifter past the set-up whose rep has not reached this screen: a squat or a bench has the bar from here on, and
	--  it must not stay in the rack while they lift. User 2026-12-30: "didnt even unrack the bar just did the motion")
	if lift ~= "Deadlift" and character:GetAttribute(MEET_LIFT_ATTRIBUTE) == lift then
		return true
	end
	return nil
end

--[[
	THE DEADLIFT BAR STAYS IN FRONT OF THE THIGHS (cartoon bodies; found 2026-12-08 in a Studio play test of the
	uploaded StationDeadlift: for about a second at the lockout the bar, which sits at the hands, was 0.23 studs INSIDE
	the Skinny build's thighs, measured against the body's real meshes; the user: "something you cant really fix
	without changing the amimation"). The rep animation is one skeleton's, shared by six builds with different thighs,
	and it brings the straight arms down a little behind the front of the legs. A real lifter's arms hang a little
	forward at the lockout with the bar resting on the thighs, so that is what is added: while the bar is held above
	the knees, the two straight arms swing forward from the shoulders by just the angle that puts the bar's back
	surface DEADLIFT_CLEAR in front of the front of this body's own thighs and hips (and whatever it wears there) at
	the bar's height. Nothing else of the animation changes; at the floor and past the knees the angle is zero.

	The body's front comes from its REAL meshes: the first time a body deadlifts, the points of its hip and thigh
	pieces and of its clothes there are read once (AssetService:CreateEditableMeshAsync) and thinned to the front-most
	point of each small patch; each frame those few hundred points are looked at as the parts are posed. Until they
	are read (or if they cannot be), the pieces' whole boxes stand in (the bar then sits a touch further forward).
	A reading is kept per mesh and size, so lifters of one build, and everyone in the same shorts, share it.
	Every player's screen does this for every lifter it shows, as it moves their bar. The muscle body's own reps are
	solved round its thighs already (station_animations DL_THIGH_PUSH) and are left alone.
]]
local AssetService = game:GetService("AssetService")

local BAR_RADIUS = 0.10
local DEADLIFT_CLEAR = 0.02 -- studs between the bar's back and the body's front
local DEADLIFT_BAND = 0.14 -- the body is looked at this far above and below the bar's centre
local DEADLIFT_ANGLE_MAX = math.rad(22)
local DEADLIFT_SWING_RATE = 12 -- how fast the swing eases BACK (per second); forward it goes at once (see below)
local DEADLIFT_KNEE_CLEAR = 0.15 -- the swing starts this far above the knees and is whole DEADLIFT_KNEE_RAMP higher
local DEADLIFT_KNEE_RAMP = 0.30
local DEADLIFT_RISE_RATE = 2.0 -- radians a second: the fastest the swing grows (the lockout needs about 0.5)
local DEADLIFT_PIECES = { "UpperLeg", "LowerTorso" } -- (in a part's name: the body's pieces and the clothes on them)

type FrontPiece = { part: BasePart, points: { Vector3 } }
type ArmSwing = {
	angle: number,
	target: number,
	seen: number,
	set: { [Instance]: CFrame },
	boxes: { BasePart },
	pieces: { FrontPiece }?,
}
local armSwings: { [Model]: ArmSwing } = {}
-- (one reading per mesh and size, shared by every lifter with that build or that garment)
local frontPoints: { [string]: { Vector3 } } = {}

-- `character`'s hip and thigh pieces and the clothes on them.
local function frontParts(character: Model): { BasePart }
	local parts = {}
	for _, item in ipairs(character:GetDescendants()) do
		if item:IsA("BasePart") and item.Transparency < 1 then
			for _, fragment in ipairs(DEADLIFT_PIECES) do
				if string.find(item.Name, fragment, 1, true) ~= nil then
					table.insert(parts, item)
					break
				end
			end
		end
	end
	return parts
end

-- Reads the front of `state.boxes` from their meshes into `state.pieces`. Yields.
local function readFront(state: ArmSwing)
	local pieces: { FrontPiece } = {}
	for _, item in ipairs(state.boxes) do
		if item:IsA("MeshPart") and item.MeshSize.X > 0.01 and item.MeshSize.Y > 0.01 and item.MeshSize.Z > 0.01 then
			local scale = item.Size / item.MeshSize
			local key = string.format("%s|%.3f|%.3f|%.3f", item.MeshId, scale.X, scale.Y, scale.Z)
			local points = frontPoints[key]
			if points == nil then
				local ok, mesh = pcall(function()
					return AssetService:CreateEditableMeshAsync(Content.fromUri(item.MeshId))
				end)
				if ok and mesh then
					-- the front-most point (smallest z, the part's own front) of each patch 0.08 high and 0.12 wide
					local best: { [number]: Vector3 } = {}
					local okRead = pcall(function()
						for _, vertex in ipairs(mesh:GetVertices()) do
							local q = mesh:GetPosition(vertex) * scale
							local patch = math.floor(q.Y / 0.08) * 1000 + math.floor(q.X / 0.12)
							local had = best[patch]
							if had == nil or q.Z < had.Z then
								best[patch] = q
							end
						end
					end)
					mesh:Destroy()
					if okRead then
						local read = {}
						for _, q in pairs(best) do
							table.insert(read, q)
						end
						frontPoints[key] = read
						points = read
					end
				end
			end
			if points == nil then
				return -- (a piece that cannot be read: the boxes stand in for the whole body, never a part of it)
			end
			table.insert(pieces, { part = item, points = points })
		end
	end
	if #pieces > 0 then
		state.pieces = pieces
	end
end

-- The body's front-most z (the lifter faces -Z) at height `y` between -halfX and halfX, in the root part's frame.
local function bodyFrontAt(state: ArmSwing, root: CFrame, y: number, halfX: number): number?
	local front: number? = nil
	local pieces = state.pieces
	if pieces ~= nil then
		for _, piece in ipairs(pieces) do
			if piece.part.Parent ~= nil then
				local rel = root:ToObjectSpace(piece.part.CFrame)
				for _, q in ipairs(piece.points) do
					local w = rel * q
					if math.abs(w.Y - y) <= DEADLIFT_BAND and math.abs(w.X) <= halfX and (front == nil or w.Z < front) then
						front = w.Z
					end
				end
			end
		end
		return front
	end
	-- (the stand-in: the pieces' whole boxes. A thigh is rounder than its box, so the bar then sits a little further
	--  forward than it needs to: in front of the body, never in it.)
	for _, part in ipairs(state.boxes) do
		if part.Parent ~= nil then
			local rel = root:ToObjectSpace(part.CFrame)
			local h = part.Size / 2
			local top, bottom = rel * Vector3.new(0, h.Y, 0), rel * Vector3.new(0, -h.Y, 0)
			if (top.Y - y) * (bottom.Y - y) <= 0 and math.abs(rel.Position.X) <= halfX + h.X then
				local z = top:Lerp(bottom, if top.Y ~= bottom.Y then (y - top.Y) / (bottom.Y - top.Y) else 0.5).Z - h.Z
				if front == nil or z < front then
					front = z
				end
			end
		end
	end
	return front
end

-- Works out this frame's forward swing for `character`'s deadlift (none when it is not holding the bar there).
local function updateDeadliftSwing(character: Model, lift: string, held: boolean, dt: number)
	local state = armSwings[character]
	local target = 0
	local root = character:FindFirstChild("HumanoidRootPart")
	local leftHand, rightHand = character:FindFirstChild("LeftHand"), character:FindFirstChild("RightHand")
	local leftArm, rightArm = character:FindFirstChild("LeftUpperArm"), character:FindFirstChild("RightUpperArm")
	local thigh = character:FindFirstChild("LeftUpperLeg")
	local cartoon = typeof(character:GetAttribute("LifterBodyBuild")) == "string"
		and character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true
	if lift == "Deadlift" and cartoon and state == nil then
		-- (as the lifter sets up, before the bar is in the hands: the body's shape is read by the time it is needed)
		local made: ArmSwing = { angle = 0, target = 0, seen = 0, set = {}, boxes = frontParts(character), pieces = nil }
		state = made
		armSwings[character] = made
		task.spawn(readFront, made)
	end
	if state ~= nil and lift == "Deadlift" and held and cartoon and root and root:IsA("BasePart") and leftHand and leftHand:IsA("BasePart")
		and rightHand and rightHand:IsA("BasePart") and leftArm and leftArm:IsA("BasePart") and rightArm and rightArm:IsA("BasePart")
		and thigh and thigh:IsA("BasePart") then
		local frame = root.CFrame
		local l, r = frame:PointToObjectSpace(leftHand.Position), frame:PointToObjectSpace(rightHand.Position)
		local halfX = math.abs(l.X - r.X) / 2
		-- the shoulders' line (the arms' pivot) and the hands' middle as the animation alone has it (the swing undone)
		local pivot = (frame:PointToObjectSpace((leftArm.CFrame * CFrame.new(0, leftArm.Size.Y / 2, 0)).Position)
			+ frame:PointToObjectSpace((rightArm.CFrame * CFrame.new(0, rightArm.Size.Y / 2, 0)).Position)) / 2
		local now = (l + r) / 2 - pivot
		local c, s = math.cos(-state.angle), math.sin(-state.angle)
		local plainY, plainZ = now.Y * c - now.Z * s, now.Y * s + now.Z * c
		-- only above the knees: at the floor and past the knees the animation's own path stands
		local knee = (frame:ToObjectSpace(thigh.CFrame) * Vector3.new(0, -thigh.Size.Y / 2, 0)).Y
		local high = math.clamp((pivot.Y + plainY - knee - DEADLIFT_KNEE_CLEAR) / DEADLIFT_KNEE_RAMP, 0, 1)
		if high > 0 then
			-- the smallest swing whose hands' height and reach clear the body there (it rises a little as it swings)
			local angle = 0
			for _ = 1, 4 do
				local ca, sa = math.cos(angle), math.sin(angle)
				local y, z = pivot.Y + plainY * ca - plainZ * sa, pivot.Z + plainY * sa + plainZ * ca
				local front = bodyFrontAt(state, frame, y, halfX)
				if front == nil then
					break
				end
				local short = z + BAR_RADIUS - (front - DEADLIFT_CLEAR)
				if short <= 0.001 then
					break
				end
				angle = math.min(DEADLIFT_ANGLE_MAX, angle + short / math.max(1, -plainY))
			end
			target = angle * high * high * (3 - 2 * high)
		end
	end
	if state == nil then
		return
	end
	state.seen = os.clock()
	-- Forward straight away, with one frame's lead (this is worked out from the pose one frame old, and the hips come
	-- through fast at the lockout: eased in, the bar was 0.06 inside the shorts for a quarter second on the way up),
	-- only never in a jump; back gently.
	local lead = math.clamp(target + math.max(0, target - state.target), 0, DEADLIFT_ANGLE_MAX)
	state.target = target
	if lead > state.angle then
		state.angle = math.min(lead, state.angle + dt * DEADLIFT_RISE_RATE)
	else
		state.angle += (lead - state.angle) * math.min(1, dt * DEADLIFT_SWING_RATE)
	end
end

-- After the animations have set the joints this frame: the swing goes on top of both shoulders.
local function applyDeadliftSwings()
	for character, state in pairs(armSwings) do
		local root = character:FindFirstChild("HumanoidRootPart")
		-- (a lifter nobody has looked at for a moment has left the lift: its swing ends with it)
		if character.Parent == nil or root == nil or not root:IsA("BasePart") or os.clock() - state.seen > 0.25 then
			armSwings[character] = nil
			continue
		end
		if state.angle > 0.0005 then
			local swing = CFrame.fromAxisAngle(root.CFrame.RightVector, state.angle)
			for _, name in ipairs({ "LeftShoulder", "RightShoulder" }) do
				-- (a shoulder is a Motor6D on the older bodies and an AnimationConstraint on the cartoon bodies; both
				--  carry the animation's Transform. Its frame: the joint's place on the torso, in the world.)
				local joint = character:FindFirstChild(name, true)
				local frame: CFrame? = nil
				if joint and joint:IsA("Motor6D") and joint.Part0 then
					frame = joint.Part0.CFrame * joint.C0
				elseif joint and joint:IsA("AnimationConstraint") and joint.Attachment0 then
					frame = joint.Attachment0.WorldCFrame
				end
				-- (only on a joint the animation has set afresh this frame: never twice on top of itself)
				if joint and frame and (joint :: any).Transform ~= state.set[joint] then
					local turn = frame.Rotation
					local swung = turn:Inverse() * swing * turn * (joint :: any).Transform
					;(joint :: any).Transform = swung
					state.set[joint] = swung
				end
			end
		end
	end
end

-- Moves `rack`'s barbell with `character`'s hands while `lift`'s animation holds the bar; otherwise rests it.
local function followHands(character: Model, rack: Instance?, lift: string, active: { [Instance]: boolean }, dt: number)
	local barbell = rack and rack:FindFirstChild("Barbell")
	local held = holdingBar(character, lift)
	updateDeadliftSwing(character, lift, held == true, dt)
	if rack == nil or not rack:IsA("Model") or barbell == nil or held == nil then
		return
	end
	local state = barStateOf(barbell)
	if state == nil then
		return
	end

	local leftHand = character:FindFirstChild("LeftHand")
	local rightHand = character:FindFirstChild("RightHand")
	if held and leftHand and leftHand:IsA("BasePart") and rightHand and rightHand:IsA("BasePart") then
		local handsMid = if lift == "Bench"
			then (benchGrip(character, leftHand, 1) + benchGrip(character, rightHand, -1)) / 2
			else (leftHand.Position + rightHand.Position) / 2
		local mid = barSpot(character, lift, handsMid)
		-- (the live muscle body: its lifts are solved for its own class, the hands locked on the bar: the bar sits in
		-- its grip shapes' bar points)
		local left, right = muscleGrip(character, lift, "Left"), muscleGrip(character, lift, "Right")
		if left and right then
			mid = (left + right) / 2
		end
		local inHands = CFrame.new(mid) * rack:GetPivot().Rotation
		if state.wasHeld == false and state.shown then
			state.grabFrom, state.grabAt = state.shown, os.clock()
		end
		local from, at = state.grabFrom, state.grabAt
		local u = if from and at then (os.clock() - at) / GRAB_SECONDS else 1
		if from and u < 1 then
			placeBar(state, from:Lerp(inHands, u * u * (3 - 2 * u)))
		else
			state.grabFrom, state.grabAt = nil, nil
			placeBar(state, inHands)
		end
	else
		local rest = restOf(barbell)
		if rest then
			glideBar(state, rest, dt)
		end
	end
	state.wasHeld = held
	HandShapeAnimator.setGrip(character, held == true)
	-- (the deadlift on the live muscle body, user 2026-12-08: "going down with open hands, then gripping the bar": its
	-- resting hand is a fist, so while it is at the deadlift and not holding the bar its hands are open)
	HandShapeAnimator.setReaching(character, lift == "Deadlift" and held ~= true)
	state.moved = true
	active[barbell] = true
end

--[[
	A meet lifter (GAME_DESIGN §37.5, MeetLiftAnimation on the server): marked
	with the attribute MeetLift = the lift and an ObjectValue MeetRack = their
	platform's rack. Players and the Local meet's computer lifters alike.
]]
local function followMeetLifter(character: Model, active: { [Instance]: boolean }, dt: number)
	local lift = character:GetAttribute(MEET_LIFT_ATTRIBUTE)
	local rackValue = character:FindFirstChild(MEET_RACK_VALUE)
	if typeof(lift) == "string" and rackValue and rackValue:IsA("ObjectValue") then
		followHands(character, rackValue.Value, lift, active, dt)
	end
end

local function updateBars(dt: number)
	local racks = Workspace:FindFirstChild(RACKS_FOLDER)
	local active: { [Instance]: boolean } = {}

	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		if character == nil then
			continue
		end
		local lift = character:GetAttribute(POSE_ATTRIBUTE)
		local rackName = character:GetAttribute(RACK_ATTRIBUTE)
		if racks and typeof(lift) == "string" and typeof(rackName) == "string" then
			followHands(character, racks:FindFirstChild(rackName), lift, active, dt)
		else
			followMeetLifter(character, active, dt)
		end
	end
	-- (and the admin's own film actors: their folder was not looked at, so a filmed star squatted while the bar stayed in the rack, 2026-12-30)
	for _, name in ipairs(LIFTER_FOLDERS) do
		local folder = Workspace:FindFirstChild(name)
		for _, body in ipairs(if folder then folder:GetChildren() else {}) do
			if body:IsA("Model") then
				followMeetLifter(body, active, dt)
			end
		end
	end

	-- Bars whose lifter stopped: back to where the server rests them, gliding (a meet's spotters follow it).
	for barbell, state in pairs(bars) do
		if state.moved and not active[barbell] then
			local rest = restOf(barbell)
			if rest then
				glideBar(state, rest, dt)
				state.moved = (state.shown :: CFrame).Position ~= rest.Position
			else
				state.moved = false
			end
		end
	end
end

-- ---------------------------------------------------------------- start

function StationPoseAnimator.start()
	if started then
		return
	end
	started = true

	localPlayer.CharacterAdded:Connect(watchOwnCharacter)
	localPlayer.CharacterRemoving:Connect(stopOwnTrack)
	if localPlayer.Character then
		watchOwnCharacter(localPlayer.Character)
	end

	RunService.RenderStepped:Connect(updateBars)
	-- (after the animations have set the joints, before the frame is drawn)
	RunService.PreSimulation:Connect(applyDeadliftSwings)
end

return StationPoseAnimator
