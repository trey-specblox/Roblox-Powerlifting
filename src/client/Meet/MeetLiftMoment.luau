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
	if MeetCinema.curtainShot and current.stage == "Walk" then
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
	if current.stage == "Walk" and current.ritualWalk then
		-- The coach's ritual's walk out: low behind them toward the lit platform, then low from in front and to one side.
		local ahead = flatLook(root, camera)
		-- (Your coach stands right at their back as they set off, still facing the chalk stand: shots taken from that
		-- way had the gym owner's big body across the lens, the camera inside the stand, the chalk bowl at the frame's
		-- edge, Studio 2026-12-18. With your coach there the walk's shots go by the way to the bar instead, so the
		-- Follow shot is behind them on their way.)
		local yourCoach = MeetCoachLook.shownNear(root.Position, 14)
		local character = Players.LocalPlayer.Character
		local rackValue = character and character:FindFirstChild(RACK_VALUE)
		local rack = if rackValue and rackValue:IsA("ObjectValue") then rackValue.Value else nil
		if yourCoach then
			if rack and rack:IsA("Model") then
				local toBar = rack:GetPivot().Position - root.Position
				toBar = Vector3.new(toBar.X, 0, toBar.Z)
				if toBar.Magnitude > 1 then
					ahead = toBar.Unit
				end
			elseif elapsed < 1 then
				-- (the bar isn't known on this screen yet in the walk's first frames: the ritual's last shot holds till
				-- it is; the Follow shot from their facing was inside him, Studio 2026-12-18)
				return
			end
		end
		local shot = if elapsed < RITUAL.FollowSeconds then "Follow" else "Side"
		-- (no Follow shot near your coach: behind the lifter on their way it stood 3.4 studs from him, his body big across
		-- the lens for 1.5 s, State, Studio 2026-12-19; straight to the Side shot then)
		local coachRoot = yourCoach and yourCoach:FindFirstChild("HumanoidRootPart")
		if current.walkShot == "Side" then
			shot = "Side"
		elseif shot == "Follow" and coachRoot and coachRoot:IsA("BasePart") then
			local followEye = root.Position - ahead * RITUAL.Walk.FollowBack + Vector3.new(0, RITUAL.Walk.FollowUp, 0)
			local toCoach = coachRoot.Position - followEye
			if toCoach.Magnitude < 6 or (toCoach:Dot(ahead) > 0 and toCoach.Magnitude < (root.Position - followEye).Magnitude) then
				shot = "Side"
			end
		end
		local from = root.Position + Vector3.new(0, 1, 0)
		if shot == "Follow" then
			eye = root.Position - ahead * RITUAL.Walk.FollowBack + Vector3.new(0, RITUAL.Walk.FollowUp, 0)
			look = root.Position + ahead * RITUAL.Walk.FollowAhead + Vector3.new(0, 1.6, 0)
		else
			-- In front and to one side, low, looking back at them as they come (clear of the side referees: sideSpot).
			eye = sideSpot(current, root, ahead)
			look = root.Position + Vector3.new(0, RITUAL.Walk.SideLookUp, 0)
		end
		eye = clearOf(from, eye, current.rayParams)
		MeetCinema.focus((eye - root.Position).Magnitude)
		local target = CFrame.lookAt(eye, look) * MeetCinema.handheld(os.clock())
		-- A hard cut into each shot, then it rides with them.
		if shot ~= current.walkShot or current.sideMoved then
			current.sideMoved = false
			current.walkShot = shot
			-- (the film's own lens from the walk's first cut on: the ritual leaves its last one on while its frame holds)
			camera.FieldOfView = RITUAL.FieldOfView
			camera.CFrame = target
		else
			camera.CFrame = camera.CFrame:Lerp(target, 1 - math.exp(-RITUAL.Walk.Rate * dt))
		end
		return
	elseif current.stage == "Walk" then
		local ahead = flatLook(root, camera)
		local from = root.Position + Vector3.new(0, 1, 0)
		if current.walkSide or someoneBehind(root, ahead, SETTINGS.WalkBack) then
			-- (the side shot, kept for the rest of the walk; a cut into it)
			eye = clearOf(from, sideSpot(current, root, ahead), current.rayParams)
			look = root.Position + Vector3.new(0, RITUAL.Walk.SideLookUp, 0)
			if not current.walkSide or current.sideMoved then
				current.sideMoved = false
				current.walkSide = true
				current.walkShot = "Side"
				camera.CFrame = CFrame.lookAt(eye, look)
				return
			end
		else
			eye = clearOf(from, root.Position - ahead * SETTINGS.WalkBack + Vector3.new(0, SETTINGS.WalkUp, 0), current.rayParams)
			look = root.Position + ahead * SETTINGS.WalkAhead + Vector3.new(0, 1.5, 0)
		end
		rate = SETTINGS.WalkRate
	elseif current.stage == "Release" then
		if elapsed >= SETTINGS.ReleaseSeconds then
			finish(true)
			return
		end
		local ahead = flatLook(root, camera)
		eye = root.Position - ahead * SETTINGS.ReleaseBack + Vector3.new(0, SETTINGS.ReleaseUp, 0)
		look = root.Position + Vector3.new(0, 1.5, 0)
		-- Never behind a Nationals backdrop (user 2026-11-18: "your camera is seen going behind the screen").
		eye = HallCameraGuard.clear(look, eye)
		rate = SETTINGS.ReleaseRate
	else
		look = current.look :: Vector3
		if current.stage == "Hold" then
			-- The lights: the camera stays where the push in got to.
			eye = camera.CFrame.Position
		else
			-- The slow push in, while the lift runs.
			local pushed = math.min(1, elapsed / SETTINGS.PushInSeconds) * current.pushInShare
			eye = (current.eye :: Vector3):Lerp(look, pushed)
		end
		rate = SETTINGS.SetRate
	end
	-- (the walk out starts with a cut: gliding there from the chalking shot, the camera crossed your coach at the
	-- lifter's back, Studio sweep 2026-12-19)
	if current.stage == "Walk" and current.walkShot == nil then
		current.walkShot = "Walk"
		camera.CFrame = CFrame.lookAt(eye, look)
		return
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
