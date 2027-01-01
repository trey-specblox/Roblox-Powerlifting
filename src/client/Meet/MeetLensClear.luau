--!strict
--[[
	MeetLensClear
	Client / Meet

	NOBODY IN FRONT OF THE LIFTER (user 2026-12-21, a phone picture of version 2000: "the coach people takes up screen space
	when the lifter is walking out"). The meet's cameras keep out of your coach where they can, but on the way back to the
	chalk stand he walks beside the camera, and on a phone's wide screen he filled a third of it.

	So from the walk out to the walk back your coach's figure fades out on the lifter's OWN screen while he is nearer to the
	camera than the lifter and either covers them or fills more than MOST_SHARE of the view, and fades back in once he is
	clear. Everyone else sees him as always. Not while he is meant to be close: the choosing shot at the chalk stand, the
	coach's ritual and the cutscenes (LocalMeetController tells it the phase; MeetCinema is asked). At State and up the
	walk out keeps the ritual's film look: there it works too (Studio 2026-12-21: he filled the whole lens for a moment as
	the lifter set off), but not while the Nationals curtain has the camera.

	Between lifts (choosing, waiting) only while the player has their own camera (State: he crossed it, two thirds of the
	screen), and only when he covers them or fills more than OWN_CAMERA_SHARE, so he doesn't vanish for standing near. In the
	choosing shot itself he is meant to be close: only filling more than SHOT_SHARE counts there (walking back to the chalk
	stand his back was the whole picture as the weights opened, play test 2027-01-01).

	CHOOSING WITH YOUR OWN CAMERA (State and Nationals, where no shot is made for it): it was left where the walk back
	ended, behind the bench, inside the coach's head and beside the caller (Studio 2026-12-21). As the choice opens it now
	turns, in half a second, to the clearest side of the lifter: their front if it can, else round them, away from walls
	and from everybody near (turnToClear). Only the once: after that the player turns it as they like.

	THE CALLER'S BUBBLE is sized in studs, so it shrinks with distance; near the camera it grew past half the screen. Nearer
	than BUBBLE_NEAREST it now keeps the size it has there (BillboardGui.DistanceLowerLimit does nothing for it, tried).

	Display only.

	PERFORMANCE: a few numbers a frame while a turn runs, for one figure; its parts are only touched while it fades.
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))
local MeetCinema = require(script.Parent:WaitForChild("MeetCinema"))
local MeetCoachLook = require(script.Parent:WaitForChild("MeetCoachLook"))
local MeetLiftMoment = require(script.Parent:WaitForChild("MeetLiftMoment"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))

local MeetLensClear = {}

-- The phases it works in.
local PHASES: { [string]: boolean } = { Ready = true, Lifting = true, Result = true }
-- How much of the view he may fill, and how little once faded before he comes back (so he never flickers at the edge).
local MOST_SHARE, BACK_SHARE = 0.12, 0.07
local OWN_CAMERA_SHARE, OWN_CAMERA_BACK = 0.24, 0.16
local SHOT_SHARE, SHOT_BACK = 0.42, 0.3
-- How long he must have been clear before he comes back, and how long a fade takes (seconds).
local CLEAR_SECONDS, FADE_SECONDS = 0.6, 0.22
-- How far from the camera he is looked for (studs).
local REACH = 16
-- The turn to a clear side as the choice opens: the sides tried, best first (degrees from the lifter's front), how long
-- the turn takes, and how close to the camera, and to its line to the lifter, somebody may stand (studs).
local SIDES = { 0, 25, -25, 50, -50, 80, -80, 110, -110, 140, -140, 180 }
local TURN_SECONDS, TURN_LEAST = 0.5, 12
local PERSON_ROOM, LINE_ROOM = 6, 2.2
-- The caller's bubble grows no bigger than it is from this far (studs), and how often that is looked at.
local BUBBLE_NEAREST, BUBBLE_SECONDS = 24, 0.1
local BUBBLE_TAG = "CallerBubble"
-- The body's parts that fill a view (never the whole model's box: his fitted clothes report a far-off place).
local PARTS = { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
	"LeftUpperLeg", "RightUpperLeg" }

-- The lift-off scene's shots without the coach.
local JUDGE_SHOTS: { [string]: boolean } = { Chair = true, Through = true, Look = true, Verdict = true }

local working = false
-- The walk out itself (phase Ready), film look or not.
local walkingOut = false
-- Between lifts: he may still cross the player's own camera.
local between = false
-- Everyone faded now, or fading: how far gone (0..1), and when they were last in the way.
type Fade = { gone: number, blockedAt: number }
local fades: { [Model]: Fade } = {}
local started = false

-- The part of the screen `figure` covers (0..1) and whether that covers the point `at`.
local function coverOf(figure: Model, camera: Camera, at: Vector2): (number, boolean)
	local view = camera.ViewportSize
	local perStud = view.Y / (2 * math.tan(math.rad(camera.FieldOfView / 2)))
	local x0, y0, x1, y1 = math.huge, math.huge, -math.huge, -math.huge
	for _, name in ipairs(PARTS) do
		local part = figure:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local point = camera:WorldToViewportPoint(part.Position)
			if point.Z > 0.2 then
				local reach = part.Size.Magnitude / 2.4 * perStud / point.Z
				x0, y0 = math.min(x0, point.X - reach), math.min(y0, point.Y - reach)
				x1, y1 = math.max(x1, point.X + reach), math.max(y1, point.Y + reach)
			end
		end
	end
	if x1 <= x0 then
		return 0, false
	end
	x0, x1 = math.clamp(x0, 0, view.X), math.clamp(x1, 0, view.X)
	y0, y1 = math.clamp(y0, 0, view.Y), math.clamp(y1, 0, view.Y)
	return (x1 - x0) * (y1 - y0) / math.max(view.X * view.Y, 1), at.X > x0 and at.X < x1 and at.Y > y0 and at.Y < y1
end

-- NEVER HALF DRESSED: a fading shirt is seen through, and his bare chest under it showed for a moment (a whole State meet
-- in Studio, 2026-12-23). The body the shirt and shorts cover goes at once, before they fade.
local COVERED: { [string]: boolean } = { UpperTorso = true, LowerTorso = true }

local function setFade(figure: Model, amount: number)
	local dressed = figure:FindFirstChild(ClothesConfig.FolderName) ~= nil
	for _, d in ipairs(figure:GetDescendants()) do
		if dressed and amount > 0 and d.Parent == figure and COVERED[d.Name] and d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
		elseif d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = amount
		end
	end
	-- (your coach's name goes with him; what he is saying stays)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local tag = playerGui and playerGui:FindFirstChild("CoachTag")
	local on = tag and tag:IsA("BillboardGui") and tag.Adornee
	local label = tag and tag:FindFirstChild("Name")
	if on and on:IsDescendantOf(figure) and label and label:IsA("GuiObject") then
		label.Visible = amount < 0.5
	end
end

-- Who may be in the way: your coach, and with the player's own camera the meet's caller, who stands by the benches.
local function figuresNear(eye: Vector3, ownCamera: boolean): { Model }
	local found: { Model } = {}
	local coach = MeetCoachLook.shownNear(eye, REACH)
	if coach then
		table.insert(found, coach)
	end
	if ownCamera then
		for _, bubble in ipairs(CollectionService:GetTagged(BUBBLE_TAG)) do
			local on = if bubble:IsA("BillboardGui") then bubble.Adornee else nil
			local figure = on and on.Parent
			if on and on:IsA("BasePart") and figure and figure:IsA("Model") and (on.Position - eye).Magnitude < REACH then
				table.insert(found, figure)
			end
		end
	end
	return found
end

local function step(dt: number)
	-- (the Nationals curtain hides people itself and gives them back as it found them: nothing changes meanwhile)
	if MeetCinema.curtainShot then
		return
	end
	local camera = Workspace.CurrentCamera
	local ownCamera = between and camera.CameraType == Enum.CameraType.Custom
	local inShot = between and not ownCamera and not working
	local active = (working and (not MeetCinema.isOpen() or walkingOut))
		or (between and not MeetCinema.isOpen())
	local now = os.clock()
	local blocking: { [Model]: boolean } = {}
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if active and root and root:IsA("BasePart") then
		local lifter = camera:WorldToViewportPoint(root.Position + Vector3.yAxis)
		for _, figure in ipairs(figuresNear(camera.CFrame.Position, ownCamera)) do
			local own = figure:FindFirstChild("HumanoidRootPart")
			if own and own:IsA("BasePart") and (lifter.Z <= 0 or camera:WorldToViewportPoint(own.Position).Z < lifter.Z) then
				local share, covers = coverOf(figure, camera, Vector2.new(lifter.X, lifter.Y))
				local was = fades[figure]
				local most = if inShot then SHOT_SHARE elseif ownCamera then OWN_CAMERA_SHARE else MOST_SHARE
				local least = if inShot then SHOT_BACK elseif ownCamera then OWN_CAMERA_BACK else BACK_SHARE
				if (covers and not inShot) or share > (if was and was.gone > 0 then least else most) then
					blocking[figure] = true
					local state = was or { gone = 0, blockedAt = now }
					state.blockedAt = now
					fades[figure] = state
				end
			end
		end
	end
	-- THE LIFT-OFF'S JUDGE (NationalsLiftOffScene): the coach stands by the curtain, right where the camera waits for the
	-- judge, and the shot went through his elbow (Studio 2026-12-23). He has no part in it: gone from the shot out at the
	-- stage, where he isn't seen going, until it is over.
	local sceneShot = Players.LocalPlayer:GetAttribute("NationalsSceneShot")
	local judgeScene = type(sceneShot) == "string" and JUDGE_SHOTS[sceneShot] == true
	if judgeScene then
		local coach = MeetCoachLook.shownNear(camera.CFrame.Position, 400)
		if coach then
			local state = fades[coach] or { gone = 0, blockedAt = now }
			state.blockedAt = now
			fades[coach] = state
			blocking[coach] = true
		end
	end
	for figure, state in pairs(fades) do
		if figure.Parent == nil then
			fades[figure] = nil
			continue
		end
		-- (they stay away a moment after they are clear; once the turn is over they come straight back)
		local out = blocking[figure] or (active and now - state.blockedAt < CLEAR_SECONDS)
		local goal = if out then 1 else 0
		if state.gone ~= goal then
			local change = dt / FADE_SECONDS
			state.gone = if goal > state.gone then math.min(goal, state.gone + change) else math.max(goal, state.gone - change)
			setFade(figure, state.gone)
		end
		if state.gone == 0 then
			fades[figure] = nil
		end
	end
end

-- Where everybody but the lifter stands now, near `from`.
local function peopleNear(from: Vector3, mine: Model): { Vector3 }
	local found: { Vector3 } = {}
	for _, d in ipairs(Workspace:QueryDescendants("#HumanoidRootPart")) do
		if d.Name == "HumanoidRootPart" and d:IsA("BasePart") and d.Parent ~= mine and (d.Position - from).Magnitude < 26 then
			table.insert(found, d.Position)
		end
	end
	return found
end

-- Turns the player's own camera to the clearest side of the lifter (see the top).
local turning = 0
local function turnToClear(seconds: number?)
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or root == nil or not root:IsA("BasePart") or camera.CameraType ~= Enum.CameraType.Custom
		or MeetCinema.isOpen() then
		return
	end
	local head = root.Position + Vector3.new(0, 1.8, 0)
	-- (it keeps the player's own distance; looking through their own eyes there is nothing to turn)
	local apart = (camera.CFrame.Position - head).Magnitude
	if apart < 3 then
		return
	end
	local zoom = math.clamp(apart, 9, 14)
	local front = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
	front = if front.Magnitude > 0.1 then front.Unit else Vector3.zAxis
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local people = peopleNear(head, character)
	local best: Vector3? = nil
	local bestScore = -math.huge
	for index, degrees in ipairs(SIDES) do
		local way = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(front)
		local out = (way + Vector3.yAxis * 0.3).Unit
		local room = (MeetLiftMoment.clearOfWalls(head, head + out * zoom, params) - head).Magnitude
		local score = -0.4 * index - math.max(0, zoom - 1 - room) * 1.5
		local eye = head + out * room
		for _, at in ipairs(people) do
			local toEye = Vector3.new(at.X - eye.X, 0, at.Z - eye.Z).Magnitude
			score -= math.max(0, PERSON_ROOM - toEye) * 2.5
			local offset = Vector3.new(at.X - head.X, 0, at.Z - head.Z)
			local along = offset:Dot(way)
			if along > 1 and along < room and (offset - way * along).Magnitude < LINE_ROOM then
				score -= 7
			end
		end
		if score > bestScore then
			best, bestScore = out, score
		end
	end
	if best == nil then
		return
	end
	local from, to = camera.CFrame.LookVector, -best
	if math.deg(from:Angle(to)) < TURN_LEAST then
		return
	end
	turning += 1
	local mine = turning
	local start = os.clock()
	-- (round the lifter, never over the top: the turn is made level, the tilt blended)
	local yawA, yawB = math.atan2(from.X, from.Z), math.atan2(to.X, to.Z)
	local turn = (yawB - yawA + math.pi) % (2 * math.pi) - math.pi
	while turning == mine and camera.CameraType == Enum.CameraType.Custom do
		local t = if seconds == 0 then 1 else math.clamp((os.clock() - start) / (seconds or TURN_SECONDS), 0, 1)
		local k = t * t * (3 - 2 * t)
		local yaw, tilt = yawA + turn * k, from.Y + (to.Y - from.Y) * k
		local flat = math.sqrt(math.max(0, 1 - tilt * tilt))
		local look = Vector3.new(math.sin(yaw) * flat, tilt, math.cos(yaw) * flat)
		-- (the player's camera keeps its own distance and takes its way from here)
		camera.CFrame = CFrame.lookAt(head - look * apart, head)
		if t >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
end

-- The caller's bubble near the camera (see the top). Its full size is kept on the bubble itself: a weak table forgets an
-- Instance that is still in the world, and the shrunk size would then be taken for the full one, smaller each time.
local FULL_SIZE = "FullSize"
local function holdBubbles()
	while true do
		task.wait(BUBBLE_SECONDS)
		local eye = Workspace.CurrentCamera.CFrame.Position
		for _, bubble in ipairs(CollectionService:GetTagged(BUBBLE_TAG)) do
			local on = if bubble:IsA("BillboardGui") then bubble.Adornee else nil
			if on and on:IsA("BasePart") then
				local gui = bubble :: BillboardGui
				local kept = gui:GetAttribute(FULL_SIZE)
				local full: UDim2 = if typeof(kept) == "UDim2" then kept else gui.Size
				if kept == nil then
					gui:SetAttribute(FULL_SIZE, full)
				end
				local share = math.clamp((on.Position - eye).Magnitude / BUBBLE_NEAREST, 0.12, 1)
				local size = UDim2.fromScale(full.X.Scale * share, full.Y.Scale * share)
				if gui.Size ~= size then
					gui.Size = size
				end
			end
		end
	end
end

-- A referee's name tag makes way for the coach's words and name. The side referees sit nearer the camera than the coach, so
-- their tags were drawn over the end of his bubble all through the lift on a small screen (Studio 2026-12-25). Both live in
-- the lifter's own PlayerGui, with their bottom edge on a point over the head (server MeetFigures.seatTag).
local TAG_ROOM, TAG_SECONDS, TAG_CLEAR_SECONDS = 6, 0.1, 0.6
type Box = { left: number, right: number, top: number, bottom: number }
local function tagPoint(tag: BillboardGui): Vector2?
	local on = tag.Adornee
	if not tag.Enabled or on == nil or not on:IsA("BasePart") then
		return nil
	end
	local camera = Workspace.CurrentCamera
	local point = camera:WorldToViewportPoint(on.Position + camera.CFrame:VectorToWorldSpace(tag.StudsOffset))
	return if point.Z > 0 then Vector2.new(point.X, point.Y) else nil
end

-- THE COACH'S WORDS KEEP OUT OF THE MIDDLE while a lift is on. At Nationals he stands beside the stage's backdrop, which
-- cut his bubble in half ("Big lift. Le", Studio 2026-12-28), and the lift's own panel is in the middle too, over the words
-- of a coach behind the lifter (Local). A coach left of the middle has his bubble slid left until it clears it, one on the
-- right slid right; one behind the lifter has his words put away while the panel is up (he said them on the walk-out;
-- slid aside they were behind the next platform's screen).
-- (a phone's line about the weight, over the lift's panel, is wider)
local PHONE = UIStyle.isTouchOnly()
local MIDDLE_FROM, MIDDLE_TO, EDGE_ROOM = if PHONE then 0.28 else 0.33, if PHONE then 0.72 else 0.67, 6
local lifting, panelUp = false, false
-- Its own place is kept on the bubble (as FULL_SIZE is, and for the same reason): from a weak table it was forgotten, the
-- slid place became the new one, and the words crept 3,000 pixels off the screen (Studio 2026-12-28).
local HOME = "HomePlace"
local AWAY = -10000 -- (pixels up)
-- The LEAVE button's place on the screen while it shows (its slashes stick out to the left), or nil.
local LEAVE_SLASHES = 24
local function leaveBox(playerGui: Instance): Box?
	for _, name in ipairs({ "LocalMeet", "MockMeet" }) do
		local screen = playerGui:FindFirstChild(name)
		local button = screen and screen:FindFirstChild("Leave")
		if screen and screen:IsA("ScreenGui") and screen.Enabled and button and button:IsA("GuiObject") and button.Visible then
			local at, size, inset = button.AbsolutePosition, button.AbsoluteSize, GuiService:GetGuiInset()
			return { left = at.X - LEAVE_SLASHES, right = at.X + size.X, top = at.Y + inset.Y, bottom = at.Y + inset.Y + size.Y }
		end
	end
	return nil
end

-- How far (pixels) the bubble is slid now (nil: put away). `top` = the bubble's upper edge on the screen.
local function slideBubble(tag: BillboardGui, bubble: GuiObject, x: number, top: number, leave: Box?): number?
	local view = Workspace.CurrentCamera.ViewportSize.X
	local half, slide = tag.Size.X.Offset / 2, 0
	local left, right = x < view * MIDDLE_FROM, x > view * MIDDLE_TO
	local away = panelUp and not left and not right
	if lifting and left then
		slide = math.min(0, math.max(view * MIDDLE_FROM - (x + half), EDGE_ROOM - (x - half)))
	elseif lifting and right then
		slide = math.max(0, math.min(view * MIDDLE_TO - (x - half), view - EDGE_ROOM - (x + half)))
	elseif leave and top < leave.bottom and x + half > leave.left and x - half < leave.right then
		-- (after a lift: "Easy work!" was under the LEAVE button, overnight play test 2026-12-29)
		slide = leave.left - EDGE_ROOM - (x + half)
	end
	local kept = bubble:GetAttribute(HOME)
	local home: UDim2 = if typeof(kept) == "UDim2" then kept else bubble.Position
	if kept == nil then
		bubble:SetAttribute(HOME, home)
	end
	local phone = tag:FindFirstChild("Phone")
	local scale = if phone and phone:IsA("UIScale") then phone.Scale else 1
	local to = home + UDim2.fromOffset(math.round(slide / scale), if away then AWAY else 0)
	if slide ~= 0 or away then
		tag.ClipsDescendants = false
	end
	if bubble.Position ~= to then
		bubble.Position = to
	end
	return if away then nil else slide
end

local function refereesMakeWay()
	local clearSince: { [GuiObject]: number } = setmetatable({}, { __mode = "k" }) :: any
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	while true do
		task.wait(TAG_SECONDS)
		local taken: { Box } = {}
		local leave = leaveBox(playerGui)
		local referees: { BillboardGui } = {}
		for _, tag in ipairs(playerGui:GetChildren()) do
			if not tag:IsA("BillboardGui") then
				continue
			end
			if tag.Name == "RefereeTag" then
				table.insert(referees, tag)
			elseif tag.Name == "CoachTag" then
				local point, bubble, name = tagPoint(tag), tag:FindFirstChild("Bubble"), tag:FindFirstChild("Name")
				if point and bubble and bubble:IsA("GuiObject") and name and name:IsA("GuiObject") then
					local wide, tall = tag.Size.X.Offset, tag.Size.Y.Offset
					local share = tall / math.max(1, bubble.Size.Y.Offset + 34) -- (a phone's is made smaller)
					local half = name.Size.X.Offset * share / 2
					local slid = slideBubble(tag, bubble, point.X, point.Y - tall, leave)
					table.insert(taken, { left = point.X - half, right = point.X + half, top = point.Y - name.Size.Y.Offset * share, bottom = point.Y })
					if bubble.Visible and slid then
						table.insert(taken, { left = point.X + slid - wide / 2, right = point.X + slid + wide / 2, top = point.Y - tall,
							bottom = point.Y - tall + bubble.Size.Y.Offset * share })
					end
				end
			end
		end
		for _, tag in ipairs(referees) do
			local name, point = tag:FindFirstChild("Name"), tagPoint(tag)
			if name and name:IsA("GuiObject") and point then
				local half, tall = name.Size.X.Offset / 2 + TAG_ROOM, name.Size.Y.Offset + TAG_ROOM
				local covers = false
				for _, box in ipairs(taken) do
					covers = covers or (point.X - half < box.right and point.X + half > box.left
						and point.Y - tall < box.bottom and point.Y + TAG_ROOM > box.top)
				end
				if covers then
					clearSince[name] = nil
					name.Visible = false
				elseif not name.Visible then
					-- (a moment later, so it doesn't blink while the camera moves)
					clearSince[name] = clearSince[name] or os.clock()
					if os.clock() - clearSince[name] > TAG_CLEAR_SECONDS then
						name.Visible = true
					end
				end
			end
		end
	end
end

function MeetLensClear.start()
	task.spawn(holdBubbles)
	task.spawn(refereesMakeWay)
end

-- The phase of the meet the player is lifting in (nil: in none).
local lastPhase: string? = nil
function MeetLensClear.setPhase(phase: string?)
	if phase == "Choose" and lastPhase ~= "Choose" then
		-- (a moment later: the walk back's camera has let go by then)
		task.delay(0.15, turnToClear)
	elseif phase == "WeighIn" and lastPhase ~= "WeighIn" then
		-- (put down at their warm-up rack, the camera was behind the wall between the two rooms: a blank wall filled more
		-- than half of the first picture of a meet, play test 2026-12-29. Turned at once, no swing: they have only just come)
		turning += 1
		task.delay(0.1, turnToClear, 0)
	elseif phase ~= "Choose" then
		turning += 1
	end
	lastPhase = phase
	working = phase ~= nil and PHASES[phase] == true
	walkingOut = phase == "Ready"
	lifting = phase == "Lifting" or phase == "Result"
	panelUp = phase == "Lifting"
	-- (the weigh-in too: the coach is put down a moment after the lifter, right where the camera had just been turned to, and his
	-- back was the whole picture for the first 14 seconds of a meet, seen 2027-01-01. He fades; turning the camera once more
	-- made it swing to and fro while he was still moving)
	between = phase == "Choose" or phase == "Waiting" or phase == "WeighIn"
	if (working or between) and not started then
		started = true
		-- (after the cameras have moved)
		RunService:BindToRenderStep("MeetLensClear", Enum.RenderPriority.Camera.Value + 2, step)
	end
end

return MeetLensClear
