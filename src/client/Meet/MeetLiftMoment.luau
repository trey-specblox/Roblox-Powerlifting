--!strict
--[[
	MeetLiftMoment
	Client / Meet

	"Your moment" (GAME_DESIGN §37.5, user 2026-11-05): a turn on the platform at a
	meet against other players feels like an event, on the lifter's own screen only:
		Ready    the card comes up (name, lift, attempt, weight, what is at stake) and
		         the camera follows the walk out, low behind the lifter
		at the bar  the camera glides to the lift's shot and slowly pushes in
		Result   the crowd's answer is louder than usual (MeetSoundController.expectRoar)
		walk back  the camera goes back to normal
	The higher the attempt's stakes level (LocalMeetConfig.StakesBuild), the further the
	camera pushes in.
	At State and up the coach's ritual (MeetRitualShot, user 2026-11-11) carries on into the
	walk out with its own shots, hard cuts and handheld (LocalMeetConfig.Ritual): low behind
	the lifter toward the platform, then low from the side; the film look (MeetCinema) ends
	and the card comes up at the bar. Skipped, the walk out gets the plain camera.
	The crowd yelling during the lift comes from the server, for every lifter
	(LocalMeetService crowdBehind).
	The side menus (GEAR, TELEPORT, STATS...) are hidden and their keys do nothing from the walk out until the walk back
	is over (MenuKeys.setOnTurn, user 2026-11-18).

	LocalMeetController passes it the meet's state. Display only: it decides and
	saves nothing, and takes no part in the lift. The shots and timings are in
	LocalMeetConfig.LiftMoment.

	PERFORMANCE: one small card, made once. Each frame while a turn runs: one camera
	move, and one ray during the walk out (so the camera stays out of walls).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local MockMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("MockMeetRemotes"))

local MeetCinema = require(script.Parent:WaitForChild("MeetCinema"))
local MeetCoachLook = require(script.Parent:WaitForChild("MeetCoachLook"))
local HallCameraGuard = require(script.Parent:WaitForChild("HallCameraGuard"))
local MeetShotGeometry = require(script.Parent:WaitForChild("MeetShotGeometry"))
local MeetSoundController = require(script.Parent:WaitForChild("MeetSoundController"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local MenuKeys = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("MenuKeys"))
local C = UIStyle.Colours

local MeetLiftMoment = {}

local SETTINGS = LocalMeetConfig.LiftMoment
local RITUAL = LocalMeetConfig.Ritual
local RENDER_NAME = "MeetLiftMoment"
-- The attribute and value MeetLiftAnimation puts on a character while it is set up at a bar.
local LIFT_ATTRIBUTE = "MeetLift"
local RACK_VALUE = "MeetRack"
local CARD_SIZE = Vector2.new(480, 130)
local CARD_SHOWN = UDim2.fromOffset(0, 0)
-- Below the bottom of the screen: the card's place is about 170 px up from it.
local CARD_HIDDEN = UDim2.fromOffset(0, 260)
-- The camera attribute that turns off the cutscenes' smoothing (World/CinemaSmoother.NoSmoothAttribute).
local NO_SMOOTH = "CinemaSmoothOff"
-- How long the walk's tracking shot takes to bring its aim from where the camera looked onto the lifter (seconds).
local TRACK_AIM_SECONDS = 0.8
-- A part this see-through doesn't stop the camera (the hall's hidden walls).
local CLEAR_PART = 0.95

type Stage = "Walk" | "Set" | "Hold" | "Release"
type Run = {
	stage: Stage,
	lift: string,
	stageStart: number,
	-- The shot at the bar, in the world, once the lifter is there.
	eye: Vector3?,
	look: Vector3?,
	rayParams: RaycastParams,
	-- The walk out took the side shot (someone walks right behind the lifter: someoneBehind).
	walkSide: boolean?,
	-- Where the walk's side shot stands (sideSpot): which side (1 or -1) and how far ahead, kept while it stays clear.
	sideSign: number?,
	sideAhead: number?,
	sideMoved: boolean?,
	-- How far the slow push in goes on this attempt.
	pushInShare: number,
	-- The walk out gets the coach's ritual's shots (State and up, not skipped), and which one is on.
	ritualWalk: boolean,
	walkShot: string?,
	-- The card waits for the bar while the ritual's shots run.
	cardState: MockMeetRemotes.MeetState?,
	-- The walk's tracking shot: the camera's place from the lifter's root, the way to the bar, the side (1 or -1) and
	-- when it is checked again, and how much of the way out is clear (0..1, smoothed).
	trackOffset: Vector3?,
	trackWay: Vector3?,
	trackSide: number?,
	trackSideCheckAt: number?,
	trackKind: number?,
	-- Where the camera looked as the walk began (from the lifter's chest) and when, to bring the aim onto them gently.
	trackAim: Vector3?,
	trackStart: number?,
	trackClear: number?,
	-- The walk back's way (the way they faced as it began), where the camera was from them then, and where it looked.
	releaseAhead: Vector3?,
	releaseFrom: Vector3?,
	releaseTo: Vector3?,
	releaseAim: Vector3?,
	-- How far back the camera is eased off the lifter's own body (offBody), and the bar shot's place before that.
	bodyPush: number?,
	baseEye: Vector3?,
}

local run: Run? = nil

type Card = {
	panel: Frame,
	tag: TextLabel,
	name: TextLabel,
	kg: TextLabel,
	stakes: TextLabel,
	token: number,
}
local card: Card? = nil

local function kgText(kg: number): string
	return if kg == math.floor(kg) then string.format("%d", kg) else string.format("%.1f", kg)
end

local function buildCard(): Card
	local gui = Instance.new("ScreenGui")
	gui.Name = "MeetLiftCard"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	UIStyle.fitToScreen(gui)

	-- Stays in place and carries the screen fit; the panel inside it slides.
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.BackgroundTransparency = 1
	holder.Position = UDim2.new(0.5, -CARD_SIZE.X / 2, 1, -170)
	holder.Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
	holder.Parent = gui

	local panel, body = UIStyle.panel(holder, "Card", CARD_HIDDEN, UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y))
	panel.Visible = false
	local tag = UIStyle.titleTag(panel, "Tag", "", UDim2.fromOffset(-14, -24), UDim2.fromOffset(300, 38))
	local name = UIStyle.label(body, "Name", UDim2.fromOffset(20, 22), UDim2.fromOffset(280, 44), C.white, UIStyle.heading())
	local kg = UIStyle.label(body, "Kg", UDim2.fromOffset(304, 20), UDim2.fromOffset(156, 50), C.yellow, UIStyle.heading(),
		Enum.TextXAlignment.Right)
	local stakes = UIStyle.label(body, "Stakes", UDim2.fromOffset(20, 76), UDim2.fromOffset(440, 32), C.yellow,
		UIStyle.heading())

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return { panel = panel, tag = tag, name = name, kg = kg, stakes = stakes, token = 0 }
end

local function showCard(state: MockMeetRemotes.MeetState)
	local built = card or buildCard()
	card = built
	built.token += 1
	built.tag.Text = string.format("%s  ·  ATTEMPT %d", string.upper(state.lift or ""), state.attemptNumber or 1)
	built.name.Text = Players.LocalPlayer.DisplayName
	built.kg.Text = kgText(state.declaredKg or 0) .. " KG"
	local stakes = state.stakes
	built.stakes.Text = stakes or ""
	built.stakes.Visible = stakes ~= nil
	-- With no stakes line the name and weight sit in the middle of the card.
	built.name.Position = UDim2.fromOffset(20, if stakes then 22 else 40)
	built.kg.Position = UDim2.fromOffset(304, if stakes then 20 else 38)
	built.panel.Position = CARD_HIDDEN
	built.panel.Visible = true
	TweenService:Create(built.panel, TweenInfo.new(SETTINGS.CardSlideSeconds, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Position = CARD_SHOWN }):Play()
end

local function hideCard()
	local built = card
	if built == nil or not built.panel.Visible then
		return
	end
	built.token += 1
	local token = built.token
	local tween = TweenService:Create(built.panel, TweenInfo.new(SETTINGS.CardSlideSeconds, Enum.EasingStyle.Quart,
		Enum.EasingDirection.In), { Position = CARD_HIDDEN })
	tween.Completed:Once(function()
		if built.token == token then
			built.panel.Visible = false
		end
	end)
	tween:Play()
end

local function rootOf(character: Model?): BasePart?
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- The way the part faces, along the floor. Lying on a bench it faces up, so then the camera's own way instead.
local function flatLook(root: BasePart, camera: Camera): Vector3
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 0.3 then
		local own = camera.CFrame.LookVector
		flat = Vector3.new(own.X, 0, own.Z)
	end
	return if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
end

-- As far along from `from` to `to` as the camera can go without passing through something solid and visible.
local function clearOf(from: Vector3, to: Vector3, params: RaycastParams): Vector3
	local ignored = table.clone(params.FilterDescendantsInstances)
	for _ = 1, 4 do
		local hit = Workspace:Raycast(from, to - from, params)
		if hit == nil then
			return to
		end
		-- (The Nationals hall's hidden camera walls stop it too: HallCameraGuard.)
		if hit.Instance.Transparency < CLEAR_PART or HallCameraGuard.blocks(hit.Instance) then
			return hit.Position + (from - to).Unit * 0.5
		end
		table.insert(ignored, hit.Instance)
		params.FilterDescendantsInstances = ignored
	end
	return to
end

-- As clearOf, but people (anyone with a Humanoid: your coach, referees, other lifters) don't stop it: someone walking
-- between the camera and the lifter is fine in a film shot, while pulling the camera in for them made it lurch (Studio
-- 2026-12-20). Walls, racks and the like still do. Leaves `params` as it was.
local function clearOfWalls(from: Vector3, to: Vector3, params: RaycastParams): Vector3
	local own = RaycastParams.new()
	own.FilterType = Enum.RaycastFilterType.Exclude
	own.RespectCanCollide = params.RespectCanCollide
	local ignored = table.clone(params.FilterDescendantsInstances)
	for _ = 1, 6 do
		own.FilterDescendantsInstances = ignored
		local hit = Workspace:Raycast(from, to - from, own)
		if hit == nil then
			return to
		end
		local body = hit.Instance:FindFirstAncestorOfClass("Model")
		local person = if body and body:FindFirstChildOfClass("Humanoid") then body else nil
		if person == nil and (hit.Instance.Transparency < CLEAR_PART or HallCameraGuard.blocks(hit.Instance)) then
			return hit.Position + (from - to).Unit * 0.5
		end
		table.insert(ignored, person or hit.Instance)
	end
	return to
end

-- The people near the lifter (looked up at most every second: the whole world is searched), for someoneBehind and
-- sideSpot. (WALKERS_REACH: the side shot stands up to 12 from the lifter, who walks up to 6 a second; at 20 the State
-- side referee, 26 from the chalk stand, was missed for the walk's first moment, Studio 2026-12-19.)
local WALKERS_REACH = 34
local walkers: { Model } = {}
local walkersAt = -math.huge
local function walkersNear(root: BasePart): { Model }
	if os.clock() - walkersAt < 1 then
		return walkers
	end
	walkersAt = os.clock()
	table.clear(walkers)
	local mine = root.Parent
	for _, humanoid in ipairs(Workspace:GetDescendants()) do
		if humanoid:IsA("Humanoid") then
			local body = humanoid.Parent
			local head = body and body:FindFirstChild("Head")
			local bodyRoot = body and body:FindFirstChild("HumanoidRootPart")
			if body and body ~= mine and body:IsA("Model") and bodyRoot and bodyRoot:IsA("BasePart") and head
				and head:IsA("BasePart") and head.LocalTransparencyModifier < 1 and (bodyRoot.Position - root.Position).Magnitude < WALKERS_REACH then
				table.insert(walkers, body)
			end
		end
	end
	return walkers
end

--[[
	Whether someone walks right behind the lifter (within `back` + 1 studs, on their line): your coach follows a second
	behind, about 9 studs, right where the walk out's camera rode, so it went inside him on every Local walk out (user
	2026-12-19, "dont forget to fix moments like this"; a Studio sweep found it; riding nearer or over him still crossed
	him as he came and went). Then the walk out takes the side shot instead (in front and to one side, looking back).
]]
local function someoneBehind(root: BasePart, ahead: Vector3, back: number): boolean
	for _, body in ipairs(walkersNear(root)) do
		if body.Parent then
			local at, size = MeetShotGeometry.bodyBox(body)
			if at and size then
				local offset = at.Position - root.Position
				local behind = -offset:Dot(ahead)
				local side = offset + ahead * behind
				side = Vector3.new(side.X, 0, side.Z)
				if behind > 0 and behind - size.Z / 2 < back + 1 and side.Magnitude < size.X / 2 + 2 then
					return true
				end
			end
		end
	end
	return false
end

--[[
	The walk's side shot's spot (in front and to one side, low, looking back at the lifter), clear of everyone near:
	not inside anyone (with SIDE_ROOM to spare) and nobody across the line to the lifter. State sweep, Studio
	2026-12-19: 11 ahead and 5 to the side it stood inside a side referee on the platform for a quarter second. Kept
	while it stays clear; else the other side, then nearer.
]]
local SIDE_ROOM = 1
local SIDE_TRIES = { { 1, 1 }, { -1, 1 }, { 1, 0.75 }, { -1, 0.75 }, { 1, 0.55 }, { -1, 0.55 } }
local function sideSpot(current: Run, root: BasePart, ahead: Vector3): Vector3
	local side = ahead:Cross(Vector3.yAxis)
	local chest = root.Position + Vector3.new(0, RITUAL.Walk.SideLookUp, 0)
	local function at(sign: number, share: number): Vector3
		return root.Position + side * sign * RITUAL.Walk.SideOut + ahead * RITUAL.Walk.SideAhead * share
			+ Vector3.new(0, RITUAL.Walk.SideUp, 0)
	end
	local function clear(eye: Vector3): boolean
		for _, body in ipairs(walkersNear(root)) do
			if body.Parent then
				local box, size = MeetShotGeometry.bodyBox(body)
				if box and size then
					local q = box:PointToObjectSpace(eye)
					local half = size / 2 + Vector3.one * SIDE_ROOM
					if math.abs(q.X) < half.X and math.abs(q.Y) < half.Y and math.abs(q.Z) < half.Z then
						return false
					end
				end
				if MeetShotGeometry.lineHits(body, eye, chest) then
					return false
				end
			end
		end
		return true
	end
	if current.sideSign and current.sideAhead and clear(at(current.sideSign, current.sideAhead)) then
		return at(current.sideSign, current.sideAhead)
	end
	for _, try in ipairs(SIDE_TRIES) do
		if clear(at(try[1], try[2])) then
			-- (a new spot is cut to, not glided to: gliding across, the camera went through whoever made it move)
			current.sideMoved = current.sideSign ~= nil
			current.sideSign, current.sideAhead = try[1], try[2]
			return at(try[1], try[2])
		end
	end
	-- (nowhere clear: keep the last spot, or the first)
	current.sideSign = current.sideSign or 1
	current.sideAhead = current.sideAhead or 1
	return at(current.sideSign :: number, current.sideAhead :: number)
end

--[[
	Your coach watches the lift from behind the lifter (the platform's coachDoorSpot, which the server puts on the rack as
	"CoachWatchAt"). In the deadlift's shot, from the front three-quarters, he stood exactly behind them in every hall: at
	Nationals the gym owner's head on the lifter's back (user 2026-12-19: "Just change the camera angle"). For the lifts in
	LiftMoment.CoachInShot the camera swings round the lifter, as little as it takes, at the shot's own distance and
	height, until he stands clear beside them through the whole push in (`pushInShare`), inside the frame, with nobody
	and nothing solid in the way; with no such way the set shot stays.
]]
local function coachClearEye(rack: Model, character: Model, eye: Vector3, look: Vector3, pushInShare: number,
	rayParams: RaycastParams): Vector3
	local spec = SETTINGS.CoachInShot
	local watch = rack:GetAttribute("CoachWatchAt")
	if typeof(watch) ~= "Vector3" then
		return eye
	end
	local copy = MeetCoachLook.shownNear(watch, 10)
	local coachSize = MeetShotGeometry.bodySize(copy) or spec.CoachSize
	local lifterSize = MeetShotGeometry.bodySize(character) or spec.CoachSize
	local coachHead = watch + Vector3.new(0, coachSize.Y * 0.85, 0)
	local camera = Workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local halfAcross = math.deg(math.atan(math.tan(math.rad(camera.FieldOfView / 2)) * viewport.X / math.max(viewport.Y, 1)))
	-- Everyone else near the bar (walkersNear, kept from the walk out): the camera not inside them, nor them across the
	-- line to him or to the lifter.
	local others: { Model } = {}
	local lifterRoot = character:FindFirstChild("HumanoidRootPart")
	if lifterRoot and lifterRoot:IsA("BasePart") then
		for _, body in ipairs(walkersNear(lifterRoot)) do
			if body.Parent and body ~= copy then
				table.insert(others, body)
			end
		end
	end
	local function flat(v: Vector3): Vector3
		return Vector3.new(v.X, 0, v.Z)
	end
	-- He is clear of the lifter seen from `from`, and inside the frame.
	local function clearFrom(from: Vector3): boolean
		local toLifter, toCoach = flat(look - from), flat(coachHead - from)
		if toLifter.Magnitude < 1 or toCoach.Magnitude < 1 then
			return false
		end
		local apart = math.deg(math.acos(math.clamp(toLifter.Unit:Dot(toCoach.Unit), -1, 1)))
		local need = math.deg(math.atan(lifterSize.X / 2 / toLifter.Magnitude))
			+ math.deg(math.atan(coachSize.X / 2 / toCoach.Magnitude)) + spec.MarginDegrees
		return apart >= need and apart <= halfAcross - spec.EdgeDegrees
	end
	-- (walls and anything else that takes rays, between the camera and his head and chest. The Nationals plate tree
	-- takes none: it may stand in front of him from the waist down, his head and shoulders above it, which looks right
	-- (Studio 2026-12-19); checked by its box it blocked every way round, the box standing far wider than its post.)
	local seeParams = RaycastParams.new()
	seeParams.FilterType = Enum.RaycastFilterType.Exclude
	seeParams.FilterDescendantsInstances = if copy then { character, copy } else { character }
	local coachChest = watch + Vector3.new(0, coachSize.Y * 0.6, 0)
	local function seen(from: Vector3, point: Vector3): boolean
		local hit = Workspace:Raycast(from, point - from, seeParams)
		return hit == nil or hit.Instance.Transparency >= CLEAR_PART
	end
	local function spotOk(from: Vector3): boolean
		local pushed = from:Lerp(look, pushInShare)
		if not clearFrom(from) or not clearFrom(pushed) then
			return false
		end
		-- (nothing solid between the lifter and the camera, nor between it and his head and chest)
		local hit = Workspace:Raycast(look, from - look, rayParams)
		if hit and hit.Instance.Transparency < CLEAR_PART then
			return false
		end
		if not seen(from, coachHead) or not seen(from, coachChest) or not seen(pushed, coachChest) then
			return false
		end
		for _, other in ipairs(others) do
			local frame, size = MeetShotGeometry.bodyBox(other)
			if frame and size then
				local q = frame:PointToObjectSpace(from)
				local room = size / 2 + Vector3.one * spec.BodyRoom
				if math.abs(q.X) < room.X and math.abs(q.Y) < room.Y and math.abs(q.Z) < room.Z then
					return false
				end
			end
			if MeetShotGeometry.lineHits(other, from, coachHead) or MeetShotGeometry.lineHits(other, from, look) then
				return false
			end
		end
		return true
	end
	local offset = eye - look
	local turns = math.floor(spec.MaxDegrees / spec.StepDegrees)
	for step = 0, turns do
		for _, sign in ipairs(if step == 0 then { 1 } else { 1, -1 }) do
			local turned = CFrame.Angles(0, math.rad(sign * step * spec.StepDegrees), 0):VectorToWorldSpace(offset)
			if spotOk(look + turned) then
				return look + turned
			end
		end
	end
	return eye
end

-- The shot at the bar, in the world (LocalMeetConfig.LiftMoment.Shots are rack-local), or nil without a rack.
local function shotAtBar(character: Model, lift: string, current: Run): (Vector3?, Vector3?)
	local value = character:FindFirstChild(RACK_VALUE)
	local rack = if value and value:IsA("ObjectValue") then value.Value else nil
	local shot = SETTINGS.Shots[lift]
	if rack == nil or not rack:IsA("Model") or shot == nil then
		return nil, nil
	end
	local frame = rack:GetPivot()
	local eye, look = frame:PointToWorldSpace(shot.eye), frame:PointToWorldSpace(shot.look)
	if SETTINGS.CoachInShot.Lifts[lift] then
		eye = coachClearEye(rack, character, eye, look, current.pushInShare, current.rayParams)
	end
	return eye, look
end

local function enterStage(current: Run, stage: Stage)
	current.stage = stage
	current.stageStart = os.clock()
end

-- Ends the turn's camera. `restore`: the camera goes back on the player (false: something else takes it straight over).
local function finish(restore: boolean)
	local current = run
	if current == nil then
		return
	end
	run = nil
	RunService:UnbindFromRenderStep(RENDER_NAME)
	Workspace.CurrentCamera:SetAttribute(NO_SMOOTH, nil)
	hideCard()
	MenuKeys.setOnTurn(false)
	if current.ritualWalk then
		MeetCinema.close()
	end
	if restore then
		local camera = Workspace.CurrentCamera
		local humanoid = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CameraType = Enum.CameraType.Custom
	end
end

-- The coach's ritual skipped on the way out, or done at the bar: the film look ends and the card comes up.
local function endRitual(current: Run)
	current.ritualWalk = false
	MeetCinema.close()
	local cardState = current.cardState
	if cardState then
		current.cardState = nil
		showCard(cardState)
	end
end

-- The walk back's camera turns round the lifter at most this far (radians).
local RELEASE_MOST_TURN = math.rad(100)

-- Between two camera places round the lifter (offsets from them): turned round them the short way, with the distance
-- and height blended, so the camera never cuts across them (or the rack beside them) on its way.
local function orbitLerp(a: Vector3, b: Vector3, k: number): Vector3
	local aFlat, bFlat = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
	if aFlat.Magnitude < 0.3 or bFlat.Magnitude < 0.3 then
		return a:Lerp(b, k)
	end
	local yawA, yawB = math.atan2(aFlat.X, aFlat.Z), math.atan2(bFlat.X, bFlat.Z)
	local turn = (yawB - yawA + math.pi) % (2 * math.pi) - math.pi
	local yaw = yawA + turn * k
	local reach = aFlat.Magnitude + (bFlat.Magnitude - aFlat.Magnitude) * k
	return Vector3.new(math.sin(yaw) * reach, a.Y + (b.Y - a.Y) * k, math.cos(yaw) * reach)
end

-- The camera at `wanted`, looking from `chest`: pulled in (smoothly, `current.trackClear`) when something solid is between,
-- or will be at `coming` (where it is heading a moment from now: it starts coming in early, so it neither cuts in nor
-- slips inside the wall for a moment, Studio 2026-12-20).
local function clearedEye(current: Run, chest: Vector3, wanted: Vector3, dt: number, comingChest: Vector3?,
	coming: Vector3?): Vector3
	local track = SETTINGS.Track
	-- (also a little to each side of the camera: a wall's corner coming between as they walked past it was seen one frame
	-- too late, and the camera jumped in, Studio 2026-12-20)
	local function shareOf(from: Vector3, point: Vector3): number
		local line = point - from
		local across = if Vector3.new(line.X, 0, line.Z).Magnitude > 0.1
			then line:Cross(Vector3.yAxis).Unit * track.SideCheck
			else Vector3.zero
		local least = 1
		for _, aside in ipairs({ Vector3.zero, across, -across }) do
			local target = point + aside
			local cleared = clearOfWalls(from, target, current.rayParams)
			least = math.min(least, (cleared - from).Magnitude / math.max((target - from).Magnitude, 0.01))
		end
		return least
	end
	local share = shareOf(chest, wanted)
	if comingChest and coming then
		share = math.min(share, shareOf(comingChest, coming))
	end
	local kept = current.trackClear or 1
	-- in quickly when something comes between, back out slowly (a slide, never a snap: snapping in front of the back
	-- wall as they set off read as a 2-4 stud cut, Studio 2026-12-20)
	local change = (share - kept) * (1 - math.exp(-(if share < kept then track.InRate else track.OutRate) * dt))
	-- (and never faster than Track.InSpeed studs a second: a sudden wall read as a cut)
	local most = track.InSpeed * dt / math.max((wanted - chest).Magnitude, 0.5)
	kept += math.clamp(change, -most, most)
	current.trackClear = kept
	return chest + (wanted - chest) * kept
end

-- KEPT OFF THE LIFTER'S OWN BODY (Studio 2026-12-20, from the meet-effects session: on the bench's walk back the
-- camera passed right through the lifter for about 2 seconds: it held close over the bench, and they sat up and got up
-- into it). When any part of them comes within BODY_CLEAR of the camera, it eases back along its line of view (fast
-- back, slowly in again) until clear.
local BODY_CLEAR = 0.9
local bodyOverlap = OverlapParams.new()
bodyOverlap.FilterType = Enum.RaycastFilterType.Include
local function offBody(current: Run, character: Model, eye: Vector3, look: Vector3, dt: number): Vector3
	local back = eye - look
	if back.Magnitude < 0.1 then
		return eye
	end
	back = back.Unit
	bodyOverlap.FilterDescendantsInstances = { character }
	local need = 0
	while need < 10 and #Workspace:GetPartBoundsInRadius(eye + back * need, BODY_CLEAR, bodyOverlap) > 0 do
		need += 0.5
	end
	local kept = current.bodyPush or 0
	kept += (need - kept) * (1 - math.exp(-(if need > kept then 14 else 2) * dt))
	current.bodyPush = kept
	return eye + back * kept
end

local function step(dt: number)
	local current = run
	if current == nil then
		return
	end
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = rootOf(character)
	if character == nil or root == nil then
		finish(true)
		return
	end
	local atBar = character:GetAttribute(LIFT_ATTRIBUTE) ~= nil
	local elapsed = os.clock() - current.stageStart
	-- Nationals: the curtain's reveal still has the camera (NationalsCurtainScene); the walk's camera follows after.
	-- (Its shots get the cutscenes' smoothing meanwhile; this turn's own camera doesn't need it.)
	local curtain = MeetCinema.curtainShot and current.stage == "Walk"
	local smoothOff = if curtain then nil else true
	if camera:GetAttribute(NO_SMOOTH) ~= smoothOff then
		camera:SetAttribute(NO_SMOOTH, smoothOff)
	end
	if curtain then
		return
	end

	if current.ritualWalk and not MeetCinema.walkShots then
		endRitual(current)
	end
	if current.stage == "Walk" and atBar then
		current.eye, current.look = shotAtBar(character, current.lift, current)
		if current.eye then
			enterStage(current, "Set")
			elapsed = 0
			if current.ritualWalk then
				endRitual(current)
			end
		end
	elseif current.stage == "Hold" and (not atBar or elapsed > SETTINGS.HoldMaxSeconds) then
		enterStage(current, "Release")
		elapsed = 0
	end

	local eye: Vector3
	local look: Vector3
	local rate: number
	if current.stage == "Walk" then
		--[[
			ONE TRACKING SHOT FOR THE WALK OUT (user 2026-12-20, at a Local meet: "The user is supposed to be the center of
			attention when they are walking out, i thought that was obvious" and "every movement the user does the camera
			is jerking and the lifter isnt even the centered"). The walk used to change shots as the lifter went (low
			behind, then a side spot, then a new side spot each time they passed it: four big swings in under four
			seconds, the lifter off to one side). Now the camera travels WITH the lifter, behind them and to one side,
			always looking at them, so they stay in the middle of the screen the whole way:
			  * it starts from wherever the camera already is (the chalking shot, the ritual's last shot): no cut;
			  * it moves over to its place behind the lifter gently (Track.Blend), never turning sharply;
			  * the side is the one the camera already is on, unless that side is blocked;
			  * something solid between the lifter and the camera pulls it in, smoothly.
			At the bar the lift's own shot takes over with a slow glide (SetRate).
		]]
		local track = SETTINGS.Track
		local scale = if current.ritualWalk then track.RitualScale else 1
		local chest = root.Position + Vector3.new(0, track.LookUp, 0)
		-- the way to the bar (its rack, once this screen knows it; their facing till then)
		local character = Players.LocalPlayer.Character
		local rackValue = character and character:FindFirstChild(RACK_VALUE)
		local rack = if rackValue and rackValue:IsA("ObjectValue") then rackValue.Value else nil
		local way = current.trackWay
		if rack and rack:IsA("Model") then
			local toBar = rack:GetPivot().Position - root.Position
			toBar = Vector3.new(toBar.X, 0, toBar.Z)
			if toBar.Magnitude > 2 then
				way = toBar.Unit
			end
		end
		if way == nil then
			way = flatLook(root, camera)
		end
		current.trackWay = way
		local wayNow = way :: Vector3
		local side = wayNow:Cross(Vector3.yAxis).Unit
		if current.trackOffset == nil then
			-- from where the camera is now, looking where it looks (onto the lifter over TRACK_AIM_SECONDS)
			current.trackOffset = camera.CFrame.Position - chest
			local cf = camera.CFrame
			local aimAt = cf.Position + cf.LookVector * math.max(1, (chest - cf.Position):Dot(cf.LookVector))
			current.trackAim = aimAt - chest
			current.trackStart = os.clock()
			local onSide = (current.trackOffset :: Vector3):Dot(side)
			current.trackSide = if onSide < 0 then -1 else 1
			current.trackClear = 1
			if current.ritualWalk then
				-- (the film's own lens from the walk on: the ritual leaves its last one on while its frame holds)
				camera.FieldOfView = RITUAL.FieldOfView
			end
		end
		-- Its places, best first: behind and to the side it is on; more to that side (a wall right behind them as they
		-- set off from the chalk stand); the other side; higher. The first one with a clear view is used (looked at
		-- four times a second, kept while it stays clear), and the camera drifts over to it (Track.Blend). Pulled in
		-- toward them only when none is clear (squeezing in by a wall moved it 3.5 studs in a frame, Studio 2026-12-20).
		local function placeFor(sign: number, kind: number): Vector3
			local back, out, up = track.Back, track.Side, track.Up
			if kind == 2 then
				back, out, up = track.Back * 0.35, track.Side * 1.7, track.Up + 0.5
			elseif kind == 3 then
				up = track.Up + 3
			end
			return (-wayNow * back + side * sign * out) * scale + Vector3.new(0, up, 0)
		end
		-- (where they will be in a moment, walking: a place beside them that runs into the back wall as they walk along
		-- it is left before it does, Studio 2026-12-20)
		local velocity = root.AssemblyLinearVelocity
		local soon = chest + Vector3.new(velocity.X, 0, velocity.Z) * track.LookAhead
		local function blockedAt(offset: Vector3): boolean
			for _, from in ipairs({ chest, soon }) do
				local wanted = from + offset
				if (clearOf(from, wanted, current.rayParams) - wanted).Magnitude > 0.5 then
					return true
				end
			end
			return false
		end
		local sign = current.trackSide or 1
		local kind = current.trackKind or 1
		if (current.trackSideCheckAt or 0) <= os.clock() then
			current.trackSideCheckAt = os.clock() + 0.25
			local order = { { sign, 1 }, { sign, 2 }, { -sign, 1 }, { -sign, 2 }, { sign, 3 }, { -sign, 3 } }
			-- (the one in use stays while clear; else the first clear one in order)
			if blockedAt(placeFor(sign, kind)) or kind ~= 1 then
				for _, pick in ipairs(order) do
					if not blockedAt(placeFor(pick[1], pick[2])) then
						sign, kind = pick[1], pick[2]
						break
					end
				end
			end
			current.trackSide, current.trackKind = sign, kind
		end
		local place = placeFor(sign, kind)
		local from = current.trackOffset :: Vector3
		local blend = 1 - math.exp(-track.Blend * dt)
		-- never circling round them faster than Track.MostTurn (from the chalking shot in front of them to behind them it
		-- swung at 250 degrees a second, Studio 2026-12-20)
		local fromFlat, placeFlat = Vector3.new(from.X, 0, from.Z), Vector3.new(place.X, 0, place.Z)
		if fromFlat.Magnitude > 0.3 and placeFlat.Magnitude > 0.3 then
			local swingLeft = math.acos(math.clamp(fromFlat.Unit:Dot(placeFlat.Unit), -1, 1))
			if swingLeft * blend > math.rad(track.MostTurn) * dt then
				blend = math.rad(track.MostTurn) * dt / swingLeft
			end
		end
		local offset = orbitLerp(from, place, blend)
		current.trackOffset = offset
		local coming = orbitLerp(offset, place, 1 - math.exp(-track.Blend * track.LookAhead))
		eye = clearedEye(current, chest, chest + offset, dt, soon, soon + coming)
		if current.ritualWalk then
			MeetCinema.focus((eye - root.Position).Magnitude)
		end
		local aimT = math.clamp((os.clock() - (current.trackStart or 0)) / TRACK_AIM_SECONDS, 0, 1)
		local aim = chest + (current.trackAim or Vector3.zero) * (1 - aimT * aimT * (3 - 2 * aimT))
		camera.CFrame = CFrame.lookAt(eye, aim)
		return
	elseif current.stage == "Release" then
		if elapsed >= SETTINGS.ReleaseSeconds then
			finish(true)
			return
		end
		-- Round behind them, looking at them all the way (user 2026-12-20: the lifter the centre of attention, no jerks).
		-- It used to slide straight from the bar's shot to behind them, through the rack and past them (the lifter up to
		-- 70 degrees off the middle, turning nearly 600 degrees a second, Studio 2026-12-20). Now it circles round them
		-- (orbitLerp) from where the bar's shot was, eased, the way they faced as the lift ended kept (worked out each
		-- frame, it whipped round as they turned to walk off), and turns its aim from the bar's onto them in the first
		-- part of it.
		local chest = root.Position + Vector3.new(0, SETTINGS.Track.LookUp, 0)
		if current.releaseAhead == nil then
			local ahead = flatLook(root, camera)
			current.releaseAhead = ahead
			local from = camera.CFrame.Position - chest
			current.releaseFrom = from
			local cf = camera.CFrame
			current.releaseAim = cf.Position + cf.LookVector * math.max(0, (chest - cf.Position):Dot(cf.LookVector))
			current.trackClear = 1
			-- where it ends: behind them, but in front of anything solid there (the hall's back wall: sliding in front of
			-- it on the way, the camera was inside it for a moment, Studio 2026-12-20), and turned round them no more than
			-- RELEASE_MOST_TURN (a half circle in a second read as a whip; the player's own camera carries on from the way
			-- this one looks, so it needn't end right behind them)
			local behind = -ahead * SETTINGS.ReleaseBack + Vector3.new(0, SETTINGS.ReleaseUp, 0)
			local fromFlat, behindFlat = Vector3.new(from.X, 0, from.Z), Vector3.new(behind.X, 0, behind.Z)
			if fromFlat.Magnitude > 0.3 then
				local turn = math.acos(math.clamp(fromFlat.Unit:Dot(behindFlat.Unit), -1, 1))
				if turn > RELEASE_MOST_TURN then
					behind = orbitLerp(from, behind, RELEASE_MOST_TURN / turn)
				end
			end
			current.releaseTo = clearOfWalls(chest, chest + behind, current.rayParams) - chest
		end
		local t = math.clamp(elapsed / SETTINGS.ReleaseSeconds, 0, 1)
		local k = t * t * (3 - 2 * t)
		eye = clearedEye(current, chest, chest + orbitLerp(current.releaseFrom :: Vector3, current.releaseTo :: Vector3, k), dt)
		-- Never behind a Nationals backdrop (user 2026-11-18: "your camera is seen going behind the screen").
		eye = HallCameraGuard.clear(chest, eye)
		eye = offBody(current, character, eye, chest, dt)
		local turnIn = math.clamp(elapsed / (SETTINGS.ReleaseSeconds * 0.4), 0, 1)
		look = (current.releaseAim :: Vector3):Lerp(chest, turnIn * turnIn * (3 - 2 * turnIn))
		camera.CFrame = CFrame.lookAt(eye, look)
		return
	else
		look = current.look :: Vector3
		if current.stage == "Hold" then
			-- The lights: the camera stays where the push in got to.
			eye = current.baseEye or camera.CFrame.Position
		else
			-- The slow push in, while the lift runs.
			local pushed = math.min(1, elapsed / SETTINGS.PushInSeconds) * current.pushInShare
			eye = (current.eye :: Vector3):Lerp(look, pushed)
		end
		current.baseEye = eye
		eye = offBody(current, character, eye, look, dt)
		rate = SETTINGS.SetRate
	end
	camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(eye, look), 1 - math.exp(-rate * dt))
end

-- The lifter's turn starts (the Ready state, as they walk out).
local function begin(state: MockMeetRemotes.MeetState)
	-- The coach's ritual carries on into the walk out (State and up, not skipped). (Read before finish, which ends the
	-- film look of an earlier turn still running.)
	local ritualWalk = state.walkOutShot == true and MeetCinema.walkShots and MeetCinema.isOpen()
	finish(false)
	local character = Players.LocalPlayer.Character
	if character == nil or state.lift == nil then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local shares = LocalMeetConfig.StakesBuild.PushInShare
	run = { stage = "Walk", lift = state.lift, stageStart = os.clock(), rayParams = params,
		pushInShare = shares[state.stakesLevel or 1] or shares[1], ritualWalk = ritualWalk, walkShot = nil,
		cardState = if ritualWalk then state else nil }
	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	-- This turn's camera moves smoothly by itself (the walk's tracking shot, the glide to the bar's shot, the walk back
	-- round them): the cutscenes' smoothing (World/CinemaSmoother) leaves it alone. Its glides on top of the tracking
	-- shot ran into the back wall, Studio 2026-12-20.
	camera:SetAttribute(NO_SMOOTH, true)
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, step)
	-- The side menus go, and their keys do nothing, until the walk back is over (finish).
	MenuKeys.setOnTurn(true)
	if not ritualWalk then
		showCard(state)
	end
end

-- Every state of the meet the player is lifting in (LocalMeetController).
function MeetLiftMoment.onState(state: MockMeetRemotes.MeetState)
	if state.phase == "Ready" then
		if state.autoLift then
			begin(state)
		end
		return
	end
	local current = run
	if current == nil then
		return
	end
	if state.phase == "Lifting" then
		hideCard()
	elseif state.phase == "Result" then
		hideCard()
		MeetSoundController.expectRoar()
		-- Lights before the lifter ever reached the bar (a timed-out walk): nothing to hold on.
		enterStage(current, if current.stage == "Set" then "Hold" else "Release")
	elseif current.stage ~= "Release" then
		enterStage(current, "Release")
	end
end

-- Ends it at once: the player left the meet or the awards take the camera. `restore` as in finish.
function MeetLiftMoment.stop(restore: boolean)
	finish(restore)
end

return MeetLiftMoment
