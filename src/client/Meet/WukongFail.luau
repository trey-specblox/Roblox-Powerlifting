--!strict
--[[
	WukongFail
	Client / Meet

	The miss UNDER THE MOUNTAIN of the Golden King set (the old novel: five hundred years under a mountain). No missed lift is
	ever seen (user 2026-12-25: "just have it where the basic fail animation does not play, and the big rock just falls on him
	... less camera cuts ... it would also be funny if the spotters are smushed"): the bar stops, a shadow grows, and the
	mountain comes down on the lifter, the bar and the spotters (the rack stands there as before when it is gone: user 2026-12-31,
	"the whole bench rack disappears fix that"). Silence. A thread of gold in the rock, another, and it bursts
	on the one scream. The spotters are flat (SpotterSquash); WukongLeaves.KingRage stamps them up again on the way out.

	ONE SHOT: the camera goes from wherever the lift had it to the wide view and in to the scream, and KingRage takes it from
	there. The server stands the lifter clear of the bar while the rock is on them (StationAnimationConfig.Crush); its attribute
	ActedOut says where, ActedFail which lift, when it lands and how long the scene is.
]]

local Players = game:GetService("Players")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local StageClear = require(WorldFolder:WaitForChild("StageClear"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))
local SpotterSquash = require(script.Parent:WaitForChild("SpotterSquash"))
local WukongKit = require(script.Parent:WaitForChild("WukongKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix

local WukongFail = {}
-- Whose stone it was last, and when it was over (this player's own clock): WukongLeaves.KingRage goes on from it.
local ended: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
function WukongFail.justOver(figure: Model): boolean
	return os.clock() - (ended[figure] or -99) < 2
end

-- Seconds after it lands (the sound track's: art/scripts/make_wukong_sound.py)
WukongFail.Cracks, WukongFail.Bursts = 0.80, 1.85
-- Where the camera stands for the scream and for KingRage after it (in the lifter's own space, studs at size 1), nearest last
-- (from above: the flat spotters round them are half the joke, and from low down they were lumps before the feet)
WukongFail.Close = { V(3.4, 6.4, -12.5), V(-3.4, 6.4, -12.5), V(6, 6.6, -10.5), V(-6, 6.6, -10.5), V(3, 7.2, -9.5) }
WukongFail.CloseAim = 3.1

local function MountainFail(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local own = Players.LocalPlayer.Character == figure
	local head = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any
	local lift, releaseText, lengthText = string.match(tostring(figure:GetAttribute("ActedFail")), "^(%a+),([%d%.]+),([%d%.]+)")
	local release: number = tonumber(releaseText) or 0.9
	local length: number = tonumber(lengthText) or 4.7
	local base: CFrame = context.base
	if lift == "Bench" then
		local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart
		local feet = -root.CFrame.UpVector
		base = CFrame.lookAlong(base.Position, if V(feet.X, 0, feet.Z).Magnitude > 0.2 then V(feet.X, 0, feet.Z).Unit else -Vector3.zAxis)
	end
	local slam, crack, burst = release, release + WukongFail.Cracks, release + WukongFail.Bursts
	local SPENT = length - 0.45
	-- (where they stand when it lets them out: theirs as soon as the server has put them there)
	local told = figure:GetAttribute("ActedOut")
	local out: CFrame = if typeof(told) == "CFrame" then told else base
	local stand: CFrame? = nil
	local hider = ShadowKit.hider(figure)
	local once = SenpuKit.onces()
	local mountain, pieces = WukongKit.thing(context, "KingMountain")
	local seams = {}
	for _, piece in ipairs(pieces) do
		if string.find(piece.part.Name, "Cracks", 1, true) then
			table.insert(seams, piece.part)
		end
	end
	local rock, count = WukongKit.rocks(context)
	local ring = WukongKit.wave(context)
	local cracks = ShadowKit.cracks(folder, k * 1.8, 23)
	local dust, bursts = SenpuKit.dust(folder, k), ShadowKit.bursts(folder, k)
	local look, lookOff = WukongKit.look()
	local fire = WukongKit.aura(context)
	-- (wide enough for the rack and the people round it)
	local size = V(1.38, 1.22, 1.38) * k
	local shadow = Tools.spot(folder, "MountainShadow")
	shadow.Shape = Enum.PartType.Cylinder
	shadow.Color, shadow.Material = Color3.fromRGB(8, 8, 12), Enum.Material.SmoothPlastic
	local dice = Random.new(4)
	local flights = {}
	for i = 1, count * 2 do
		flights[i] = { a = i / count * math.pi + dice:NextNumber(-0.2, 0.2), out = dice:NextNumber(9, 19), up = dice:NextNumber(10, 24), from = dice:NextNumber(1, 9), size = dice:NextNumber(0.6, 1.5), turn = dice:NextNumber(-7, 7) }
	end
	local rock2 = WukongKit.rocks(context)

	local from, fromLens = SceneCamera.shown()
	local eyeNow, aimNow, lensNow = from.Position, from.Position + from.LookVector * 14, fromLens
	local aimFrom = from.Position + from.LookVector * math.max(6, (base.Position + UP * 3 * k - from.Position):Dot(from.LookVector))
	local giveBack: ((number, number?) -> ())? = nil
	local screensBack: (() -> ())? = nil
	local wide, wideRoom, near, nearRoom = V(6, 3.2, -20), 1, WukongFail.Close[1], 1
	-- (both from the front, the way they face as they come out of it)
	local front = CFrame.new(base.Position) * out.Rotation
	if own then
		wide, wideRoom = WukongKit.bestEye(front, base.Position + UP * 6 * k, k, { V(5, 3.2, -21), V(-5, 3.2, -21), V(11, 4, -18), V(-11, 4, -18), V(8, 9, -18), V(-8, 9, -18) }, { figure, folder })
		near, nearRoom = WukongKit.bestEye(out, out.Position + UP * 4 * k, k, WukongFail.Close, { figure, folder })
	end

	local scene: any = {}
	local function step(t: number, _: number, _: number)
		local falls = ease(0.05, slam, t)
		shadow.Transparency = if t < slam then 1 - 0.55 * falls else 1
		shadow.Size = V(0.06, mix(5, 17, falls) * k, mix(5, 17, falls) * k)
		shadow.CFrame = CFrame.new(base.Position + UP * 0.06) * CFrame.Angles(0, 0, math.pi / 2)
		-- The mountain: down in a third of a second, a squash, stillness; then it shakes itself to pieces
		local u = clamp01((t - (slam - 0.34)) / 0.34)
		local jolt = if t >= slam then math.exp(-(t - slam) * 9) else 0
		local restless = ease(crack, burst, t)
		local place = CFrame.new(base.Position + UP * (46 * k * (1 - u ^ 2.2) - 0.25 * k)) * base.Rotation
			* CFrame.Angles(0.012 * restless * math.sin(t * 61), 0, 0.012 * restless * math.cos(t * 53))
		mountain(place, V(size.X * (1 + 0.05 * jolt), size.Y * (1 - 0.09 * jolt), size.Z * (1 + 0.05 * jolt)) * (1 + 0.05 * ease(burst - 0.12, burst, t)), if u > 0 and t < burst then 1 else 0)
		-- the gold in it: thread by thread, brighter with each
		local glow = if t < burst then 0.40 * ease(crack, crack + 0.12, t) + 0.25 * ease(crack + 0.40, crack + 0.48, t) + 0.35 * ease(crack + 0.70, burst, t) else 0
		for _, seam in ipairs(seams) do
			seam.LocalTransparencyModifier = if t < burst then 1 - glow else 1
		end
		once("slam", t >= slam, function()
			for i = 0, 5 do
				local a = i / 6 * math.pi * 2
				dust(base.Position + V(math.cos(a), 0, math.sin(a)) * 7 * k, 26)
			end
			SceneCamera.shake(3.0, 1.3, base.Position)
		end)
		for i, at in ipairs({ 0, 0.40, 0.70 }) do
			once("crack" .. i, t >= crack + at, function()
				SceneCamera.shake(0.35 + 0.25 * i, 0.3, base.Position)
			end)
		end
		once("burst", t >= burst, function()
			for i = 0, 3 do
				local a = i / 4 * math.pi * 2
				dust(base.Position + V(math.cos(a), 0, math.sin(a)) * 3.5 * k, 30)
			end
			bursts.splash(base.Position + UP * 3 * k, 90)
			SceneCamera.shake(2.8, 1.2, base.Position)
		end)
		SceneCamera.rumble(0.45 * restless * (if t < burst then 1 else 0), base.Position)
		-- the pieces: out, over, and gone before anyone could stand on them
		local a = t - burst
		for i, one in ipairs(flights) do
			local set, index = if i <= count then rock else rock2, (i - 1) % count + 1
			local high = one.from * k + one.up * k * a - 38 * a * a
			local at = base.Position + V(math.cos(one.a), 0, math.sin(one.a)) * (2.5 + one.out * a) * k + UP * math.max(high, 0.3 * k)
			set(index, CFrame.new(at) * CFrame.Angles(a * one.turn, a * one.turn * 0.6, i), one.size * k, if a >= 0 then 1 - ease(0.55, 1.05, a) else 0)
		end
		local w = clamp01(a / 0.8)
		ring(base.Position + UP * 0.12, mix(3, 15, 1 - (1 - w) ^ 3) * k, if a >= 0 and w < 1 then 1 - ease(0.3, 1, w) else 0)
		cracks(base.Position, clamp01(a / 0.2), if a >= 0 then 1 - ease(length - 0.3, length, t) else 0)

		-- The lifter: holding what they can't lift, eyes going up to it; under it; and out of it in one scream
		if t < slam then
			scene.over = true
			if lift ~= "Bench" then
				body:turn("Neck", 24 * ease(0.20, 0.55, t), 0, 0)
			end
			SceneFigure.face(face, "grit", "gasp", ease(0.20, 0.45, t))
		elseif t < burst then
			hider.hide(false)
		else
			scene.over = false
			hider.unhide()
			local on: CFrame = stand or body:floor()
			stand = on
			local yell = SenpuKit.during(burst - 0.05, burst + 0.10, SPENT - 0.25, SPENT + 0.1, t)
			local rise = ease(burst - 0.05, burst + 0.22, t)
			local calm = ease(SPENT, length, t)
			body:hips(V(0.014 * k * yell * math.sin(t * 83), (-0.75 * (1 - rise) - 0.40 * yell - 0.06 * (1 - calm)) * k, 0), 26 * (1 - rise) + 8 * yell, 0, 0)
			body:spine(V(-12 * (1 - rise) + 10 * yell, 0, 0), V(-18 * (1 - rise) + 26 * yell, 0, 0))
			body:foot("Left", on * V(-body.hipOut * mix(1.9, 1.35, calm), 0, 0.1 * k * (1 - calm)), 0, 16, 0)
			body:foot("Right", on * V(body.hipOut * mix(1.9, 1.35, calm), 0, 0), 0, 16, 0)
			local list = { { burst, WukongKit.WAIST, WukongKit.AHEAD }, { burst + 0.16, V(1.05, -0.65, -0.35), V(0.75, -0.3, -0.6) },
				{ SPENT, V(1.05, -0.65, -0.35), V(0.75, -0.3, -0.6) }, { length, WukongKit.HANG, WukongKit.DOWN } }
			for _, side in ipairs({ "Left", "Right" }) do
				WukongKit.arm(body, side, list, t, 0.02 * yell)
				body:shape(side, if t < SPENT then "Fist" else nil)
			end
			SceneFigure.face(face, "grit", "scream", yell)
			fire(on, 0.95 * k, (0.40 + 0.07 * math.sin(t * 17)) * k, 0.85 * yell, t * 1.4)
			SceneCamera.rumble(0.42 * yell, on.Position)
		end
		once("press", t >= slam + 0.05, function()
			SpotterSquash.press(base.Position, 10 * k, out, 5.2 * k)
		end)
		once("flat", t >= burst, SpotterSquash.show)

		if own then
			local quiet = SenpuKit.during(slam - 0.1, slam + 0.2, burst - 0.02, burst + 0.1, t)
			look(0.35 * ease(0.1, slam, t) * (1 - ease(burst, burst + 0.5, t)) + 0.35 * quiet, 0.40 * SenpuKit.during(burst - 0.02, burst + 0.05, burst + 0.3, SPENT, t))
			if giveBack == nil then
				screensBack = StageClear.screens("MeetCinema")
				giveBack = SceneCamera.take(function()
					return eyeNow, aimNow, lensNow
				end)
			end
			-- One path: out as the shadow grows, a slow push at the silent rock, and in to the scream
			local back, close = ease(0, slam, t), ease(burst + 0.05, burst + 0.95, t)
			local wideAim = base.Position + UP * 5.6 * k
			local wideEye = wideAim:Lerp(front * (wide * k * mix(1, 0.92, ease(slam + 0.2, burst, t))), wideRoom)
			local chest = out.Position + UP * 3.9 * k
			local nearEye = chest:Lerp(out * (near * k * 1.12), nearRoom)
			eyeNow = from.Position:Lerp(wideEye, back):Lerp(nearEye, close)
			aimNow = aimFrom:Lerp(wideAim, back):Lerp(out.Position + UP * WukongFail.CloseAim * k, close)
			lensNow = mix(mix(fromLens, 60 + 24 * (1 - wideRoom), back), 56 + 26 * (1 - nearRoom), close)
		end
	end

	local function clean()
		ended[figure] = os.clock()
		lookOff()
		hider.unhide()
		-- (slowly, and the menus not yet: KingRage takes both over from here)
		if giveBack then
			giveBack(0.8, 0.6)
		end
		local screens = screensBack
		StageClear.later(function()
			if screens then
				screens()
			end
		end)
		SceneFigure.face(face, "calm", "calm", 0)
	end
	scene.step, scene.clean, scene.over, scene.fadeOut = step, clean, true, 0.35
	scene.view = function()
		return eyeNow, aimNow
	end
	return scene
end

WukongFail.MountainFail = MountainFail

return WukongFail
