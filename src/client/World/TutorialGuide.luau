--!strict
--[[
	TutorialGuide
	Client / World

	What shows a new player where to go on their first day (UI/Tutorial, TutorialConfig), on their own screen only:

	  - golden arrows along the floor from their feet to the place;
	  - a gold arrow bouncing over a button (never over a place: that is the path's job);
	  - the Gym Owner, everyone's first coach, standing beside that rack; he runs there ahead of them, and to another rack when
	    theirs changes (user 2026-12-28: "i just saw the coach just magically teleport"). He says his own recorded lines (Meet/CoachVoice).

	PERFORMANCE: at most 70 small beams lit, one picture, one extra figure; a way is worked out only when the place changes or
	they stray from it. All gone when the tutorial is.
]]

local PathfindingService = game:GetService("PathfindingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))
local CoachingConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachingConfig"))
local CoachVoiceConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachVoiceConfig"))
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))

local CoachVoice = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("CoachVoice"))
local SceneFigure = require(script.Parent:WaitForChild("SceneFigure"))
local Gamepad = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Gamepad"))
local UIFancy = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIFancy"))

local TutorialGuide = {}

local make = UIFancy.make
local HALL_END_Z = 60
local FLOOR_GAP = 0.2 -- (the paving in front of the gym stands a little over what is walked on)
local CLOTHES_DRAW_SECONDS = 1.5
local COACH_RUN = { id = "rbxassetid://507767714", speed = 19, pace = 1.05, turn = 9 } -- (they run 22: he stays about level with them)
local COACH_RADII = { 2.5, 2, 1.5, 1 }
local COACH_TRIES_SECONDS = 8
local FIGURE_WAIT = 60

-- ------------------------------------------------------------------------------------------------------- the path on the floor
--[[
	Golden arrows on the floor, one behind the other, from their feet to where they have to go (user 2026-12-27: "change the
	arrow thing to a path thing", then "that paths ugly make it arrows not just a big square": no strip under them, no light at
	the end). They go round walls and through doors (PathfindingService, on this player's machine) and slide slowly forward.

	The way is worked out once per place, and again only when they stray from it. Its points lie one TILE apart, counted from
	the END. An arrow is one beam with the picture the buttons' arrow has; its place is a distance along the way, so it bends
	with it. They fade in at the feet and out at the end; at most AHEAD studs of them are lit (16 beams).
]]
local TILE = 3.4
local AHEAD = 110
local PAST_GOAL = 4 -- studs the way goes on past where it leads (see work)
local ARROW = 5.6 -- studs, the picture's side (the arrow fills three quarters of it)
local SPACING = 7
local SLIDE = 4 -- studs a second
local FADE = 2
local STRAY = 9
local RETRY_SECONDS = 1.2
local AGENT = { AgentRadius = 2.5, AgentHeight = 6, AgentCanJump = false, AgentCanClimb = false, WaypointSpacing = 4 }
local PATH_RADII = { 2.5, 1.5, 1 } -- (tried in turn, see work)
local MOST_STUDS = 2500 -- (Roblox finds no way longer than 3,000)
local STRAIGHT_STUDS = 160 -- (no way found: a straight line, if it is no farther than this)

type FloorArrow = { back: Attachment, tip: Attachment, beam: Beam, shown: number }
local arrows: { FloorArrow } = {}
local path: { goal: Vector3, points: { Vector3 } }? = nil
local working = false
local triedAt, triedGoal = -math.huge, Vector3.zero

local function flat(position: Vector3, way: Vector3): CFrame
	-- (a beam runs along its attachments' X, and its width lies across their Y: Y level makes it lie on the floor)
	return CFrame.fromMatrix(position, way, way:Cross(Vector3.yAxis).Unit)
end

local function arrowAt(index: number): FloorArrow
	local one = arrows[index]
	if one == nil then
		local back = make("Attachment", { Name = "TutorialPath", Parent = Workspace.Terrain })
		local tip = make("Attachment", { Name = "TutorialPath", Parent = Workspace.Terrain })
		one = { back = back, tip = tip, shown = 0,
			beam = make("Beam", { Name = "TutorialArrow", Attachment0 = back, Attachment1 = tip, FaceCamera = false, Segments = 1,
				CurveSize0 = 0, CurveSize1 = 0, Width0 = ARROW, Width1 = ARROW, Texture = TutorialConfig.Images.Arrow,
				TextureMode = Enum.TextureMode.Stretch, TextureLength = 1, TextureSpeed = 0, LightInfluence = 0, LightEmission = 0, Brightness = 1.5,
				ZOffset = 0.5, Enabled = false, Parent = Workspace.Terrain }) }
		arrows[index] = one
	end
	return one
end

-- 0 = off, 1 = fully lit.
local function lit(one: FloorArrow, share: number)
	if one.shown == share then
		return
	end
	one.shown = share
	one.beam.Enabled = share > 0
	one.beam.Transparency = NumberSequence.new(1 - share)
end

function TutorialGuide.hidePath()
	for _, one in ipairs(arrows) do
		lit(one, 0)
	end
end

-- `corners` with its bends rounded, cut into points one TILE apart from its end, each put on the floor under it.
local function pointsOf(corners: { Vector3 }): { Vector3 }
	for _ = 1, 2 do
		local round = { corners[1] }
		for i = 1, #corners - 1 do
			local a, b = corners[i], corners[i + 1]
			table.insert(round, a:Lerp(b, 0.25))
			table.insert(round, a:Lerp(b, 0.75))
		end
		table.insert(round, corners[#corners])
		corners = round
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local people: { Instance } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(people, player.Character)
		end
	end
	params.FilterDescendantsInstances = people
	params.RespectCanCollide = true
	local points: { Vector3 } = {}
	local function add(at: Vector3)
		local floor = Workspace:Raycast(at + Vector3.new(0, 2.5, 0), Vector3.new(0, -7, 0), params)
		table.insert(points, 1, (if floor then floor.Position else at) + Vector3.new(0, FLOOR_GAP, 0))
	end
	add(corners[#corners])
	local left = TILE
	for i = #corners, 2, -1 do
		local a, b = corners[i], corners[i - 1]
		local long = (b - a).Magnitude
		local at = left
		while at <= long do
			add(a:Lerp(b, at / long))
			at += TILE
		end
		left = at - long
	end
	return points
end

-- The place so many studs along the way.
local function along(points: { Vector3 }, studs: number): Vector3
	local index = math.clamp(math.floor(studs / TILE) + 1, 1, #points - 1)
	return points[index]:Lerp(points[index + 1], math.clamp(studs / TILE - (index - 1), 0, 1))
end

local function work(feet: Vector3, goal: Vector3)
	working, triedAt, triedGoal = true, os.clock(), goal
	task.spawn(function()
		local corners: { Vector3 }? = nil
		local ok, problem = pcall(function()
			-- (wide first, so the arrows keep off the walls; then as slim as a lifter: to Wren at the spa there was no wide way
			-- from anywhere, and the arrows went straight through the wall instead; play test 2026-12-29)
			for _, radius in ipairs(PATH_RADII) do
				if (goal - feet).Magnitude > MOST_STUDS then
					break -- (still in another building: they are on their way home)
				end
				local agent = table.clone(AGENT)
				agent.AgentRadius = radius
				local found = PathfindingService:CreatePath(agent)
				found:ComputeAsync(feet + Vector3.new(0, 1, 0), goal)
				if found.Status == Enum.PathStatus.Success then
					local way = {}
					for _, waypoint in ipairs(found:GetWaypoints()) do
						table.insert(way, waypoint.Position)
					end
					corners = if #way >= 2 then way else nil
				end
				if corners then
					break
				end
			end
		end)
		if not ok then
			warn("[TutorialGuide] no path: " .. tostring(problem))
		end
		if corners == nil and (goal - feet).Magnitude < STRAIGHT_STUDS then
			corners = { feet, goal }
		end
		TutorialGuide.hidePath()
		-- (a little past the goal, straight on: an arrow needs room before and behind it, so the last ones went out 5 studs short,
		-- before the E button of what they lead to was there; play test 2026-12-29, the rack and the front desk)
		if corners then
			local last, before = corners[#corners], corners[#corners - 1]
			local on = Vector3.new(last.X - before.X, 0, last.Z - before.Z)
			if on.Magnitude > 0.05 then
				table.insert(corners, last + on.Unit * PAST_GOAL)
			end
		end
		local points = if corners then pointsOf(corners) else {}
		path = if #points >= 2 then { goal = goal, points = points } else nil
		working = false
	end)
end

-- The way over the floor from `feet` to `goal` (call it every frame while it should show).
function TutorialGuide.showPath(feet: Vector3, goal: Vector3)
	local way = path
	if way and (way.goal - goal).Magnitude > 3 then
		way, path = nil, nil
		TutorialGuide.hidePath()
	end
	local nearest, away = 1, math.huge
	if way then
		for index, at in ipairs(way.points) do
			local far = (at - feet).Magnitude
			if far < away then
				nearest, away = index, far
			end
		end
	end
	if (way == nil or away > STRAY) and not working and (os.clock() - triedAt > RETRY_SECONDS or (triedGoal - goal).Magnitude > 3) then
		work(feet, goal)
	end
	if way == nil then
		return
	end
	local points = way.points
	-- (how far along they are, smoothly between two points)
	local before, after = points[math.max(nearest - 1, 1)], points[math.min(nearest + 1, #points)]
	local forward = if (after - before).Magnitude > 0.05 then (after - before).Unit else Vector3.zero
	local start = (nearest - 1) * TILE + math.clamp((feet - points[nearest]):Dot(forward), -TILE / 2, TILE / 2)
	local finish = (#points - 1) * TILE
	local far = math.min(finish, start + AHEAD)
	local half = ARROW / 2
	-- (places counted from the way's beginning, so walking never drags the arrows along)
	local slide = os.clock() * SLIDE % SPACING
	local studs = slide + SPACING * math.max(0, math.ceil((start + half - slide) / SPACING))
	local used = 0
	while studs + half <= far do
		used += 1
		local one = arrowAt(used)
		local back, tip = along(points, studs - half), along(points, studs + half)
		local line = tip - back
		if Vector3.new(line.X, 0, line.Z).Magnitude > 0.05 then
			-- (on steps: over their edges)
			local rise = Vector3.yAxis * math.min(math.abs(line.Unit.Y) * 2, 0.7)
			one.back.CFrame, one.tip.CFrame = flat(back + rise, line.Unit), flat(tip + rise, line.Unit)
		end
		lit(one, math.clamp(math.min(studs - half - start, far - half - studs) / FADE, 0.02, 1))
		studs += SPACING
	end
	for index = used + 1, #arrows do
		lit(arrows[index], 0)
	end
end

-- ------------------------------------------------------------------------------------------------------------ the arrow at a button

export type Arrow = {
	over: (button: GuiObject) -> (),
	under: (button: GuiObject) -> (),
	hide: () -> (),
}

-- `gui` must cover the whole glass (ScreenInsets None): its points are the camera's.
function TutorialGuide.arrow(gui: ScreenGui): Arrow
	local picture = make("ImageLabel", { Name = "Arrow", BackgroundTransparency = 1, Image = TutorialConfig.Images.Arrow,
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(84, 84), Visible = false, ZIndex = 20, Parent = gui })
	local arrow = {} :: Arrow
	local function size(): number
		return if gui.AbsoluteSize.Y < 500 then 60 else 84
	end
	local function bounce(): number
		return math.abs(math.sin(os.clock() * 4.2)) * 16
	end
	function arrow.hide()
		picture.Visible = false
		Gamepad.aim(nil)
	end
	-- At a button, `side` -1 above it and pointing down, 1 below it and pointing up. (AbsolutePosition counts from under the
	-- top bar and inside a phone's notch; this screen's own corner says how far that is from the glass's corner.)
	local function at(button: GuiObject, side: number)
		Gamepad.aim(button)
		local corner = button.AbsolutePosition - gui.AbsolutePosition
		local s = size()
		picture.Visible = button.AbsoluteSize.X > 1
		picture.Size = UDim2.fromOffset(s, s)
		picture.Rotation = if side > 0 then 180 else 0
		picture.Position = UDim2.fromOffset(corner.X + button.AbsoluteSize.X / 2,
			corner.Y + button.AbsoluteSize.Y * (if side > 0 then 1 else 0) + side * (s / 2 + 4 + bounce()))
	end
	function arrow.over(button: GuiObject)
		at(button, -1)
	end
	function arrow.under(button: GuiObject)
		at(button, 1)
	end
	return arrow
end

-- ---------------------------------------------------------------------------------------------------------------- the coach

local coach: Model? = nil
local coachSpot: CFrame? = nil
local bubble: TextLabel? = nil
local talk: AnimationTrack? = nil
local cheer: AnimationTrack? = nil
local calling = 0
local drawnBefore = false
local drawn = false -- (he stands there and is seen)
local run: AnimationTrack? = nil
local moving = 0

-- HE IS NEVER IN THE WAY (2026-12-28): he is a big man right beside the player, and with the camera behind him he filled a
-- phone's screen; in the crate's film his arms were all there was to see. Near the camera, or between it and the player, he
-- fades; in a film of another screen he is not there at all.
local filming = false
local gone = false -- (between two places with no way over the floor)
local faded = 0
local fading: RBXScriptConnection? = nil
-- (0.96: his body, clothes and hair lie over each other, and at 0.85 they added up to a big reddish blob)
local FADE_NEAR_STUDS, FADE_BETWEEN_STUDS, FADED = 7, 3, 0.96

function TutorialGuide.film(on: boolean)
	filming = on
end

local function wantsFade(model: Model): number
	if filming or gone then
		return 1
	end
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root, body = model:FindFirstChild("HumanoidRootPart"), character and character:FindFirstChild("HumanoidRootPart")
	if camera == nil or root == nil or not root:IsA("BasePart") or body == nil or not body:IsA("BasePart") then
		return 0
	end
	local eye = camera.CFrame.Position
	if (root.Position - eye).Magnitude < FADE_NEAR_STUDS then
		return FADED
	end
	-- (how far he stands from the line of sight to the player, on this side of the player)
	local way = body.Position - eye
	local along = (root.Position - eye):Dot(way.Unit)
	local aside = ((root.Position - eye) - way.Unit * along).Magnitude
	return if along > 0 and along < way.Magnitude - 1 and aside < FADE_BETWEEN_STUDS then FADED else 0
end

-- (every piece he has now, also what came after he did)
local function drawAt(model: Model, unseen: number)
	for _, piece in ipairs(model:GetDescendants()) do
		if piece:IsA("BasePart") or piece:IsA("Decal") then
			(piece :: any).LocalTransparencyModifier = unseen
		end
	end
end

local function watchFade(model: Model)
	if fading then
		fading:Disconnect()
	end
	faded = 0
	fading = RunService.RenderStepped:Connect(function(dt: number)
		local want = wantsFade(model)
		if want == 1 and filming then
			-- (said again every frame: once in the crate's film he stood there all the same, right before the camera, 2026-12-28)
			faded = 1
			drawAt(model, 1)
			return
		end
		local now = faded + math.clamp(want - faded, -dt * 5, dt * 5)
		if now ~= faded then
			faded = now
			drawAt(model, now)
		end
	end)
end

function TutorialGuide.hideCoach()
	calling += 1
	moving += 1
	drawn, run = false, nil
	coachSpot = nil
	if fading then
		fading:Disconnect()
		fading = nil
	end
	if coach then
		coach:Destroy()
		coach, bubble, talk, cheer = nil, nil, nil, nil
	end
end

local function place(model: Model, spot: CFrame)
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if root and root:IsA("BasePart") and humanoid then
		model:PivotTo(spot + Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0))
	end
end

-- He runs to `spot` over the floor, round the walls. With no way there he fades out and comes back there: never a jump in sight.
local function runTo(model: Model, spot: CFrame)
	moving += 1
	local mine = moving
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if root == nil or not root:IsA("BasePart") or humanoid == nil then
		return
	end
	local lift = Vector3.new(0, humanoid.HipHeight + root.Size.Y / 2, 0)
	local feet = root.Position - lift
	local function on(): boolean
		return mine == moving and model.Parent ~= nil
	end
	task.spawn(function()
		local corners: { Vector3 }? = nil
		-- (his spot beside the rack is a tight one: as wide as the arrows' own way there was none to it, and he was gone from the
		-- doors and stood at the rack, Studio 2026-12-28)
		-- (and in the first moments after they come to the gym the floor's map is not made yet: he stands there and tries again)
		local tries, tryUntil = 0, os.clock() + COACH_TRIES_SECONDS
		while corners == nil and on() and os.clock() < tryUntil do
			if tries > 0 and tries % #COACH_RADII == 0 then
				task.wait(0.4)
			end
			tries += 1
			local radius = COACH_RADII[(tries - 1) % #COACH_RADII + 1]
			pcall(function()
				local agent = table.clone(AGENT)
				agent.AgentRadius = radius
				agent.AgentHeight = 5
				local found = PathfindingService:CreatePath(agent)
				found:ComputeAsync(feet + Vector3.new(0, 1, 0), spot.Position + Vector3.new(0, 1, 0))
				if found.Status == Enum.PathStatus.Success then
					local way = {}
					for _, waypoint in ipairs(found:GetWaypoints()) do
						table.insert(way, waypoint.Position)
					end
					corners = if #way >= 2 then way else nil
				end
			end)
		end
		if not on() then
			return
		end
		if corners == nil and (spot.Position - feet).Magnitude < 14 then
			corners = { feet, spot.Position }
		end
		if corners == nil then
			warn("[TutorialGuide] no way over the floor for the Gym Owner")
			gone = true
			task.wait(0.35)
			if on() then
				place(model, spot)
			end
			gone = false
			return
		end
		local points = pointsOf(corners)
		if #points < 2 then
			place(model, spot)
			return
		end
		local whole = (#points - 1) * TILE
		if run then
			run:Play(0.2, 1, COACH_RUN.pace)
		end
		local studs, last = 0, feet
		while on() and studs < whole do
			local dt = RunService.RenderStepped:Wait()
			studs = math.min(whole, studs + COACH_RUN.speed * dt)
			-- (the way begins on a whole tile, a little off his feet: he eases onto it, and off it onto his spot)
			local at = along(points, studs) - Vector3.new(0, FLOOR_GAP, 0)
			at = feet:Lerp(at, math.clamp(studs / (TILE * 2), 0, 1))
			at = at:Lerp(spot.Position, math.clamp(1 - (whole - studs) / (TILE * 2), 0, 1))
			local way = (at - last) * Vector3.new(1, 0, 1)
			local turn = root.CFrame.Rotation
			if way.Magnitude > 0.01 then
				turn = turn:Lerp(CFrame.lookAt(Vector3.zero, way).Rotation, 1 - math.exp(-COACH_RUN.turn * dt))
			end
			last = at
			model:PivotTo(CFrame.new(at + lift) * turn)
		end
		if run then
			run:Stop(0.25)
		end
		local from, turned = root.CFrame.Rotation, 0
		while on() and turned < 1 do
			turned = math.min(1, turned + RunService.RenderStepped:Wait() / 0.35)
			model:PivotTo(CFrame.new(spot.Position + lift) * from:Lerp(spot.Rotation, turned * turned * (3 - 2 * turned)))
		end
	end)
end

-- The Gym Owner beside the rack at `rack` (he runs there, and on if the free rack changes).
function TutorialGuide.showCoach(rack: CFrame)
	local spot, look = rack * TutorialConfig.CoachSpot, rack * TutorialConfig.CoachLooksAt
	TutorialGuide.showCoachAt(CFrame.lookAt(spot, Vector3.new(look.X, spot.Y, look.Z)), true)
end

-- Whether he stands there, dressed and to be seen.
function TutorialGuide.coachDrawn(): boolean
	return drawn
end

-- His figure, while he is out.
function TutorialGuide.coach(): Model?
	return coach
end

-- His hands going as he talks, for so long.
function TutorialGuide.talk(seconds: number)
	local track = talk
	if track then
		track:Play(0.25)
		task.delay(seconds, function()
			track:Stop(0.4)
		end)
	end
end

-- His arms up, cheering.
function TutorialGuide.cheer()
	if cheer then
		cheer:Play(0.2)
	end
end

-- Whether the Gym Owner's figure can be copied: his clothes have come and are shown (before the server has dressed him he
-- simply has none, and nothing says so).
function TutorialGuide.isDressed(source: Instance): boolean
	return source:FindFirstChild(ClothesConfig.FolderName) ~= nil and SceneFigure.isDressed(source :: Model)
end

-- The Gym Owner standing at `spot` (on the floor, facing its way), on this screen. He comes once he is dressed. `runs`: he runs
-- there from where he stands; without it he is simply put there (a scene that begins, a place they cannot see).
function TutorialGuide.showCoachAt(spot: CFrame, runs: boolean?)
	if coachSpot and (coachSpot.Position - spot.Position).Magnitude < 0.1 then
		return
	end
	coachSpot = spot
	if coach then
		if runs and drawn then
			runTo(coach, spot)
		else
			moving += 1
			if run then
				run:Stop(0)
			end
			place(coach, spot)
		end
		return
	end
	calling += 1
	local mine = calling
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(CoachingConfig.FiguresFolder, FIGURE_WAIT)
		local source = folder and folder:WaitForChild(CoachingConfig.OwnerId, FIGURE_WAIT)
		local until_ = os.clock() + FIGURE_WAIT
		while source and not TutorialGuide.isDressed(source) and os.clock() < until_ and mine == calling do
			task.wait(0.25)
		end
		if source == nil or mine ~= calling or coachSpot == nil or not TutorialGuide.isDressed(source) then
			return
		end
		local model = (source :: Model):Clone()
		model.Name = "TutorialCoach"
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BillboardGui") or d:IsA("ProximityPrompt") or d:IsA("BaseScript") then
				d:Destroy()
			elseif d:IsA("BasePart") then
				d.CanCollide, d.CanQuery, d.CanTouch = false, false, false
			end
		end
		local root = model:FindFirstChild("HumanoidRootPart")
		local humanoid = model:FindFirstChildOfClass("Humanoid")
		if root == nil or not root:IsA("BasePart") or humanoid == nil then
			model:Destroy()
			return
		end
		root.Anchored = true
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		place(model, coachSpot :: CFrame)
		-- (as good as unseen for a moment: his clothes are drawn a little later than his body the first time, and he stood
		-- there without them; a part not drawn at all would never load its clothes)
		local shownAt = os.clock() + (if drawnBefore then 0 else CLOTHES_DRAW_SECONDS)
		drawnBefore = true
		local pieces: { BasePart } = {}
		for _, d in ipairs(model:GetDescendants()) do
			if d:IsA("BasePart") or d:IsA("Decal") then
				table.insert(pieces, d :: any)
				;(d :: any).LocalTransparencyModifier = 0.985
			end
		end
		-- (in the world before the part below starts: the second time he comes it does not wait, found him in no world yet, and he
		-- never counted as seen, so he was put at the rack instead of running there, Studio 2026-12-28)
		model.Parent = Workspace
		coach = model
		task.spawn(function()
			while os.clock() < shownAt do
				task.wait()
			end
			-- (he fades in: he never pops up)
			local from = os.clock()
			while model.Parent and os.clock() - from < 0.35 do
				for _, piece in ipairs(pieces) do
					piece.LocalTransparencyModifier = 0.985 * (1 - (os.clock() - from) / 0.35)
				end
				RunService.RenderStepped:Wait()
			end
			for _, piece in ipairs(pieces) do
				piece.LocalTransparencyModifier = 0
			end
			if model.Parent and coach == model then
				drawn = true
				watchFade(model)
			end
		end)
		local animator = humanoid:FindFirstChildOfClass("Animator") or make("Animator", { Parent = humanoid })
		local function track(id: string): AnimationTrack?
			local animation = make("Animation", { AnimationId = id })
			local ok, made = pcall((animator :: Animator).LoadAnimation, animator :: Animator, animation)
			return if ok then made else nil
		end
		local idle = track(LocalMeetConfig.ComputerLifters.IdleAnimationId)
		if idle then
			idle.Priority, idle.Looped = Enum.AnimationPriority.Idle, true
			idle:Play(0)
		end
		run = track(COACH_RUN.id)
		if run then
			run.Priority, run.Looped = Enum.AnimationPriority.Movement, true
		end
		talk = track(LocalMeetConfig.Chalk.CoachTalkAnimationId)
		if talk then
			talk.Priority = Enum.AnimationPriority.Action
		end
		cheer = track(LocalMeetConfig.ComputerLifters.CheerAnimationId)
		if cheer then
			cheer.Priority, cheer.Looped = Enum.AnimationPriority.Action, false
		end
		local board = make("BillboardGui", { Name = "TutorialBubble", Size = UDim2.fromOffset(230, 54), StudsOffset = Vector3.new(0, 2.6, 0),
			AlwaysOnTop = true, MaxDistance = 90, Adornee = model:FindFirstChild("Head"), Parent = model })
		local label = make("TextLabel", { Name = "Words", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 1),
			AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = UIFancy.White, TextColor3 = UIFancy.Ink, FontFace = UIFancy.BodyFont,
			TextSize = 22, Text = "", Visible = false, Parent = board })
		make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 7),
			PaddingBottom = UDim.new(0, 7), Parent = label })
		UIFancy.corner(label, UDim.new(0, 14))
		UIFancy.outline(label, 2.5)
		bubble = label
	end)
end

local saying = 0
-- One of the Gym Owner's lines out loud (CoachVoiceConfig.Lines.Owner), in his bubble too (not with `noBubble`: a scene that
-- writes it at the bottom). Returns its words and seconds.
function TutorialGuide.say(key: string, noBubble: boolean?): (string, number)
	local line = CoachVoiceConfig.Lines.Owner[key]
	local written = TutorialConfig.Unrecorded[key]
	if line == nil and written == nil then
		return "", 0
	end
	local said, seconds = if line then line.text else written, if line then line.seconds else math.max(3.5, #(written :: string) / 20)
	if line then
		CoachVoice.say(CoachingConfig.OwnerId, key)
	end
	saying += 1
	local mine = saying
	local label = bubble
	if label then
		label.Text, label.Visible = said, noBubble ~= true
		if talk then
			talk:Play(0.25)
		end
		task.delay(seconds + 1, function()
			if mine == saying then
				label.Visible = false
				if talk then
					talk:Stop(0.4)
				end
			end
		end)
	end
	return said, seconds
end

function TutorialGuide.preload()
	CoachVoice.preload(CoachingConfig.OwnerId)
end

-- Everything of it gone.
function TutorialGuide.clear()
	TutorialGuide.hideCoach()
	for _, one in ipairs(arrows) do
		one.beam:Destroy()
		one.back:Destroy()
		one.tip:Destroy()
	end
	table.clear(arrows)
	path = nil
end

-- The player turned towards a place, the camera behind them.
function TutorialGuide.face(place: Vector3)
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if character == nil or root == nil or not root:IsA("BasePart") or camera == nil then
		return
	end
	local at = root.Position
	local way = Vector3.new(place.X, at.Y, place.Z)
	if (way - at).Magnitude < 2 then
		return
	end
	character:PivotTo(CFrame.lookAt(at, way))
	local ahead = (way - at).Unit
	camera.CFrame = CFrame.lookAt(at - ahead * 12 + Vector3.new(0, 5, 0), at + Vector3.new(0, 1.5, 0))
end

-- Towards the gym's hall (they arrive facing the way out).
function TutorialGuide.faceHall()
	TutorialGuide.face(Vector3.new(TutorialConfig.Door.X, 0, HALL_END_Z))
end

return TutorialGuide
