--!strict
--[[
	CinemaSmoother
	Client / World

	SMOOTH CAMERA IN EVERY CINEMATIC (user 2026-12-20, after watching a cutscene: "there is ALOT of camera angles
	switches. DO NOT HAVE SO MANY that looks so weird. Just have smooth camera movement, no sharp camera turns or
	changes. Smooth camera movement for all cinematics.").

	VERSION 2 (user 2026-12-20, after a Local meet with version 1: "it is smooth yes But terrible. You literally captured
	nothing about the character. The user is never the center of the users screen i literally saw the camera go inside
	the weights and that was the view for SECONDS" and "The user is supposed to be the center of attention when they are
	walking out"). Version 1 slid the whole camera in a straight line for about 3 seconds after every cut: the aim
	swung off the lifter, the line went through the rack, and the scenes (which move on from where the camera is) kept
	restarting the slide so it never arrived. Version 2:

	  * a glide is SHORT (GLIDE_MIN..GLIDE_MAX seconds, eased in and out) and always arrives exactly on the shot;
	  * during a glide the camera keeps LOOKING AT THE SUBJECT (the lifter when both shots show them, otherwise the
	    point both shots look at) and swings around it at a sensible distance, so the lifter stays in the middle;
	  * a glide never passes through anything: if the way round is blocked by something solid you can see (a rack,
	    plates, a wall, a person) it rises over it (RISES), and only when that is blocked too is it a straight cut; a
	    glide whose camera would end up inside something ends at once;
	  * the scenes always see their OWN last camera (put back before they run each frame), so their follow shots and
	    push-ins behave exactly as written and a follow shot stays centred on the lifter;
	  * steady moves (a slow push-in, a follow shot, a heavy-lift shake) are left exactly as the scene set them;
	  * the lens (FieldOfView) is eased during a glide, small lens changes pass straight through.

	The admin free camera (AdminFreecam) is left alone: it sets the camera attribute NO_SMOOTH while it flies.
	Tests: set the camera attribute CinemaSmoothDebug = true to print every glide and cut decision.

	Display only. PERFORMANCE: a few rays when a cut starts a glide, one ray a frame while gliding, only while a
	Scriptable camera is in use.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CinemaSmoother = {}

local NO_SMOOTH = "CinemaSmoothOff" -- camera attribute: true = leave the camera exactly as scripts set it
local CUT_DISTANCE = 1.5 -- studs in one frame: more than this is a cut
-- ... but more than this is a change of PLACE (a teleport to another hall): that stays a straight cut, or the glide
-- would fly across the map.
local PLACE_CHANGE = 60
local CUT_ANGLE = math.rad(12) -- turned more than this in one frame is a cut
local FOV_JUMP = 0.6 -- degrees: a lens change bigger than this in one frame is eased with the glide
-- How long a glide takes: short for a small move, longer (never more than GLIDE_MAX) for a big swing round.
local GLIDE_MIN, GLIDE_MAX = 0.7, 1.4 -- (0.45 at least read as a quick snap at the walk out, Studio 2026-12-20)
local GLIDE_PER_RADIAN = 0.25 -- extra seconds per radian swung round the subject
local GLIDE_PER_STUD = 0.012 -- extra seconds per stud moved
-- The lifter counts as the subject when both shots look within this of their upper body.
local SUBJECT_ANGLE = math.rad(28)
-- Two shots look at the same thing when their aims pass within this many studs of each other (in front of both).
local SAME_SUBJECT_GAP = 5
local SOLID_SEEN = 0.6 -- parts more see-through than this don't block a glide
local PATH_CHECKS = 6 -- points along a glide checked for a clear view of the subject before it starts
-- When the way round is blocked, the glide tries rising over it by these heights (studs at the middle of the glide).
local RISES = { 0, 3, 6 }
-- Camera attribute: true = print each glide decision (and what blocked it) to the Output, for tests.
local DEBUG = "CinemaSmoothDebug"

local started = false

local function angleBetween(a: CFrame, b: CFrame): number
	local dot = math.clamp(a.LookVector:Dot(b.LookVector), -1, 1)
	return math.acos(dot)
end

local function same(a: CFrame, b: CFrame): boolean
	return (a.Position - b.Position).Magnitude < 1e-3 and angleBetween(a, b) < 1e-3
end

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The nearest point to `p` on the ray from `origin` along `dir` (unit), never behind the origin.
local function nearestOnRay(origin: Vector3, dir: Vector3, p: Vector3): Vector3
	return origin + dir * math.max(0, (p - origin):Dot(dir))
end

-- The local lifter's upper body, or nil.
local function lifterPoint(): Vector3?
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root.Position + Vector3.new(0, 1.2, 0)
	end
	return nil
end

local function looksAt(cf: CFrame, p: Vector3): boolean
	local to = p - cf.Position
	if to.Magnitude < 0.5 then
		return false
	end
	return math.acos(math.clamp(cf.LookVector:Dot(to.Unit), -1, 1)) < SUBJECT_ANGLE
end

-- What both shots look at: the lifter if both show them, else the place both aims pass closest (in front of both).
local function subjectOf(from: CFrame, to: CFrame): Vector3?
	local lifter = lifterPoint()
	if lifter and looksAt(from, lifter) and looksAt(to, lifter) then
		return lifter
	end
	local d1, d2 = from.LookVector, to.LookVector
	local r = from.Position - to.Position
	local b = d1:Dot(d2)
	local denom = 1 - b * b
	if denom < 1e-4 then
		return nil -- the two shots look the same way side by side: no single subject
	end
	local d, e = d1:Dot(r), d2:Dot(r)
	local s = (b * e - d) / denom
	local t = (e - b * d) / denom
	if s < 1 or t < 1 or s > 80 or t > 80 then
		return nil
	end
	local p1, p2 = from.Position + d1 * s, to.Position + d2 * t
	if (p1 - p2).Magnitude > SAME_SUBJECT_GAP then
		return nil
	end
	return (p1 + p2) / 2
end

-- A ray test that ignores the local lifter and anything you can mostly see through.
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.RespectCanCollide = false

local function blocker(from: Vector3, to: Vector3): Instance?
	local offset = to - from
	if offset.Magnitude < 0.05 then
		return nil
	end
	local ignored: { Instance } = {}
	local character = Players.LocalPlayer.Character
	if character then
		table.insert(ignored, character)
	end
	for _ = 1, 6 do
		rayParams.FilterDescendantsInstances = ignored
		local hit = Workspace:Raycast(from, offset, rayParams)
		if hit == nil then
			return nil
		end
		if hit.Instance.Transparency < SOLID_SEEN then
			return hit.Instance
		end
		table.insert(ignored, hit.Instance)
	end
	return nil
end

-- Whether the camera point sits inside something solid you can see (people too, never the local lifter).
local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
local function insideSomething(p: Vector3): Instance?
	local character = Players.LocalPlayer.Character
	overlap.FilterDescendantsInstances = if character then { character } else {}
	for _, part in ipairs(Workspace:GetPartBoundsInRadius(p, 0.3, overlap)) do
		if part.Transparency < SOLID_SEEN then
			return part
		end
	end
	return nil
end

-- Where the camera is at `k` (0..1) of a glide from `fromPos` to `toPos`: round the subject when there is one
-- (turning the short way, distance and height blended), else straight.
local function glidePosition(fromPos: Vector3, toPos: Vector3, subject: Vector3?, k: number, rise: number): Vector3
	local up = Vector3.new(0, rise * math.sin(math.pi * k), 0)
	if subject == nil then
		return fromPos:Lerp(toPos, k) + up
	end
	local a, b = fromPos - subject, toPos - subject
	local aFlat, bFlat = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
	if aFlat.Magnitude < 0.3 or bFlat.Magnitude < 0.3 then
		return fromPos:Lerp(toPos, k) + up
	end
	local yawA = math.atan2(aFlat.X, aFlat.Z)
	local yawB = math.atan2(bFlat.X, bFlat.Z)
	local turn = (yawB - yawA + math.pi) % (2 * math.pi) - math.pi
	local yaw = yawA + turn * k
	local reach = aFlat.Magnitude + (bFlat.Magnitude - aFlat.Magnitude) * k
	local height = a.Y + (b.Y - a.Y) * k
	return subject + Vector3.new(math.sin(yaw) * reach, height, math.cos(yaw) * reach) + up
end

local function swing(fromPos: Vector3, toPos: Vector3, subject: Vector3?): number
	if subject == nil then
		return 0
	end
	local a, b = fromPos - subject, toPos - subject
	local aFlat, bFlat = Vector3.new(a.X, 0, a.Z), Vector3.new(b.X, 0, b.Z)
	if aFlat.Magnitude < 0.3 or bFlat.Magnitude < 0.3 then
		return 0
	end
	return math.acos(math.clamp(aFlat.Unit:Dot(bFlat.Unit), -1, 1))
end

-- What blocks the way of a glide (the view of the subject, or the camera's own way), or nil when it is clear.
local function wayBlocker(fromPos: Vector3, toPos: Vector3, subject: Vector3?, rise: number): Instance?
	local last = fromPos
	for i = 1, PATH_CHECKS - 1 do
		local p = glidePosition(fromPos, toPos, subject, i / PATH_CHECKS, rise)
		local hit = if subject then blocker(subject, p) else nil
		hit = hit or blocker(last, p) or insideSomething(p)
		if hit then
			return hit
		end
		last = p
	end
	return blocker(last, toPos)
end

function CinemaSmoother.start()
	if started then
		return
	end
	started = true
	local lastOut: CFrame? = nil -- what this wrote last frame
	local target: CFrame? = nil -- where the scene wants the camera (its own last camera)
	local targetBefore: CFrame? = nil -- the scene's camera the frame before that (how fast it was moving)
	local targetFov: number? = nil
	local lastFovOut: number? = nil
	local lastPlayerCam: CFrame? = nil -- the player's own camera before a cutscene took over
	local lastPlayerFov: number? = nil
	-- the glide in progress
	local gliding = false
	local glideFrom: CFrame = CFrame.identity
	local glideFov = 70
	local glideTime, glideLength = 0, GLIDE_MIN
	-- How fast the camera was already moving when the glide began, as a share (0..1) of the glide's own pace: a moving
	-- camera carries on at its speed instead of stopping dead and speeding up again (Studio 2026-12-20).
	local glideKick = 0
	local lastSpeed = 0 -- how fast what this wrote moved last frame (studs a second)
	local glideSubject: Vector3? = nil
	local glideFollowsLifter = false
	local glideRise = 0

	local function reset()
		lastOut, target, targetBefore, targetFov, lastFovOut, gliding = nil, nil, nil, nil, nil, false
		lastSpeed = 0
	end

	local function startGlide(from: CFrame, fromFov: number, to: CFrame): boolean
		if (to.Position - from.Position).Magnitude > PLACE_CHANGE then
			return false
		end
		local subject = subjectOf(from, to)
		local camera = Workspace.CurrentCamera
		local debug = camera ~= nil and camera:GetAttribute(DEBUG) == true
		local rise: number? = nil
		local stops: { string } = {}
		for _, height in ipairs(RISES) do
			local hit = wayBlocker(from.Position, to.Position, subject, height)
			if hit == nil then
				rise = height
				break
			end
			table.insert(stops, hit:GetFullName())
		end
		if rise == nil then
			if debug then
				print(string.format("[CinemaSmoother] CUT %.1f studs (subject %s): blocked by %s", (to.Position - from.Position).Magnitude,
					if subject then "yes" else "none", table.concat(stops, ", ")))
			end
			return false -- a cut beats a camera inside the rack
		end
		glideRise = rise :: number
		glideFrom, glideFov = from, fromFov
		glideSubject = subject
		local lifter = lifterPoint()
		glideFollowsLifter = subject ~= nil and lifter ~= nil and (subject - lifter).Magnitude < 1e-3
		glideTime = 0
		local distance = (to.Position - from.Position).Magnitude
		glideLength = math.clamp(GLIDE_MIN + swing(from.Position, to.Position, subject) * GLIDE_PER_RADIAN
			+ (to.Position - from.Position).Magnitude * GLIDE_PER_STUD, GLIDE_MIN, GLIDE_MAX)
		glideKick = math.clamp(lastSpeed * glideLength / math.max(distance, 0.1) / 2, 0, 1)
		gliding = true
		if debug then
			print(string.format("[CinemaSmoother] glide %.1f studs, swing %.0f deg, %.2f s, rise %d, subject %s", (to.Position - from.Position).Magnitude,
				math.deg(swing(from.Position, to.Position, subject)), glideLength, glideRise,
				if glideFollowsLifter then "lifter" elseif subject then "shared aim" else "none"))
		end
		return true
	end

	-- Before any scene runs: give the scenes back their own last camera, so they carry on from where THEY put it (not
	-- from the glide's in-between view). Only when nothing else moved the camera since this wrote it.
	RunService:BindToRenderStep("CinemaSmootherRestore", Enum.RenderPriority.First.Value, function()
		local camera = Workspace.CurrentCamera
		if camera == nil or lastOut == nil or target == nil then
			return
		end
		if camera.CameraType ~= Enum.CameraType.Scriptable or camera:GetAttribute(NO_SMOOTH) == true then
			return
		end
		if same(camera.CFrame, lastOut :: CFrame) then
			camera.CFrame = target :: CFrame
		end
		if targetFov and lastFovOut and math.abs(camera.FieldOfView - lastFovOut) < 1e-3 then
			camera.FieldOfView = targetFov
		end
	end)

	-- After every scene: what the scenes set is the shot; a cut becomes a short glide round the subject.
	RunService:BindToRenderStep("CinemaSmoother", Enum.RenderPriority.Last.Value, function(dt: number)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		if camera.CameraType ~= Enum.CameraType.Scriptable or camera:GetAttribute(NO_SMOOTH) == true then
			-- not a cutscene: remember the player's own view, to glide out of it when one starts
			if camera.CameraType ~= Enum.CameraType.Scriptable then
				lastPlayerCam = camera.CFrame
				lastPlayerFov = camera.FieldOfView
			end
			reset()
			return
		end
		local now = camera.CFrame
		local fovNow = camera.FieldOfView
		if lastOut == nil then
			-- a cutscene just started: glide in from the player's own view when that is near and clear
			target, targetFov = now, fovNow
			if lastPlayerCam then
				local cam = lastPlayerCam :: CFrame
				local away = (now.Position - cam.Position).Magnitude
				if away > CUT_DISTANCE or angleBetween(now, cam) > CUT_ANGLE then
					startGlide(cam, lastPlayerFov or fovNow, now)
				end
			end
		else
			local before = target :: CFrame
			local cut = false
			if not same(now, before) then
				-- A cut is a sudden change in how the scene's camera moves, not a fast move: a scene swinging the camera
				-- quickly but steadily was read as a cut every frame, each restarting the glide, so the camera stalled and
				-- then jumped (Studio 2026-12-20). So the jump is measured against where its last move would have taken it.
				local jump, turned = (now.Position - before.Position).Magnitude, angleBetween(now, before)
				if targetBefore then
					local prev = targetBefore :: CFrame
					jump = ((now.Position - before.Position) - (before.Position - prev.Position)).Magnitude
					turned = math.max(0, turned - angleBetween(before, prev))
				end
				if jump > CUT_DISTANCE or turned > CUT_ANGLE then
					cut = true
					-- a cut: glide from what is on screen now (mid-glide too), or cut straight when the way is blocked
					if not startGlide(lastOut :: CFrame, lastFovOut or fovNow, now) then
						gliding = false
					end
				end
			end
			-- (after a cut the new shot starts from standing still, or its first steady frame reads as another cut)
			targetBefore = if cut then now else before
			target = now
			if targetFov == nil or math.abs(fovNow - (targetFov :: number)) > 1e-3 then
				if not gliding and targetFov and math.abs(fovNow - targetFov) > FOV_JUMP then
					-- a lens jump on its own: ease it like a glide that stays in place
					glideFrom, glideFov, glideSubject, glideFollowsLifter = now, targetFov, nil, false
					glideTime, glideLength, gliding, glideRise, glideKick = 0, GLIDE_MIN, true, 0, 0
				end
				targetFov = fovNow
			end
		end

		local goal = target :: CFrame
		local goalFov = targetFov :: number
		local out, fovOut = goal, goalFov
		if gliding then
			glideTime += math.min(dt, 0.25)
			local t = math.clamp(glideTime / glideLength, 0, 1)
			-- eased in and out from standing still; from moving, straight off at its speed and eased out
			local k = ease(t) * (1 - glideKick) + (1 - (1 - t) * (1 - t)) * glideKick
			-- the lifter keeps walking during a glide: swing round where they are now
			local subject = glideSubject
			if glideFollowsLifter then
				subject = lifterPoint() or subject
			end
			local pos = glidePosition(glideFrom.Position, goal.Position, subject, k, glideRise)
			local aim: Vector3
			if subject then
				-- keep looking at the subject: blend each shot's own aim point nearest it
				local aimFrom = nearestOnRay(glideFrom.Position, glideFrom.LookVector, subject)
				local aimTo = nearestOnRay(goal.Position, goal.LookVector, subject)
				aim = aimFrom:Lerp(aimTo, k)
			else
				local reach = 10
				aim = (glideFrom.Position + glideFrom.LookVector * reach):Lerp(goal.Position + goal.LookVector * reach, k)
			end
			if (aim - pos).Magnitude > 0.05 then
				out = CFrame.lookAt(pos, aim, goal.UpVector)
			else
				out = CFrame.new(pos) * goal.Rotation
			end
			fovOut = glideFov + (goalFov - glideFov) * k
			-- arrived, or (the lifter walked into the way) the camera would be inside something: the shot itself
			local inside = if k < 1 then insideSomething(pos) else nil
			if k >= 1 or inside then
				if inside and camera:GetAttribute(DEBUG) == true then
					print("[CinemaSmoother] glide ended early: camera inside " .. inside:GetFullName())
				end
				gliding = false
				out, fovOut = goal, goalFov
			end
		end
		camera.CFrame = out
		camera.FieldOfView = fovOut
		if lastOut and dt > 0 then
			lastSpeed = (out.Position - (lastOut :: CFrame).Position).Magnitude / dt
		end
		lastOut = out
		lastFovOut = fovOut
	end)

	Players.LocalPlayer.CharacterAdded:Connect(reset)
end

CinemaSmoother.NoSmoothAttribute = NO_SMOOTH

return CinemaSmoother
