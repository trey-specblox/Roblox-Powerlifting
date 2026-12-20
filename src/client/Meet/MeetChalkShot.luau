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

type Run = {
	chalk: MockMeetRemotes.ChalkView,
	lifter: Follower?,
	coach: Follower?,
	-- The way from the stand out to the camera (the open side, unless your coach stands in the way there), when it is
	-- checked again, and the solid things round the stand (gathered once).
	way: Vector3?,
	wayCheckAt: number?,
	solid: { BasePart }?,
	-- The shot as last worked out (step): held exactly until something that matters changes.
	held: { root: Vector3, way: Vector3, coachIn: boolean, viewport: Vector2, fov: number, eye: Vector3, look: Vector3 }?,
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
local PANEL_MARGIN = 0.06
local COACH_IN_SHOT_STUDS = 7
-- The lifter alone fills this share of the frame's half height (and of the clear part's half width): room round them
-- for your coach beside them (0.85, the old group's share, cut their head off with the coach looming, Studio 2026-12-20).
local LIFTER_SHARE = 0.6
-- The held shot is worked out again only when the lifter's root moves this far (studs).
local HOLD_MOVE = 0.75
-- How far round toward the lifter's front the camera turns from the open side (1 = 45 degrees).
local FRONT_TURN = 0.8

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
	if MeetCinema.ritualCamera then
		return
	end
	local camera = Workspace.CurrentCamera
	local viewport = camera.ViewportSize
	local shot = SETTINGS.Shot
	local out = current.chalk.out
	local shown = current.coach and MeetCoachLook.shownAs(current.coach.figure)
	local character = Players.LocalPlayer.Character
	-- (three-quarters from in front on the open side, not side on: side on the lifter and the coach at their back stood
	-- side by side across the frame, too wide to come close beside the choose panel)
	local facing = character and character:FindFirstChild("HumanoidRootPart")
	if facing and facing:IsA("BasePart") then
		local front = Vector3.new(facing.CFrame.LookVector.X, 0, facing.CFrame.LookVector.Z)
		if front.Magnitude > 0.1 then
			out = (Vector3.new(out.X, 0, out.Z).Unit + front.Unit * FRONT_TURN).Unit
		end
	end
	local head = character and character:FindFirstChild("Head")
	local chest = character and character:FindFirstChild("UpperTorso")
	--[[
		FRAMED FROM WHAT IT MUST SHOW (user 2026-12-19, on the gym owner's chalking: "the wait thing is too far out, and not
		centered on the lifters screen"; it stood a fixed 10 studs back, x1.4 for the gym owner, with the group 58% across
		the space left of the panel): the lifter and your coach (when he is near), head to feet and side to side, fill
		FRAME_SHARE of the screen's height and width from the chosen side, centred; moved sideways only as far as keeps them
		clear of the choose panel on the right.
	]]
	--[[
		YOUR LIFTER IN THE MIDDLE, AND STILL (user 2026-12-20, at a Local meet: "while waiting for the weight to be picked,
		i notice the camera keeps moving like slightly and its weird" and "The user is supposed to be the center of
		attention"). The shot used to centre the lifter AND the coach as a pair (the lifter well off to one side) and was
		framed again every frame from the moving arms, so it crept in and out with every clap. Now:
		  * the lifter's body fills the clear part of the screen (left of the choose panel), in its middle; your coach
		    beside them is in the shot as far as he fits;
		  * the framing is worked out once and then held exactly (moving only with the lifter's root), and only worked out
		    again when the lifter really moves, the way round changes, the coach comes or goes, or the screen changes.
	]]
	local function boxKeys(model: Model?): { Vector3 }
		local found: { Vector3 } = {}
		local at, size = MeetShotGeometry.bodyBox(model)
		if at and size then
			for _, sx in ipairs({ -0.5, 0.5 }) do
				for _, sy in ipairs({ -0.5, 0.5 }) do
					table.insert(found, at * Vector3.new(size.X * sx, size.Y * sy, 0))
				end
			end
		end
		return found
	end
	local lifterRoot = character and character:FindFirstChild("HumanoidRootPart")
	local shownRoot = shown and shown:FindFirstChild("HumanoidRootPart")
	local coachIn = shown ~= nil and shownRoot ~= nil and shownRoot:IsA("BasePart") and lifterRoot ~= nil and lifterRoot:IsA("BasePart")
		and ((shownRoot :: BasePart).Position - (lifterRoot :: BasePart).Position).Magnitude < COACH_IN_SHOT_STUDS
	local lifterAt = MeetShotGeometry.bodyBox(character)
	local middle = if lifterAt then lifterAt.Position else current.chalk.at
	local panelEdge = clearWidth(viewport) / viewport.X * 2 - 1 - PANEL_MARGIN
	-- the clear part of the screen: from its left edge (-1) to the panel's edge; its middle, and its half width
	local clearMiddle = (panelEdge - 1) / 2
	local clearHalf = (panelEdge + 1) / 2
	local function keysFor(way: Vector3): { Vector3 }
		-- the lifter alone (your coach beside them is in the shot as far as he fits: fitting him on both sides stood the
		-- camera so far back the lifter was small and half behind him, Studio 2026-12-20)
		local keys = boxKeys(character)
		if #keys == 0 then
			table.insert(keys, current.chalk.at)
		end
		return keys
	end
	local function framed(way: Vector3): (Vector3, number)
		local level = Vector3.new(way.X, 0, way.Z).Unit
		local back = (level * math.cos(FRAME_PITCH) + Vector3.yAxis * math.sin(FRAME_PITCH)).Unit
		return MeetShotGeometry.frameKeys(keysFor(way), back, camera.FieldOfView, FRAME_LEAST, LIFTER_SHARE * clearHalf, LIFTER_SHARE, 0, 0)
	end
	-- From the open side, unless your coach stands between it and the lifter (the gym owner hid them at a Local meet,
	-- Studio 2026-12-18): then the first way round (a little turned, then the far side) where he hides neither their
	-- head nor chest and nothing solid stands in the way. Kept while it works; looked at twice a second.
	if shown and head and head:IsA("BasePart") and chest and chest:IsA("BasePart") then
		local now = os.clock()
		if current.way == nil or now >= (current.wayCheckAt or 0) then
			current.wayCheckAt = now + 0.5
			if current.solid == nil then
				current.solid = MeetShotGeometry.solidNear(current.chalk.at, 12, head.Position.Y - 4.5)
			end
			local solid = current.solid or {}
			local function clear(way: Vector3): boolean
				local aim, distance = framed(way)
				local level = Vector3.new(way.X, 0, way.Z).Unit
				local eye = aim + (level * math.cos(FRAME_PITCH) + Vector3.yAxis * math.sin(FRAME_PITCH)).Unit * distance
				return not MeetShotGeometry.lineHits(shown :: Model, eye, head.Position)
					and not MeetShotGeometry.lineHits(shown :: Model, eye, chest.Position)
					and not MeetShotGeometry.insideAny(solid, eye, 0.5)
					and not MeetShotGeometry.lineHitsParts(solid :: { any }, eye, head.Position)
			end
			if current.way == nil or not clear(current.way :: Vector3) then
				local chosen = out
				for _, degrees in ipairs({ 0, 20, -20, 40, -40, 180, 160, -160 }) do
					local way = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(out)
					if clear(way) then
						chosen = way
						break
					end
				end
				current.way = chosen
			end
		end
		out = current.way :: Vector3
	end
	local rootAt = if lifterRoot and lifterRoot:IsA("BasePart") then lifterRoot.Position else current.chalk.at
	local held = current.held
	local eye: Vector3, look: Vector3
	if held and (rootAt - held.root).Magnitude < HOLD_MOVE and held.way:Dot(out) > 0.9995 and held.coachIn == coachIn
		and held.viewport == viewport and math.abs(held.fov - camera.FieldOfView) < 0.01 then
		-- nothing that matters has changed: exactly the same shot (it moves only with the lifter's root)
		eye, look = rootAt + held.eye, rootAt + held.look
	else
		local distance
		look, distance = framed(out)
		local level = Vector3.new(out.X, 0, out.Z).Unit
		eye = look + (level * math.cos(FRAME_PITCH) + Vector3.yAxis * math.sin(FRAME_PITCH)).Unit * distance
		-- The lifter in the middle of the clear part (moved sideways, not turned).
		local frame = CFrame.lookAt(eye, look)
		local tanH = math.tan(math.rad(camera.FieldOfView / 2)) * viewport.X / math.max(viewport.Y, 1)
		local q = frame:PointToObjectSpace(middle)
		local depth = math.max(-q.Z, 0.5)
		local shift = frame.RightVector * (q.X / depth / tanH - clearMiddle) * depth * tanH
		eye += shift
		look += shift
		current.held = { root = rootAt, way = out, coachIn = coachIn, viewport = viewport, fov = camera.FieldOfView,
			eye = eye - rootAt, look = look - rootAt }
	end
	camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(eye, look), 1 - math.exp(-shot.Rate * dt))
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
	}
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Scriptable
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, step)
end

return MeetChalkShot
