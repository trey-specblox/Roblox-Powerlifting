--!strict
--[[
	EclipseMoves
	Client / Meet

	The Last Eclipse set's celebration, THE LAST ECLIPSE (Legendary, 9.4 s): Ryo Tachi (Ichigo)'s final form, from
	References/Ryo Tachi (Ichigo) Study.md, second study. Every step causes the next:
		fist     head bowed; a hand comes up, closes
		light    a thin blue light falls on the lifter; the head lifts into it
		tear     black goes up where the light was, all round the lifter
		calm     it sinks away: the final form stands there, quite still, black columns behind, the long hair in the wind
		blade    the black runs down the arm and grows out of the hand; it goes up over the head
		cut      one cut. The picture goes black from the top down
		silence  only the lifter, edged in violet
		flakes   the black breaks up and drifts off, the blade, the hair and the aura with it; a breath, a look at the hand

	The big black dome is only on the lifter's own screen; everyone else sees a small one, so no other platform goes dark.

	PERFORMANCE: ten small models (uploaded, about 40,000 triangles, never more than two thirds of them at once), four emitters and
	two lights, for nine seconds, on the screens of the players near. No live meshes: Roblox allows a screen only about eight.
]]

local Players = game:GetService("Players")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local OutfitTuck = require(WorldFolder:WaitForChild("OutfitTuck"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local EclipseKit = require(script.Parent:WaitForChild("EclipseKit"))

local V = Vector3.new
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local clamp01, ease, arrive, mix, path = Tools.clamp01, Tools.ease, Tools.arrive, Tools.mix, Tools.path

local FIST, LIGHT, TEAR, OPEN, GROW, RAISE, CUT, BREAK, LEAVE = 0.75, 1.05, 2.0, 2.75, 3.75, 4.7, 5.62, 7.15, 8.25

local EclipseMoves = {}

local function TheLastEclipse(context: any): any
	local figure: Model, body, base: CFrame, folder: Folder = context.figure, context.body, context.base, context.folder
	local k: number = context.size
	local wide: number = body.shoulderOut
	local right, ahead = base.RightVector, base.LookVector
	local head0 = figure:FindFirstChild("Head") :: BasePart?
	local face = { face = head0 and head0:FindFirstChildOfClass("FaceControls") } :: any
	local own = Players.LocalPlayer ~= nil and Players.LocalPlayer.Character == figure
	local sh = body.shoulder / k
	local s = wide / k

	-- The black --------------------------------------------------------------------------------------
	local shroud = EclipseKit.ink(context, "InkShroud")
	local columns: { any } = {}
	for i, c in ipairs({ { 128, 4.9, 0.95, 1.05 }, { -122, 5.2, 1.05, 1.2 }, { 166, 6.6, 1.35, 1.5 }, { -160, 5.8, 1.0, 1.15 }, { 97, 6.6, 0.85, 0.9 }, { -91, 6.8, 0.9, 1.0 } }) do
		local a = math.rad(c[1])
		table.insert(columns, { ink = EclipseKit.ink(context, if i % 2 == 1 then "InkOne" else "InkTwo"), at = base * CFrame.new(math.sin(a) * c[2] * k, 0, -math.cos(a) * c[2] * k),
			wide = c[3] * k, tall = c[4] * k, born = OPEN - 0.35 + i * 0.09 })
	end
	local blade = EclipseKit.ink(context, "ShadowBlade")
	local R = (if own then 17 else 5.2) * k
	local dome = EclipseKit.ink(context, "NightDome")
	local crescent = EclipseKit.ink(context, "NightCut")
	local floor = Tools.spot(folder, "BlackFloor", V(0.06, 2 * R, 2 * R))
	floor.Shape = Enum.PartType.Cylinder
	floor.CFrame = base * CFrame.new(0, 0.02, 0) * CFrame.Angles(0, 0, math.rad(90))
	floor.Color, floor.Material = EclipseKit.INK, Enum.Material.Neon

	-- The light --------------------------------------------------------------------------------------
	local pillar = Tools.spot(folder, "BlueLight", V(44 * k, 1, 1))
	pillar.Shape = Enum.PartType.Cylinder
	pillar.Color, pillar.Material = rgb(38, 84, 255), Enum.Material.Neon
	local core = pillar:Clone()
	core.Name, core.Color, core.Parent = "BlueCore", rgb(150, 190, 255), folder
	local lightAt = Tools.spot(folder, "EclipseLight")
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = rgb(110, 170, 255), 18, 0, false
	light.Parent = lightAt
	local keyAt = Tools.spot(folder, "EclipseKey")
	local key = Instance.new("PointLight")
	key.Color, key.Range, key.Brightness, key.Shadows = rgb(206, 214, 255), 16, 0, false
	key.Parent = keyAt

	local round = Tools.spot(folder, "Round", V(3.2 * k, 0.4, 3.2 * k))
	round.CFrame = base * CFrame.new(0, 0.3, 0)
	local wisps = EclipseKit.wisps(round, k)
	local onBody = Tools.spot(folder, "OnBody", V(2.4 * k, 5 * k, 1.8 * k))
	onBody.CFrame = base * CFrame.new(0, 3 * k, 0)
	local flakes = EclipseKit.flakes(onBody, k)
	local sky = Tools.spot(folder, "Sky", V(16 * k, 7 * k, 16 * k))
	sky.CFrame = base * CFrame.new(0, 5 * k, 0)
	local skyFlakes = EclipseKit.flakes(sky, 1.7 * k)
	local atHand = Tools.spot(folder, "AtHand")
	local handWisps = EclipseKit.wisps(atHand, 0.45 * k)

	local empties: ((number) -> ())? = nil -- (what stands inside the night, gone while it is dark)

	local fired: { [string]: boolean } = {}
	local function once(name: string, when: boolean, what: () -> ())
		if when and not fired[name] then
			fired[name] = true
			what()
		end
	end

	-- (the long hair is a piece of its own on the head: it sways about where it hangs)
	local mane = figure:FindFirstChild("DarkMane_Hair", true)
	local maneWeld = if mane then mane:FindFirstChildOfClass("Weld") else nil
	local maneRest = if maneWeld then maneWeld.C0 else CFrame.identity

	-- Where the closed right hand is and which way the blade runs, in base studs / k.
	local grips = {
		{ GROW, V(s + 0.62, sh - 1.75, -0.55) }, { RAISE, V(s + 0.75, sh - 1.45, -0.95) }, { RAISE + 0.45, V(s + 0.62, sh + 0.55, -1.15) }, { CUT - 0.10, V(s * 0.55, sh + 1.55, -0.35) },
		{ CUT + 0.13, V(s * 0.35, sh - 0.05, -1.75) }, { CUT + 0.36, V(-0.25, sh - 1.55, -1.35) }, { CUT + 0.9, V(-0.20, sh - 1.60, -1.30) },
		{ BREAK + 0.2, V(-0.10, sh - 1.55, -1.30) },
	}
	local ways = {
		{ GROW, V(0.30, -0.70, -0.62) }, { RAISE, V(0.34, -0.25, -0.90) }, { RAISE + 0.45, V(0.22, 0.80, -0.55) }, { CUT - 0.10, V(-0.10, 0.80, 0.60) },
		{ CUT + 0.06, V(-0.02, 0.45, -0.90) }, { CUT + 0.18, V(-0.10, -0.40, -0.91) }, { CUT + 0.36, V(-0.42, -0.62, -0.62) }, { CUT + 0.9, V(-0.46, -0.58, -0.62) },
		{ BREAK + 0.2, V(-0.42, -0.62, -0.62) },
	}

	local outfitOn = false
	local function step(t: number, dt: number, _: number)
		local lunge = ease(CUT - 0.22, CUT + 0.10, t) * (1 - ease(BREAK + 0.45, BREAK + 1.15, t))
		local wound = ease(RAISE + 0.15, CUT - 0.10, t) * (1 - ease(CUT - 0.10, CUT + 0.14, t))
		local bowed = ease(0, 0.35, t) * (1 - ease(LIGHT + 0.15, LIGHT + 0.85, t))
		local lit = ease(LIGHT + 0.15, LIGHT + 0.85, t) * (1 - ease(TEAR + 0.3, OPEN, t))
		local looks = ease(BREAK + 0.75, BREAK + 1.25, t) * (1 - ease(LEAVE + 0.35, LEAVE + 0.75, t))
		local breath = math.sin(t * 2.1)
		local hold = ease(CUT + 0.4, CUT + 0.9, t) * (1 - ease(BREAK, BREAK + 0.4, t))

		-- The body ------------------------------------------------------------------------------------
		body:hips(V(0, (-0.06 - 0.34 * lunge + 0.03 * wound) * k, (-0.42 * lunge + 0.12 * wound) * k), 4 * lunge, 10 * lunge - 10 * wound, 0)
		body:spine(V(-6 * bowed + 7 * lit - 15 * lunge + 9 * wound + 1.2 * breath - 3 * looks, 14 * lunge - 13 * wound, 0),
			V(-24 * bowed + 15 * lit + 11 * lunge + 4 * wound - 17 * looks, -8 * lunge + 9 * wound - 14 * looks, 0))
		local out = body.hipOut + 0.26 * k
		local stepping = math.sin(math.pi * clamp01((t - CUT + 0.22) / 0.32)) + math.sin(math.pi * clamp01((t - BREAK - 0.45) / 0.70)) * 0.7
		body:foot("Right", base * V(out + 0.05 * k * lunge, 0, (-0.10 - 1.20 * lunge) * k), 0.30 * k * stepping, 12)
		body:foot("Left", base * V(-out - 0.06 * k * lunge, 0, (0.10 + 0.55 * lunge) * k), 0, 16 + 10 * lunge, 16 * lunge)

		-- The arms ------------------------------------------------------------------------------------
		local chest: CFrame = body:chest()
		local shoulderY = chest:PointToObjectSpace(chest.Position).Y + (body.joints.RightShoulder.Attachment0 :: Attachment).CFrame.Position.Y
		local level = CFrame.lookAlong(chest.Position, ahead)
		local armed = ease(0, 0.35, t) * (1 - ease(8.95, 9.35, t))
		-- (the left hangs quiet at the side, and goes back as he cuts)
		local swing = lunge + 0.55 * wound
		body:hand("Left", level * V(-(wide + mix(0.42, 1.10, swing) * k), shoulderY - mix(1.95, 1.35, swing) * k, mix(-0.12, 0.65, lunge) * k), -right * 0.8 + base.LookVector * -0.6,
			(-UP + -right * 0.25 * swing + ahead * 0.12):Lerp(-UP * 0.75 - ahead * 0.5 - right * 0.4, lunge).Unit, right, armed)
		body:shape("Left", nil)
		-- (the right: up before the chest and shut; again at the end, open)
		local holds = ease(GROW - 0.45, GROW, t) * (1 - ease(BREAK + 0.35, BREAK + 0.75, t))
		local before = level * V((s * 0.62) * k, shoulderY - 0.95 * k, -1.35 * k)
		local down = level * V(wide + 0.42 * k, shoulderY - 1.95 * k, -0.15 * k)
		local raised = ease(0.10, 0.60, t) * (1 - ease(TEAR + 0.1, TEAR + 0.6, t)) + ease(BREAK + 0.55, BREAK + 1.05, t) * (1 - ease(LEAVE + 0.45, LEAVE + 0.95, t))
		local arc = math.sin(math.pi * raised) * 0.30 * k
		body:hand("Right", down:Lerp(before, raised) + ahead * arc, right * 0.8 - ahead * 0.5 - UP * 0.3, (-UP):Lerp((ahead * 0.35 + UP * 0.85 - right * 0.25).Unit, raised).Unit,
			(-right):Lerp((-ahead + UP * 0.25).Unit, raised).Unit, armed)
		local G = base * (path(grips, t) * k) + (chest.Position - level.Position)
		local W = base:VectorToWorldSpace(path(ways, t)).Unit
		if holds > 0 then
			body:hold("Right", G, W, chest:VectorToWorldSpace(V(-1, 0.1, 0.1)), right * 0.7 - UP * 0.6 - ahead * 0.1, holds, "Blade")
		end
		body:shape("Right", if (t > FIST and t < TEAR + 0.35) or holds > 0.6 then (if holds > 0.6 then "Grip" else "Fist") else nil)

		-- The face ------------------------------------------------------------------------------------
		if t < LIGHT then
			SceneFigure.face(face, "calm", "settled", ease(0.1, 0.5, t))
		elseif t < RAISE then
			SceneFigure.face(face, "settled", "calm", ease(LIGHT + 0.1, LIGHT + 0.45, t))
		elseif t < CUT + 0.5 then
			SceneFigure.face(face, "calm", "grit", ease(CUT - 0.35, CUT - 0.05, t) * (1 - ease(CUT + 0.2, CUT + 0.45, t)))
		elseif t < LEAVE then
			SceneFigure.face(face, "calm", "blow", ease(BREAK + 0.55, BREAK + 0.8, t) * (1 - ease(BREAK + 1.0, BREAK + 1.1, t)))
		else
			SceneFigure.face(face, "calm", "proud", ease(LEAVE + 0.35, LEAVE + 0.65, t) * (1 - ease(9.0, 9.35, t)))
		end

		-- The light: a thread, then a pillar, then the black takes it ------------------------------------
		do
			local falls = clamp01((t - LIGHT) / 0.22)
			local thick = (0.10 + 0.95 * ease(LIGHT + 0.25, TEAR - 0.1, t)) * (1 - ease(TEAR, TEAR + 0.28, t)) * k
			local there = t > LIGHT and t < TEAR + 0.28
			local high = 44 * k * falls
			local middle = base * CFrame.new(0, 44 * k - high / 2, 0) * CFrame.Angles(0, 0, math.rad(90))
			pillar.Size, core.Size = V(math.max(high, 0.1), thick * 2, thick * 2), V(math.max(high, 0.1), thick * 0.7, thick * 0.7)
			pillar.CFrame, core.CFrame = middle, middle
			pillar.Transparency, core.Transparency = if there then 0.72 else 1, if there then 0.25 else 1
			local blue = ease(LIGHT + 0.1, LIGHT + 0.7, t) * (1 - ease(TEAR, TEAR + 0.4, t))
			local violet = ease(OPEN - 0.2, OPEN + 0.5, t) * (1 - ease(BREAK + 0.3, BREAK + 1.1, t))
			lightAt.CFrame = if t < TEAR + 0.4 then base * CFrame.new(0, 7.5 * k, -1.2 * k) else base * CFrame.new(-1.6 * k, 5.2 * k, 3.0 * k)
			light.Color = if t < TEAR + 0.4 then rgb(110, 170, 255) else rgb(124, 98, 255)
			light.Brightness = 3.2 * blue + (1.5 + 2.6 * hold) * violet
			keyAt.CFrame = base * CFrame.new(3.6 * k, 6.4 * k, -5.2 * k)
			key.Brightness = 1.6 * ease(CUT + 0.15, CUT + 0.6, t) * (1 - ease(BREAK, BREAK + 0.6, t))
		end

		-- The black goes up round him, and sinks -----------------------------------------------------------
		do
			local up, sinks = arrive(TEAR, TEAR + 0.42, t), ease(OPEN, OPEN + 0.75, t)
			local broad = (wide + 1.15 * k) / 2.0
			EclipseKit.set(shroud, base * CFrame.Angles(0, -t * 1.5, 0), V(broad * mix(0.35, 1, up) * (1 + 0.55 * sinks), 1.02 * k * math.max(up * (1 - sinks), 0.01), broad * mix(0.35, 1, up) * (1 + 0.55 * sinks)),
				if up > 0.02 and sinks < 0.99 then 1 else 0)
		end
		local on = t > TEAR + 0.45 and t < LEAVE + 0.35
		if on ~= outfitOn then
			outfitOn = on
			OutfitTuck.show(figure, on)
		end
		if t > BREAK + 0.5 and on then
			OutfitTuck.fade(figure, 1 - ease(BREAK + 0.55, LEAVE + 0.25, t))
		end
		for i, c in ipairs(columns) do
			local up = arrive(c.born, c.born + 0.75, t) * (1 - ease(CUT + 0.45, CUT + 0.6, t))
			EclipseKit.column(c.ink, c.at, t, i * 1.37, c.wide, c.tall, up)
		end
		once("tear", t > TEAR + 0.05, function()
			wisps:Emit(26)
		end)
		Tools.steady(wisps, if t > OPEN - 0.2 and t < CUT + 0.3 then 14 else 0)

		-- The blade -------------------------------------------------------------------------------------
		local long = ease(GROW + 0.10, RAISE + 0.15, t)
		local bladeThere = if t > GROW then 1 - ease(BREAK + 0.05, BREAK + 0.40, t) else 0
		do
			local edge = UP - W * UP:Dot(W)
			edge = if edge.Magnitude < 0.1 then -ahead else edge.Unit
			local lick = 1 + 0.06 * math.sin(t * 13)
			EclipseKit.set(blade, CFrame.lookAlong(G, W, edge), V(k, k * lick * (0.4 + 0.6 * long), k * math.max(long, 0.05)), bladeThere)
			if t > GROW then
				atHand.CFrame = CFrame.new(G)
			end
		end
		Tools.steady(handWisps, if t > GROW - 0.35 and t < CUT then 22 else 0)

		-- The cut: a crescent that goes ahead, and the black comes down -------------------------------------
		do
			local u = clamp01((t - CUT - 0.04) / 0.60)
			local grow = (1.6 + 7.4 * u) * k
			-- (its model leaves toward +Z: turned to go the lifter's way)
			EclipseKit.set(crescent, base * CFrame.new(0, sh * 0.62 * k, -(0.6 + 12 * u) * k) * CFrame.Angles(0, math.pi, 0), V(grow, grow, grow * (1 - 0.3 * u)),
				if u > 0 and u < 1 then 1 - ease(0.65, 1, u) else 0)
			-- (the night: a lid high up, pulled down over everything to the floor)
			local p = clamp01((t - CUT - 0.10) / 0.62)
			p = p * p * (3 - 2 * p)
			local across = R / 10 * mix(0.45, 1, math.min(1, p * 1.8))
			local down = R / 10 * mix(0.06, 0.92, p)
			local top = 8.2 * R / 10 * 0.92
			EclipseKit.set(dome, base * CFrame.new(0, top - 8.2 * down, 0) * CFrame.Angles(0, 0.35 * p, 0), V(across, down, across), if p > 0 then 1 - ease(BREAK, BREAK + 0.7, t) else 0)
		end
		if own and t > CUT and t < BREAK + 1 and empties == nil then
			empties = EclipseKit.empties({ figure, folder }, base.Position + UP * 4 * k, R * 1.05, base.Position.Y)
		end
		if empties then
			empties(ease(CUT + 0.30, CUT + 0.62, t) * (1 - ease(BREAK, BREAK + 0.6, t)))
		end
		floor.Transparency = 1 - ease(CUT + 0.35, CUT + 0.72, t) * (1 - ease(BREAK, BREAK + 0.7, t))
		once("break", t > BREAK, function()
			skyFlakes:Emit(if own then 150 else 40)
		end)
		once("off", t > BREAK + 0.1, function()
			atHand.CFrame = CFrame.new(G + W * 2 * k)
			flakes:Emit(16)
		end)
		Tools.steady(flakes, if t > BREAK + 0.45 and t < LEAVE + 0.2 then 46 else 0)

		-- The wind in the hair ----------------------------------------------------------------------------
		if maneWeld then
			local wind = 0.5 + 0.5 * ease(TEAR, OPEN, t)
			maneWeld.C0 = maneRest * CFrame.Angles(math.rad((3.2 * math.sin(t * 2.7) - 5 * lunge) * wind), math.rad(4.5 * math.sin(t * 2.1 + 0.8) * wind), math.rad(3.4 * math.sin(t * 3.3 + 1.9) * wind))
		end
	end

	-- ONE camera move: close on the bowed head, back as the light falls, slowly in on the still figure, round to the side and
	-- back for the cut, and in again on the hand and the face.
	local function view(t: number): (Vector3, Vector3)
		local turnBy = mix(16, -20, ease(0.3, 4.0, t))
		turnBy = mix(turnBy, 34, ease(3.9, 6.3, t))
		turnBy = mix(turnBy, 20, ease(6.6, 9.2, t))
		local far = mix(8.4, 12.2, ease(0.6, 2.3, t))
		far = mix(far, 8.2, ease(2.5, 4.1, t))
		far = mix(far, 12.6, ease(4.2, 5.7, t))
		far = mix(far, 8.0, ease(6.1, 8.7, t))
		local high = mix(3.6, 2.0, ease(0.4, 2.2, t))
		high = mix(high, 3.4, ease(3.0, 5.6, t))
		high = mix(high, 4.3, ease(6.2, 8.7, t))
		local lookHigh = 3.9 + 0.7 * ease(1.0, 2.2, t) * (1 - ease(2.6, 3.8, t)) + 0.6 * ease(4.5, 5.4, t) * (1 - ease(5.7, 6.7, t)) + 0.2 * ease(7, 8.5, t)
		local a = math.rad(turnBy)
		return base * V(math.sin(a) * far * k, high * k, -math.cos(a) * far * k), base * V(0, lookHigh * k, 0)
	end

	local function clean()
		if empties then
			empties(0)
		end
		OutfitTuck.show(figure, false)
		SceneFigure.face(face, "calm", "calm", 0)
		if maneWeld and maneWeld.Parent then
			maneWeld.C0 = maneRest
		end
	end
	return { step = step, view = view, clean = clean }
end

EclipseMoves.TheLastEclipse = TheLastEclipse

return EclipseMoves
