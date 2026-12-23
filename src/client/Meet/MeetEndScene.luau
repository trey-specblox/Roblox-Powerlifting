--!strict
--[[
	MeetEndScene
	Client / Meet

	The camera side of THE END-OF-MEET COACH SCENE (GAME_DESIGN §40.5, user 2026-11-25; server MeetEndScene moves the
	coach): when the meet ends, your coach walks up beside you, pats your back and tells you how it went. On your screen
	only: the film look (MeetCinema: bars, other screens and bubbles hidden), ONE held two-shot of you and him from in
	front, gliding slowly in (user's cutscene notes: few shots, held, the line heard in full), his words as the subtitle,
	and SKIP. SKIP ends it here and tells the server ("MeetEndSkip": off the podium you are let go at once).

	Display only: it moves nothing but the camera (and, walking, your coach beside you). Remote: LocalMeetRemotes.SCENE
	kinds "MeetEndCoach" (start: where you stand, where he stands), "MeetEndCoachLine" (his words, said in his voice),
	"MeetEndWalk" (on the podium: you walk together all the way to the line for the podium while he talks, one tracking
	shot, no cut), "MeetEndCoachEnd"; then for everyone in the hall "Ceremony",
	"CeremonyFocus", "CeremonyEnd" (MeetCeremony).
]]

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))
local AwardsWall = require(Shared:WaitForChild("Meet"):WaitForChild("AwardsWall"))
local MeetCinema = require(script.Parent:WaitForChild("MeetCinema"))
local MeetLiftMoment = require(script.Parent:WaitForChild("MeetLiftMoment"))
local MenuKeys = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("MenuKeys"))
local SoftFollow = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("SoftFollow"))

local SETTINGS = LocalMeetConfig.MeetEnd
local RENDER_NAME = "MeetEndSceneCamera"
local FREEZE_ACTION = "MeetEndSceneFreeze"
local WALL_MARGIN = 0.6 -- studs kept in front of a wall between the camera and the pair

-- (the cameras follow softly, never a jerk: user 2026-12-20, "no sharp camera turns or changes")
local CEREMONY_FOLLOW, WALK_FOLLOW = 2.8, 4 -- how closely those cameras follow
-- The walk's camera goes round them no faster than this as they turn (it whipped at 130 degrees a second, 2026-12-23).
local WALK_TURN_MOST, WALK_TURN_RATE = math.rad(70), 5

type Walk = { coach: Model, eye: Vector3?, started: number, seconds: number, aim: SoftFollow.SoftFollow?, off: SoftFollow.SoftFollow?,
	way: Vector3?, wayAt: number? }
type Ceremony = { gold: CFrame, line: CFrame?, lifter: Model?, referee: Model?, focus: SoftFollow.SoftFollow? }
type Scene = { started: number, eye0: Vector3, eye1: Vector3, look: Vector3, seconds: number, token: number, walk: Walk?,
	ceremony: Ceremony?, skip: (() -> ())?, line: string?, coachAt: Vector3?, aim: SoftFollow.SoftFollow? }
local PIN_NAME = "MeetEndScenePin"
local MeetCoachLook = require(script.Parent:WaitForChild("MeetCoachLook"))
local CoachVoice = require(script.Parent:WaitForChild("CoachVoice"))

local MeetEndScene = {}

local started = false
local remotes: LocalMeetRemotes.RemoteSet? = nil
local scene: Scene? = nil
local tokens = 0

local function setControls(on: boolean)
	pcall(function()
		local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
		local module = scripts and scripts:FindFirstChild("PlayerModule")
		if module and module:IsA("ModuleScript") then
			local controls = (require(module) :: any):GetControls()
			if on then
				controls:Enable()
			else
				controls:Disable()
			end
		end
	end)
end

-- (Studio 2026-11-26: a "TITLE UNLOCKED" card slipped into the second between the coach scene and the ceremony's camera
-- and stayed over the ceremony) isPlaying holds on this long after a scene ends.
local HOLD_AFTER = 6
local holdUntil = 0

local function stop(skipped: boolean)
	local current = scene
	if current == nil then
		return
	end
	scene = nil
	holdUntil = if current.ceremony then 0 else os.clock() + HOLD_AFTER
	RunService:UnbindFromRenderStep(RENDER_NAME)
	RunService:UnbindFromRenderStep(PIN_NAME)
	ContextActionService:UnbindAction(FREEZE_ACTION)
	setControls(true)
	MenuKeys.setOnTurn(false)
	MeetCinema.subtitle(nil)
	MeetCinema.skipButton(nil)
	MeetCinema.close()
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	camera.CameraType = Enum.CameraType.Custom
	if skipped and remotes then
		remotes.scene:FireServer("MeetEndSkip")
	end
end

-- A scene takes the camera over from the last lift's (MeetLiftMoment), which ran on underneath until the awards and kept
-- the cutscenes' smoothing off through the whole end of the meet (2026-12-23). The side menus stay away as in a turn.
local function takeCamera()
	MeetLiftMoment.stop(false)
	MenuKeys.setOnTurn(true)
end

-- The first solid thing (not a body: people never block the shot, they ARE the shot) from `from` along `along`.
local function solidAt(from: Vector3, along: Vector3): number?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	local character = Players.LocalPlayer.Character
	if character then
		table.insert(ignore, character)
	end
	for _ = 1, 6 do
		params.FilterDescendantsInstances = ignore
		local hit = Workspace:Raycast(from, along, params)
		if hit == nil then
			return nil
		end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		local body = model and model:FindFirstChildOfClass("Humanoid")
		if body or hit.Instance.Transparency >= 0.95 or not hit.Instance.CanQuery then
			table.insert(ignore, if body then model :: Model else hit.Instance)
		else
			return hit.Distance
		end
	end
	return nil
end

-- Whichever is nearer: something solid, or the awards' wall.
local function blockedAt(from: Vector3, along: Vector3): number?
	return AwardsWall.nearer(solidAt(from, along), from, along)
end

--[[
	The camera's spot (Studio 2026-11-25: the waiting spot is right by a wall and the chalk stand, so the one fixed angle
	got pulled in until the heads were cut off, and the chalk bowl stood in front): try angles round the pair, from in
	front on the coach's side first, keep the one with the most clear room (a wall or the bowl between the camera and
	either of them rules an angle out), at most CameraDistance away.
]]
local ANGLES = { 25, 0, 50, -25, 75, -50, 105, -80, 140, -120, 180 } -- degrees from straight in front, + to the coach's side
local MIN_CLEAR = 5.5

-- How far `point` is from the line from `from` to `to` (within it; past its ends, from the nearer end).
local function gapFromLine(from: Vector3, to: Vector3, point: Vector3): number
	local along = to - from
	local length = along.Magnitude
	if length < 1e-3 then
		return (point - from).Magnitude
	end
	local t = math.clamp((point - from):Dot(along) / (length * length), 0, 1)
	return (point - (from + along * t)).Magnitude
end
-- (Studio 2026-11-27, a bomb-out at State: with the front blocked it took an angle from the coach's side and Coach
-- Benchamin stood right in front of the lifter) an angle where one stands in front of the other's face is marked down:
-- the coach covering the lifter most, the lifter covering the coach less. Studs from the line of sight to their chest.
local COVER_GAP = 1.4
local COACH_COVERS, LIFTER_COVERS = 30, 12

-- (Studio 2026-12-23, a bomb-out at a Local meet: the camera stood 4 studs from the coach, his head cut off, a referee's
-- back in front of the lot) nearer than HEAD_FITS to either of them the film's lens cuts the head off, and nobody else may
-- stand by the camera (STRANGER_ROOM) or in front of the pair (STRANGER_GAP).
local HEAD_FITS, TOO_NEAR = 9, 8
local STRANGER_ROOM, STRANGER_GAP, STRANGER_COVERS = 3.5, 2, 40

-- Everybody standing about near `look` but the pair at `heads`.
local function strangersNear(look: Vector3, heads: { Vector3 }): { Vector3 }
	local found: { Vector3 } = {}
	local seen: { [Instance]: boolean } = {}
	local character = Players.LocalPlayer.Character
	if character then
		seen[character] = true
	end
	for _, part in ipairs(Workspace:GetPartBoundsInRadius(look, SETTINGS.CameraDistance + 4)) do
		local model = part:FindFirstAncestorOfClass("Model")
		while model and not model:FindFirstChildOfClass("Humanoid") do
			model = model:FindFirstAncestorOfClass("Model")
		end
		if model and not seen[model] then
			seen[model] = true
			local root = model:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local ofThePair = false
				for _, head in ipairs(heads) do
					if Vector3.new(root.Position.X - head.X, 0, root.Position.Z - head.Z).Magnitude < 1.5 then
						ofThePair = true
					end
				end
				if not ofThePair then
					table.insert(found, root.Position)
				end
			end
		end
	end
	return found
end

-- `heads`: the lifter's head, then the coach's.
local function chooseEye(look: Vector3, forward: Vector3, heads: { Vector3 }): Vector3
	local best: Vector3? = nil
	local bestScore = -math.huge
	local strangers = strangersNear(look, heads)
	for index, degrees in ipairs(ANGLES) do
		local turn = CFrame.Angles(0, -math.rad(degrees), 0) -- (+ turns toward the lifter's right: the coach's side)
		local dir = (turn:VectorToWorldSpace(forward) + Vector3.new(0, 0.12, 0)).Unit
		local want = SETTINGS.CameraDistance
		local hitAt = blockedAt(look, dir * (want + WALL_MARGIN))
		local room = if hitAt then hitAt - WALL_MARGIN else want
		local eye = look + dir * math.max(1, room)
		local seen = true
		for _, head in ipairs(heads) do
			if blockedAt(eye, head - eye) then
				seen = false
			end
		end
		local score = math.min(room, want) - index * 0.15 - (if seen then 0 else 100)
		local lifterHead, coachHead = heads[1], heads[2]
		if lifterHead and coachHead then
			local chestDrop = Vector3.new(0, 1.2, 0)
			if gapFromLine(eye, lifterHead, coachHead - chestDrop) < COVER_GAP then
				score -= COACH_COVERS
			elseif gapFromLine(eye, coachHead, lifterHead - chestDrop) < COVER_GAP then
				score -= LIFTER_COVERS
			end
		end
		if room < MIN_CLEAR then
			score -= 50
		end
		local flatEye = Vector3.new(eye.X, 0, eye.Z)
		for _, head in ipairs(heads) do
			score -= math.max(0, HEAD_FITS - (head - eye).Magnitude) * TOO_NEAR
		end
		for _, person in ipairs(strangers) do
			local at = Vector3.new(person.X, 0, person.Z)
			local blocks = (at - flatEye).Magnitude < STRANGER_ROOM
			for _, head in ipairs(heads) do
				local flatHead = Vector3.new(head.X, 0, head.Z)
				-- (only someone between the camera and them: behind them they are the background)
				if (at - flatEye).Magnitude < (flatHead - flatEye).Magnitude and gapFromLine(flatEye, flatHead, at) < STRANGER_GAP then
					blocks = true
				end
			end
			if blocks then
				score -= STRANGER_COVERS
			end
		end
		if score > bestScore then
			bestScore, best = score, eye
		end
	end
	return best or (look + forward * SETTINGS.CameraDistance)
end

local function begin(data: any)
	if typeof(data.lifterAt) ~= "CFrame" or typeof(data.coachAt) ~= "CFrame" then
		return
	end
	stop(false)
	takeCamera()
	tokens += 1
	local lifterAt: CFrame, coachAt: CFrame = data.lifterAt, data.coachAt
	local look = (lifterAt.Position + coachAt.Position) / 2 + Vector3.new(0, SETTINGS.CameraHeight, 0)
	local forward = Vector3.new(lifterAt.LookVector.X, 0, lifterAt.LookVector.Z).Unit
	local up = Vector3.new(0, SETTINGS.HeadHeight, 0)
	local eye0 = chooseEye(look, forward, { lifterAt.Position + up, coachAt.Position + up })
	local eye1 = look + (eye0 - look) * math.max(0.5, 1 - SETTINGS.CameraGlide / math.max(1, (eye0 - look).Magnitude))
	local current: Scene = { started = os.clock(), eye0 = eye0, eye1 = eye1, look = look,
		seconds = tonumber(data.seconds) or SETTINGS.MaxSeconds, token = tokens, coachAt = coachAt.Position }
	current.skip = function()
		stop(true)
	end
	scene = current
	MeetCinema.open()
	MeetCinema.skipButton(current.skip)
	-- You stay put while the camera is away (the server holds you there anyway).
	ContextActionService:BindActionAtPriority(FREEZE_ACTION, function()
		return Enum.ContextActionResult.Sink
	end, false, 3000, table.unpack(Enum.PlayerActions:GetEnumItems()))
	setControls(false)
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(eye0, look)
	MeetCinema.focus((eye0 - look).Magnitude)
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		MeetEndScene.render(camera)
	end)
end

-- The top of `figure`'s head (its height in the world), or nothing to speak of.
local COACH_TOP = 7.8
local BAND_SHARE = 0.8 -- how much of the picture the film's black bars leave
local function headTop(figure: Model?): number
	local head = figure and figure:FindFirstChild("Head")
	return if head and head:IsA("BasePart") then head.Position.Y + head.Size.Y / 2 else -math.huge
end

-- One frame of whichever scene is on: the coach's two-shot, the walk to the podium or the ceremony.
function MeetEndScene.render(camera: Camera)
		local now = scene
		if now == nil then
			return
		end
		-- (Studio 2026-11-26: the meet's end hands the camera back 0.7 s in (MeetChalkShot/MeetLiftMoment restore it);
		-- the scene keeps it, or Roblox's camera and the Nationals hall's HallCameraGuard pull the shot about)
		if camera.CameraType ~= Enum.CameraType.Scriptable then
			camera.CameraType = Enum.CameraType.Scriptable
		end
		-- (Studio 2026-11-27, user: "I did not get a cutscene when i bombed out") the film look is one switch shared with
		-- the lift's own camera, which turned it off as it finished just after this scene began (a bomb-out's scene starts
		-- at once): the meet's panels came back over the scene. The scene keeps it on, with its SKIP and his words.
		if not MeetCinema.isOpen() then
			MeetCinema.open()
			MeetCinema.skipButton(now.skip)
			if now.line then
				MeetCinema.subtitle(now.line)
			end
		end
		local t = os.clock() - now.started
		local ceremony = now.ceremony
		if ceremony then
			-- THE PODIUM CEREMONY (MeetCeremony): from the crowd's side, a little above, on whoever is being called up and
			-- the referee (the podium's middle before the first), eased.
			if t > now.seconds + 10 then
				stop(false)
				return
			end
			local crowd = ceremony.gold.LookVector
			local side = crowd:Cross(Vector3.yAxis)
			-- (before the first is called: the line waiting by the podium)
			local focus = if ceremony.line then ceremony.line.Position + Vector3.new(0, 3.2, 0)
				else ceremony.gold.Position + Vector3.new(0, -0.5, 0)
			local a = ceremony.lifter and ceremony.lifter:FindFirstChild("HumanoidRootPart")
			local b = ceremony.referee and ceremony.referee:FindFirstChild("HumanoidRootPart")
			if a and a:IsA("BasePart") then
				focus = if b and b:IsA("BasePart") then (a.Position + b.Position) / 2 else a.Position
				focus += Vector3.new(0, 1.2, 0)
			end
			-- (the aim and the camera move together, softly: the aim used to jump to the next lifter, 15 degrees in a frame)
			local aim = ceremony.focus or SoftFollow.new(focus)
			ceremony.focus = aim
			focus = aim:step(focus, CEREMONY_FOLLOW)
			local eye = focus + crowd * 12 + side * 3.5 + Vector3.new(0, 2.2, 0)
			camera.CFrame = CFrame.lookAt(eye, focus) * MeetCinema.handheld(t)
			MeetCinema.focus((eye - focus).Magnitude)
			return
		end
		local walk = now.walk
		if walk then
			-- THE WALK TO THE PODIUM: one tracking shot from in front of them, a little to the coach's side, eased so the
			-- turn at the platform's front doesn't jerk.
			if os.clock() - walk.started > walk.seconds + 2 then
				stop(false)
				return
			end
			local character = Players.LocalPlayer.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			local coachRoot = walk.coach:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") and coachRoot and coachRoot:IsA("BasePart") then
				-- (Studio 2026-11-25: 8.5 studs out and eased slowly, it trailed as they walked at it and cropped them at the
				-- waist: further out, higher, and it keeps up)
				-- (Studio 2026-11-27: once he let go and walked off, framing between the two slid the lifter to the edge of
				-- the shot for a second) while he walks with you the shot is on both of you; after he lets go
				-- (WalkWithUserId cleared), on you, eased by the same follow below.
				local together = walk.coach:GetAttribute("WalkWithUserId") == Players.LocalPlayer.UserId
				local mid = (if together then (root.Position + coachRoot.Position) / 2 else root.Position)
					+ Vector3.new(0, 1.8, 0)
				local ahead = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
				local right = ahead:Cross(Vector3.yAxis)
				-- (Studio 2026-11-26: straight in front, the lifter ahead of them in the line filled the shot) from in
				-- front and to the lifter's left (the coach is on their right), so whoever walks ahead is off to one side;
				-- pulled in where a wall or the barricade is in the way.
				local dir = (ahead * 0.78 - right * 0.62 + Vector3.new(0, 0.16, 0)).Unit
				local reach = SETTINGS.CameraDistance * 1.1
				local hitAt = blockedAt(mid, dir * (reach + WALL_MARGIN))
				local out = dir * (if hitAt then math.max(4, hitAt - WALL_MARGIN) else reach)
				-- Both follow softly RELATIVE to the lifter, so the shot keeps up with the walk and never crops them, and a
				-- turn of theirs swings it round gently. (The first frame starts from the shot before it.)
				local aim = walk.aim or SoftFollow.new(if walk.eye then now.look - root.Position else mid - root.Position)
				local off = walk.off or SoftFollow.new(if walk.eye then walk.eye - now.look else out)
				walk.aim, walk.off = aim, off
				mid = root.Position + aim:step(mid - root.Position, WALK_FOLLOW)
				local wanted = off:step(out, WALK_FOLLOW)
				local before, now_ = walk.way, os.clock()
				if before and wanted.Magnitude > 0.1 then
					local dt = math.clamp(now_ - (walk.wayAt or now_), 0, 0.1)
					local left = math.acos(math.clamp(before.Unit:Dot(wanted.Unit), -1, 1))
					local axis = before:Cross(wanted)
					if left > 1e-3 then
						local turn = math.min(left * (1 - math.exp(-WALK_TURN_RATE * dt)), WALK_TURN_MOST * dt)
						wanted = CFrame.fromAxisAngle(if axis.Magnitude > 1e-4 then axis.Unit else Vector3.yAxis, turn)
							:VectorToWorldSpace(before.Unit) * wanted.Magnitude
					end
				end
				walk.way, walk.wayAt = wanted, now_
				local eye = mid + wanted
				camera.CFrame = CFrame.lookAt(eye, mid) * MeetCinema.handheld(t)
				MeetCinema.focus((eye - mid).Magnitude)
			end
			return
		end
		if t > now.seconds + 2 then
			stop(false) -- the server never said it ended: never strand the camera
			return
		end
		local u = math.clamp(t / now.seconds, 0, 1)
		u = u * u * (3 - 2 * u)
		local eye = now.eye0:Lerp(now.eye1, u)
		-- BOTH HEADS IN THE PICTURE, whatever size they are (the muscle bodies stand up to two studs taller than the height
		-- this shot was made for: the coach talked with his head cut off, Studio 2026-12-23).
		local top = headTop(Players.LocalPlayer.Character)
		if now.coachAt then
			-- (till he is there, and as he goes: about as tall as he will be, so the shot doesn't rise after him)
			local coach = MeetCoachLook.shownNear(now.coachAt, 4)
			top = math.max(top, if coach then headTop(coach) else now.coachAt.Y + COACH_TOP)
		end
		local flat = Vector3.new(now.look.X - eye.X, 0, now.look.Z - eye.Z).Magnitude
		local half = math.tan(math.rad(camera.FieldOfView / 2)) * BAND_SHARE
		local up = math.clamp(top + 0.3 - half * flat - now.look.Y, 0, 4)
		local aim = now.aim or SoftFollow.new(now.look + Vector3.new(0, up, 0))
		now.aim = aim
		local look = aim:step(now.look + Vector3.new(0, up, 0), CEREMONY_FOLLOW)
		eye += Vector3.new(0, math.min(up, look.Y - now.look.Y), 0) -- (level with them, not looking up at them)
		camera.CFrame = CFrame.lookAt(eye, look) * MeetCinema.handheld(t)
		MeetCinema.focus((eye - look).Magnitude)
end

--[[
	While walking to the podium, the coach is kept beside YOU every frame (the server walks him on a parallel way, which
	drifts round the corner): his root where his walking offset from your root says (WalkSide to your right, WalkBack
	behind, both facing your way), at his own standing height; and your chosen coach's copy with him (MeetCoachLook).
]]
local PIN_BLEND = 0.45 -- seconds from his pat stance (turned toward you) into walking beside you
local pinFrom: CFrame? = nil
local pinStarted = 0

function MeetEndScene.pinCoach(coach: Model)
	if coach:GetAttribute("WalkWithUserId") ~= Players.LocalPlayer.UserId then
		return
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local coachRoot = coach:FindFirstChild("HumanoidRootPart")
	local coachHumanoid = coach:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid and coachRoot and coachRoot:IsA("BasePart") and coachHumanoid) then
		return
	end
	local side = tonumber(coach:GetAttribute("WalkSide")) or 3.6
	local back = tonumber(coach:GetAttribute("WalkBack")) or 0
	local floor = root.CFrame * CFrame.new(0, -(humanoid.HipHeight + root.Size.Y / 2), 0)
	local spot = floor * CFrame.new(side, 0, back)
	local want = spot + Vector3.new(0, coachHumanoid.HipHeight + coachRoot.Size.Y / 2, 0)
	-- (eased from where he stood for the pat, so he doesn't jump into step; not after the cut)
	if pinFrom == nil then
		pinFrom = coachRoot.CFrame
		pinStarted = os.clock()
	end
	local u = math.clamp((os.clock() - pinStarted) / PIN_BLEND, 0, 1)
	coachRoot.CFrame = if u < 1 then (pinFrom :: CFrame):Lerp(want, u * u * (3 - 2 * u)) else want
	MeetCoachLook.syncNow(coach)
end

-- Everyone in the hall: the podium ceremony's camera (bars, SKIP ends it here only), until "CeremonyEnd".
local function beginCeremony(data: any)
	if typeof(data.gold) ~= "CFrame" then
		return
	end
	stop(false)
	takeCamera()
	tokens += 1
	local current: Scene = { started = os.clock(), eye0 = Vector3.zero, eye1 = Vector3.zero, look = Vector3.zero,
		seconds = tonumber(data.seconds) or 40, token = tokens, walk = nil,
		ceremony = { gold = data.gold, line = if typeof(data.line) == "CFrame" then data.line else nil, lifter = nil,
			referee = nil, focus = nil } }
	current.skip = function()
		stop(false)
	end
	scene = current
	MeetCinema.open()
	MeetCinema.skipButton(current.skip)
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, function()
		MeetEndScene.render(camera)
	end)
end

-- True while one of these scenes is on this screen (RankMoment waits: no title cards over the ceremony).
function MeetEndScene.isPlaying(): boolean
	return scene ~= nil or os.clock() < holdUntil
end

function MeetEndScene.start()
	if started then
		return
	end
	started = true
	local set = LocalMeetRemotes.waitForClient(ReplicatedStorage)
	remotes = set
	set.scene.OnClientEvent:Connect(function(data: any)
		if typeof(data) ~= "table" then
			return
		end
		if data.kind == "MeetEndCoach" then
			begin(data)
		elseif data.kind == "MeetEndCoachLine" and scene and typeof(data.line) == "string" then
			(scene :: Scene).line = data.line
			MeetCinema.subtitle(data.line)
			-- (user 2026-11-28: "the coaches have 0 voicelines for the podium cutscene") said in your coach's voice here,
			-- not only through his bubble (CoachVoice skips it if the bubble already said it).
			if typeof(data.coachId) == "string" then
				CoachVoice.sayText(data.coachId, data.line)
			end
		elseif data.kind == "MeetEndWalk" and scene and typeof(data.coach) == "Instance" and data.coach:IsA("Model") then
			-- (his line goes on while they walk: the subtitle stays)
			local current = scene :: Scene
			pinFrom = nil
			current.walk = { coach = data.coach, eye = Workspace.CurrentCamera.CFrame.Position, started = os.clock(),
				seconds = tonumber(data.seconds) or SETTINGS.MaxSeconds }
			-- (after MeetWalkView draws the walks this frame, before the camera)
			RunService:BindToRenderStep(PIN_NAME, Enum.RenderPriority.Camera.Value, function()
				MeetEndScene.pinCoach(data.coach)
			end)
		elseif data.kind == "MeetEndCut" and scene and scene.walk then
			-- A cut to the floor in front of the platforms: the camera jumps with them, the coach is already beside you.
			local walk = (scene :: Scene).walk :: Walk
			walk.eye, walk.off, walk.aim = nil, nil, nil
			pinFrom = CFrame.new()
			pinStarted = -math.huge
		elseif data.kind == "MeetEndCoachEnd" then
			stop(false)
		elseif data.kind == "Ceremony" then
			beginCeremony(data)
		elseif data.kind == "CeremonyFocus" and scene and scene.ceremony then
			local c = (scene :: Scene).ceremony :: Ceremony
			c.lifter = if typeof(data.lifter) == "Instance" then data.lifter else nil
			c.referee = if typeof(data.referee) == "Instance" then data.referee else nil
		elseif data.kind == "CeremonyEnd" and scene and scene.ceremony then
			stop(false)
		end
	end)
	-- EVERY PLAYER'S OWN COACH (user 2026-11-28: "only visible to the lifters screen"): a scene coach built for another
	-- player (server MeetEndScene, tag PrivateFigure) is hidden on this screen, whatever is added to him later.
	local function hideIfNotMine(item: Instance)
		if not item:IsA("Model") or item:GetAttribute("OnlyForUserId") == Players.LocalPlayer.UserId then
			return
		end
		local function apply(d: Instance)
			if d:IsA("BasePart") or d:IsA("Decal") then
				d.LocalTransparencyModifier = 1
			end
		end
		for _, d in ipairs(item:GetDescendants()) do
			apply(d)
		end
		item.DescendantAdded:Connect(apply)
	end
	for _, item in ipairs(CollectionService:GetTagged("PrivateFigure")) do
		hideIfNotMine(item)
	end
	CollectionService:GetInstanceAddedSignal("PrivateFigure"):Connect(hideIfNotMine)
	-- Leaving the meet mid-scene (or dying) never leaves the camera stuck.
	Players.LocalPlayer.CharacterAdded:Connect(function()
		stop(false)
	end)
end

return MeetEndScene
