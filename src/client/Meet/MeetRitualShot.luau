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

local MeetRitualShot = {}

local SETTINGS = LocalMeetConfig.Ritual
local RENDER_NAME = "MeetRitualShot"
local ATTEMPT_WORDS = { "FIRST", "SECOND", "THIRD" }
-- A part this see-through doesn't stop the camera (hidden walls).
local CLEAR_PART = 0.95
-- A coach further than this from the lifter has not reached them yet: the over-the-shoulder shot waits for them.
local COACH_NEAR_STUDS = 7
-- A big coach (MeetCoachLook.sizeFactor > 1) this near the lifter gets the big coach's own close shots.
local BIG_COACH_NEAR = 12
-- The most of the frame a big coach may cover in a cut (share of its area).
local COACH_COVER_MAX = 0.45
-- How often a big coach's cut checks its camera spot again (seconds).
local BIG_COACH_RECHECK = 0.3
-- A big coach's shot aims this share of the way from what the shot looks at (the lifter) up to his head.
local BIG_COACH_LOOK_SHARE = 0.45
-- A big coach's cut keeps the camera at least this far from the lifter's head.
local BIG_COACH_CLEARANCE = 2.2
-- ... and at least this far beyond the edge of the coach's body (his box's half width from his middle).
local BIG_COACH_CLEARANCE_COACH = 1.5
-- A big coach's side-on send-off: this far out (times his size).
local SEND_OFF_STUDS = 5
-- Other people (staff, other lifters) standing nearer the camera than the lifter may cover at most this share of a big
-- coach's cut; `bystanders` is refreshed at each search (people within BYSTANDER_NEAR of the lifter).
local BYSTANDER_COVER_MAX = 0.06
local BYSTANDER_NEAR = 16
local bystanders: { Model } = {}
local bystandersAt = 0
local clearOfCoach: (character: Model, coach: Model, offset: Vector3, look: Vector3, fieldOfView: number,
	shot: string) -> Vector3

type Run = {
	view: MockMeetRemotes.RitualView,
	chalk: MockMeetRemotes.ChalkView,
	shot: string?,
	shotStart: number,
	-- A big coach's cut: the camera's spot (offset from what it looks at), and when to check it again.
	bigOffset: Vector3?,
	bigCheckAt: number?,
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

local function stopShots()
	if run == nil then
		return
	end
	run = nil
	MeetCinema.ritualCamera = false
	RunService:UnbindFromRenderStep(RENDER_NAME)
end

local function enterShot(current: Run, name: string)
	current.shot = name
	current.shotStart = os.clock()
	current.bigOffset = nil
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
	local box, size = model:GetBoundingBox()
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
	A big coach's cut: from `offset` (camera minus `look`, where the shot would put the camera) the first spot round the
	lifter where the coach hides neither the lifter's head nor chest and covers at most COACH_COVER_MAX of the frame:
	swinging round in steps both ways, then a little higher, then a little further. Returns the camera's offset from
	`look`; the shot's own one when nothing passes.
]]
-- Whether the line from `a` to `b` passes through any visible part of `model` (each part's own box; worked out here,
-- not by rays: the coach's copy on this screen can't be hit by them).
local function lineHits(model: Model, a: Vector3, b: Vector3): boolean
	for _, piece in ipairs(model:GetDescendants()) do
		if piece:IsA("BasePart") and piece.Transparency < 0.9 and piece.Size.Magnitude > 0.4 then
			local la, lb = piece.CFrame:PointToObjectSpace(a), piece.CFrame:PointToObjectSpace(b)
			local half = piece.Size / 2
			local t0, t1 = 0, 1
			local d = lb - la
			local hit = true
			for _, axis in ipairs({ "X", "Y", "Z" }) do
				local p0, dd, h = (la :: any)[axis], (d :: any)[axis], (half :: any)[axis]
				if math.abs(dd) < 1e-6 then
					if math.abs(p0) > h then
						hit = false
						break
					end
				else
					local e0, e1 = (-h - p0) / dd, (h - p0) / dd
					if e0 > e1 then
						e0, e1 = e1, e0
					end
					t0, t1 = math.max(t0, e0), math.min(t1, e1)
					if t0 > t1 then
						hit = false
						break
					end
				end
			end
			if hit then
				return true
			end
		end
	end
	return false
end

-- Whether `point` is inside the frame of a camera at `eye` looking at `look` (clear of the black bars and the edges).
local function inFrame(point: Vector3, eye: Vector3, look: Vector3, fieldOfView: number): boolean
	local frame = CFrame.lookAt(eye, look)
	local q = point - eye
	local ahead = q:Dot(frame.LookVector)
	if ahead < 0.3 then
		return false
	end
	local viewport = Workspace.CurrentCamera.ViewportSize
	local tanV = math.tan(math.rad(fieldOfView) / 2)
	local tanH = tanV * viewport.X / math.max(viewport.Y, 1)
	local x, y = q:Dot(frame.RightVector) / ahead / tanH, q:Dot(frame.UpVector) / ahead / tanV
	return math.abs(x) <= 0.85 and math.abs(y) <= (1 - 2 * SETTINGS.BarShare) * 0.85
end

-- Whether a camera at `look + offset` sees the lifter's head and chest past the coach, has both the lifter's head and
-- the coach's head in the frame, and (with `cover`) the coach covers at most that share of it.
local function spotClear(targets: { Vector3 }, coach: Model, offset: Vector3, look: Vector3, fieldOfView: number,
	shot: string, cover: number?): boolean
	local eye = look + offset
	-- (never against his body: a camera at his shoulder made him "insanely close", Studio 2026-12-18)
	local coachRoot = part(coach, "HumanoidRootPart")
	if coachRoot then
		local _, size = coach:GetBoundingBox()
		local away = Vector3.new(eye.X - coachRoot.Position.X, 0, eye.Z - coachRoot.Position.Z).Magnitude
		if away < math.min(math.max(size.X, size.Z), 8) / 2 + BIG_COACH_CLEARANCE_COACH then
			return false
		end
	end
	if cover and coverOf(coach, eye, look, fieldOfView) > cover then
		return false
	end
	-- (the TOP of his head: with only its middle in frame the crown was cut off, Studio 2026-12-18)
	local coachHead = part(coach, "Head")
	local coachTop = if coachHead then coachHead.Position + Vector3.new(0, coachHead.Size.Y * 0.6, 0) else nil
	if (targets[1] and not inFrame(targets[1], eye, look, fieldOfView))
		or (coachTop and not inFrame(coachTop, eye, look, fieldOfView)) then
		return false
	end
	for _, target in ipairs(targets) do
		if lineHits(coach, eye, target) then
			return false
		end
	end
	-- (not right behind the lifter's head, and the lifter not hiding his face: the send-off's first frames, Studio
	-- 2026-12-18)
	local character = Players.LocalPlayer.Character
	if targets[1] and (eye - targets[1]).Magnitude < BIG_COACH_CLEARANCE then
		return false
	end
	-- (the send-off is side-on with him at the lifter's back: there the lifter may cover part of his face; insisting on
	-- it swung the camera round to the front, both of them staring into it, user 2026-12-18)
	if shot ~= "SendOff" and character and coachHead and lineHits(character, eye, coachHead.Position) then
		return false
	end
	-- (no one else close in front of the camera: a staff member's blurred head filled a corner, Studio 2026-12-18)
	if targets[1] then
		local toLifter = (targets[1] - eye).Magnitude
		for _, other in ipairs(bystanders) do
			if other.Parent and other ~= coach and other ~= character then
				local otherRoot = other:FindFirstChild("HumanoidRootPart")
				if otherRoot and otherRoot:IsA("BasePart") and (otherRoot.Position - eye).Magnitude < toLifter
					and coverOf(other, eye, look, fieldOfView) > BYSTANDER_COVER_MAX then
					return false
				end
			end
		end
	end
	return true
end

-- The lifter's head and chest: what must not be hidden.
local function targetsOf(character: Model): { Vector3 }
	local targets: { Vector3 } = {}
	for _, name in ipairs({ "Head", "UpperTorso" }) do
		local piece = part(character, name)
		if piece then
			table.insert(targets, piece.Position)
		end
	end
	return targets
end

function clearOfCoach(character: Model, coach: Model, offset: Vector3, look: Vector3, fieldOfView: number,
	shot: string): Vector3
	local targets = targetsOf(character)
	-- (everyone visible with a body near the lifter, for the bystander check; looked up at most every 2 seconds: the
	-- whole world is searched; figures hidden on this screen, like the platform coach under your coach's copy, don't count)
	local rootPart = part(character, "HumanoidRootPart")
	if rootPart and os.clock() >= bystandersAt then
		bystandersAt = os.clock() + 2
		table.clear(bystanders)
		for _, humanoid in ipairs(Workspace:GetDescendants()) do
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
	-- (close up, his body fills much of the frame from almost anywhere: the rule is that he never hides the lifter; of the
	-- spots that keep to it, the first where he covers at most COACH_COVER_MAX, else the one where he covers least)
	local flatOffset = Vector3.new(offset.X, 0, offset.Z)
	local height = offset.Y
	-- The shot's own angle first (a little further out or higher), and only then turned round it, smallest turns first
	-- (Studio 2026-12-18: trying every turn before going further put the send-off in front of them). The first spot
	-- where he covers at most COACH_COVER_MAX wins, else the first that keeps to the rules.
	local first: Vector3? = nil
	-- (the send-off stays a side view: at most 60 degrees round from its own angle)
	local turns = if shot == "SendOff" then { 0, 15, -15, 30, -30, 45, -45, 60, -60 }
		else { 0, 20, -20, 40, -40, 60, -60, 80, -80, 100, -100, 130, -130, 160, -160 }
	for _, degrees in ipairs(turns) do
		-- (the hands' close-up starts so close that only further out does a spot show both heads: Studio 2026-12-18)
		for _, reach in ipairs({ 1, 1.2, 1.45, 1.8, 2.2 }) do
			for _, lift in ipairs({ 0, 0.8, 1.6, 2.4 }) do
				local turned = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(flatOffset) * reach
				local candidate = turned + Vector3.new(0, height + lift, 0)
				if spotClear(targets, coach, candidate, look, fieldOfView, shot) then
					if coverOf(coach, look + candidate, look, fieldOfView) <= COACH_COVER_MAX then
						return candidate
					end
					first = first or candidate
				end
			end
		end
	end
	-- (the send-off keeps its side-on spot when nothing passes: better than a turn toward the front)
	return first or offset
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
	-- A BIG COACH (k > 1, the gym owner's own body; user 2026-12-18: "the camera to change depending on the coach size",
	-- then "still too far, it needs to be cinematic, not just a far out camera watching one angle"). The same four close
	-- shots through the same film lens, but at each cut the camera's spot is checked: from where the shot would put it,
	-- the coach must not hide the lifter's head or chest, nor cover more than COACH_COVER_MAX of the frame. If he does, the
	-- camera swings round the lifter in steps (then a little higher, then a little further) until both are true; that
	-- spot is kept for the cut, so the shots stay close and varied with the coach in them, never over the lifter.
	local shown = MeetCoachLook.shownAs(current.chalk.coach)
	local shownRoot = part(shown, "HumanoidRootPart")
	if k > 1 and name == "Hands" then
		-- (the hands' cut runs while he walks round to the lifter's back, through any spot beside them: from above the
		-- lifter's shoulder looking down at the chalk bowl, where he can't come between)
		eye = look + up * 2.4 - ahead * 0.9 + out * 0.5
	elseif k > 1 and shown and shownRoot and (shownRoot.Position - root.Position).Magnitude < BIG_COACH_NEAR then
		-- BUILT ROUND HIS SIZE (user 2026-12-18: "the coach is still not visible in any frame, just make the cinematic based
		-- on his size. his head is not visible"): the shot aims between the lifter's head and his (he stands far taller),
		-- from the shot's own direction at its distance times his size; the spot must show both heads (and he must not
		-- hide the lifter), else it swings round / rises / goes a little further. Looked at again a few times a second:
		-- he walks round during the cuts; a spot that still works is kept.
		local coachHead = part(shown, "Head")
		local shotOffset = (eye - look) * k
		if coachHead then
			look = look:Lerp(coachHead.Position, BIG_COACH_LOOK_SHARE)
		end
		if name == "SendOff" then
			-- THE BACK SLAP (user 2026-12-18: the face-on send-off "look weird ... insanely close and head facing the wrong
			-- way", then "i want the frame i had you delete replaced"): a different shot in its place, side-on from the
			-- lifter's own facing at shoulder height, aimed at the lifter's upper back where his hands land and up toward
			-- his head. Like every big-coach cut it goes through the checks below (a fixed spot let his body cover the
			-- frame, Studio 2026-12-18: "hes covering the screen again").
			local across = Vector3.new(-ahead.Z, 0, ahead.X)
			if across:Dot(out) < 0 then
				across = -across
			end
			local chest = part(character, "UpperTorso")
			local back = (if chest then chest.Position else root.Position + up * 1.2) - ahead * 0.7 + up * 0.5
			look = back + up * 0.9
			if coachHead then
				look = look:Lerp(coachHead.Position, 0.25)
			end
			shotOffset = (across + ahead * 0.3).Unit * SEND_OFF_STUDS * k + up * 0.6
		end
		local now = os.clock()
		local kept = current.bigOffset
		if kept == nil or now >= (current.bigCheckAt or 0) then
			current.bigCheckAt = now + BIG_COACH_RECHECK
			if kept == nil or not spotClear(targetsOf(character :: Model), shown :: Model, kept, look, camera.FieldOfView, name) then
				current.bigOffset = clearOfCoach(character :: Model, shown :: Model, shotOffset, look, camera.FieldOfView, name)
			end
		end
		eye = look + (current.bigOffset :: Vector3)
	end
	-- A slow push in through each shot, so nothing sits dead still.
	local shotTime = os.clock() - current.shotStart
	eye = eye:Lerp(look, 0.07 * math.min(1, shotTime / 2.5))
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
