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

local MeetCut = require(script.Parent:WaitForChild("MeetCut"))
local MeetCinema = require(script.Parent:WaitForChild("MeetCinema"))
local MeetCoachLook = require(script.Parent:WaitForChild("MeetCoachLook"))
local HallCameraGuard = require(script.Parent:WaitForChild("HallCameraGuard"))
local MeetShotGeometry = require(script.Parent:WaitForChild("MeetShotGeometry"))
local MeetSoundController = require(script.Parent:WaitForChild("MeetSoundController"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local MenuKeys = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("MenuKeys"))
local C = UIStyle.Colours

local MeetLiftMoment = {}

-- The last shot of the lifter choosing a weight at the chalk stand (MeetChalkShot), for homeNow.
MeetLiftMoment.standShot = nil :: { root: Vector3, eye: Vector3, look: Vector3 }?

local SETTINGS = LocalMeetConfig.LiftMoment
local RITUAL = LocalMeetConfig.Ritual
local RENDER_NAME = "MeetLiftMoment"
-- The attribute and value MeetLiftAnimation puts on a character while it is set up at a bar.
local LIFT_ATTRIBUTE = "MeetLift"
local RACK_VALUE = "MeetRack"
-- (a phone gets a smaller card, user 2026-12-21: "the panels are huge tho for mobile")
local TOUCH = UIStyle.isTouchOnly()
local CARD_SIZE = if TOUCH then Vector2.new(344, 86) else Vector2.new(480, 130)
local CARD_SHOWN = UDim2.fromOffset(0, 0)
-- Below the bottom of the screen: the card's place is about 170 px up from it.
local CARD_HIDDEN = UDim2.fromOffset(0, 260)
-- The camera attribute that turns off the cutscenes' smoothing (World/CinemaSmoother.NoSmoothAttribute).
local NO_SMOOTH = "CinemaSmoothOff"
-- (CinemaSmoother's: the next cut dims over)
local DIM_NEXT = "CinemaDimNext"
-- After the last lift the meet moves the lifter to where the coach talks to them: this long the camera stays as it is, for
-- the end scene to glide on from (it chased the lifter across the hall for a moment: a turn of 110 degrees, 2026-12-23).
local OVER_HOLD = 2.5
-- How long the walk's tracking shot takes to bring its aim from where the camera looked onto the lifter (seconds).
local TRACK_AIM_SECONDS = 0.8
-- While the lights are up, the camera keeps this far from their head (studs).
local HOLD_ROOM = 8
local SET_ROOM = 7
-- Off the bench they stand up TOWARD the camera: it eases back this far as soon as the bar is racked (a big lifter's back
-- filled the picture from top to bottom, 120 kg, Studio 2026-12-23), and never further back than HOLD_BACK_MOST.
local HOLD_BACK_BENCH, HOLD_BACK_MOST = 3.5, 5.5
-- A part this see-through doesn't stop the camera (the hall's hidden walls).
local CLEAR_PART = 0.95

type Stage = "Walk" | "Set" | "Hold" | "Release" | "Home"
local LENS_SECONDS = 1.5
-- A 2nd attempt at a Local meet opens this much further back than the bar's shot (studs).
local CUT_OPENS_BACK = 3
type Run = {
	stage: Stage,
	-- The lens opening again after the ritual's film look (from, to, when it began), LENS_SECONDS long.
	lens: { from: number, to: number, at: number }?,
	lift: string,
	stageStart: number,
	-- No walk out (the state's `atBar`): "Going" while the screen goes dark (the camera stands still), "Dark" until they are
	-- at the bar, then nil.
	cut: string?,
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
	trail: { { along: number, at: Vector3 } }?, -- where they have walked (footstepsEye)
	trailEye: Vector3?,
	trailFrom: Vector3?,
	trailGo: number?, -- when they set off
	trailAll: boolean?, -- in their footsteps all the way to the bar (they set off from the chalk room)
	setFrom: Vector3?, -- the way round to the bar's shot (setOrbit)
	setAim: Vector3?,
	setTurn: number?,
	setSeconds: number?,
	followHome: boolean?, -- the walk back is followed too
	homeAside: boolean?, -- nothing takes over as they choose (State and up): the camera steps aside (homeRest)
	throughAt: number?, -- when the walk back went through a Nationals curtain (homeThrough)
	chooseAt: Vector3?, -- where they were as the choosing opened
	homeRest: { at: number, chest: Vector3, from: Vector3, to: Vector3, seconds: number, look: Vector3? }?,
	homeAt: Vector3?,
	holdBack: number?,
	stillSince: number?,
	-- Where the camera looked as the walk began (from the lifter's chest) and when, to bring the aim onto them gently.
	trackAim: Vector3?,
	-- Where the lifter was last frame, and how fast they walk (smoothed).
	walkAt: Vector3?,
	walkSpeed: Vector3?,
	trackStart: number?,
	trackClear: number?,
	-- The walk back's way (the way they faced as it began), where the camera was from them then, and where it looked.
	releaseAhead: Vector3?,
	releaseFrom: Vector3?,
	releaseTo: Vector3?,
	releaseSeconds: number?,
	-- The meet is over (os.clock() then): the shot is held for the scene that comes next.
	overAt: number?,
	-- The rack of this turn (its value leaves the lifter as the lift ends).
	rack: Instance?,
	releaseAim: Vector3?,
	-- How far back the camera is eased off the lifter's own body (offBody), and the bar shot's place before that.
	bodyPush: number?,
	headTip: number?, -- how far the aim is tipped up for the head (headInShot)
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
	holder.Position = UDim2.new(0.5, -CARD_SIZE.X / 2, 1, if TOUCH then -100 else -170)
	holder.Size = UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y)
	holder.Parent = gui

	local panel, body = UIStyle.panel(holder, "Card", CARD_HIDDEN, UDim2.fromOffset(CARD_SIZE.X, CARD_SIZE.Y))
	panel.Visible = false
	local tag = UIStyle.titleTag(panel, "Tag", "", UDim2.fromOffset(-14, -24), if TOUCH then UDim2.fromOffset(236, 34) else UDim2.fromOffset(300, 38))
	local name = UIStyle.label(body, "Name", UDim2.fromOffset(20, 22), if TOUCH then UDim2.fromOffset(188, 30)
		else UDim2.fromOffset(280, 44), C.white, UIStyle.heading())
	local kg = UIStyle.label(body, "Kg", UDim2.fromOffset(304, 20), if TOUCH then UDim2.fromOffset(116, 34)
		else UDim2.fromOffset(156, 50), C.yellow, UIStyle.heading(), Enum.TextXAlignment.Right)
	local stakes = UIStyle.label(body, "Stakes", if TOUCH then UDim2.fromOffset(16, 48) else UDim2.fromOffset(20, 76),
		if TOUCH then UDim2.fromOffset(312, 24) else UDim2.fromOffset(440, 32), C.yellow, UIStyle.heading())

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
	if TOUCH then
		built.name.Position = UDim2.fromOffset(16, if stakes then 14 else 28)
		built.kg.Position = UDim2.fromOffset(212, if stakes then 12 else 26)
	else
		built.name.Position = UDim2.fromOffset(20, if stakes then 22 else 40)
		built.kg.Position = UDim2.fromOffset(304, if stakes then 20 else 38)
	end
	built.panel.Position = CARD_HIDDEN
	built.panel.Visible = true
	TweenService:Create(built.panel, TweenInfo.new(SETTINGS.CardSlideSeconds, Enum.EasingStyle.Quart, Enum.EasingDirection.Out),
		{ Position = CARD_SHOWN }):Play()
end

-- `quick`: the lift's own panel is coming up where it stands (they crossed for a moment on the bench, Studio 2026-12-25).
local function hideCard(quick: boolean?)
	local built = card
	if built == nil or not built.panel.Visible then
		return
	end
	built.token += 1
	local token = built.token
	local tween = TweenService:Create(built.panel, if quick then TweenInfo.new(0.1, Enum.EasingStyle.Linear)
		else TweenInfo.new(SETTINGS.CardSlideSeconds, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Position = CARD_HIDDEN })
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
	for _, humanoid in ipairs(Workspace:QueryDescendants("Humanoid")) do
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

-- Whether somebody spoils a camera at `eye` looking at the lifter's `chest`: standing right by it (a body next to the lens
-- fills the screen) or between the two. (By their size and place: your coach's copy can't be hit by rays.)
local function someoneInShot(eye: Vector3, chest: Vector3, people: { Model }): boolean
	local line = Vector3.new(chest.X - eye.X, 0, chest.Z - eye.Z)
	local long = line.Magnitude
	for _, body in ipairs(people) do
		local bodyRoot = body:FindFirstChild("HumanoidRootPart")
		if bodyRoot and bodyRoot:IsA("BasePart") then
			local size = MeetShotGeometry.bodySize(body)
			local round = if size then math.max(size.X, size.Z) / 2 else 1
			local to = Vector3.new(bodyRoot.Position.X - eye.X, 0, bodyRoot.Position.Z - eye.Z)
			if to.Magnitude < SETTINGS.Track.PersonRoom + round then
				return true
			end
			if long > 0.5 then
				local along = to:Dot(line.Unit)
				if along > 0 and along < long - 0.5 and (to - line.Unit * along).Magnitude < round + 0.4 then
					return true
				end
			end
		end
	end
	return false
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
	local from = shot.eye
	-- (your coach on the screen's left: the shot from the other side of the bar, or he stood right behind the lifter)
	if SETTINGS.CoachInShot.Lifts[lift] and rack:GetAttribute("CoachOnLeft") == true then
		from = Vector3.new(-from.X, from.Y, from.Z)
	end
	local eye, look = frame:PointToWorldSpace(from), frame:PointToWorldSpace(shot.look)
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
	if current.lens then
		Workspace.CurrentCamera.FieldOfView = current.lens.to
	end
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
	-- (the film's narrow lens opens slowly: it jumped from 42 to 70 degrees in one frame at the bar)
	local camera = Workspace.CurrentCamera
	local narrow = camera.FieldOfView
	MeetCinema.close()
	if math.abs(camera.FieldOfView - narrow) > 0.5 then
		current.lens = { from = narrow, to = camera.FieldOfView, at = os.clock() }
		camera.FieldOfView = narrow
	end
	local cardState = current.cardState
	if cardState then
		current.cardState = nil
		showCard(cardState)
	end
end

-- The ways the walk back's camera may back out, best first: degrees round the lifter from the bar's shot.
local RELEASE_TURNS = { 0, 25, -25, 50, -50, 75, -75 }

-- Between two camera places round the lifter (offsets from them): turned round them the short way, with the distance
-- and height blended, so the camera never cuts across them (or the rack beside them) on its way.
local function orbitLerp(a: Vector3, b: Vector3, k: number, near: number?): Vector3
	local aFlat, bFlat = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
	if aFlat.Magnitude < 0.3 or bFlat.Magnitude < 0.3 then
		return a:Lerp(b, k)
	end
	local yawA, yawB = math.atan2(aFlat.X, aFlat.Z), math.atan2(bFlat.X, bFlat.Z)
	local turn = (yawB - yawA + math.pi) % (2 * math.pi) - math.pi
	if near then
		-- (the way round nearest this turn, not the short one: the caller chose it, and it must not flip half way)
		turn += math.round((near - turn) / (2 * math.pi)) * 2 * math.pi
	end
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

-- IN THEIR FOOTSTEPS (Studio 2026-12-20: at the chalk stand the camera sits off to one side, and as they went through the
-- doorway its wall squeezed the camera in from 13 studs to 3 and out again). The camera follows the way they really
-- walked, Track.TrailBack studs of it behind them, so it goes through the doorway where they did and never comes in
-- on them. It starts from where it is (eased) and before they have walked that far it waits on the line to them.
local function footstepsEye(current: Run, chest: Vector3, scale: number, dt: number): Vector3
	local track = SETTINGS.Track
	local trail = current.trail
	if trail == nil then
		trail = { { along = 0, at = chest } }
		current.trail = trail
		current.trailEye = chest + (current.trackOffset :: Vector3)
		local out = current.trackOffset :: Vector3
		out = Vector3.new(out.X, 0, out.Z)
		current.trailFrom = if out.Magnitude > 0.1 then out.Unit else -(current.trackWay :: Vector3)
	end
	local steps = trail :: { { along: number, at: Vector3 } }
	local newest = steps[#steps]
	local moved = (chest - newest.at).Magnitude
	if moved > 0.05 then
		newest = { along = newest.along + moved, at = chest }
		table.insert(steps, newest)
	end
	-- (it holds still until they set off)
	if current.trailGo == nil then
		if newest.along < 0.3 then
			return current.trailEye :: Vector3
		end
		current.trailGo = os.clock()
	end
	-- (the walk back sets off from standing beside the camera: further behind and slower, or it swung round too quickly)
	local home = current.stage == "Home"
	local back = if home then track.HomeBack else track.TrailBack
	-- (they have stopped at the chalk stand: up into the doorway, or it waited outside with the door's frame down both
	-- sides of the picture, a phone picture from the meet-panels session, 2026-12-21)
	if home and newest.along > 3 and os.clock() - (current.stillSince or os.clock()) > 0.2 then
		back = track.HomeStop
	end
	local want = newest.along - back * scale
	local target
	if want <= 0 then
		target = steps[1].at + (current.trailFrom :: Vector3) * -want
	else
		while #steps > 2 and steps[2].along < want do
			table.remove(steps, 1)
		end
		local a, b = steps[1], steps[2]
		target = a.at:Lerp(b.at, math.clamp((want - a.along) / math.max(b.along - a.along, 0.001), 0, 1))
	end
	target += Vector3.new(0, track.Up, 0)
	local ramp = math.clamp((os.clock() - (current.trailGo or 0)) / (if home then track.HomeEase else 0.5), 0, 1)
	ramp = ramp * ramp * (3 - 2 * ramp)
	local eye = (current.trailEye :: Vector3):Lerp(target, 1 - math.exp(-(if home then track.HomeRate else track.TrailRate) * ramp * dt))
	-- (only a little faster than they walk: catching up at twice their pace as they turned the corner behind the platform
	-- turned the picture 66 degrees in two thirds of a second, Studio 2026-12-23)
	local step = eye - (current.trailEye :: Vector3)
	local most = track.HomeSpeed * dt
	if home and step.Magnitude > most then
		eye = (current.trailEye :: Vector3) + step.Unit * most
	end
	current.trailEye = eye
	return eye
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

-- THE WHOLE HEAD IN THE PICTURE at the bar: the bench's shot aims low, at the bench, and a big trained lifter standing
-- up from it stood 5 studs from the camera with the head cut off for 3 seconds (a State meet at 93 kg, Studio
-- 2026-12-23). The aim tips up, softly, by what the head needs, and back down as they lie down. Its place stays.
local HEAD_ROOM = math.rad(4)
local HEAD_TIP_MOST = math.rad(22)
local function headInShot(current: Run, character: Model, eye: Vector3, aim: Vector3, dt: number): Vector3
	local head = character:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") then
		return aim
	end
	local function tilt(at: Vector3): (number, number)
		local flat = Vector3.new(at.X - eye.X, 0, at.Z - eye.Z).Magnitude
		return math.atan2(at.Y - eye.Y, math.max(flat, 0.1)), flat
	end
	local top = tilt(head.Position + Vector3.new(0, head.Size.Y * 0.5, 0))
	local aimTilt, aimFlat = tilt(aim)
	local half = math.rad(Workspace.CurrentCamera.FieldOfView / 2)
	local need = math.clamp(top + HEAD_ROOM - half - aimTilt, 0, HEAD_TIP_MOST)
	local kept = current.headTip or 0
	kept += (need - kept) * (1 - math.exp(-3.5 * dt))
	current.headTip = kept
	if kept < 1e-3 then
		return aim
	end
	return Vector3.new(aim.X, eye.Y + aimFlat * math.tan(math.min(aimTilt + kept, math.rad(60))), aim.Z)
end

-- WHILE THEY CHOOSE AT STATE AND UP (Studio 2026-12-23): they step back from the chalk stand to choose and walk up to it
-- again after, and the camera, following in their footsteps, was on that very line: it went over their head, 90 degrees
-- in half a second. So as they step back it goes to the side of that line, the nearer one that is clear, and stays.
local REST_BACK = 8
local REST_UP = 2.4
local REST_MIDDLE = 2.2 -- they step back about twice this far
local REST_TURNS = { 90, 70, 110, 50, 130 }
local function homeRest(current: Run, root: BasePart, chest: Vector3, eye: Vector3, line: Vector3, middle: Vector3)
	local from = eye - middle
	local side = if from:Dot(line:Cross(Vector3.yAxis)) > 0 then -1 else 1
	local people = walkersNear(root)
	local best, bestScore = from, -math.huge
	for _, hand in ipairs({ side, -side }) do
		for order, degrees in ipairs(REST_TURNS) do
			local wanted = CFrame.Angles(0, math.rad(degrees * hand), 0):VectorToWorldSpace(line) * REST_BACK
				+ Vector3.new(0, REST_UP, 0)
			local free = clearOfWalls(middle, middle + wanted, current.rayParams) - middle
			local score = free.Magnitude - order * 0.2 - (if hand == side then 0 else 2.5)
				- (if someoneInShot(middle + free, chest, people) then 4 else 0)
			if score > bestScore then
				best, bestScore = free, score
			end
		end
	end
	local a, b = Vector3.new(from.X, 0, from.Z), Vector3.new(best.X, 0, best.Z)
	local round = if a.Magnitude > 0.3 and b.Magnitude > 0.3
		then math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1))) else 0
	current.homeRest = { at = os.clock(), chest = middle, from = from, to = best, seconds = math.max(1.2, round / 55) }
end

-- BACK THROUGH A NATIONALS CURTAIN (Studio 2026-12-23): the camera may not go through the backdrop (HallCameraGuard), so
-- as they went through it was pulled in against the cloth, 4 studs in a frame. It dims over instead, as the walk out's
-- curtain does, to a still shot backstage that they walk toward, and stays there while they choose.
local THROUGH_TURNS = { 0, 20, -20, 40, -40 }
local function restBefore(current: Run, root: BasePart, chest: Vector3, way: Vector3): Vector3
	local people = walkersNear(root)
	local best, bestScore = way * 6, -math.huge
	for _, reach in ipairs({ 13, 11, 9 }) do
		for order, degrees in ipairs(THROUGH_TURNS) do
			local wanted = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(way) * reach + Vector3.new(0, REST_UP + 0.6, 0)
			local free = clearOfWalls(chest, chest + wanted, current.rayParams) - chest
			local score = free.Magnitude - order * 0.3 - (if someoneInShot(chest + free, chest, people) then 5 else 0)
			if score > bestScore then
				best, bestScore = free, score
			end
		end
	end
	return best
end
local function homeThrough(current: Run, camera: Camera, root: BasePart, chest: Vector3)
	local steps = current.trail :: { { along: number, at: Vector3 } }
	local newest = steps[#steps]
	local way = root.CFrame.LookVector
	for i = #steps, 1, -1 do
		if newest.along - steps[i].along > 1.2 then
			way = newest.at - steps[i].at
			break
		end
	end
	way = Vector3.new(way.X, 0, way.Z).Unit
	local best = restBefore(current, root, chest, way)
	current.throughAt = os.clock()
	current.homeRest = { at = os.clock(), chest = chest, from = best, to = best, seconds = 1 }
	camera:SetAttribute(NO_SMOOTH, nil)
	camera:SetAttribute(DIM_NEXT, true)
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
	local lens = current.lens
	if lens then
		local t = math.clamp((os.clock() - lens.at) / LENS_SECONDS, 0, 1)
		camera.FieldOfView = lens.from + (lens.to - lens.from) * t * t * (3 - 2 * t)
		if t >= 1 then
			current.lens = nil
		end
	end
	if current.overAt and os.clock() - (current.overAt :: number) < OVER_HOLD then
		camera:SetAttribute(NO_SMOOTH, nil)
		return
	end
	if current.cut == "Going" then
		return
	end
	local atBar = character:GetAttribute(LIFT_ATTRIBUTE) ~= nil
	local elapsed = os.clock() - current.stageStart
	-- Nationals: the curtain's reveal still has the camera (NationalsCurtainScene); the walk's camera follows after.
	-- (Its shots get the cutscenes' smoothing meanwhile; this turn's own camera doesn't need it.)
	local curtain = MeetCinema.curtainShot and current.stage == "Walk"
	local through = current.throughAt ~= nil and os.clock() - (current.throughAt :: number) < 1
	local smoothOff = if curtain or through then nil else true
	if camera:GetAttribute(NO_SMOOTH) ~= smoothOff then
		camera:SetAttribute(NO_SMOOTH, smoothOff)
	end
	if curtain then
		-- (out of the curtain they are in the open, the camera already ahead of them: it stays on that side of them to the
		-- bar. In their footsteps it had to come round behind them at 277 degrees a second, Studio 2026-12-23.)
		current.trailAll = false
		return
	end

	if current.ritualWalk and not MeetCinema.walkShots then
		endRitual(current)
	end
	if current.stage == "Walk" and atBar then
		current.eye, current.look = shotAtBar(character, current.lift, current)
		if current.eye then
			enterStage(current, "Set")
			local value = character:FindFirstChild(RACK_VALUE)
			current.rack = if value and value:IsA("ObjectValue") then value.Value else nil
			elapsed = 0
			if current.ritualWalk then
				endRitual(current)
			end
			if current.cut then
				-- (nobody saw a walk: the shot opens a little further out and eases in, Set below)
				current.cut = nil
				local eye, look = current.eye :: Vector3, current.look :: Vector3
				camera.CFrame = CFrame.lookAt(clearOfWalls(look, eye + (eye - look).Unit * CUT_OPENS_BACK, current.rayParams), look)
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
		local nearBar: Vector3? = nil
		if rack and rack:IsA("Model") then
			local toBar = rack:GetPivot().Position - root.Position
			toBar = Vector3.new(toBar.X, 0, toBar.Z)
			if toBar.Magnitude > 2 then
				way = toBar.Unit
			end
			-- (short of the bar, so its own rack is not in the way)
			nearBar = if toBar.Magnitude > 5 then chest + toBar.Unit * (toBar.Magnitude - 5) else chest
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
		-- IN FRONT OF THEM (user 2026-12-20, a picture of the deadlift walk out: "for deadlift coach is blocking the
		-- frame"): behind the lifter, your coach walking out behind them filled half the screen. So the camera goes ahead of
		-- them and to one side, looking back at them as they come (their face, the coach small behind them), and only
		-- behind them as the last way out.
		local function placeFor(sign: number, kind: number): Vector3
			local ahead, out, up = track.Ahead, track.Side, track.Up
			if kind == 2 then
				ahead, out, up = track.Ahead * 0.35, track.Side * 1.7, track.Up + 0.5
			elseif kind == 3 then
				up = track.Up + 3
			elseif kind == 4 then
				ahead = -track.Back
			elseif kind == 5 then
				-- THROUGH A DOORWAY: in their footsteps (footstepsEye), until they are out in the open
				return (current.trailEye or (chest + (current.trackOffset :: Vector3))) - chest
			end
			return (wayNow * ahead + side * sign * out) * scale + Vector3.new(0, up, 0)
		end
		-- (where they will be in a moment, walking: a place beside them that runs into the back wall as they walk along
		-- it is left before it does, Studio 2026-12-20)
		-- (from where they were last frame: the walk is moved by CFrame, so AssemblyLinearVelocity reads nothing and this
		-- never looked ahead at all, Studio 2026-12-20)
		local velocity = current.walkSpeed or Vector3.zero
		if current.walkAt and dt > 0 then
			velocity = velocity:Lerp((root.Position - current.walkAt :: Vector3) / dt, 1 - math.exp(-12 * dt))
		end
		current.walkAt, current.walkSpeed = root.Position, velocity
		local soon = chest + Vector3.new(velocity.X, 0, velocity.Z) * track.LookAhead
		-- (and never right by someone: a body next to the lens fills the screen)
		local people = walkersNear(root)
		local function blockedAt(offset: Vector3): boolean
			for _, from in ipairs({ chest, soon }) do
				local wanted = from + offset
				if (clearOf(from, wanted, current.rayParams) - wanted).Magnitude > 0.5 then
					return true
				end
				if someoneInShot(wanted, from, people) then
					return true
				end
			end
			return false
		end
		-- (every frame, used or not: it must know the way they came)
		local footsteps = if current.trackKind == nil or current.trackKind == 5
			then footstepsEye(current, chest, scale, dt)
			else nil
		-- still in another room than the bar (the chalk room, the doorway): nothing but their footsteps leads out of it
		local indoors = footsteps ~= nil and (nearBar == nil
			or (clearOfWalls(chest, nearBar :: Vector3, current.rayParams) - nearBar :: Vector3).Magnitude > 1)
		local sign = current.trackSide or 1
		local kind = current.trackKind or 1
		if (current.trackSideCheckAt or 0) <= os.clock() then
			current.trackSideCheckAt = os.clock() + 0.25
			-- (set off from the chalk room: in their footsteps all the way to the bar. Going round in front of them outside
			-- the doorway it had to squeeze past them along the back wall, 3 studs from their face)
			if current.trailAll == nil and nearBar then
				current.trailAll = indoors
			end
			local order = if footsteps and current.trailAll ~= false then { { sign, 5 } }
				else { { sign, 1 }, { sign, 2 }, { -sign, 1 }, { -sign, 2 }, { sign, 3 }, { -sign, 3 }, { sign, 4 }, { -sign, 4 } }
			-- Whether the way round to `place` from where the camera is now goes through a wall (then it would be squeezed
			-- in against them on the way).
			local function wayRoundClear(place: Vector3): boolean
				for _, k in ipairs({ 0.25, 0.5, 0.75 }) do
					local point = chest + orbitLerp(current.trackOffset :: Vector3, place, k)
					if (clearOfWalls(chest, point, current.rayParams) - point).Magnitude > 0.8 then
						return false
					end
				end
				return true
			end
			-- (the one in use stays while clear; else the first clear one in order)
			if current.trackKind == nil or blockedAt(placeFor(sign, kind)) or kind ~= 1 then
				for _, pick in ipairs(order) do
					local place = placeFor(pick[1], pick[2])
					if pick[2] == 5 or (not blockedAt(place) and wayRoundClear(place)) then
						sign, kind = pick[1], pick[2]
						break
					end
				end
			end
			current.trackSide, current.trackKind = sign, kind
		end
		if kind == 5 and footsteps then
			current.trackOffset = footsteps - chest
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
		-- (in their footsteps there is nothing to look ahead for: it goes where they went)
		eye = if kind == 5
			then clearedEye(current, chest, chest + offset, dt)
			else clearedEye(current, chest, chest + offset, dt, soon, soon + coming)
		if current.ritualWalk then
			MeetCinema.focus((eye - root.Position).Magnitude)
		end
		local aimT = math.clamp((os.clock() - (current.trackStart or 0)) / TRACK_AIM_SECONDS, 0, 1)
		local aim = chest + (current.trackAim or Vector3.zero) * (1 - aimT * aimT * (3 - 2 * aimT))
		camera.CFrame = CFrame.lookAt(eye, aim)
		return
	elseif current.stage == "Release" then
		if elapsed >= (current.releaseSeconds or SETTINGS.ReleaseSeconds) then
			if current.followHome then
				enterStage(current, "Home")
				current.trail, current.trailGo, current.trackClear = nil, nil, 1
				current.trackWay = current.releaseAhead
				current.trackOffset = camera.CFrame.Position - (root.Position + Vector3.new(0, SETTINGS.Track.LookUp, 0))
			else
				finish(true)
			end
			return
		end
		-- Back out from the bar's shot, looking at them all the way (user 2026-12-20: the lifter the centre of attention, no
		-- jerks). NEVER ROUND BEHIND THEM: your coach stands there, and his back filled the screen under the verdict (user
		-- 2026-12-20, a picture of a deadlift just made: "for deadlift coach is blocking the frame"). The player's own camera
		-- carries on from the way this one looks, so where it ends is what they see as they walk back. It circles
		-- (orbitLerp), eased, no further round than it must (RELEASE_TURNS) to be clear of walls and of everybody, and turns
		-- its aim from the bar's onto them in the first part of it.
		local chest = root.Position + Vector3.new(0, SETTINGS.Track.LookUp, 0)
		if current.releaseAhead == nil then
			local ahead = flatLook(root, camera)
			current.releaseAhead = ahead
			local from = camera.CFrame.Position - chest
			current.releaseFrom = from
			local cf = camera.CFrame
			current.releaseAim = cf.Position + cf.LookVector * math.max(0, (chest - cf.Position):Dot(cf.LookVector))
			current.trackClear = 1
			local flat = Vector3.new(from.X, 0, from.Z)
			flat = if flat.Magnitude > 0.3 then flat.Unit else ahead
			-- ALWAYS ON THE HALL'S SIDE of the bar, where the lifter walks away from it: the bench's shot looks from the back
			-- wall, so they walked back toward the camera with your coach ahead of them, all over the lens (Studio
			-- 2026-12-20). From there it comes round to the hall's side, the nearer way.
			local rackValue = character:FindFirstChild(RACK_VALUE)
			local rack = if rackValue and rackValue:IsA("ObjectValue") then rackValue.Value else nil
			rack = rack or current.rack
			if rack and rack:IsA("Model") then
				local hall = -rack:GetPivot().LookVector
				hall = Vector3.new(hall.X, 0, hall.Z).Unit
				-- (it follows them all the way back to the chalk stand, "Home": one shot from the lights to the next weight.
				-- Only Local meets until 2026-12-23: at State the player's own camera took over on the way and stood inside the
				-- chalk stand's screen, black for three seconds, until the next weight)
				current.followHome = true
				current.homeAside = rack:GetAttribute("CoachOnLeft") == nil
				if flat:Dot(hall) < 0.4 then
					local toward = if flat:Dot(hall:Cross(Vector3.yAxis)) > 0 then -1 else 1
					flat = CFrame.Angles(0, math.rad(35) * toward, 0):VectorToWorldSpace(hall)
				end
				-- (which way they walk off: away from the hall)
				ahead = hall
			end
			local people = walkersNear(root)
			local back: Vector3?, spare: Vector3? = nil, nil
			for _, degrees in ipairs(RELEASE_TURNS) do
				local way = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(flat)
				local wanted = chest + way * SETTINGS.ReleaseBack + Vector3.new(0, SETTINGS.ReleaseUp, 0)
				local free = clearOfWalls(chest, wanted, current.rayParams)
				-- (clear now, and as they set off back the way they came)
				if (free - wanted).Magnitude < 3 then
					if not someoneInShot(free, chest, people) and not someoneInShot(free - ahead * 4, chest - ahead * 4, people) then
						back = free - chest
						break
					end
					spare = spare or free - chest
				end
			end
			-- (nowhere clear of everybody: the first one clear of walls)
			back = back or spare
			current.releaseTo = back or from
			-- (a long way round takes longer: never a whip. At 70 degrees a second the bench's way out still peaked at 120:
			--  114 degrees in 1.15 s, Studio 2026-12-23, user "no sharp camera turns")
			local to = current.releaseTo :: Vector3
			local fromFlat, toFlat = Vector3.new(from.X, 0, from.Z), Vector3.new(to.X, 0, to.Z)
			local round = if fromFlat.Magnitude > 0.3 and toFlat.Magnitude > 0.3
				then math.deg(math.acos(math.clamp(fromFlat.Unit:Dot(toFlat.Unit), -1, 1)))
				else 0
			current.releaseSeconds = math.max(SETTINGS.ReleaseSeconds, round / 45)
		end
		local t = math.clamp(elapsed / (current.releaseSeconds or SETTINGS.ReleaseSeconds), 0, 1)
		local k = t * t * (3 - 2 * t)
		eye = clearedEye(current, chest, chest + orbitLerp(current.releaseFrom :: Vector3, current.releaseTo :: Vector3, k), dt)
		-- Never behind a Nationals backdrop (user 2026-11-18: "your camera is seen going behind the screen").
		eye = HallCameraGuard.clear(chest, eye)
		eye = offBody(current, character, eye, chest, dt)
		local turnIn = math.clamp(elapsed / (SETTINGS.ReleaseSeconds * 0.4), 0, 1)
		look = (current.releaseAim :: Vector3):Lerp(chest, turnIn * turnIn * (3 - 2 * turnIn))
		camera.CFrame = CFrame.lookAt(eye, look)
		return
	elseif current.stage == "Home" then
		-- BACK TO THE CHALK STAND, in their footsteps (footstepsEye), until the next weight is chosen (that
		-- shot takes over from here, MeetChalkShot). The player's own camera kept looking along the back wall as they
		-- turned in at the doorway: squeezed by its wall, 3 studs from them, your coach across the lens (Studio 2026-12-20).
		local chest = root.Position + Vector3.new(0, SETTINGS.Track.LookUp, 0)
		local rest = current.homeRest
		if rest then
			local t = math.clamp((os.clock() - rest.at) / rest.seconds, 0, 1)
			eye = rest.chest + orbitLerp(rest.from, rest.to, t * t * (3 - 2 * t))
		else
			eye = footstepsEye(current, chest, 1, dt)
			if current.homeAside and (HallCameraGuard.clear(chest, eye) - eye).Magnitude > 0.05 then
				homeThrough(current, camera, root, chest)
				eye = chest + (current.homeRest :: any).to
			else
				eye = clearedEye(current, chest, eye, dt)
			end
		end
		camera.CFrame = if rest and rest.look then CFrame.lookAt(eye, rest.look)
			else CFrame.lookAt(offBody(current, character, eye, chest, dt), chest)
		-- (nothing took over: the player has the camera again once they have stood at the stand a while)
		local newest = (current.trail :: { { along: number, at: Vector3 } })
		if (newest[#newest].at - (current.homeAt or Vector3.zero)).Magnitude > 0.05 then
			current.homeAt, current.stillSince = newest[#newest].at, os.clock()
		end
		local chose = current.chooseAt
		if chose and rest == nil and current.homeAside then
			local stepped = Vector3.new(chest.X - chose.X, 0, chest.Z - chose.Z)
			if stepped.Magnitude > 0.4 then
				local line = stepped.Unit
				homeRest(current, root, chest, camera.CFrame.Position, line, chose + line * REST_MIDDLE)
			end
		end
		if (current.trailGo and os.clock() - (current.stillSince or 0) > 10) or elapsed > 40 then
			finish(true)
		end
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
		if current.stage == "Hold" then
			-- (off the bench they sit up toward the camera, 4 studs from it: it eases back as they do)
			local head = character:FindFirstChild("Head")
			local near = if head and head:IsA("BasePart") then (head.Position - eye).Magnitude else HOLD_ROOM
			local kept = current.holdBack or 0
			local least = if current.lift == "Bench" then HOLD_BACK_BENCH else 0
			kept += (math.clamp(HOLD_ROOM - near, least, HOLD_BACK_MOST) - kept) * (1 - math.exp(-2.5 * dt))
			current.holdBack = kept
			eye = clearOfWalls(look, eye + (eye - look).Unit * kept, current.rayParams)
		end
		if current.stage == "Set" then
			-- ROUND TO THE BAR'S SHOT: one slow eased arc round the lifter, never a straight line (from behind them to in
			-- front of the squat that went right through them), and up over the crew's heads on the way when it is a long one.
			if current.setFrom == nil then
				local from = camera.CFrame.Position - look
				current.setFrom = from
				local cf = camera.CFrame
				current.setAim = cf.Position + cf.LookVector * math.max(1, (look - cf.Position):Dot(cf.LookVector))
				local to = eye - look
				local turn = (math.atan2(to.X, to.Z) - math.atan2(from.X, from.Z) + math.pi) % (2 * math.pi) - math.pi
				-- (nearly half way round: the way your coach isn't)
				local watch = current.rack and current.rack:GetAttribute("CoachWatchAt")
				if math.abs(turn) > math.rad(150) and typeof(watch) == "Vector3" then
					local coachSide = (watch - look):Dot(Vector3.new(from.Z, 0, -from.X))
					if coachSide * turn > 0 then
						turn -= math.sign(turn) * 2 * math.pi
					end
				end
				current.setTurn = turn
				current.setSeconds = math.max(1.6, math.deg(math.abs(turn)) / 55)
			end
			local t = math.clamp(elapsed / (current.setSeconds or 1.6), 0, 1)
			local k = t * t * (3 - 2 * t)
			local turn = current.setTurn or 0
			-- (4 studs up: at 2.5 a spotter's head took the bottom of the picture as it went over, Studio 2026-12-21)
			local rise = math.sin(math.pi * k) * 4 * math.clamp((math.abs(turn) - 1) / 1.5, 0, 1)
			local at = look + orbitLerp(current.setFrom :: Vector3, eye - look, k, turn) + Vector3.new(0, rise, 0)
			local aim = (current.setAim :: Vector3):Lerp(look, k)
			at = offBody(current, character, at, look, dt)
			if current.lift == "Bench" then
				-- (getting onto the bench they pass 4 studs from it, a big lifter's head over the top edge: it makes room, and
				-- comes back in as they lie down)
				local head = character:FindFirstChild("Head")
				local near = if head and head:IsA("BasePart") then (head.Position - at).Magnitude else SET_ROOM
				local kept = current.holdBack or 0
				kept += (math.clamp(SET_ROOM - near, 0, 3) - kept) * (1 - math.exp(-2.5 * dt))
				current.holdBack = kept
				at = clearOfWalls(look, at + (at - look).Unit * kept, current.rayParams)
			end
			camera.CFrame = CFrame.lookAt(at, headInShot(current, character, at, aim, dt))
			return
		end
		eye = offBody(current, character, eye, look, dt)
		rate = SETTINGS.SetRate
		if current.stage == "Hold" then
			-- (a lift over while the camera was still on its way round: it carries on from standing still, never with a snap;
			-- 199 degrees a second in its first frame after a bench, Studio 2026-12-23)
			local t = math.clamp(elapsed / 1.4, 0, 1)
			rate = (rate + 1.5) * t * t * (3 - 2 * t)
		end
		-- (the head as this frame's camera sees it: it is still on its way back to `eye`)
		look = headInShot(current, character, if current.stage == "Hold" then camera.CFrame.Position else eye, look, dt)
	end
	camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(eye, look), 1 - math.exp(-rate * dt))
end

--[[
	NO SHARP TURNS (user 2026-12-23): while they walk (out to the bar, off the platform and home) the camera may turn no
	faster than TURN_MOST degrees a second. Round the corners of their way it whipped at 140, and leaving the bench at 199
	(a whole Local meet in Studio, 2026-12-23). A corner is taken a little late instead, the lifter off the middle for a
	moment, and caught up smoothly (TURN_RATE). Its place is untouched; the shots at the bar have their own smoothing.
]]
local TURN_MOST = 100
local TURN_RATE = 14
local turnedStages: { [string]: boolean } = { Walk = true, Release = true, Home = true }
local shownLook: Vector3? = nil

local function steadyStep(dt: number)
	step(dt)
	local current = run
	local camera = Workspace.CurrentCamera
	if current == nil or not turnedStages[current.stage] or camera:GetAttribute(NO_SMOOTH) ~= true then
		shownLook = nil
		return
	end
	local wanted = camera.CFrame.LookVector
	local before = shownLook
	if before then
		local left = math.acos(math.clamp(before:Dot(wanted), -1, 1))
		if left > 1e-3 then
			local turn = math.min(left * (1 - math.exp(-TURN_RATE * dt)), math.rad(TURN_MOST) * dt)
			local axis = before:Cross(wanted)
			axis = if axis.Magnitude > 1e-4 then axis.Unit else Vector3.yAxis
			local look = CFrame.fromAxisAngle(axis, turn):VectorToWorldSpace(before)
			camera.CFrame = CFrame.lookAt(camera.CFrame.Position, camera.CFrame.Position + look)
			wanted = look
		end
	end
	shownLook = wanted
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
		cardState = if ritualWalk then state else nil, cut = if state.atBar then "Going" else nil }
	local started = run
	if state.atBar then
		MeetCut.play(function()
			if started then
				started.cut = "Dark"
			end
		end, function()
			return run ~= started or started == nil or started.stage ~= "Walk"
		end, function()
			if started then
				started.cut = nil
			end
		end)
	end
	local camera = Workspace.CurrentCamera
	-- (it turns on from what is on the screen now: a glide of the shot before, cut short here, ended in a snap of 5 degrees
	-- in one frame at every State walk out, Studio 2026-12-23)
	shownLook = camera.CFrame.LookVector
	camera.CameraType = Enum.CameraType.Scriptable
	-- This turn's camera moves smoothly by itself (the walk's tracking shot, the glide to the bar's shot, the walk back
	-- round them): the cutscenes' smoothing (World/CinemaSmoother) leaves it alone. Its glides on top of the tracking
	-- shot ran into the back wall, Studio 2026-12-20.
	camera:SetAttribute(NO_SMOOTH, true)
	shownLook = camera.CFrame.LookVector
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, steadyStep)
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
	if state.phase == "Done" and current.overAt == nil then
		current.overAt = os.clock()
	end
	if state.phase == "Choose" and current.chooseAt == nil then
		local root = rootOf(Players.LocalPlayer.Character)
		current.chooseAt = root and root.Position + Vector3.new(0, SETTINGS.Track.LookUp, 0)
	end
	if state.phase == "Lifting" then
		hideCard(true)
	elseif state.phase == "Result" then
		hideCard()
		MeetSoundController.expectRoar()
		-- Lights before the lifter ever reached the bar (a timed-out walk): nothing to hold on.
		enterStage(current, if current.stage == "Set" then "Hold" else "Release")
	elseif current.stage ~= "Release" and current.stage ~= "Home" then
		enterStage(current, "Release")
	end
end

-- SKIP on the walk back (MeetSkipBack), the screen dark and the lifter just put back at the chalk stand: a still shot of
-- them there, until the next weight's shot takes over (or the player's own camera, once nothing does).
function MeetLiftMoment.homeNow()
	local current = run
	local root = rootOf(Players.LocalPlayer.Character)
	if current == nil or root == nil then
		return
	end
	enterStage(current, "Home")
	local now = os.clock()
	local chest = root.Position + Vector3.new(0, SETTINGS.Track.LookUp, 0)
	local ahead = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z).Unit
	-- (the shot they chose their weight in, when they stand where they stood then: the next choice opens with no move at all)
	local stand = MeetLiftMoment.standShot
	local known = stand ~= nil and (stand.root - root.Position).Magnitude < 2
	local best = if stand and known then stand.eye - chest else restBefore(current, root, chest, ahead)
	current.trail, current.trailGo = { { along = 0, at = root.Position } }, now
	current.homeAt, current.stillSince, current.trackClear = root.Position, now, 1
	current.homeRest = { at = now, chest = chest, from = best, to = best, seconds = 1,
		look = if stand and known then stand.look else nil }
	shownLook = nil
end

-- Whether this turn still has the camera.
function MeetLiftMoment.isRunning(): boolean
	return run ~= nil
end

-- Ends it at once: the player left the meet or the awards take the camera. `restore` as in finish.
function MeetLiftMoment.stop(restore: boolean)
	finish(restore)
end

-- For the choosing shot's way in (MeetChalkShot): round the lifter, never through a wall.
MeetLiftMoment.orbitLerp = orbitLerp
MeetLiftMoment.clearOfWalls = clearOfWalls

return MeetLiftMoment
