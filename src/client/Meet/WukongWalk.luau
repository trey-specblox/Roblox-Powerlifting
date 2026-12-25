--!strict
--[[
	WukongWalk
	Client / Meet

	The walk out ONE LEAP of the Cloud King set (References/Sun Wukong Study.md; user: "you can have an instant transmission").
	No walk: two shots.

		the call    where they wait: one arm up at the lights; a cloud drops out of them, under their feet, and off they go
		the flight  round the platform and up over it, whooping
		the leap    off the cloud, the staff overhead, and it grows until it is as wide as the platform; thrown down flat it
		            lands where the bar goes, and it is the bar
		the landing low on both feet in front of it; up, a thumb across the nose, a fist into the palm
		the set-up  (the server's attribute ActedArrived) a curl of cloud shuts and opens round them: they are under the bar, and
		            the floor cracks where their feet come down

	The server puts the body on the platform while it is out of sight (MeetEntrance.rise). Without it (Nationals, through its
	curtain) they walk, and the staff comes down out of the lights by itself.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local SenpuWalk = require(script.Parent:WaitForChild("SenpuWalk"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local WukongKit = require(script.Parent:WaitForChild("WukongKit"))
local StationAnimationConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StationAnimationConfig"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix

-- In seconds (EntranceConfig `rise`: moved at 2.45, 9.4 in all; art/scripts/make_wukong_sound.py)
local CALLS, UNDER, OFF, AWAY = 0.20, 0.80, 1.00, 2.25
local FLIES, LEAPS, TOP, THROWS, SLAM, LANDS, STANDS, STOOD = 2.85, 4.80, 5.15, 5.42, 5.85, 6.20, 6.60, 7.05
local NOSE, FIST = 7.30, 8.25

local WukongWalk = {}

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

local function OneLeap(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local own = figure == Players.LocalPlayer.Character
	local rises = figure:GetAttribute("ActedRise") == true
	local head = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any
	local once = SenpuKit.onces()
	local dust = SenpuKit.dust(folder, k)
	local bursts = ShadowKit.bursts(folder, k)
	local hider = ShadowKit.hider(figure)
	local cloud = WukongKit.thing(context, "KingCloud")
	local staff = WukongKit.thing(context, "KingStaff")
	local ring = WukongKit.wave(context)
	local cracks = ShadowKit.cracks(folder, k * 1.3, 11)

	local start: CFrame = context.base
	local barbell, _ = SenpuWalk.barOf(context)
	local shaft = barbell and barbell:FindFirstChild("Bar_Shaft")
	local shaftPart: BasePart? = if shaft and shaft:IsA("BasePart") then shaft else nil
	local seeBar = if barbell then Tools.fader(barbell :: any) else nil
	local saidSpot, saidBar = figure:GetAttribute("ActedSpot"), figure:GetAttribute("ActedBar")
	local spot: CFrame = if rises and typeof(saidSpot) == "CFrame" then saidSpot else start
	local barAt, along = spot * V(0, 3 * k, 5), spot.RightVector
	if shaftPart then
		local size = shaftPart.Size
		local axis = if size.X >= size.Y and size.X >= size.Z then shaftPart.CFrame.XVector elseif size.Y >= size.Z then shaftPart.CFrame.YVector else shaftPart.CFrame.ZVector
		barAt, along = shaftPart.Position, flat(axis).Unit
	end
	local floorY = if typeof(saidBar) == "CFrame" then saidBar.Position.Y else spot.Y
	local under = V(barAt.X, floorY, barAt.Z)
	-- (the staff's own long way is up: laid along the bar)
	local laid = CFrame.fromMatrix(barAt, along:Cross(UP), along)

	-- The flight, seen from the spot: across, up, out -------------------------------------------------------------
	local out, across = spot.LookVector, spot.RightVector
	local side = 1
	local function at(p: Vector3): Vector3
		return spot.Position + (across * side * p.X + UP * p.Y + out * p.Z) * k
	end
	local WAY = { { FLIES, V(13, 17, -13) }, { 3.35, V(-7, 9.5, -8) }, { 3.90, V(-7, 3.6, 2) }, { 4.40, V(1.5, 4.8, 4.5) }, { LEAPS, V(4.5, 8.0, 0.5) }, { 5.5, V(12, 15, -9) } }
	local function flown(t: number): (Vector3, Vector3)
		local p = at(Tools.path(WAY, t))
		local v = at(Tools.path(WAY, t + 0.03)) - at(Tools.path(WAY, t - 0.03))
		return p, if v.Magnitude > 0.01 then v.Unit else out
	end
	-- Up and off from where they wait, over the camera
	local function risen(t: number): (Vector3, Vector3)
		local u = clamp01((t - OFF) / (AWAY - OFF))
		local p = start * (V(1.6 * u, 0.9 * ease(UNDER, OFF, t) + 15 * u ^ 2.2, -13 * u ^ 1.6) * k)
		return p, (start:VectorToWorldSpace(V(0.25, 1.1 * u, -1))).Unit
	end

	local cloudSize = V(1.35, 1.35, 1.45) * k
	local function putCloud(feet: Vector3, way: Vector3, bank: number, share: number)
		local level = flat(way)
		local look = CFrame.lookAlong(feet, if level.Magnitude > 0.05 then level.Unit else out)
		cloud(look * CFrame.Angles(math.asin(math.clamp(way.Y, -0.7, 0.7)) * 0.6, 0, bank) * CFrame.new(0, -0.42 * k, 0) * CFrame.Angles(0, math.pi, 0), cloudSize, share)
		return look
	end

	-- The staff overhead in both hands; returns where it is in the body's own unmoved space ---------------------------
	local function overhead(t: number): CFrame
		local chest: CFrame = body:chest()
		local back = ease(TOP, THROWS - 0.10, t) * (1 - ease(THROWS - 0.10, THROWS, t))
		local middle = chest * V(0, (2.05 - 0.25 * back) * k, (-0.35 + 0.95 * back) * k)
		for _, which in ipairs({ "Left", "Right" }) do
			local o = if which == "Right" then 1 else -1
			body:hold(which, middle + chest.RightVector * o * 0.85 * k, chest.RightVector, -chest.LookVector * -1, chest:VectorToWorldSpace(V(o, 0.1, -0.3)), ease(LEAPS, LEAPS + 0.14, t), "staff")
			body:shape(which, "Fist")
		end
		return CFrame.fromMatrix(middle, chest.RightVector:Cross(UP), chest.RightVector)
	end
	local thrownFrom: CFrame? = nil
	local BIG = 2.7

	local function setStaff(t: number, held: CFrame?)
		if t >= SLAM + 0.42 then
			staff(laid, Vector3.one, 0)
			return
		end
		local grow = mix(0.9, BIG, ease(LEAPS + 0.10, THROWS, t))
		if held and t < THROWS then
			thrownFrom = held
			staff(held, V(mix(1.2, 2.6, ease(LEAPS + 0.1, THROWS, t)), grow, mix(1.2, 2.6, ease(LEAPS + 0.1, THROWS, t))) * k, ease(LEAPS + 0.02, LEAPS + 0.10, t))
		elseif t >= THROWS and t < SLAM then
			local from = thrownFrom or (laid + UP * 26)
			local u = clamp01((t - THROWS) / (SLAM - THROWS))
			local p = from.Position:Lerp(laid.Position, u ^ 1.7)
			staff((from.Rotation:Lerp(laid.Rotation, ease(0, 1, u)) * CFrame.Angles(0.5 * math.sin(math.pi * u), 0, 0)) + p, V(2.6, BIG, 2.6) * k, 1)
		elseif t >= SLAM then
			-- (it is the bar: down to its size)
			local u = ease(SLAM + 0.06, SLAM + 0.40, t)
			staff(laid, V(2.6, BIG, 2.6):Lerp(V(0.7, 0.95, 0.7), u) * k, 1 - ease(SLAM + 0.26, SLAM + 0.42, t))
		end
	end

	local function lands(t: number)
		if seeBar then
			seeBar(ease(SLAM + 0.12, SLAM + 0.32, t))
		end
		once("slam", t >= SLAM, function()
			dust(under, 90)
			dust(under + along * 5, 30)
			dust(under - along * 5, 30)
			bursts.splash(barAt - UP, 70)
			SceneCamera.shake(2.4, 1.1, under)
		end)
		local a = clamp01((t - SLAM) / 0.75)
		ring(under + UP * 0.1, mix(2, 11, 1 - (1 - a) ^ 3) * k, if t >= SLAM and a < 1 then 1 - ease(0.35, 1, a) else 0)
		cracks(under, clamp01((t - SLAM) / 0.22), (1 - ease(SLAM + 1.4, SLAM + 3.2, t)) * (if t >= SLAM then 1 else 0))
	end

	-- The lifter where they wait: an arm up, and the cloud is there --------------------------------------------------
	local function poseCall(t: number)
		local up = ease(CALLS - 0.15, CALLS + 0.12, t) * (1 - ease(UNDER - 0.15, UNDER + 0.1, t))
		local crouch = ease(0.50, 0.66, t) * (1 - ease(0.68, UNDER, t))
		body:hips(V(0, (-0.08 - 0.5 * crouch) * k, 0), 4 + 14 * crouch, 0, 0)
		body:stand(body.hipOut * 1.35, 0.3 * k, 12)
		body:spine(V(5 * up - 8 * crouch, 0, 0), V(24 * up, 0, 0))
		WukongKit.arm(body, "Right", { { 0, WukongKit.HANG, WukongKit.DOWN }, { 0.30, V(0.30, 2.20, -0.45), V(0.05, 1, -0.05) }, { 0.52, V(0.30, 2.20, -0.45), V(0.05, 1, -0.05) }, { 0.72, V(0.9, -0.9, 0.5), V(0.5, -0.8, 0.2) } }, t)
		WukongKit.arm(body, "Left", { { 0, WukongKit.HANG, WukongKit.DOWN }, { 0.30, V(0.28, -0.85, -0.05), V(-0.5, -0.5, -0.5) }, { 0.52, V(0.28, -0.85, -0.05), V(-0.5, -0.5, -0.5) }, { 0.72, V(0.9, -0.9, 0.5), V(0.5, -0.8, 0.2) } }, t)
		SceneFigure.face(face, "calm", "joy", ease(0.05, 0.3, t))
	end

	-- On the platform --------------------------------------------------------------------------------------------------
	local function poseLanded(t: number)
		local down = 1 - ease(STANDS, STOOD, t)
		local jolt = math.exp(-math.max(0, t - LANDS) * 8) * (if t >= LANDS then 1 else 0)
		local nose = SenpuKit.during(NOSE - 0.22, NOSE, NOSE + 0.42, NOSE + 0.70, t)
		local punch = math.exp(-((t - FIST) / 0.07) ^ 2)
		body:hips(V(0, (-0.05 - 1.05 * down - 0.35 * jolt) * k, 0.10 * k * down), 34 * down + 2, 0, 0)
		body:spine(V(-10 * down + 2 - 5 * punch, 0, 3 * nose), V(mix(6, 24, ease(LANDS + 0.12, LANDS + 0.35, t)) * down - 4 * punch, 0, -9 * nose))
		body:foot("Left", spot * V(-body.hipOut * mix(1.35, 2.0, down), 0, -0.35 * k * down), 0, 14, 0)
		body:foot("Right", spot * V(body.hipOut * mix(1.35, 2.0, down), 0, 0.55 * k * down), 0, 14, 38 * down)
		-- the right: a palm on the floor; then a thumb across the nose; then a fist into the other palm
		local chest: CFrame = body:chest()
		local top: CFrame = body:head()
		if t < NOSE - 0.22 then
			local low = spot * V(0.75 * k, 0.16 * k, -0.95 * k)
			local hung = chest * V(body.shoulderOut + 0.42 * k, -1.72 * k, -0.30 * k)
			body:hand("Right", hung:Lerp(low, down), spot:VectorToWorldSpace(V(1, 0.2, 0.4)), (-UP):Lerp(spot.LookVector, down * 0.9).Unit, spot:VectorToWorldSpace(V(-1, 0, 0)):Lerp(-UP, down).Unit, 1)
			body:shape("Right", nil)
		else
			local wipe = ease(NOSE, NOSE + 0.40, t)
			local atNose = top * V(mix(0.42, -0.10, wipe) * k, -0.12 * k, -(top.Position - top * V(0, 0, 0)).Magnitude - 0.98 * k)
			local hung = chest * V(body.shoulderOut + 0.42 * k, -1.72 * k, -0.30 * k)
			local meet = chest * V(0.12 * k, 0.05 * k, mix(-1.55, -1.30, punch) * k)
			local go = ease(FIST - 0.45, FIST - 0.12, t)
			local p = hung:Lerp(atNose, nose):Lerp(meet + chest.RightVector * mix(0.95, 0, ease(FIST - 0.12, FIST, t)) * k, go)
			local f = (-UP):Lerp(top:VectorToWorldSpace(V(-0.75, 0.6, 0.1)), nose):Lerp(-chest.RightVector, go)
			body:hand("Right", p, chest:VectorToWorldSpace(V(1, -0.5, 0.1)), (f + chest.LookVector * 0.02).Unit, chest:VectorToWorldSpace(V(-0.2, 0, 1):Lerp(V(0, 0.15, 1), go)).Unit, 1)
			body:shape("Right", "Fist")
		end
		local go = ease(FIST - 0.45, FIST - 0.12, t)
		local swept = chest * V(-(body.shoulderOut + 1.25 * k), 0.35 * k, 0.95 * k)
		local hungLeft = chest * V(-(body.shoulderOut + 0.42 * k), -1.72 * k, -0.30 * k)
		local palm = chest * V(-0.10 * k, 0.05 * k, mix(-1.62, -1.40, punch) * k)
		body:hand("Left", hungLeft:Lerp(swept, down):Lerp(palm, go), chest:VectorToWorldSpace(V(-1, -0.4, 0.3)), (-UP):Lerp(chest:VectorToWorldSpace(V(-0.8, 0.3, 0.5)), down):Lerp(chest:VectorToWorldSpace(V(0.05, 1, -0.15)), go).Unit,
			chest:VectorToWorldSpace(V(1, 0, 0.05)), 1)
		body:shape("Left", nil)
		SceneFigure.face(face, "grit", "joy", ease(LANDS + 0.2, STANDS, t))
	end

	-- The camera of the lifter's own player ----------------------------------------------------------------------------
	local eyeNow, aimNow, lens = start.Position + UP * 5, start.Position, 50
	local giveBack: ((number) -> ())? = nil
	local screensBack: (() -> ())? = nil
	local firstEye, wideEye = V(3.0, 2.6, -10.0), V(3.6, 2.6, -13.0)
	local firstRoom, wideRoom = 1, 1
	if own and rises then
		local skip = { figure, folder } :: { Instance }
		for _, person in ipairs(Workspace:GetPartBoundsInRadius(start.Position, 16)) do
			local model = person:FindFirstAncestorWhichIsA("Model")
			if model and model:FindFirstChildWhichIsA("Humanoid") then
				table.insert(skip, model)
			end
		end
		firstEye, firstRoom = WukongKit.bestEye(start, start.Position + UP * 4 * k, k, { V(3.0, 2.6, -10), V(-3.0, 2.6, -10), V(6.5, 3.4, -8), V(-6.5, 3.4, -8), V(8.6, 5.4, -7.4), V(-8.6, 5.4, -7.4), V(9.5, 4.4, -3), V(-9.5, 4.4, -3), V(4, 7, -9), V(-4, 7, -9) }, skip)
		-- (the coach walks up from where they waited: and passes behind: this side stays free)
		local away = if spot:PointToObjectSpace(start.Position).X > 0 then 1 else -1
		wideEye, wideRoom = WukongKit.bestEye(spot, spot.Position + UP * 4 * k, k, { V(3.6 * away, 2.6, -13), V(6 * away, 2.8, -12), V(3.6 * away, 5, -12.5), V(-3.6 * away, 2.6, -13), V(-6 * away, 2.8, -12), V(-3.6 * away, 5, -12.5), V(8 * away, 5, -10), V(-8 * away, 5, -10) }, skip)
		side = if wideEye.X >= 0 then 1 else -1
	end
	local seen = start.Position + UP * 4 * k
	local function film(t: number, dt: number, him: Vector3)
		-- (cut as they leave the picture)
		if t < AWAY - 0.1 then
			local chest = start.Position + UP * 3.9 * k
			eyeNow = chest:Lerp(start * (firstEye * k), firstRoom * mix(1, 0.92, ease(0, 1, t)))
			-- (after them as they go up, a little behind)
			-- (only the start of the climb: past it the hall's board is between them, and there was nobody in the picture)
			local rise = him - start.Position
			local along = flat(rise)
			local goal = start.Position + (if along.Magnitude > 4 * k then along.Unit * 4 * k else along) + UP * (math.min(rise.Y, 4.5 * k) + 3.6 * k)
			seen = if t < OFF then chest else seen:Lerp(goal, 1 - math.exp(-dt * 12))
			-- (a camera pushed in by a wall takes a wider lens, so the head stays in the picture)
			aimNow, lens = seen, math.min(80, 56 + 45 * (1 - firstRoom) + 10 * ease(OFF, OFF + 0.3, t))
		else
			local chest = spot.Position + UP * 4 * k
			local near = ease(LANDS + 0.2, 8.8, t)
			local eye = chest:Lerp(spot * (wideEye * k), wideRoom)
			local close = chest:Lerp(spot * (V(wideEye.X * 0.45, 3.4, -8.6) * k), math.min(1, wideRoom * 1.35))
			eyeNow = eye:Lerp(close, near)
			local follow = ease(FLIES, FLIES + 0.5, t) * mix(mix(0.86, 0.6, ease(THROWS, SLAM, t)), 0, ease(SLAM, LANDS + 0.1, t))
			local middle = chest:Lerp(barAt, 0.35 * SenpuKit.during(THROWS, SLAM, LANDS, LANDS + 0.6, t))
			aimNow = middle:Lerp(him + UP * 2.5 * k, follow)
			lens = mix(mix(72, 58, ease(SLAM, LANDS + 0.3, t)), 48, near) + 26 * (1 - wideRoom)
		end
	end

	-- The curls of cloud into the set-up ---------------------------------------------------------------------------------
	type Step = { off: number, on: number, bar: boolean }
	local steps: { Step }? = nil
	local function stepsOf(): { Step }
		local said = figure:GetAttribute("ActedSteps")
		local lift = if typeof(said) == "string" then said else "Squat"
		local list: { Step }, from = {}, 0
		for i, part in ipairs(StationAnimationConfig.QuickSetups.LeapIn[lift]) do
			table.insert(list, { off = from, on = from + StationAnimationConfig.QuickGapSeconds, bar = i > 1 and part.from > StationAnimationConfig.Setups[lift].barHeldAt })
			from += StationAnimationConfig.QuickGapSeconds + part.seconds
		end
		return list
	end

	local scene: any = nil
	local heldAt: number? = nil -- (Studio only)
	local stamped = 99
	local function step(t: number, dt: number, real: number)
		local base: CFrame = body:floor()
		local said = figure:GetAttribute("ActedArrived")
		local tau = if typeof(said) == "number" then math.max(Workspace:GetServerTimeNow() - said, 0) else nil
		local held = Workspace:GetAttribute("ActedHold")
		if tau and typeof(held) == "number" and RunService:IsStudio() then
			heldAt = heldAt or t
			tau = t - (heldAt :: number)
		end

		if tau == nil and not rises then
			-- (walking out through a curtain: the staff comes down by itself)
			body:turn("Neck", 10 * ease(THROWS - 0.6, THROWS, t) * (1 - ease(SLAM, SLAM + 0.4, t)), 0, 0)
			setStaff(t, nil)
			lands(t)
			return
		end
		if tau == nil then
			local moved = flat(base.Position - start.Position).Magnitude > 1.5 or (typeof(held) == "number" and t > AWAY + 0.2)
			if own and giveBack == nil then
				screensBack = StageClear.screens("MeetCinema")
				giveBack = SceneCamera.take(function()
					return eyeNow, aimNow, lens
				end)
			end
			local him = base.Position
			if t < AWAY then
				-- the cloud: out of the lights and under them, then up
				local feet, way = risen(t)
				if t < UNDER then
					local u = ease(0.38, UNDER, t)
					putCloud((start * (V(-9, 17, 6) * k)):Lerp(start * (V(0, 0.45, 0) * k), u), start.LookVector, 0.5 * (1 - u), ease(0.36, 0.46, t))
				else
					putCloud(feet, way, 0, 1)
				end
				if t < UNDER then
					poseCall(t)
					SenpuKit.lift(body, 1.5 * k * math.sin(math.pi * clamp01((t - 0.66) / (UNDER + 0.06 - 0.66))) + 0.9 * k * ease(0.70, UNDER, t))
				else
					WukongKit.ride(body, base, t, 0, -4)
					SceneFigure.face(face, "joy", "joy", 1)
					WukongKit.move(body, base, CFrame.lookAlong(feet, flat(start.LookVector).Unit))
					him = feet
				end
				once("hop", t >= UNDER, function()
					WukongKit.wisps(start.Position + UP * 0.8, 4 * k, 12)
					SceneCamera.shake(0.5, 0.35, start.Position)
				end)
				once("off", t >= OFF + 0.12, function()
					dust(start.Position, 30)
					SceneCamera.shake(0.9, 0.6, start.Position)
				end)
			elseif t < FLIES or not moved then
				hider.hide(false)
				cloud(start, cloudSize, 0)
				him = at(V(13, 17, -13))
			else
				hider.unhide()
				if t < LEAPS then
					local feet, way = flown(t)
					local _, before = flown(t - 0.08)
					local bank = math.clamp(before:Cross(way).Y * 5, -0.6, 0.6)
					local look = putCloud(feet, way, bank, 1)
					WukongKit.ride(body, base, t, SenpuKit.during(3.75, 3.95, 4.35, 4.6, t), math.deg(bank) * 0.5)
					body:shape("Left", nil)
					body:shape("Right", nil)
					SceneFigure.face(face, "calm", "joy", 1)
					WukongKit.move(body, base, look)
					him = feet
				elseif t < LANDS then
					local feet, way = flown(t)
					putCloud(feet, way, 0, 1 - ease(5.2, 5.5, t))
					-- the leap: up off the cloud, a hang at the top, and down
					local from = at(V(4.5, 8.0, 0.5))
					local top = at(V(1.8, 11.2, 1.0))
					local p = if t < TOP then from:Lerp(top, 1 - (1 - clamp01((t - LEAPS) / (TOP - LEAPS))) ^ 2)
						else top:Lerp(spot.Position, clamp01((t - TOP - 0.12) / (LANDS - TOP - 0.12)) ^ 2)
					-- (facing the bar until the staff is thrown, then round to the front)
					local turn = mix(math.pi, 0, ease(THROWS + 0.05, LANDS - 0.1, t)) * side
					local swing = SenpuKit.during(TOP, THROWS - 0.08, THROWS - 0.05, THROWS + 0.12, t)
					local after = ease(THROWS - 0.05, THROWS + 0.15, t)
					body:hips(V(0, 0, 0), mix(-6, 24, after), 0, 0)
					body:spine(V(14 * swing - 22 * after * (1 - ease(5.8, LANDS, t)), 0, 0), V(-6 - 10 * after, 0, 0))
					for _, which in ipairs({ "Left", "Right" }) do
						local o = if which == "Right" then 1 else -1
						body:foot(which, base * V(o * body.hipOut * 1.4, 0, (0.5 + 0.35 * o) * k), (1.5 - 0.45 * o) * k * (1 - ease(5.9, LANDS, t)), 8, 34)
					end
					local goal = CFrame.new(p) * spot.Rotation * CFrame.Angles(0, turn, 0)
					if t < THROWS then
						local hold = overhead(t)
						setStaff(t, goal * base:Inverse() * hold)
					else
						local list = { { THROWS, V(-0.2, 1.4, -1.5), V(0, 0.4, -1) }, { THROWS + 0.12, V(-0.1, -0.7, -1.7), V(0, -0.5, -1) }, { LANDS - 0.05, V(0.9, 0.1, 0.4), V(0.8, -0.2, 0.3) } }
						WukongKit.arm(body, "Left", list, t)
						WukongKit.arm(body, "Right", list, t)
						setStaff(t, nil)
					end
					SceneFigure.face(face, "joy", "scream", SenpuKit.during(TOP, THROWS - 0.05, SLAM, LANDS, t))
					WukongKit.move(body, base, goal)
					him = p
				else
					cloud(start, cloudSize, 0)
					poseLanded(t)
					setStaff(t, nil)
				end
				lands(t)
				once("lands", t >= LANDS, function()
					dust(spot.Position, 40)
					SceneCamera.shake(1.3, 0.6, spot.Position)
				end)
				once("fist", t >= FIST, function()
					bursts.splash(spot * V(0, 3.4 * k, -1.7 * k), 10)
					SceneCamera.shake(0.6, 0.3, spot.Position)
				end)
			end
			film(t, real, him)
			return
		end

		-- Under the bar --------------------------------------------------------------------------------------------------
		scene.over = true
		if seeBar then
			seeBar(1)
		end
		staff(laid, Vector3.one, 0)
		steps = steps or stepsOf()
		local gone, withBar = false, false
		for i, one in ipairs(steps :: { Step }) do
			if tau >= one.off + 0.10 and tau < one.on then
				gone, withBar = true, one.bar
			end
			local hips = figure:FindFirstChild("LowerTorso")
			local here = if hips and hips:IsA("BasePart") then hips.Position else base.Position + UP * 3 * k
			local floor = CFrame.new(V(here.X, base.Y, here.Z)) * base.Rotation
			once("off" .. i, tau >= one.off, function()
				WukongKit.snap(floor, k, false, 0.8, if one.bar then 1.25 else 1)
				if i == 1 then
					if giveBack then
						giveBack(0.01)
					end
					if screensBack then
						screensBack()
						screensBack = nil
					end
				end
			end)
			once("on" .. i, tau >= one.on - 0.02, function()
				WukongKit.snap(floor, k, true, 0, if one.bar then 1.25 else 1)
				stamped = tau
				dust(floor.Position, 22)
				SceneCamera.shake(if one.bar then 1.3 else 0.8, 0.5, here)
			end)
			if tau >= one.on - 0.02 then
				cracks(floor.Position, clamp01((tau - stamped) / 0.12), 1 - ease(stamped + 0.6, stamped + 1.6, tau))
			end
		end
		if gone then
			hider.hide(withBar)
		else
			hider.unhide()
		end
		SceneFigure.face(face, "calm", "joy", ease(0.3, 0.45, tau) * (1 - ease(1.3, 1.7, tau)))
	end

	local function view(_: number): (Vector3, Vector3)
		return eyeNow, aimNow
	end
	local function clean()
		hider.unhide()
		if seeBar then
			seeBar(1)
		end
		if giveBack then
			giveBack(0.6)
		end
		if screensBack then
			screensBack()
		end
		SceneFigure.face(face, "calm", "calm", 0)
	end
	scene = { step = step, view = view, clean = clean, over = not rises, fadeOut = 0.35 }
	return scene
end

WukongWalk.OneLeap = OneLeap

return WukongWalk
