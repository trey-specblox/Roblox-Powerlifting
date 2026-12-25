--!strict
--[[
	EclipseFail
	Client / Meet

	The Last Eclipse set's miss, THE DARK LETS GO (References/Ryo Tachi (Ichigo) Study.md, second study: the final form is
	paid for with his power, and he looks at the hand it leaves). Acted over the usual fail animation for that lift and part
	(the server plays it, StationAnimationConfig.SetFails), so the bar, the spotters and the way the body gives in stay.

		0 to `release`   columns of black ink stand up round the platform with the effort; as the lift slips they shake and thin
		release          they break, all at once: flakes, drifting off
		after            the right hand comes up: the last of the black leaves it. A look; it closes. Not gone

	The server's attribute ActedFail says which lift, when the bar leaves the hands and how long the fail is.

	PERFORMANCE: three small models (about 14,000 triangles) and four emitters, for the players near.
]]

local CollectionService = game:GetService("CollectionService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local EclipseKit = require(script.Parent:WaitForChild("EclipseKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, mix = Tools.ease, Tools.mix

local EclipseFail = {}

local function flat(v: Vector3, otherwise: Vector3): Vector3
	local f = V(v.X, 0, v.Z)
	return if f.Magnitude > 0.2 then f.Unit else otherwise
end

local function DarkFail(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local wide: number = body.shoulderOut
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = figure:FindFirstChild("Head") :: BasePart
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any

	local lift, releaseText, lengthText = string.match(tostring(figure:GetAttribute("ActedFail")), "^(%a+),([%d%.]+),([%d%.]+)")
	local release: number = tonumber(releaseText) or 1.4
	local length: number = tonumber(lengthText) or 4.8
	local lying = lift == "Bench"

	local ahead = if lying then flat(-root.CFrame.UpVector, V(0, 0, -1)) else flat(root.CFrame.LookVector, V(0, 0, -1))
	local across = ahead:Cross(UP)
	local look = RaycastParams.new()
	look.FilterType = Enum.RaycastFilterType.Exclude
	look.FilterDescendantsInstances = { figure, folder }
	local rack = figure:FindFirstChild("MeetRack")
	if rack and rack:IsA("ObjectValue") and rack.Value then
		look:AddToFilter(rack.Value)
	end
	for _, spotter in ipairs(CollectionService:GetTagged("MeetSpotter")) do
		look:AddToFilter(spotter)
	end
	-- (one small at the platform's front corner, two tall ones at the back: clear of the plates, the spotters and the view)
	local columns: { any } = {}
	for i, c in ipairs({ { 3.2, -5.4, 0.42, 0.42 }, { -5.2, -4.6, 0.80, 0.85 }, { -5.4, 4.6, 0.75, 1.0 } }) do
		local from = root.Position + ahead * c[1] + across * c[2]
		local under = Workspace:Raycast(from + UP * 0.5, V(0, -14, 0), look)
		local floor = if under then under.Position else V(from.X, body:floor().Position.Y, from.Z)
		local at = Tools.spot(folder, "Breaks" .. i, V(1.6 * c[3], 9 * c[4], 1.6 * c[3]))
		at.CFrame = CFrame.new(floor + UP * 4.6 * c[4])
		table.insert(columns, { ink = EclipseKit.ink(context, if i == 2 then "InkTwo" else "InkOne"), at = CFrame.lookAlong(floor, ahead), wide = c[3], tall = c[4],
			flakes = EclipseKit.flakes(at, 1.4), seed = i * 2.1 })
	end
	local handAt = Tools.spot(folder, "AtHand", V(0.5, 0.5, 0.5) * k)
	local handWisps = EclipseKit.wisps(handAt, 0.34 * k)

	local broke = false
	local LOOK = math.max(release + 0.9, length - 2.0)
	local SHUT = LOOK + 1.0
	local DOWN = length - 0.42

	local function step(t: number, dt: number, _: number)
		-- The columns ---------------------------------------------------------------------------------
		local rises = ease(0.05, math.max(release * 0.62, 0.3), t)
		local slips = ease(release * 0.55, release, t)
		for i, c in ipairs(columns) do
			local up = if t < release then rises * (1 - 0.30 * slips) else 0
			local shake = slips * 0.05
			local at = c.at * CFrame.Angles(shake * math.sin(t * 34 + i), 0, shake * math.sin(t * 29 + i * 2))
			EclipseKit.column(c.ink, at, t, c.seed, c.wide * (1 - 0.55 * slips), c.tall, up)
		end
		if t >= release and not broke then
			broke = true
			for i, c in ipairs(columns) do
				c.flakes:Emit(if i == 1 then 22 else 46)
			end
		end

		-- The face and the head -------------------------------------------------------------------------
		local eyes = ease(LOOK, LOOK + 0.35, t) * (1 - ease(DOWN - 0.1, DOWN + 0.25, t))
		if lying then
			body:turn("Neck", 5 * eyes, -10 * eyes, 0)
		else
			body:turn("Neck", -9 * eyes, -13 * eyes, 0)
		end
		if t < release then
			SceneFigure.face(face, "calm", "grit", ease(0, 0.35, t))
		elseif t < SHUT then
			SceneFigure.face(face, "grit", "worried", ease(release, release + 0.35, t))
		else
			SceneFigure.face(face, "worried", "settled", ease(SHUT, SHUT + 0.3, t))
		end

		-- The hand ----------------------------------------------------------------------------------------
		local up = ease(LOOK - 0.1, LOOK + 0.40, t) * (1 - ease(DOWN, DOWN + 0.40, t))
		if up > 0 then
			local chest: CFrame = body:chest()
			local spot = chest * V(wide * 0.52, 0.28 * k, -1.95 * k)
			local fingers = chest:VectorToWorldSpace(V(-0.25, 0.85, -0.35)).Unit
			local palm = chest:VectorToWorldSpace(V(-0.15, 0.25, 1)).Unit
			body:hand("Right", spot, chest:VectorToWorldSpace(V(0.75, -0.65, 0.1)), fingers, palm, up)
			handAt.CFrame = CFrame.new(spot)
		end
		body:shape("Right", if t > SHUT and t < DOWN + 0.2 then "Fist" else nil)
		Tools.steady(handWisps, if up > 0.6 and t < SHUT then mix(30, 6, ease(LOOK, SHUT, t)) else 0)
	end

	-- (a miss has no camera of its own; this is only for a close look at the scene by itself)
	local function view(_: number): (Vector3, Vector3)
		return root.Position + ahead * 13 - across * 4 + UP * 1.6, root.Position
	end

	local function clean()
		SceneFigure.face(face, "calm", "calm", 0)
	end
	return { step = step, view = view, clean = clean, over = true, fadeOut = 0.35 }
end

EclipseFail.DarkFail = DarkFail

return EclipseFail
