--!strict
--[[
	ActedMoves
	Client / Meet

	Plays the moves that come with a gear set (CelebrationConfig entries with `acted`): the lifter's own character acts them
	frame by frame (World/ActingBody), with real props in its hands and a scene around it, instead of a fixed animation. So
	they fit every body size, and the hands are really on what they hold. The scenes themselves are in Meet/SetMoves.

	The server only says who started which move and when (CelebrationRemotes); every player near draws it for themselves.
	The character's attribute "ActedMove" is cleared by the server when the move is over or called off: it then ends here.

	In Studio only, the Workspace attribute ActedHold holds the clock at that second, to look at one moment.

	Looks only: it decides and saves nothing.
	PERFORMANCE: a scene exists only while it plays, only for players near it (CULL_STUDS); see each scene's own note.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local ActingBody = require(WorldFolder:WaitForChild("ActingBody"))
local SetMoves = require(script.Parent:WaitForChild("SetMoves"))

local ActedMoves = {}

ActedMoves.Attribute = "ActedMove"
local PROPS = "SetSceneProps"
local HOLD = "ActedHold"
local CULL_STUDS = 160
local FADE_IN, FADE_OUT = 0.25, 0.35

type Run = { scene: SetMoves.Scene, figure: Model, clock: () -> number, stop: () -> () }
local runs: { [Model]: Run } = {}

-- A copy of one of the sets' props (server Economy/SetSceneProps), or nil if it never loaded.
local function prop(name: string, scale: number, parent: Instance): Model?
	local from = ReplicatedStorage:FindFirstChild(PROPS)
	local found = from and from:FindFirstChild(name)
	if found == nil or not found:IsA("Model") then
		return nil
	end
	local copy = found:Clone()
	copy.WorldPivot = CFrame.identity
	if scale ~= 1 then
		copy:ScaleTo(scale)
	end
	copy.Parent = parent
	return copy
end

-- A scene's own pictures, asked for as it begins and not when they are first seen (each once a session).
local asked: { [string]: boolean } = {}
local function loadPictures(folder: Instance)
	local wanted: { Instance } = {}
	for _, item in ipairs(folder:GetDescendants()) do
		local picture = if item:IsA("ParticleEmitter") or item:IsA("Decal") or item:IsA("Beam") or item:IsA("Trail") then item.Texture else ""
		if picture ~= "" and not asked[picture] then
			asked[picture] = true
			table.insert(wanted, item)
		end
	end
	if #wanted > 0 then
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(wanted)
			end)
		end)
	end
end

--[[
	Plays `move` (SetMoves.Scenes) on `figure`, as of `startedAt` (Workspace:GetServerTimeNow()). `over` is called once when
	it has ended. Returns false when there is nothing to play it with (it then calls `over` at once).
]]
function ActedMoves.play(move: string, startedAt: number, seconds: number, figure: Model, over: (() -> ())?,
	timer: (() -> number)?): boolean
	local make = SetMoves.Scenes[move]
	local root = figure:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	local old = runs[figure]
	if old then
		old.stop()
	end
	local body = if make and root and root:IsA("BasePart") and camera
			and (camera.CFrame.Position - root.Position).Magnitude < CULL_STUDS then ActingBody.new(figure) else nil
	if body == nil or make == nil then
		if over then
			over()
		end
		return false
	end
	local folder = Instance.new("Folder")
	folder.Name = "ActedMove"
	folder.Parent = Workspace
	local base = body:floor()
	local ok, made = pcall(make, {
		figure = figure, body = body, base = base, size = body.tall, folder = folder,
		prop = function(name: string, scale: number): Model?
			return prop(name, scale, folder)
		end,
	})
	if not ok then
		warn("[ActedMoves] " .. move .. " could not start: " .. tostring(made))
		folder:Destroy()
		if over then
			over()
		end
		return false
	end
	local scene = made :: SetMoves.Scene
	local joined = old ~= nil and scene.joins == true
	loadPictures(folder)
	local function clock(): number
		local held = if RunService:IsStudio() then Workspace:GetAttribute(HOLD) else nil
		if typeof(held) == "number" then
			return held
		end
		return if timer then timer() else Workspace:GetServerTimeNow() - startedAt
	end
	local stepping: RBXScriptConnection? = nil
	local stopped = false
	local calledOff: number? = nil
	local seen = false
	local function stop()
		if stopped then
			return
		end
		stopped = true
		if stepping then
			stepping:Disconnect()
		end
		if runs[figure] and runs[figure].scene == scene then
			runs[figure] = nil
		end
		for _, side in ipairs({ "Left", "Right" }) do
			body:shape(side, nil)
		end
		pcall(scene.clean)
		folder:Destroy()
		if over then
			over()
		end
	end
	runs[figure] = { scene = scene, figure = figure, clock = clock, stop = stop }
	local last = 0
	stepping = RunService.PreSimulation:Connect(function(dt: number)
		local t = clock()
		-- (also when the body is swapped for a grown one meanwhile: its old joints are gone)
		if figure.Parent == nil or root.Parent == nil or t > seconds + (scene.stays or 0) + 0.05 or body.joints.LeftShoulder.Parent == nil
			or body.joints.Root.Parent == nil then
			stop()
			return
		end
		-- (called off by the server: the lifter was called up, left, or the move is over early)
		if figure:GetAttribute(ActedMoves.Attribute) == move then
			seen = true
		elseif seen and calledOff == nil and not (RunService:IsStudio() and Workspace:GetAttribute(HOLD) ~= nil) then
			calledOff = os.clock()
		end
		local share = (if joined then 1 else math.clamp(t / FADE_IN, 0, 1)) * math.clamp((seconds + (scene.stays or 0) - t) / FADE_OUT, 0, 1)
		if calledOff then
			share = math.min(share, 1 - (os.clock() - calledOff) / (scene.fadeOut or 0.25))
			if share <= 0 then
				stop()
				return
			end
		end
		share = math.min(share, scene.share or 1)
		local began = os.clock()
		body:begin(scene.over)
		local good, problem = pcall(scene.step, math.max(t, 0), math.min(math.max(t - last, 0), 0.1), dt)
		last = t
		body:finish(share * share * (3 - 2 * share))
		if RunService:IsStudio() then
			Workspace:SetAttribute("ActedCost", (os.clock() - began) * 1000) -- (thousandths of a second this frame took)
			if Workspace:GetAttribute(HOLD) ~= nil and good then
				local eye, aim, lens = scene.view(math.max(t, 0))
				Workspace:SetAttribute("ActedView", CFrame.lookAt(eye, aim)) -- (a frozen scene, seen from its own camera)
				Workspace:SetAttribute("ActedLens", lens or 50)
			end
		end
		if not good then
			warn("[ActedMoves] " .. move .. " stopped: " .. tostring(problem))
			stop()
		end
	end)
	return true
end

-- Where the lifter's own camera is and looks for the move playing on `figure` now (Meet/CelebrationCinema), or nil.
function ActedMoves.view(figure: Model): (Vector3?, Vector3?, number?)
	local run = runs[figure]
	if run == nil then
		return nil, nil, nil
	end
	return run.scene.view(math.max(run.clock(), 0))
end

function ActedMoves.stop(figure: Model)
	local run = runs[figure]
	if run then
		run.stop()
	end
end

return ActedMoves
