--!strict
--[[
	CoatSway
	Client / World

	SWINGS THE SKIRTS OF LONG COATS (server Economy/MuscleCoat). A coat's skirt hangs on ten joints in the hips' piece,
	five round the body and two down (tag "MuscleGearSway"). Every frame each one is a small weight on a spring:
		it hangs straight down in the world however the hips lean,
		it trails behind when the wearer moves and swings past when they stop,
		it is pushed out by a leg coming forward (or back) under it, so a knee never comes through the cloth,
		it stirs a little when nothing happens.
	Looks only: every screen does it for the coats it can see; nothing is sent. A coat further than FAR is left hanging.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAG = "MuscleGearSway"
local FAR = 70 -- (150 until 2026-12-30)
local STIFF, DAMP = 62, 8.5 -- the spring (per second squared, per second): swings past once, then settles
local TRAIL = 0.050 -- radians for every stud a second it moves
local OUT_MOST, IN_MOST = 1.05, 0.10 -- radians a level may stand out, and lean in
local LEG_ROOM = 0.06 -- radians the cloth is kept off a leg
local KNEE_ROOM = 0.28 -- studs the cloth is kept off a bent knee (the sleeve on it, and a little air)

type Joint = { bone: Bone, at: Vector3, out: Vector3, axis: Vector3, angle: number, speed: number, seed: number }
type Coat = { hips: BasePart, last: Vector3?, velocity: Vector3, upper: { Joint }, lower: { Joint }, ready: boolean }

local CoatSway = {}
local coats: { [BasePart]: Coat } = {}
local started = false

local function add(instance: Instance)
	local hips = instance.Parent
	if not (instance:IsA("Bone") and hips and hips:IsA("BasePart")) then
		return
	end
	local coat = coats[hips]
	if coat == nil then
		coat = { hips = hips, last = nil, velocity = Vector3.zero, upper = {}, lower = {}, ready = false }
		coats[hips] = coat
	end
	local out = instance:GetAttribute("SwayOut")
	if typeof(out) ~= "Vector3" or out.Magnitude < 0.01 then
		return
	end
	local list = if instance:GetAttribute("SwayLevel") == 2 then coat.lower else coat.upper
	table.insert(list, { bone = instance, at = instance.CFrame.Position, out = out.Unit, axis = (-Vector3.yAxis):Cross(out.Unit).Unit,
		angle = 0, speed = 0, seed = math.atan2(out.X, out.Z) })
	-- (each knee joint under its own hip joint)
	local function byWay(a: Joint, b: Joint): boolean
		return a.seed < b.seed
	end
	table.sort(coat.upper, byWay)
	table.sort(coat.lower, byWay)
	coat.ready = #coat.upper == #coat.lower
end

local function remove(instance: Instance)
	for hips, coat in pairs(coats) do
		for _, list in ipairs({ coat.upper, coat.lower }) do
			for i = #list, 1, -1 do
				if list[i].bone == instance then
					table.remove(list, i)
				end
			end
		end
		coat.ready = #coat.upper == #coat.lower
		if #coat.upper == 0 and #coat.lower == 0 then
			coats[hips] = nil
		end
	end
end

-- The angle a limb's line leans out toward `out`, from straight down (hips' frame).
local function lean(line: Vector3, out: Vector3): number
	return math.atan2(line:Dot(out), math.max(-line.Y, 0.05))
end

-- A joint's angle pulled toward `to` (small steps, so a slow frame never throws it).
local function pull(joint: Joint, to: number, stiff: number, damp: number, dt: number)
	local parts = math.clamp(math.ceil(dt * 90), 1, 6)
	local h = math.min(dt, 0.066) / parts
	for _ = 1, parts do
		joint.speed += ((to - joint.angle) * stiff - joint.speed * damp) * h
		joint.angle += joint.speed * h
	end
end

local function step(coat: Coat, dt: number, now: number)
	local hips = coat.hips
	local body = hips.Parent
	local here = hips.Position
	local moved = if coat.last then (here - coat.last) / dt else Vector3.zero
	coat.last = here
	if moved.Magnitude > 70 then -- (moved in one go: a teleport is no wind)
		moved = Vector3.zero
	end
	coat.velocity = coat.velocity:Lerp(moved, 1 - math.exp(-dt * 12))
	local wind = hips.CFrame:VectorToObjectSpace(coat.velocity)
	local down = hips.CFrame:VectorToObjectSpace(-Vector3.yAxis)
	local thighs: { { any } } = {}
	if body then
		for _, side in ipairs({ "Left", "Right" }) do
			local upper, lower = body:FindFirstChild(side .. "UpperLeg"), body:FindFirstChild(side .. "LowerLeg")
			if upper and lower and upper:IsA("BasePart") and lower:IsA("BasePart") then
				table.insert(thighs, { hips.CFrame:VectorToObjectSpace(-upper.CFrame.UpVector),
					hips.CFrame:VectorToObjectSpace(-lower.CFrame.UpVector), hips.CFrame:PointToObjectSpace(upper.Position).X,
					hips.CFrame:PointToObjectSpace((lower.CFrame * CFrame.new(0, lower.Size.Y * 0.42, 0)).Position),
					math.max(lower.Size.X, lower.Size.Z) / 2 + KNEE_ROOM })
			end
		end
	end
	for i, a in ipairs(coat.upper) do
		local b = coat.lower[i]
		local breeze = 0.022 * math.sin(now * 1.3 + a.seed * 2.1) + 0.014 * math.sin(now * 2.3 + a.seed * 3.7)
		local hang = math.clamp(lean(down, a.out), -0.35, 0.9)
		local wanted = hang + breeze + math.clamp(-wind:Dot(a.out) * TRAIL, -0.2, 0.7) - math.clamp(wind.Y, -14, 14) * 0.02
		local least, leastLow = -IN_MOST, -math.huge
		for _, leg in ipairs(thighs) do
			-- (a leg pushes the cloth on its own side, and the cloth behind)
			local own = if math.abs(a.out.X) < 0.35 then 0.9 else math.clamp(0.5 + a.out.X * math.sign(leg[3]) * 1.6, 0, 1)
			if own > 0.05 then
				local thigh = lean(leg[1], a.out)
				if thigh > 0.10 then
					least = math.max(least, (thigh - 0.10 + LEG_ROOM) * own)
					-- (a bent knee stands out past the line of the thigh: the cloth's own line, from its hip joint to its knee
					--  joint, has to pass in front of the knee itself. 2026-12-24)
					local knee, hangs = leg[4] - a.at, b.at - a.at
					local needs = math.atan2(knee:Dot(a.out) + leg[5], math.max(-knee.Y, 0.05)) - math.atan2(hangs:Dot(a.out), -hangs.Y)
					least = math.max(least, needs * own * math.clamp((thigh - 0.10) / 0.3, 0, 1))
				end
				leastLow = math.max(leastLow, (lean(leg[2], a.out) - 0.10) * own)
			end
		end
		least = math.min(least, OUT_MOST + 0.35)
		wanted = math.clamp(wanted, least, math.max(OUT_MOST, least))
		pull(a, wanted, STIFF, DAMP, dt)
		if a.angle < least then
			a.angle, a.speed = least, math.max(a.speed, 0)
		end
		-- (the lower half hangs from where the upper one has swung to, and lags behind it)
		local below = math.clamp(hang + breeze * 1.6 + math.clamp(-wind:Dot(a.out) * TRAIL * 1.7, -0.25, 1.1), -0.5, 1.3) - a.angle
		below = math.clamp(below - a.speed * 0.05, -1.5, 0.8)
		if leastLow > -math.huge then
			below = math.max(below, math.min(leastLow - a.angle, 0.8))
		end
		pull(b, below, STIFF * 0.7, DAMP * 0.75, dt)
		local first = CFrame.new(a.at) * CFrame.fromAxisAngle(a.axis, a.angle)
		a.bone.CFrame = first
		b.bone.CFrame = first * CFrame.new(b.at - a.at) * CFrame.fromAxisAngle(b.axis, b.angle)
	end
end

function CoatSway.start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(remove)
	for _, instance in ipairs(CollectionService:GetTagged(TAG)) do
		add(instance)
	end
	RunService.PreRender:Connect(function(dt)
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local look = if camera then camera.CFrame.LookVector else Vector3.zAxis
		local now = os.clock()
		for hips, coat in pairs(coats) do
			if hips.Parent == nil then
				coats[hips] = nil
			elseif coat.ready and (hips.Position - eye).Magnitude < FAR and ((hips.Position - eye):Dot(look) > 0 or (hips.Position - eye).Magnitude < 12) then
				step(coat, math.max(dt, 1e-3), now)
			else
				coat.last = nil
			end
		end
	end)
end

return CoatSway
