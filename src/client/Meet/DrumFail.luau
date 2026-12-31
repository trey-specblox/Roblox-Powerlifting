--!strict
--[[
	DrumFail
	Client / Meet

	The Full Volume set's miss, DROPPED THE BEAT (References/Full Volume Set Design.md). Acted over the usual fail animation
	for that lift and part (the server plays it, StationAnimationConfig.SetFails), so the bar, the spotters and the way the
	body gives in stay as they are; this adds a drum's brass hoop on the floor, the face and one arm.

		0            the hoop stands spinning on its edge at the platform's corner; the lifter grits
		to `release` it slows and leans as the lift slips
		release      it goes over, the way a dropped coin does: flatter and flatter, quicker and quicker, and flat with a clack
		after        a slap on the thigh, off the beat. A shake of the head. Two more: right, and the hoop hops and lights up

	The server's attribute ActedFail says which lift, when the bar leaves the hands and how long the fail is.

	PERFORMANCE: two hoops (two small meshes each), two emitters, for the players near.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CelebrationConfig = require(Config:WaitForChild("CelebrationConfig"))
local StationAnimationConfig = require(Config:WaitForChild("StationAnimationConfig"))
local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local DrumKit = require(script.Parent:WaitForChild("DrumKit"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("PlayerSettings"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, mix, clamp01 = Tools.ease, Tools.mix, Tools.clamp01

local FLAT_AFTER = 1.1 -- (from the release to the clack; the sound track has it there too)
local SOUNDS: { [string]: string } = StationAnimationConfig.SetFails.DroppedTheBeat.sounds or {}

local DrumFail = {}

local function flat(v: Vector3, otherwise: Vector3): Vector3
	local f = V(v.X, 0, v.Z)
	return if f.Magnitude > 0.2 then f.Unit else otherwise
end

local function HoopFail(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = figure:FindFirstChild("Head") :: BasePart
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any

	local lift, releaseText, lengthText = string.match(tostring(figure:GetAttribute("ActedFail")), "^(%a+),([%d%.]+),([%d%.]+)")
	local release: number = tonumber(releaseText) or 1.4
	local length: number = tonumber(lengthText) or 4.8
	local lying = lift == "Bench"

	-- Where it spins: the platform's front corner on the lifter's left, as FerryFail's lantern (seen past the panel and the knees).
	local ahead = if lying then flat(-root.CFrame.UpVector, V(0, 0, -1)) else flat(root.CFrame.LookVector, V(0, 0, -1))
	local across = ahead:Cross(UP)
	local from = root.Position + (if lying then ahead * 1.0 - across * 4.6 else ahead * 3.2 - across * 5.0)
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
	local under = Workspace:Raycast(from + UP * 0.5, V(0, -14, 0), look)
	local floor: Vector3 = if under then under.Position else V(from.X, body:floor().Position.Y, from.Z)

	local R = 1.15 * k
	local TALL = 0.26 * k
	local hoop, echo = DrumKit.hoop(context), DrumKit.hoop(context)
	local dustAt, glintAt = Tools.spot(folder, "HoopDust", V(1.8, 0.1, 1.8) * k), Tools.spot(folder, "HoopGlints", V(1.6, 0.1, 1.6) * k)
	dustAt.CFrame, glintAt.CFrame = CFrame.new(floor + UP * 0.1), CFrame.new(floor + UP * 0.2)
	local dust, glints = DrumKit.dust(dustAt, 0.8 * k), DrumKit.glints(glintAt, k)

	local falls = release + FLAT_AFTER
	-- The slaps: wrong, then right (twice, on the beat).
	local wrong = math.max(falls + 0.10, length - 1.75)
	local good = { wrong + 0.68, wrong + 0.92 }
	local lets = good[2] + 0.12

	local done: { [string]: boolean } = {}
	local function once(name: string, when: boolean, what: () -> ())
		if when and not done[name] then
			done[name] = true
			what()
		end
	end
	local function sound(which: string)
		local id = SOUNDS[which]
		if id then
			local made = Instance.new("Sound")
			PlayerSettings.put(made, "Celebrations")
			made.SoundId = id
			made.Volume = CelebrationConfig.SoundtrackVolume * 0.9
			made.RollOffMode = Enum.RollOffMode.InverseTapered
			made.RollOffMinDistance, made.RollOffMaxDistance = CelebrationConfig.SoundNear, CelebrationConfig.SoundFar
			made.Parent = head or root
			made:Play()
			Debris:AddItem(made, 4)
		end
	end

	local spun, turned = 0, 0 -- (how far it has gone round; how far the hoop itself has rolled)
	local function step(t: number, dt: number, _: number)
		-- The hoop --------------------------------------------------------------------------------
		-- `angle`: between it and the floor. Spun upright it hardly leans; then the lean grows, slowly, and all at once.
		local angle: number
		if t < release then
			angle = math.rad(mix(84, 58, (t / release) ^ 2.2))
		else
			angle = math.rad(58) * clamp01((falls - t) / FLAT_AFTER) ^ 0.62
		end
		-- (it goes round the quicker the flatter it lies)
		local rate = if t < release then mix(9, 7, t / release) else math.min(8 / math.sqrt(math.max(math.sin(angle), 0.02)), 34)
		if t < falls then
			spun += rate * dt
			turned += rate * dt * (1 - math.cos(angle))
		end
		-- (and at the end, the slap that is right makes it hop)
		local since = t - good[1]
		local hop = 0
		for _, at in ipairs(good) do
			local u = (t - at) / 0.22
			if u > 0 and u < 1 then
				hop = math.max(hop, 4 * u * (1 - u))
			end
		end
		local shown = ease(0, 0.2, t) * (1 - ease(length - 0.40, length - 0.12, t))
		local lean = V(math.cos(spun), 0, math.sin(spun))
		local axis = (UP * math.cos(angle) + lean * math.sin(angle)).Unit
		local side = axis:Cross(UP)
		side = if side.Magnitude < 1e-3 then V(1, 0, 0) else side.Unit
		local middle = floor + UP * (R * math.sin(angle) + TALL * 0.5 * math.cos(angle) + 0.02 + 0.30 * k * hop)
		DrumKit.setHoop(hoop, CFrame.fromMatrix(middle, side, axis) * CFrame.Angles(0, turned, 0) * CFrame.Angles(0.10 * hop, 0, 0), R, TALL, shown)
		do
			local u = since / 0.7
			DrumKit.setHoop(echo, CFrame.new(floor + UP * 0.05), mix(R, R + 3.0 * k, 1 - (1 - clamp01(u)) ^ 2), 0.12 * k, if u > 0 and u < 1 then 1 - u * u else 0)
		end
		once("flat", t > falls, function()
			dust:Emit(12)
		end)
		once("wrong", t > wrong, function()
			sound("wrong")
		end)
		once("right", t > good[1], function()
			sound("right")
			glints:Emit(18)
		end)

		-- The face and the head ---------------------------------------------------------------------
		local shake = ease(wrong + 0.12, wrong + 0.24, t) * (1 - ease(good[1] - 0.14, good[1], t))
		local eyes = ease(release + 0.15, release + 0.5, t) * (1 - ease(wrong - 0.1, wrong + 0.1, t)) -- (looks over at the noise)
		local nod = DrumKit.jolt(t, good[1], 9) + DrumKit.jolt(t, good[2], 9)
		if not lying then
			body:turn("Neck", -9 * nod, 24 * eyes + 15 * shake * math.sin((t - wrong) * 21), 0)
		else
			body:turn("Neck", 4 * eyes - 4 * nod, 20 * eyes + 11 * shake * math.sin((t - wrong) * 21), 0)
		end
		if t < release then
			SceneFigure.face(face, "calm", "grit", ease(0, 0.35, t))
		elseif t < wrong then
			SceneFigure.face(face, "grit", "worried", ease(release, release + 0.3, t))
		elseif t < good[1] then
			SceneFigure.face(face, "worried", "wince", ease(wrong, wrong + 0.1, t))
		else
			SceneFigure.face(face, "wince", "settled", ease(good[1], good[1] + 0.2, t))
		end

		-- The slaps ---------------------------------------------------------------------------------
		local mine = ease(wrong - 0.42, wrong - 0.14, t) * (1 - ease(lets, lets + 0.42, t))
		local thigh = figure:FindFirstChild("RightUpperLeg") :: BasePart?
		if mine > 0 and thigh then
			local up = 1
			for _, at in ipairs({ wrong, good[1], good[2] }) do
				up = math.min(up, math.max(clamp01((at - t) / 0.13), if t >= at then clamp01((t - at - 0.03) / 0.16) else 0))
			end
			-- (between them it hovers just off the thigh)
			up = up * up * (3 - 2 * up)
			up *= if t > wrong + 0.2 and t < good[1] - 0.16 then 0.75 else 1
			if t > lets then
				up = 0
			end
			local s = thigh.Size
			local outward = thigh.CFrame.RightVector
			local down = -thigh.CFrame.UpVector
			local front = thigh.CFrame.LookVector
			-- (the flat of the hand on the outside of the thigh, a little to the front, fingers down it)
			local face2 = (outward * 0.9 + front * 0.45).Unit
			local on = thigh.CFrame * V(0.36 * s.X, 0.12 * s.Y, -0.18 * s.Z) + face2 * 0.30 * k
			local spot = on + face2 * 0.42 * k * up + UP * 0.10 * k * up
			local chest: CFrame = body:chest()
			body:hand("Right", spot, chest:VectorToWorldSpace(V(0.8, -0.3, 0.45)), (down + face2 * 0.15 * up + front * 0.25).Unit, -face2, mine)
			body:shape("Right", nil)
		end
	end

	-- (a miss has no camera of its own; this is only for a close look at the scene by itself)
	local function view(_: number): (Vector3, Vector3)
		return floor + ahead * 7.5 * k + UP * 3.4 * k + across * 1.5, root.Position - across * 1.4
	end

	local function clean()
		SceneFigure.face(face, "calm", "calm", 0)
	end
	return { step = step, view = view, clean = clean, over = true, fadeOut = 0.35 }
end

DrumFail.HoopFail = HoopFail

return DrumFail
