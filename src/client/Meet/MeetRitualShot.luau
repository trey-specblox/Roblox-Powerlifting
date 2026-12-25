--!strict
--[[
	MeetRitualShot
	Client / Meet

	The coach's ritual at the chalk stand (GAME_DESIGN §36.4, user 2026-11-11; LocalMeetConfig.Ritual), on the lifter's
	own screen on every turn at State and up. From "You're up" the camera cuts, hard, through the shots of the user's
	reference video:
		Face       a profile close-up of the lifter chalking up; the attempt and weight come up below
		OverCoach  over the coach's shoulder: the lifter faces the camera while the coach talks (subtitle)
		Hands      the hands, close, on the chalk claps
		SendOff    from behind: the coach slaps their back and shouts (subtitle, text only)
	The server times the coach (LocalMeetService coachSendOff); the shots follow the server's clock from the moment it
	sent ("startedAt"), so they line up with what the coach does. At the walk out MeetLiftMoment carries on with the
	walk's shots and ends the film look (MeetCinema) at the bar.
	The first turn of a meet always plays; after that SKIP (MeetCinema) cuts straight to the plain camera.

	Display only: it decides and saves nothing.
	PERFORMANCE: while it runs, one camera move and one ray a frame.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local MockMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("MockMeetRemotes"))

local MeetCinema = require(script.Parent:WaitForChild("MeetCinema"))
local MeetCoachLook = require(script.Parent:WaitForChild("MeetCoachLook"))
local MeetShotGeometry = require(script.Parent:WaitForChild("MeetShotGeometry"))
local lineHits, lineHitsParts = MeetShotGeometry.lineHits, MeetShotGeometry.lineHitsParts

local MeetRitualShot = {}

local SETTINGS = LocalMeetConfig.Ritual
local RENDER_NAME = "MeetRitualShot"
local ATTEMPT_WORDS = { "FIRST", "SECOND", "THIRD" }
-- A part this see-through doesn't stop the camera (hidden walls).
local CLEAR_PART = 0.95
-- A coach further than this from the lifter has not reached them yet: the over-the-shoulder shot waits for them.
local COACH_NEAR_STUDS = 7
-- A big coach (MeetCoachLook.sizeFactor > 1) this near the lifter gets the big coach's own shots.
local BIG_COACH_NEAR = 12
-- How often a big coach's cut checks its camera angle again (seconds); a working angle is kept.
local BIG_COACH_RECHECK = 0.3
-- A big coach's cut keeps the camera at least this far from the lifter's head ...
local BIG_COACH_CLEARANCE = 2.2
-- ... and at least this far beyond the edge of the coach's body (his box's half width from his middle).
local BIG_COACH_CLEARANCE_COACH = 1.5
-- The share of the frame's half width / of the half height between the black bars that a big coach's cut fills with
-- what it must show (the heads): the rest is room round them.
local BIG_FRAME_X = 0.78
local BIG_FRAME_Y = 0.8
-- Every shot pushes in slowly by this share of its distance (so nothing sits dead still).
local PUSH_IN = 0.07
-- Other people (staff, other lifters) standing nearer the camera than the lifter may cover at most this share of a big
-- coach's cut; `bystanders` is refreshed at most every 2 seconds (people within BYSTANDER_NEAR of the lifter).
local BYSTANDER_COVER_MAX = 0.06
local BYSTANDER_NEAR = 16
local bystanders: { Model } = {}
local bystandersAt = 0
-- The solid-looking things round the chalk stand (its gantry, the screen, the bowl): a big coach's camera never goes in
-- or behind them. Gathered at each ritual's start, by hand: the stand's decoration can't be hit by rays (CanQuery off),
-- and a camera inside the screen's frame made a cut all black (Studio 2026-12-18).
local OBSTACLE_REACH = 14
local obstacles: { BasePart } = {}
-- How bad breaking each of spotOk's rules is, for when no angle keeps to all of them (the least bad is taken): inside
-- him or a solid thing, a wall in the way, him hiding the lifter worst; a bystander's corner or the lifter half hiding his
-- face least. 1 (no body) never.
local RULE_WEIGHT = { 99, 3, 10, 5, 6, 8, 4, 2, 9, 10, 9, 1 }

type Run = {
	view: MockMeetRemotes.RitualView,
	chalk: MockMeetRemotes.ChalkView,
	shot: string?,
	shotStart: number,
	-- A big coach's cut: the way the camera looks back from what it frames (a unit vector), how far back it is now, when
	-- to check the angle again, and the last frame's clock.
	bigDir: Vector3?,
	bigDistance: number?,
	bigCheckAt: number?,
	lastStep: number?,
	-- A big coach's cut filmed as another (the hands' close-up as the talk's two-shot when it has no clean angle).
	bigAs: string?,
	params: RaycastParams,
}
local run: Run? = nil
-- Turns with a ritual in this meet (the first can't be skipped), and the ritual already skipped or played.
local turnsThisMeet = 0
local doneAt: number? = nil

local function kgText(kg: number): string
	return if kg == math.floor(kg) then string.format("%d", kg) else string.format("%.1f", kg)
end

local function part(model: Model?, name: string): BasePart?
	local found = model and model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function flat(vector: Vector3): Vector3
	local level = Vector3.new(vector.X, 0, vector.Z)
	return if level.Magnitude > 0.01 then level.Unit else Vector3.new(0, 0, -1)
end

-- As far from `subject` toward `eye` as the camera can go without passing through something solid and visible.
local function clearOf(subject: Vector3, eye: Vector3, params: RaycastParams): Vector3
	local ignored = table.clone(params.FilterDescendantsInstances)
	for _ = 1, 4 do
		local hit = Workspace:Raycast(subject, eye - subject, params)
		if hit == nil then
			return eye
		end
		if hit.Instance.Transparency < CLEAR_PART then
			return hit.Position + (subject - eye).Unit * 0.4
		end
		table.insert(ignored, hit.Instance)
		params.FilterDescendantsInstances = ignored
	end
	return eye
end

-- The shot on at `elapsed` seconds into the ritual.
local function shotAt(elapsed: number): string
	local name = SETTINGS.Shots[1].name
	for _, shot in ipairs(SETTINGS.Shots) do
		if elapsed >= shot.from then
			name = shot.name
		end
	end
	return name
end

-- When the send-off shot is due (seconds into the ritual), and how much longer it may wait for your coach.
local SENDOFF_WAIT_SECONDS = 2
local function sendOffFrom(): number
	for _, shot in ipairs(SETTINGS.Shots) do
		if shot.name == "SendOff" then
			return shot.from
		end
	end
	return math.huge
end

local function stopShots()
	if run == nil then
		return
	end
	run = nil
	MeetCinema.ritualCamera = false
	-- (a big coach's send-off may have widened the lens: the walk out has the film's own. When the walk out carries the
	-- film on, it sets that lens at its own first cut: the walk's first moments hold this last frame, and narrowing the
	-- lens on it zoomed in on the coach at the lifter's back, Benchamin and Sumo big for a second, Studio 2026-12-18.)
	if MeetCinema.isOpen() and not MeetCinema.walkShots then
		Workspace.CurrentCamera.FieldOfView = SETTINGS.FieldOfView
	end
	RunService:UnbindFromRenderStep(RENDER_NAME)
end

local function enterShot(current: Run, name: string)
	current.shot = name
	current.shotStart = os.clock()
	current.bigDir, current.bigDistance, current.bigAs = nil, nil, nil
	if name == "OverCoach" then
		MeetCinema.subtitle(current.view.coachLine)
	elseif name == "Hands" then
		MeetCinema.subtitle(nil)
	elseif name == "SendOff" then
		MeetCinema.subtitle(current.view.sendOffLine)
	end
end

-- How much of the frame (share of its area) `model` covers from a camera at `eye` looking at `look`, through `fieldOfView`.
local function coverOf(model: Model, eye: Vector3, look: Vector3, fieldOfView: number): number
	local frame = CFrame.lookAt(eye, look)
	local forward, right, up = frame.LookVector, frame.RightVector, frame.UpVector
	local viewport = Workspace.CurrentCamera.ViewportSize
	local tanV = math.tan(math.rad(fieldOfView) / 2)
	local tanH = tanV * viewport.X / math.max(viewport.Y, 1)
	-- (a body's own parts: a coach's fitted clothes report a far-off place, MeetShotGeometry.bodyBox)
	local bodyAt, bodySize = MeetShotGeometry.bodyBox(model)
	local box, size
	if bodyAt and bodySize then
		box, size = bodyAt, bodySize
	else
		box, size = model:GetBoundingBox()
	end
	local minX, maxX, minY, maxY = math.huge, -math.huge, math.huge, -math.huge
	for _, sx in ipairs({ -0.5, 0.5 }) do
		for _, sy in ipairs({ -0.5, 0.5 }) do
			for _, sz in ipairs({ -0.5, 0.5 }) do
				local q = box * Vector3.new(size.X * sx, size.Y * sy, size.Z * sz) - eye
				local ahead = q:Dot(forward)
				if ahead < 0.2 then
					return 1 -- (round the camera itself)
				end
				local x, y = q:Dot(right) / ahead / tanH, q:Dot(up) / ahead / tanV
				minX, maxX, minY, maxY = math.min(minX, x), math.max(maxX, x), math.min(minY, y), math.max(maxY, y)
			end
		end
	end
	local w = math.max(0, math.min(maxX, 1) - math.max(minX, -1)) / 2
	local h = math.max(0, math.min(maxY, 1) - math.max(minY, -1)) / 2
	return w * h
end


--[[
	A BIG COACH'S SHOTS (k > 1: the gym owner's own body). User 2026-12-18, in order: "the camera to change depending on
	the coach size", "still too far, it needs to be cinematic", "his head is not visible", "insanely close and head facing
	the wrong way", "hes covering the screen again". Earlier versions moved the normal shots' camera spots round until
	checks passed, and still cut his crown off under the black bar (Studio 2026-12-18). Now each cut is WORKED OUT from
	what it must show (`keys`: the heads, crown to chin, or the hands): from a chosen angle, the camera goes exactly as
	far back as it takes to fit all of them between the bars with room round them (and no closer than the shot's least
	distance), aimed at their middle. Each cut has its own angle and a few others close to it; the first angle that keeps
	to the rules (spotOk) is kept for the cut while it still does.
]]

-- The top (crown, hair and headbands included) and bottom (chin, a little of the neck) of `model`'s head.
local headKeys = MeetShotGeometry.headKeys
local wayBack = MeetShotGeometry.wayBack

-- Where a camera looking back along `way` aims and how far back it must be to show all of `keys` inside the frame's
-- safe part (BIG_FRAME_X / BIG_FRAME_Y, between the black bars) at the end of the push in.
local function frameKeys(keys: { Vector3 }, way: Vector3, fieldOfView: number, least: number): (Vector3, number)
	return MeetShotGeometry.frameKeys(keys, way, fieldOfView, least, BIG_FRAME_X, BIG_FRAME_Y, SETTINGS.BarShare, PUSH_IN)
end

type BigShot = {
	keys: { Vector3 },
	-- What the coach must not hide.
	targets: { Vector3 },
	flatWay: Vector3,
	pitch: number,
	turns: { number },
	least: number,
	-- (the camera stays in front of the lifter: the face cut came out as the back of their head, Studio 2026-12-18)
	facing: Vector3?,
	-- The lens (degrees) when not the ritual's own: in front of the lifter there is only room up to the gantry (4.5
	-- studs ahead), too near for the two of them through the long lens.
	lens: number?,
}

-- A big coach's cut `name`, from where the lifter and the coach (as this screen shows him) are now.
local function bigShotOf(name: string, character: Model, shown: Model, ahead: Vector3, out: Vector3): BigShot?
	local head, chest = part(character, "Head"), part(character, "UpperTorso")
	local coachHead = part(shown, "Head")
	if head == nil or chest == nil or coachHead == nil then
		return nil
	end
	local lifterKeys = headKeys(character)
	--[[
		Where he goes (measured in Studio 2026-12-18, in the lifter's own frame: ahead = the way they face, out = the
		chalk view's open side): Face, he walks in from the open side (out 6) to stand in front of them (ahead 3.7);
		OverCoach, he stands there; Hands, he walks back out wide on the open side (out 3); SendOff, round to their back
		(ahead -2.8). In front, past ahead 4.5, stands the rack's gantry and screen. So the far side (-out) is free all
		through the ritual: the face and the hands are filmed from there, the talk side on from the open side (he is in
		front by then), the send-off from the far side's front, both faces to the camera.
	]]
	if name == "Face" then
		-- Over the lifter's far shoulder as he walks in to them: he comes toward the camera and ends face on. (A profile
		-- of the lifter close up had him pass huge and blurred across the frame's edge, Studio 2026-12-18.)
		local keys = table.clone(lifterKeys)
		for _, key in ipairs(headKeys(shown)) do
			table.insert(keys, key)
		end
		return { keys = keys, targets = { head.Position }, flatWay = (-out * 0.75 - ahead * 0.65).Unit, pitch = 0.08,
			turns = { 0, -15, 15, -30, 30 }, least = 5 }
	end
	-- The rest: the two of them, crown to chin, the camera a touch low so the coach stands tall.
	local keys = table.clone(lifterKeys)
	for _, key in ipairs(headKeys(shown)) do
		table.insert(keys, key)
	end
	if name == "Hands" then
		-- Over the lifter's far shoulder at him, the chalk clap below: no close-up of the hands with him here (the only
		-- angles clear of him put the lifter's own arm across the lens, Studio 2026-12-18); he walks off round the open
		-- side.
		local left, right = part(character, "LeftHand"), part(character, "RightHand")
		if left and right then
			table.insert(keys, (left.Position + right.Position) / 2)
		end
		return { keys = keys, targets = { head.Position }, flatWay = (-out * 0.55 - ahead * 0.85).Unit, pitch = 0.1,
			turns = { 0, -15, 15, -30, 30 }, least = 4.5 }
	end
	if name == "SendOff" then
		-- From in front on the far side: both faces to the camera, his hands on their back behind them.
		return { keys = keys, targets = { head.Position, chest.Position }, flatWay = (-out * 0.6 + ahead * 0.8).Unit,
			pitch = -0.03, turns = { 0, -15, 15, -30, 30, -45, 45 }, least = 3.5, facing = ahead, lens = 58 }
	end
	-- (the talk: side on to the line between them, from the open side; the far side next)
	local between = flat(coachHead.Position - head.Position)
	local side = Vector3.new(-between.Z, 0, between.X)
	if side:Dot(out) < 0 then
		side = -side
	end
	return { keys = keys, targets = { head.Position, chest.Position }, flatWay = side, pitch = -0.03,
		turns = { 0, 20, -20, 40, -40, 180, 160, -160 }, least = 4 }
end

-- Everyone visible with a body near the lifter, for the bystander check (looked up at most every 2 seconds: the whole
-- world is searched; figures hidden on this screen, like the platform coach under your coach's copy, don't count).
local function refreshBystanders(character: Model)
	local rootPart = part(character, "HumanoidRootPart")
	if rootPart == nil or os.clock() < bystandersAt then
		return
	end
	bystandersAt = os.clock() + 2
	table.clear(bystanders)
	for _, humanoid in ipairs(Workspace:QueryDescendants("Humanoid")) do
		if humanoid:IsA("Humanoid") then
			local body = humanoid.Parent
			local bodyRoot = body and body:FindFirstChild("HumanoidRootPart")
			local bodyHead = body and body:FindFirstChild("Head")
			local hiddenHere = bodyHead ~= nil and bodyHead:IsA("BasePart") and bodyHead.LocalTransparencyModifier >= 1
			if body and body:IsA("Model") and bodyRoot and bodyRoot:IsA("BasePart") and not hiddenHere
				and (bodyRoot.Position - rootPart.Position).Magnitude < BYSTANDER_NEAR then
				table.insert(bystanders, body)
			end
		end
	end
end

-- Which rule a camera for a big coach's cut `name` at `eye`, aimed at `look`, breaks (RULE_WEIGHT), or 0 for none.
local function spotOk(name: string, shot: BigShot, character: Model, shown: Model, eye: Vector3, look: Vector3,
	fieldOfView: number, params: RaycastParams): number
	local lifterRoot, coachRoot = part(character, "HumanoidRootPart"), part(shown, "HumanoidRootPart")
	local head, coachHead = part(character, "Head"), part(shown, "Head")
	if lifterRoot == nil or coachRoot == nil or head == nil or coachHead == nil then
		return 1
	end
	if shot.facing and (eye - look):Dot(shot.facing) < 0 then
		return 2
	end
	-- Never against his body (a camera at his shoulder made him "insanely close", Studio 2026-12-18) ... (his box's width
	-- is from hand to hand, 6.5 studs: 60% of half of it)
	local size = MeetShotGeometry.bodySize(shown) or Vector3.new(4, 6, 2)
	local away = Vector3.new(eye.X - coachRoot.Position.X, 0, eye.Z - coachRoot.Position.Z).Magnitude
	if away < math.min(math.max(size.X, size.Z), 8) / 2 * 0.6 + BIG_COACH_CLEARANCE_COACH then
		return 3
	end
	-- ... nor with him in the foreground, nearer the camera than the lifter (his blurred shoulder filled the face cut's
	-- first frames, Studio 2026-12-18) ...
	if (coachRoot.Position - eye).Magnitude < (lifterRoot.Position - eye).Magnitude * 0.8 then
		return 4
	end
	-- ... nor at the lifter's own head (the hands from above were their blurred head, Studio 2026-12-18).
	if (head.Position - eye).Magnitude < BIG_COACH_CLEARANCE then
		return 5
	end
	-- He never hides what the shot is of. (Checked to its near side: his hands on their back, round a line to the
	-- middle of their chest, refused every send-off angle, Studio 2026-12-18.)
	for _, target in ipairs(shot.targets) do
		if lineHits(shown, eye, target + (eye - target).Unit * 0.7) then
			return 6
		end
	end
	if name ~= "SendOff" and lineHits(character, eye, coachHead.Position) then
		-- (the lifter doesn't hide his face either; at the send-off he stands at their back and may be partly behind them)
		return 8
	end
	-- No wall or stand between: the camera would be pushed in front of it and the frame no longer fit. (The line stops
	-- short of what it looks at: the hands clap over the bowl.)
	if (clearOf(look, eye, params) - eye).Magnitude > 0.3 then
		return 9
	end
	local short = look + (eye - look).Unit * 0.8
	if MeetShotGeometry.insideAny(obstacles, eye, 0.3) then
		return 10
	end
	if lineHitsParts(obstacles :: { any }, eye, short) then
		return 11
	end
	-- No one else close in front of the camera (a staff member's blurred head filled a corner, Studio 2026-12-18).
	local toLifter = (head.Position - eye).Magnitude
	for _, other in ipairs(bystanders) do
		if other.Parent and other ~= shown and other ~= character then
			local otherRoot = other:FindFirstChild("HumanoidRootPart")
			if otherRoot and otherRoot:IsA("BasePart") and (otherRoot.Position - eye).Magnitude < toLifter
				and coverOf(other, eye, look, fieldOfView) > BYSTANDER_COVER_MAX then
				return 12
			end
		end
	end
	return 0
end

-- The first angle for cut `name` that keeps to the rules: its own first, then turned round it a little at a time, then
-- the same a little higher; with it, whether it keeps to all of them. When none does: the one breaking the least bad
-- rule (keeping the cut's old angle mid-cut put the camera in him as he walked round, Studio 2026-12-18).
local function bigWay(name: string, shot: BigShot, character: Model, shown: Model, fieldOfView: number,
	params: RaycastParams): (Vector3, boolean)
	refreshBystanders(character)
	local best, bestWeight = wayBack(shot.flatWay, 0, shot.pitch), math.huge
	for _, raise in ipairs({ 0, 0.18, 0.36 }) do
		for _, degrees in ipairs(shot.turns) do
			local way = wayBack(shot.flatWay, degrees, shot.pitch + raise)
			local look, distance = frameKeys(shot.keys, way, fieldOfView, shot.least)
			local broken = spotOk(name, shot, character, shown, look + way * distance, look, fieldOfView, params)
			if broken == 0 then
				return way, true
			end
			if RULE_WEIGHT[broken] < bestWeight then
				best, bestWeight = way, RULE_WEIGHT[broken]
			end
		end
	end
	return best, false
end

local function step()
	local current = run
	if current == nil then
		return
	end
	local camera = Workspace.CurrentCamera
	-- (Something else may have handed the camera back meanwhile: it stays this shot's.)
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local character = Players.LocalPlayer.Character
	local root = part(character, "HumanoidRootPart")
	local head = part(character, "Head")
	if root == nil or head == nil then
		return
	end
	local elapsed = Workspace:GetServerTimeNow() - current.view.startedAt
	local name = shotAt(elapsed)
	-- (the send-off waits, on the hands, until your coach is at the lifter's back, at most SENDOFF_WAIT_SECONDS: going
	-- round their side he came later, and the send-off's first second filmed him big in front of them, Nationals,
	-- Studio sweep 2026-12-19)
	if name == "SendOff" and current.shot ~= "SendOff" then
		local coachRoot = part(MeetCoachLook.shownAs(current.chalk.coach), "HumanoidRootPart")
		local lifterRoot = part(Players.LocalPlayer.Character, "HumanoidRootPart")
		if coachRoot and lifterRoot and elapsed < sendOffFrom() + SENDOFF_WAIT_SECONDS then
			local behind = -(coachRoot.Position - lifterRoot.Position):Dot(flat(lifterRoot.CFrame.LookVector))
			if behind < 1 then
				name = current.shot or name
			end
		end
	end
	if name ~= current.shot then
		enterShot(current, name)
	end
	local ahead = flat(root.CFrame.LookVector)
	local out = flat(current.chalk.out)
	local up = Vector3.yAxis
	local headAt = head.Position
	-- The coach's size (MeetCoachLook.sizeFactor): 1 for the lift coaches, whose shots stay as they were made; the gym
	-- owner's own body is too big for them (user 2026-12-18: "i want the camera to change depending on the coach size
	-- its just gym owner that is too big to fit in frame"), so for him the shots are made differently (below).
	local k = MeetCoachLook.sizeFactor(current.chalk.coach)
	local eye: Vector3
	local look: Vector3
	if name == "Face" then
		-- Profile, from the open side, a little ahead of the face: head and shoulders.
		eye = headAt + out * 3.6 + ahead * 0.9 - up * 0.1
		look = headAt + ahead * 0.25 - up * 0.45
	elseif name == "OverCoach" then
		local coachHead = part(current.chalk.coach, "Head")
		if coachHead and (coachHead.Position - headAt).Magnitude < COACH_NEAR_STUDS then
			-- Behind the coach's shoulder on the open side, looking past them at the lifter's face: the coach a soft
			-- edge of the frame, not half of it.
			local away = flat(coachHead.Position - headAt)
			eye = coachHead.Position + away * 1.1 * k + out * 1.6 * k + up * 0.25 * k
		else
			-- (The coach hasn't reached the stand: from in front, three-quarters.)
			eye = headAt + ahead * 3.4 + out * 1.4 + up * 0.2
		end
		look = headAt - up * 0.15
	elseif name == "Hands" then
		local left, right = part(character, "LeftHand"), part(character, "RightHand")
		local hands = if left and right then (left.Position + right.Position) / 2 else root.Position + ahead * 0.8 + up * 0.6
		eye = hands + ahead * 2.5 + out * 1.5 + up * 0.45
		look = hands + up * 0.1
	else
		-- SendOff: side on from the open side (where nothing stands in the way), the coach at the lifter's back.
		local coachRoot = part(current.chalk.coach, "HumanoidRootPart")
		local between = if coachRoot and (coachRoot.Position - root.Position).Magnitude < COACH_NEAR_STUDS
			then (root.Position + coachRoot.Position) / 2 else root.Position - ahead * 0.9
		eye = between + out * 5.2 - ahead * 0.8 + up * 1.4
		look = between + up * 1.1
	end
	-- YOUR COACH NEAR: each cut worked out from what it must show (bigShotOf, frameKeys), from the first angle that keeps
	-- to the rules (bigWay), checked again a few times a second (he walks round during the cuts); the distance follows
	-- them smoothly. Made for the gym owner's big body; used for every coach since the shots above, made for the gym's
	-- own coach, had Squatavious's spiky hair fill the talk and the send-off (Studio 2026-12-18). The shots above stay
	-- for when he is not near yet.
	local shown = MeetCoachLook.shownAs(current.chalk.coach)
	local shownRoot = part(shown, "HumanoidRootPart")
	local now = os.clock()
	local dt = math.clamp(now - (current.lastStep or now), 0, 0.1)
	current.lastStep = now
	if shown and shownRoot and (name == "Hands" or (shownRoot.Position - root.Position).Magnitude < BIG_COACH_NEAR) then
		local shot = bigShotOf(current.bigAs or name, character :: Model, shown :: Model, ahead, out)
		if shot then
			camera.FieldOfView = shot.lens or SETTINGS.FieldOfView
			local params = current.params
			if current.bigDir == nil or now >= (current.bigCheckAt or 0) then
				current.bigCheckAt = now + BIG_COACH_RECHECK
				local kept = current.bigDir
				local keptOk = false
				if kept then
					local keptLook, keptDistance = frameKeys(shot.keys, kept, camera.FieldOfView, shot.least)
					refreshBystanders(character :: Model)
					keptOk = spotOk(current.bigAs or name, shot, character :: Model, shown :: Model,
						keptLook + kept * keptDistance, keptLook, camera.FieldOfView, params) == 0
				end
				if not keptOk then
					local way, clean = bigWay(current.bigAs or name, shot, character :: Model, shown :: Model,
						camera.FieldOfView, params)
					-- (the hands' close-up with no clean angle at the cut's start, while he is still in front of them:
					-- the talk's two-shot goes on through it instead, Studio 2026-12-18)
					if not clean and kept == nil and name == "Hands" and current.bigAs == nil then
						current.bigAs = "OverCoach"
						shot = bigShotOf("OverCoach", character :: Model, shown :: Model, ahead, out) :: BigShot
						way = bigWay("OverCoach", shot, character :: Model, shown :: Model, camera.FieldOfView, params)
					end
					if way ~= kept then
						current.bigDistance = nil
					end
					current.bigDir = way
				end
			end
			local way = current.bigDir :: Vector3
			local framedLook, distance = frameKeys(shot.keys, way, camera.FieldOfView, shot.least)
			-- (further out at once when something would leave the frame; back in gently)
			local held = current.bigDistance
			if held == nil or distance > held then
				held = distance
			else
				held += (distance - held) * math.min(1, dt * 3)
			end
			current.bigDistance = held
			look = framedLook
			eye = look + way * held
		end
	end

	-- A slow push in through each shot, so nothing sits dead still.
	local shotTime = os.clock() - current.shotStart
	eye = eye:Lerp(look, PUSH_IN * math.min(1, shotTime / 2.5))
	eye = clearOf(look, eye, current.params)
	MeetCinema.focus((eye - look).Magnitude)
	camera.CFrame = CFrame.lookAt(eye, look) * MeetCinema.handheld(os.clock())
end

-- SKIP: straight to the plain camera for the rest of this turn.
local function skip()
	if run then
		doneAt = run.view.startedAt
	end
	stopShots()
	MeetCinema.close()
end

local function begin(state: MockMeetRemotes.MeetState, view: MockMeetRemotes.RitualView, chalk: MockMeetRemotes.ChalkView)
	stopShots()
	doneAt = view.startedAt
	turnsThisMeet += 1
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	local character = Players.LocalPlayer.Character
	if character then
		table.insert(ignore, character)
	end
	if chalk.coach then
		table.insert(ignore, chalk.coach)
		-- (and the coach the lifter actually sees, their own coach's body: the camera's wall check stopped in front of
		-- him, so the shot over his shoulder came out all coach)
		local shown = MeetCoachLook.shownAs(chalk.coach)
		if shown and shown ~= chalk.coach then
			table.insert(ignore, shown)
		end
	end
	params.FilterDescendantsInstances = ignore
	params.RespectCanCollide = false
	run = { view = view, chalk = chalk, shot = nil, shotStart = os.clock(), params = params }
	-- (round the stand: visible parts not on anyone's body, above the floor)
	table.clear(obstacles)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		obstacles = MeetShotGeometry.solidNear(chalk.at, OBSTACLE_REACH, root.Position.Y - 2.2)
	end

	MeetCinema.open()
	MeetCinema.ritualCamera = true
	MeetCinema.walkShots = true
	MeetCinema.skipButton(if turnsThisMeet > 1 then skip else nil)
	MeetCinema.caption(string.format("%s %s", ATTEMPT_WORDS[state.attemptNumber or 1] or "", string.upper(state.lift or "")),
		kgText(state.declaredKg or 0) .. " KG")
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 2, step)
end

-- Every state of the meet the player is lifting in (LocalMeetController).
function MeetRitualShot.onState(state: MockMeetRemotes.MeetState)
	if state.phase == "WeighIn" then
		turnsThisMeet = 0
	end
	local view, chalk = state.ritual, state.chalk
	if state.phase == "Waiting" and view and chalk then
		-- (The same turn's state again, or a ritual already skipped: nothing new.)
		if doneAt ~= view.startedAt then
			begin(state, view, chalk)
		elseif run then
			run.chalk = chalk
		end
		return
	end
	if state.phase == "Ready" then
		-- The walk out: MeetLiftMoment takes the camera and carries the film look on to the bar.
		stopShots()
		MeetCinema.subtitle(nil)
		return
	end
	if state.phase == "Waiting" and (state :: any).curtain and run then
		-- Nationals: on to the curtain. Its scene (NationalsCurtainScene, told by the same message, before or after this)
		-- carries the film look on, so it is not closed here (it was: the bars and the caption went and the meet's
		-- panels lay over the lifter, Studio 2026-12-23). If that scene couldn't start, it closes after all.
		stopShots()
		MeetCinema.walkShots = false
		MeetCinema.skipButton(nil)
		if not MeetCinema.curtainShot then
			MeetCinema.subtitle(nil)
		end
		task.defer(function()
			if run == nil and not MeetCinema.curtainShot then
				MeetCinema.close()
			end
		end)
		return
	end
	if run then
		-- Anything else (they withdrew, the meet ended): all back to normal.
		stopShots()
		MeetCinema.close()
	end
end

-- Ends it at once (the player left the meet).
function MeetRitualShot.stop()
	stopShots()
	MeetCinema.close()
end

return MeetRitualShot
