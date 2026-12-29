--!strict
--[[
	MeetChalkShot
	Client / Meet

	While the lifter chooses a weight at a Local meet they stand at the chalk stand
	chalking up (GAME_DESIGN §37.5, user 2026-11-06: "a clean animation where the
	lifter is seen putting on the chalk while waiting for attempt selection"). The
	server plays the animations (MeetChalk); on the lifter's own screen, this:
		- holds the camera side-on to the lifter, the stand and the coach, with them in
		  the clear part of the screen beside the choose panel (not while the coach's
		  ritual has it, State and up: MeetRitualShot)
		- puts a puff of chalk on each clap and slap, and plays their sounds

	Display only: it decides and saves nothing.

	PERFORMANCE: each frame while choosing, one camera move and one look at the
	playing animations. Two particle emitters, emitting only on a clap or slap, on
	this player's screen only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local MuscleMoveAnimations = require(Shared:WaitForChild("Config"):WaitForChild("MuscleMoveAnimations"))
local MockMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("MockMeetRemotes"))

local MeetCinema = require(script.Parent:WaitForChild("MeetCinema"))
local MeetCoachLook = require(script.Parent:WaitForChild("MeetCoachLook"))
local MeetShotGeometry = require(script.Parent:WaitForChild("MeetShotGeometry"))
local MeetCut = require(script.Parent:WaitForChild("MeetCut"))
local MeetLiftMoment = require(script.Parent:WaitForChild("MeetLiftMoment"))
local MeetSoundController = require(script.Parent:WaitForChild("MeetSoundController"))

local MeetChalkShot = {}

local SETTINGS = LocalMeetConfig.Chalk
local RENDER_NAME = "MeetChalkShot"
local PANEL_GUI, PANEL_NAME = "LocalMeet", "Action"

-- A moment in an animation's loop: a sound, and a puff of chalk or not.
type Moment = { at: number, sound: string, puff: boolean }
local LIFTER_MOMENTS: { Moment } = {
	{ at = SETTINGS.RubAt[1], sound = "ChalkRub", puff = false },
	{ at = SETTINGS.RubAt[2], sound = "ChalkRub", puff = false },
	{ at = SETTINGS.ClapAt[1], sound = "ChalkClap", puff = true },
	{ at = SETTINGS.ClapAt[2], sound = "ChalkClap", puff = true },
}
local COACH_MOMENTS: { Moment } = {
	{ at = SETTINGS.SlapAt[1], sound = "BackSlap", puff = true },
	{ at = SETTINGS.SlapAt[2], sound = "BackSlap", puff = true },
}

-- One figure's animation being followed: when its loop passes a moment, that moment happens.
type Follower = {
	figure: Model,
	id: string,
	moments: { Moment },
	lastTime: number,
	emitter: ParticleEmitter?,
	attachment: Attachment?,
}

-- A shot worked out (step), in the world, and what it was worked out for.
type Held = { root: Vector3, ahead: Vector3, coachIn: boolean, viewport: Vector2, panelEdge: number, fov: number, eye: Vector3, look: Vector3 }
-- The way in to it: which shot, when it began, the camera's place from the lifter then, where it looked, how much of the
-- way out from them is clear.
type Glide = { to: Held, at: number, from: Vector3, aim: Vector3, share: number, eye: Vector3, look: Vector3, done: boolean,
	turn: number, seconds: number }
type Run = {
	chalk: MockMeetRemotes.ChalkView,
	lifter: Follower?,
	coach: Follower?,
	-- The way from the stand out to the camera (the open side, unless your coach stands in the way there), when it is
	-- checked again, and the solid things round the stand (gathered once).
	solid: { BasePart }?,
	-- The shot as last worked out (step): held exactly until something that matters changes.
	held: Held?,
	glide: Glide?,
	-- Your coach walking up: where he was last, since when, and whether he has arrived and stopped.
	coachAt: Vector3?,
	coachSince: number?,
	coachStood: boolean?,
	-- He goes to the lifter's back (squat), not in front of them.
	onBack: boolean,
}
local run: Run? = nil

local function makeFollower(figure: Model?, id: string, moments: { Moment }, handName: string): Follower?
	if figure == nil then
		return nil
	end
	-- (the puff on the hand you see: your own coach's copy stands in for the platform's coach, MeetCoachLook)
	local shown = MeetCoachLook.shownAs(figure) or figure
	local hand = shown:FindFirstChild(handName)
	local attachment: Attachment? = nil
	local emitter: ParticleEmitter? = nil
	if hand and hand:IsA("BasePart") then
		local made = Instance.new("Attachment")
		made.Name = "ChalkPuff"
		made.Parent = hand
		attachment = made
		local puff = Instance.new("ParticleEmitter")
		puff.Texture = "rbxasset://textures/particles/smoke_main.dds"
		puff.Color = ColorSequence.new(Color3.fromRGB(245, 245, 240))
		puff.Enabled = false
		puff.LightInfluence = 0.3
		puff.Lifetime = NumberRange.new(0.5, 0.9)
		puff.Rate = 0
		puff.Speed = NumberRange.new(1.5, 3)
		puff.SpreadAngle = Vector2.new(180, 180)
		puff.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1.3) })
		puff.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
		puff.Parent = made
		emitter = puff
	end
	return { figure = figure, id = id, moments = moments, lastTime = 0, emitter = emitter, attachment = attachment }
end

local function follow(follower: Follower?)
	if follower == nil or not follower.figure.Parent then
		return
	end
	local humanoid = follower.figure:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		return
	end
	for _, track in ipairs(animator:GetPlayingAnimationTracks()) do
		local animation = track.Animation
		if animation and MuscleMoveAnimations.sameMove(animation.AnimationId, follower.id) then
			local now = track.TimePosition
			local last = follower.lastTime
			follower.lastTime = now
			for _, moment in ipairs(follower.moments) do
				-- Passed since the last frame; a loop that came round passes what lies past its end, or before now.
				local passed = if now >= last then last < moment.at and moment.at <= now else moment.at > last or moment.at <= now
				if passed then
					-- (Coach Squatavious jumps up and slaps HARD: the louder slap and twice the chalk, MeetCoachLook)
					local hard = moment.sound == "BackSlap" and MeetCoachLook.slapsHard(follower.figure)
					local attachment = follower.attachment
					if attachment then
						MeetSoundController.playAt(if hard then "BackSlapHard" else moment.sound, attachment.WorldPosition)
					end
					if moment.puff and follower.emitter then
						follower.emitter:Emit(SETTINGS.PuffParticles * (if hard then 2 else 1))
					end
				end
			end
			return
		end
	end
end

-- The chalk-up shot's framing (step): the group fills this share of the frame's half height / half width, from a camera
-- raised this much (radians), never nearer than FRAME_LEAST; the group's right edge stays this far (of the half width)
-- left of the choose panel; your coach counts as in the group within this far of the lifter.
local FRAME_SHARE = 0.85
local FRAME_PITCH = 0.12
local FRAME_LEAST = 5
local PANEL_MARGIN = 0.03
local COACH_IN_SHOT_STUDS = 7
-- The lifter stands at most this far off the screen's middle (of its half width) to keep the coach off the panels; and
-- nobody is further left than LEFT_EDGE. (It was -0.46, beside the standings panel; since the new meet panels,
-- 2026-12-20, there is only a strip at the top there.)
local OFF_MIDDLE = 0.1
local LEFT_EDGE = -0.92
-- Your coach has arrived when he hasn't moved for this long.
local COACH_STILL_SECONDS = 0.35
-- How long the camera takes to come round to the shot.
local GLIDE_SECONDS = 1.6
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
-- The camera attribute that turns off the cutscenes' smoothing (World/CinemaSmoother): this shot is smooth by itself.
local NO_SMOOTH = "CinemaSmoothOff"
local SHOT_MOVED = 2.5 -- studs: a shot worked out anew this far from the last one gets its own glide
-- The held shot is worked out again only when the lifter's root moves this far (studs).
local HOLD_MOVE = 0.75
-- How far round toward the lifter's front the camera turns from the open side (1 = 45 degrees).
local FRONT_TURN = 0.8
local TALK_TURN = 0.45
-- The coach's tag and speech bubble over his head (MeetFigures): studs up to their middle, and their height in pixels, for
-- when the tag itself isn't found.
local BUBBLE_UP, BUBBLE_PIXELS = 2.6, 130

-- How wide the clear part of the screen is, beside the docked choose panel.
local function clearWidth(viewport: Vector2): number
	local gui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	local screen = gui and gui:FindFirstChild(PANEL_GUI)
	local panel = screen and screen:FindFirstChild(PANEL_NAME)
	if panel and panel:IsA("GuiObject") and panel.Visible and panel.AnchorPoint.X > 0.9 then
		return math.clamp(panel.AbsolutePosition.X, viewport.X * 0.3, viewport.X)
	end
	return viewport.X
end

local function step(dt: number)
	local current = run
	if current == nil then
		return
	end
	follow(current.lifter)
	follow(current.coach)
	-- The coach's ritual has the camera (State and up, MeetRitualShot): only the puffs and sounds here.
	local camera = Workspace.CurrentCamera
	if MeetCinema.ritualCamera then
		camera:SetAttribute(NO_SMOOTH, nil)
		return
	end
	if camera:GetAttribute(NO_SMOOTH) ~= true then
		camera:SetAttribute(NO_SMOOTH, true)
	end
	local viewport = camera.ViewportSize
	local out = current.chalk.out
	local shown = current.coach and MeetCoachLook.shownAs(current.coach.figure)
	local character = Players.LocalPlayer.Character
	-- (three-quarters from in front on the open side, not side on: side on the lifter and the coach at their back stood
	-- side by side across the frame, too wide to come close beside the choose panel)
	local facing = character and character:FindFirstChild("HumanoidRootPart")
	if facing and facing:IsA("BasePart") then
		local front = Vector3.new(facing.CFrame.LookVector.X, 0, facing.CFrame.LookVector.Z)
		if front.Magnitude > 0.1 then
			-- (your coach in front of them, talking: side on to the two, just enough from in front that the lifter's face shows,
			-- so they face each other across the frame. Turned as far to the lifter's front as on squat he stood nearer the
			-- lens, his back over their face, bench, Studio 2026-12-20)
			local turn = if current.onBack then FRONT_TURN else TALK_TURN
			out = (Vector3.new(out.X, 0, out.Z).Unit + front.Unit * turn).Unit
		end
	end
	local head = character and character:FindFirstChild("Head")
	local chest = character and character:FindFirstChild("UpperTorso")
	--[[
		BOTH WHOLE, YOUR LIFTER IN THE MIDDLE, AND STILL (user 2026-12-20, at Local meets: "while waiting for the weight to
		be picked, i notice the camera keeps moving like slightly and its weird", "the camera is not centered on the user
		still", then "coach is too close, cam keeps moviing with the lifter, cant even see the coach cam too close"):
		  * the lifter is the middle of the screen, and the lifter AND the coach are whole in the frame, clear of the
		    choose panel: the camera goes back as far as that takes (`fit`), the lifter at most OFF_MIDDLE off the middle;
		  * the shot is worked out ONCE, with room for the coach where he is about to stand (`coachAt`), and then stands
		    still in the world. It is worked out again only when the coach has stopped somewhere it doesn't show whole, the
		    lifter has walked HOLD_MOVE studs, or the screen or panel changed size: never for an arm, a clap or a slap.
	]]
	-- The corners of `model`'s own body parts, as if its root stood at `place` (nil: where it is). (Its real outline: the
	-- one box round everything stood the camera so far back the lifter was 29% of the screen's height.)
	local function bodyKeys(model: Model?, place: CFrame?): { Vector3 }
		local found: { Vector3 } = {}
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if model == nil or root == nil or not root:IsA("BasePart") then
			return found
		end
		local move = if place then place * root.CFrame:Inverse() else CFrame.identity
		for _, name in ipairs(MeetShotGeometry.BodyParts) do
			local piece = model:FindFirstChild(name)
			if piece and piece:IsA("BasePart") then
				local frame, half = move * piece.CFrame, piece.Size / 2
				for _, sx in ipairs({ -1, 1 }) do
					for _, sy in ipairs({ -1, 1 }) do
						for _, sz in ipairs({ -1, 1 }) do
							table.insert(found, frame * Vector3.new(half.X * sx, half.Y * sy, half.Z * sz))
						end
					end
				end
			end
		end
		return found
	end
	local lifterRoot = character and character:FindFirstChild("HumanoidRootPart")
	local rootAt = if lifterRoot and lifterRoot:IsA("BasePart") then lifterRoot.Position else current.chalk.at
	-- The coach counts once he is near and has stood still for COACH_STILL_SECONDS (not while he walks up).
	local shownRoot = shown and shown:FindFirstChild("HumanoidRootPart")
	if not current.coachStood and shownRoot and shownRoot:IsA("BasePart") then
		local at = shownRoot.Position
		if current.coachAt == nil or (at - current.coachAt :: Vector3).Magnitude > 0.05 then
			current.coachAt, current.coachSince = at, os.clock()
		elseif os.clock() - (current.coachSince or 0) > COACH_STILL_SECONDS and (at - rootAt).Magnitude < COACH_IN_SHOT_STUDS then
			current.coachStood = true
		end
	end
	local coachIn = current.coachStood == true and shown ~= nil
	local panelEdge = clearWidth(viewport) / viewport.X * 2 - 1 - PANEL_MARGIN
	local tanV = math.tan(math.rad(camera.FieldOfView / 2))
	local tanH = tanV * viewport.X / math.max(viewport.Y, 1)
	-- How far `keys` reach on the screen from `frame` (-1..1 each way): left, right, low, high.
	local function reachOf(frame: CFrame, keys: { Vector3 }): (number, number, number, number)
		local left, right, low, high = math.huge, -math.huge, math.huge, -math.huge
		for _, key in ipairs(keys) do
			local q = frame:PointToObjectSpace(key)
			local depth = math.max(-q.Z, 0.5)
			local x, y = q.X / depth / tanH, q.Y / depth / tanV
			left, right, low, high = math.min(left, x), math.max(right, x), math.min(low, y), math.max(high, y)
		end
		return left, right, low, high
	end
	-- (which way they face: they turn to the stand only once they are there, and the shot goes by it)
	local ahead = if lifterRoot and lifterRoot:IsA("BasePart") then lifterRoot.CFrame.LookVector else -out
	ahead = Vector3.new(ahead.X, 0, ahead.Z)
	ahead = if ahead.Magnitude > 1e-3 then ahead.Unit else -out
	local held = current.held
	local again = held == nil or (rootAt - held.root).Magnitude > HOLD_MOVE or held.ahead:Dot(ahead) < 0.97 or held.viewport ~= viewport
		or math.abs(held.panelEdge - panelEdge) > 0.02 or math.abs(held.fov - camera.FieldOfView) > 0.01
	if held and coachIn and not held.coachIn then
		-- He has arrived. Whole in the shot, and off the panel, as expected? Then it stays exactly as it is.
		held.coachIn = true
		local left, right, low, high = reachOf(CFrame.lookAt(held.eye, held.look), bodyKeys(shown))
		again = again or left < -0.97 or right > panelEdge + PANEL_MARGIN or low < -0.97 or high > 0.97
	end
	if again then
		local lifterAt = MeetShotGeometry.bodyBox(character)
		local middle = if lifterAt then lifterAt.Position else current.chalk.at
		local lifterKeys = bodyKeys(character)
		if #lifterKeys == 0 then
			table.insert(lifterKeys, current.chalk.at)
		end
		-- Where the coach stands, or is about to: behind them on the camera's side on squat (MeetCoachLook's back slap),
		-- else across the stand from them, talking.
		local function coachAt(way: Vector3): CFrame
			local across = ahead:Cross(Vector3.yAxis)
			local side = if way:Dot(across) > 0 then 1 else -1
			local height = if shownRoot and shownRoot:IsA("BasePart") then shownRoot.Position.Y else rootAt.Y
			local here = Vector3.new(rootAt.X, height, rootAt.Z)
			if current.onBack then
				return MeetCoachLook.backPlace(current.coach and current.coach.figure, here, ahead, side)
			end
			return CFrame.lookAt(here + ahead * SETTINGS.CoachFrontAheadStuds, here)
		end
		-- The camera and what it looks at, from `way`: back until everyone fits.
		-- (his speech bubble too: it was cut off by the top of the screen, deadlift, Studio 2026-12-20)
		local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
		local tag = playerGui and playerGui:FindFirstChild("CoachTag")
		local bubbleUp = if tag and tag:IsA("BillboardGui") then tag.StudsOffset.Y else BUBBLE_UP
		local bubbleTall = (if tag and tag:IsA("BillboardGui") then tag.Size.Y.Offset else BUBBLE_PIXELS) / math.max(viewport.Y, 1)
		local shownHead = shown and shown:FindFirstChild("Head")
		local function fit(way: Vector3): (Vector3, Vector3)
			local keys = table.clone(lifterKeys)
			local place = if coachIn then nil else coachAt(way)
			for _, key in ipairs(bodyKeys(shown, place)) do
				table.insert(keys, key)
			end
			local bubble: Vector3? = nil
			if shownHead and shownHead:IsA("BasePart") and shownRoot and shownRoot:IsA("BasePart") then
				local at = shownHead.Position
				if place then
					at = place * shownRoot.CFrame:PointToObjectSpace(at)
				end
				bubble = at + Vector3.new(0, bubbleUp, 0)
			end
			local level = Vector3.new(way.X, 0, way.Z).Unit
			local back = (level * math.cos(FRAME_PITCH) + Vector3.yAxis * math.sin(FRAME_PITCH)).Unit
			local eye, look = middle, middle
			for step = 0, 40 do
				local distance = FRAME_LEAST + step * 0.5
				local frame = CFrame.lookAt(middle + back * distance, middle)
				local left, right, low, high = reachOf(frame, keys)
				-- (off the choose panel on the right, inside the screen on the left, else the lifter in the very middle)
				local across = if panelEdge < right then panelEdge - right elseif left < LEFT_EDGE then LEFT_EDGE - left else 0
				-- up or down: everyone in the middle, moved up as far as the bubble's top needs, their feet still in
				local lift = (low + high) / 2
				local bubbleFits = true
				if bubble then
					local _, _, _, middleOfIt = reachOf(frame, { bubble })
					local least, most = middleOfIt + bubbleTall - 0.92, low + 0.96
					bubbleFits = least <= most
					lift = math.clamp(lift, math.min(least, most), most)
				end
				local shift = frame.RightVector * (-across * distance * tanH) + frame.UpVector * (lift * distance * tanV)
				eye, look = frame.Position + shift, middle + shift
				if math.abs(across) <= OFF_MIDDLE and left + across >= LEFT_EDGE - 1e-3 and right + across <= panelEdge + 1e-3
					and (high - low) / 2 <= FRAME_SHARE and bubbleFits then
					break
				end
			end
			return eye, look
		end
		-- From the open side, unless your coach stands between it and the lifter (the gym owner hid them at a Local meet,
		-- Studio 2026-12-18) or something solid does: then the first way round where neither happens.
		if head and head:IsA("BasePart") and chest and chest:IsA("BasePart") then
			if current.solid == nil then
				current.solid = MeetShotGeometry.solidNear(current.chalk.at, 16, head.Position.Y - 4.5)
			end
			local solid = current.solid or {}
			local function clear(way: Vector3): boolean
				local eye = fit(way)
				if MeetShotGeometry.insideAny(solid, eye, 0.5) or MeetShotGeometry.lineHitsParts(solid :: { any }, eye, head.Position) then
					return false
				end
				return not coachIn or not (MeetShotGeometry.lineHits(shown :: Model, eye, head.Position)
					or MeetShotGeometry.lineHits(shown :: Model, eye, chest.Position))
			end
			for _, degrees in ipairs({ 0, 20, -20, 40, -40, 180, 160, -160 }) do
				local way = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(out)
				if clear(way) then
					out = way
					break
				end
			end
		end
		local eye, look = fit(out)
		MeetCoachLook.setShotWay(eye - rootAt)
		-- (SKIP on the walk back comes straight to this shot: MeetLiftMoment.homeNow)
		MeetLiftMoment.standShot = { root = rootAt, eye = eye, look = look }
		held = { root = rootAt, ahead = ahead, coachIn = coachIn, viewport = viewport, panelEdge = panelEdge, fov = camera.FieldOfView,
			eye = eye, look = look }
		current.held = held
	end
	local still = held :: Held
	local goal = CFrame.lookAt(still.eye, still.look)
	-- THE WAY IN: from where the camera is, round the lifter to the shot, looking at them, in GLIDE_SECONDS; tucked in close
	-- to them past a wall. (Straight there, it met the wall between the platforms and the chalk stands as a new round
	-- opened, and snapped the rest of the way, 10 studs and 44 degrees in a frame, Studio 2026-12-20.) Then dead still.
	local chestAt = rootAt + Vector3.new(0, 1.5, 0)
	-- (The shot worked out anew somewhere else with the glide well on its way: a new glide from here. Drifting its end over,
	-- the camera raced 12 studs in a quarter of a second after a missed squat, Studio 2026-12-23.)
	local under = current.glide
	local moved = under ~= nil and under.to ~= still and (under.done or ((under.eye - still.eye).Magnitude > SHOT_MOVED
		and os.clock() - under.at > under.seconds * 0.35))
	if under == nil or moved then
		local cf = camera.CFrame
		current.glide = { to = still, at = os.clock(), from = cf.Position - chestAt, share = 1, done = false,
			eye = still.eye, look = still.look,
			aim = cf.Position + cf.LookVector * math.max(1, (chestAt - cf.Position):Dot(cf.LookVector)), turn = 0, seconds = GLIDE_SECONDS }
		-- Round the side your coach isn't on: going past him his back filled the screen as the bench's choosing opened
		-- (Studio 2026-12-20). (Where he is about to stand, if he isn't there yet.)
		local function yaw(v: Vector3): number
			return math.atan2(v.X, v.Z)
		end
		local start = yaw(cf.Position - chestAt)
		local turn = (yaw(still.eye - chestAt) - start + math.pi) % (2 * math.pi) - math.pi
		local coachRoot = shown and shown:FindFirstChild("HumanoidRootPart")
		if coachRoot and coachRoot:IsA("BasePart") then
			local at = if coachIn then coachRoot.Position
				elseif current.onBack then MeetCoachLook.backPlace(current.coach and current.coach.figure, rootAt, ahead,
					if out:Dot(ahead:Cross(Vector3.yAxis)) > 0 then 1 else -1).Position
				else rootAt + ahead * SETTINGS.CoachFrontAheadStuds
			local toCoach = (yaw(at - chestAt) - start + math.pi) % (2 * math.pi) - math.pi
			local passes = toCoach * turn > 0 and math.abs(toCoach) < math.abs(turn)
			-- (not all the way round for a small move, where he is hardly passed)
			if passes and math.abs(turn) > math.rad(100) then
				turn -= (if turn > 0 then 2 else -2) * math.pi
			end
		end
		current.glide.turn = turn
		current.glide.seconds = math.max(GLIDE_SECONDS, math.abs(math.deg(turn)) / 62)
	end
	local glide = current.glide :: Glide
	-- (the screen is dark, a SKIP on the walk back: straight to the shot, no way in to see)
	if MeetCut.isDark() then
		glide.done = true
		glide.eye, glide.look = still.eye, still.look
	end
	-- (the shot worked out again on the way there, as they walk up: the same glide carries on, its end drifting over)
	glide.to = still
	local near = 1 - math.exp(-6 * dt)
	glide.eye, glide.look = glide.eye:Lerp(still.eye, near), glide.look:Lerp(still.look, near)
	local since = os.clock() - glide.at
	local t = math.clamp(since / glide.seconds, 0, 1)
	local k = t * t * (3 - 2 * t)
	if glide.done or (t >= 1 and (glide.eye - still.eye).Magnitude < 0.01 and (glide.share > 0.995 or since > glide.seconds * 3)) then
		glide.done = true
		camera.CFrame = goal
	else
		local offset = MeetLiftMoment.orbitLerp(glide.from, glide.eye - chestAt, k, glide.turn)
		wallParams.FilterDescendantsInstances = if character then { character } else {}
		local free = MeetLiftMoment.clearOfWalls(chestAt, chestAt + offset, wallParams)
		local share = (free - chestAt).Magnitude / math.max(offset.Magnitude, 0.01)
		-- (in fast, out slowly, never so fast that it reads as a cut)
		local change = (share - glide.share) * (1 - math.exp(-(if share < glide.share then 22 else 5) * dt))
		local most = 40 * dt / math.max(offset.Magnitude, 0.5)
		glide.share += math.clamp(change, -most, most)
		camera.CFrame = CFrame.lookAt(chestAt + offset * glide.share, glide.aim:Lerp(glide.look, k))
	end
end

local function clearFollower(follower: Follower?)
	if follower and follower.attachment then
		follower.attachment:Destroy()
	end
end

-- The camera goes back on the player when `restore` (false: the lift's own shot takes it straight over).
function MeetChalkShot.stop(restore: boolean)
	local current = run
	if current == nil then
		return
	end
	run = nil
	RunService:UnbindFromRenderStep(RENDER_NAME)
	Workspace.CurrentCamera:SetAttribute(NO_SMOOTH, nil)
	MeetCoachLook.setShotWay(nil)
	clearFollower(current.lifter)
	clearFollower(current.coach)
	if restore then
		local camera = Workspace.CurrentCamera
		local humanoid = Players.LocalPlayer.Character and Players.LocalPlayer.Character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
		camera.CameraType = Enum.CameraType.Custom
	end
end

-- Every state of the meet the player is lifting in (LocalMeetController).
function MeetChalkShot.onState(state: MockMeetRemotes.MeetState)
	local chalk = state.chalk
	if chalk == nil then
		MeetChalkShot.stop(state.phase ~= "Ready")
		return
	end
	if run then
		run.chalk = chalk
		return
	end
	-- Anything left of the last lift's camera ends now.
	MeetLiftMoment.stop(false)
	run = {
		chalk = chalk,
		lifter = makeFollower(Players.LocalPlayer.Character, SETTINGS.LifterAnimationId, LIFTER_MOMENTS, "LeftHand"),
		coach = makeFollower(chalk.coach, SETTINGS.CoachBackAnimationId, COACH_MOMENTS, "RightHand"),
		onBack = state.lift == "Squat",
	}
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, step)
end

return MeetChalkShot
