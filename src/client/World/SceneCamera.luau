--!strict
--[[
	SceneCamera
	Client / World

	The camera of a scene the player's own lifter acts out (Meet/EclipseWalk, Meet/ShadowLeaves; user 2026-12-24: "we just need
	more vfx camera shake or anything, anything that adds emotion ... there is just no Prescence like its a special cutscene").
	Drawn over whatever camera the meet has at that moment, and taken off again before the next frame, so the meet's own
	cameras never notice: when the scene lets go, theirs is where it should be.

		take(view)      the scene's own shot from now on; the function it returns gives the camera back over some seconds
		shake(...)      one hit: a sharp jolt that dies away, less from far off
		rumble(...)     a tremble for as long as it is set, each frame
		black(u)        0..1, the picture (not the menus) to black: only to hide a change of place

	A player who has "Reduce Motion" on in Roblox's settings gets no shake.
	PERFORMANCE: nothing runs while nothing is asked for.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local APPLY, UNDO = "SceneCameraApply", "SceneCameraUndo"
local HEARD_STUDS = 70 -- (from here on a hit is not felt at all)
local MOST = 1.6

local SceneCamera = {}

export type View = () -> (Vector3, Vector3, number?)
type Hit = { at: number, power: number, seconds: number }
local hits: { Hit } = {}
local trembling, trembledAt = 0, 0
local shot: View? = nil
local shotToken = 0
local letGoAt: number?, letGoSeconds = nil, 1
local last: { CFrame | number }? = nil -- (the scene's last picture, to go from)
local before: { cf: CFrame, fov: number, set: CFrame, camera: Camera }? = nil
local running = false
local cover: Frame? = nil

local function undo()
	local was = before
	before = nil
	if was and was.camera.Parent and was.camera.CFrame:FuzzyEq(was.set, 1e-3) then
		was.camera.CFrame, was.camera.FieldOfView = was.cf, was.fov
	end
end

local function stop()
	running = false
	undo()
	RunService:UnbindFromRenderStep(APPLY)
	RunService:UnbindFromRenderStep(UNDO)
end

local function apply()
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local now = os.clock()
	local cf, fov = camera.CFrame, camera.FieldOfView
	local out, outFov = cf, fov
	if shot then
		local eye, look, lens = shot()
		out, outFov = CFrame.lookAt(eye, look), lens or fov
		last = { out, outFov }
	elseif letGoAt and last then
		local u = math.clamp((now - letGoAt) / letGoSeconds, 0, 1)
		u = u * u * u * (u * (u * 6 - 15) + 10)
		out = (last[1] :: CFrame):Lerp(cf, u)
		outFov = (last[2] :: number) + (fov - (last[2] :: number)) * u
		if u >= 1 then
			letGoAt, last = nil, nil
		end
	end
	local power = if now - trembledAt < 0.2 then trembling else 0
	for i = #hits, 1, -1 do
		local hit = hits[i]
		local u = (now - hit.at) / hit.seconds
		if u >= 1 then
			table.remove(hits, i)
		else
			power += hit.power * (1 - u) ^ 2
		end
	end
	if power > 0.002 and not GuiService.ReducedMotionEnabled then
		power = math.min(power, MOST)
		local s = now * 17
		out *= CFrame.new(math.noise(s, 1.7) * 0.55 * power, math.noise(s, 9.2) * 0.75 * power, 0)
			* CFrame.Angles(math.rad(math.noise(s, 4.4) * 2.6 * power), math.rad(math.noise(s, 6.1) * 2.2 * power), math.rad(math.noise(s, 12.9) * 3.4 * power))
	end
	if out ~= cf or outFov ~= fov then
		before = { cf = cf, fov = fov, set = out, camera = camera }
		camera.CFrame, camera.FieldOfView = out, outFov
		;(before :: any).set = camera.CFrame
	elseif shot == nil and #hits == 0 and letGoAt == nil and now - trembledAt > 0.3 then
		stop()
	end
end

local function start()
	if not running then
		running = true
		-- (after the meet's own cameras, their smoother and the lift's own push, and off again before any of them)
		RunService:BindToRenderStep(APPLY, Enum.RenderPriority.Last.Value + 3, apply)
		RunService:BindToRenderStep(UNDO, Enum.RenderPriority.First.Value - 3, undo)
	end
end

-- WHO IS ABOUT, by where they stand: people's parts can't be found by Roblox's own searches (CanQuery is off on them, for
-- speed), so a search round the camera never saw the coach (Studio 2026-12-24).
type Person = { model: Model, root: BasePart, wide: number, tall: number }
local function peopleAbout(): { Person }
	local list: { Person } = {}
	local mine = Players.LocalPlayer.Character
	for _, humanoid in ipairs(Workspace:QueryDescendants("Humanoid")) do
		local model = humanoid.Parent
		local root = model and model:FindFirstChild("HumanoidRootPart")
		if model and model:IsA("Model") and model ~= mine and root and root:IsA("BasePart") then
			local torso, head = model:FindFirstChild("UpperTorso"), model:FindFirstChild("Head")
			table.insert(list, {
				model = model, root = root,
				wide = (if torso and torso:IsA("BasePart") then torso.Size.X / 2 else 1) + 1.1, -- (with their arms)
				tall = if head and head:IsA("BasePart") then math.clamp((head.Position - root.Position).Magnitude + head.Size.Y, 2, 7) else 4,
			})
		end
	end
	return list
end

local function isIn(person: Person, at: Vector3, more: number): boolean
	local off = at - person.root.Position
	return math.abs(off.Y) < person.tall + more and Vector2.new(off.X, off.Z).Magnitude < person.wide + more
end

-- Everyone about but the player's own body, `skip` left out: `room(spot)` = the studs from there to the nearest one's edge.
-- (someone on their way counts where they are going too: the coach walked right into the picture, Studio 2026-12-26)
function SceneCamera.people(skip: { Instance }): (Vector3) -> number
	local people = peopleAbout()
	return function(spot: Vector3): number
		local least = 99
		for _, person in ipairs(people) do
			if person.root.Parent and not table.find(skip, person.model :: Instance) then
				local off = spot - person.root.Position
				if math.abs(off.Y) < 12 then
					least = math.min(least, Vector2.new(off.X, off.Z).Magnitude - person.wide)
				end
				local goes = person.model:GetAttribute("WalksTo")
				if typeof(goes) == "Vector3" and math.abs(spot.Y - goes.Y) < 12 then
					least = math.min(least, Vector2.new(spot.X - goes.X, spot.Z - goes.Z).Magnitude - person.wide)
				end
			end
		end
		return least
	end
end

-- Whether someone stands on the straight way from `a` to `b` (the player's own body does not count).
local function someoneBetween(a: Vector3, b: Vector3, people: { Person }): boolean
	local steps = math.clamp(math.ceil((b - a).Magnitude), 1, 28)
	for i = 0, steps do
		local at = a:Lerp(b, i / steps)
		for _, person in ipairs(people) do
			if person.root.Parent and isIn(person, at, 0.3) then
				return true
			end
		end
	end
	return false
end

-- The player's own camera can stand inside the coach by the time it is given back (they walk up to the lifter during the
-- scene): swung round the lifter, no further than it must, to where nobody is. Where it ends up.
local function clearHome(camera: Camera, home: CFrame, people: { Person }): CFrame
	local character = Players.LocalPlayer.Character
	local head = character and character:FindFirstChild("Head")
	if camera.CameraType ~= Enum.CameraType.Custom or not (head and head:IsA("BasePart")) then
		return home
	end
	local centre = head.Position
	local arm = home.Position - centre
	if arm.Magnitude < 2 or arm.Magnitude > 40 then
		return home
	end
	local walls = RaycastParams.new()
	walls.FilterType = Enum.RaycastFilterType.Exclude
	walls.FilterDescendantsInstances = { character :: any }
	for _, degrees in ipairs({ 0, 30, -30, 60, -60, 95, -95, 135, -135, 180 }) do
		local way = CFrame.Angles(0, math.rad(degrees), 0) * arm
		local eye = centre + way
		-- (the nearest stretch is the lifter's own room: whoever talks to them may stand there)
		if not someoneBetween(centre + way * 0.55, eye, people) and (degrees == 0 or Workspace:Raycast(centre, way, walls) == nil) then
			if degrees == 0 then
				return home
			end
			local turned = CFrame.lookAt(eye, centre)
			camera.CFrame = turned
			return turned
		end
	end
	return home
end

-- During a scene and for some seconds after it, whoever walks right into the camera is out of this player's picture until they
-- are out of it again (the coach comes up to the lifter as an exit ends: it looked out from inside his head, State meet in
-- Studio 2026-12-24). A few distances a frame, and only for that long.
local LENS = "SceneCameraLens"
local gone: { [Model]: { Instance } } = {} -- (whoever is out of the picture now, and what of them)
local function back(model: Model)
	for _, item in ipairs(gone[model]) do
		(item :: any).LocalTransparencyModifier = 0
	end
	gone[model] = nil
end
local function keepLensClear(seconds: number, people: { Person })
	local ends = os.clock() + seconds
	RunService:UnbindFromRenderStep(LENS)
	-- (after the scene's camera is on)
	RunService:BindToRenderStep(LENS, Enum.RenderPriority.Last.Value + 4, function()
		local camera = Workspace.CurrentCamera
		local over = os.clock() > ends or camera == nil
		local close: { [Model]: boolean } = {}
		if not over then
			-- (a little further to come back than to go, so nobody blinks at the edge)
			local eye, ahead = (camera :: Camera).CFrame.Position, (camera :: Camera).CFrame.LookVector
			for _, person in ipairs(people) do
				local more = if gone[person.model] then 1.4 else 0.9
				-- (or right before the lens, where a shoulder fills half the picture)
				if person.root.Parent and (isIn(person, eye, more) or isIn(person, eye + ahead * 2, more) or isIn(person, eye + ahead * 3.5, more - 0.6)) then
					close[person.model] = true
				end
			end
		end
		for model in pairs(close) do
			if gone[model] == nil then
				local items: { Instance } = {}
				for _, item in ipairs(model:GetDescendants()) do
					if (item:IsA("BasePart") or item:IsA("Decal")) and item.LocalTransparencyModifier < 1 then
						table.insert(items, item)
					end
				end
				gone[model] = items
			end
			-- (every frame: Meet/MeetLensClear fades the coach by the meet's own camera meanwhile)
			for _, item in ipairs(gone[model]) do
				(item :: any).LocalTransparencyModifier = 1
			end
		end
		for model in pairs(gone) do
			if not close[model] then
				back(model)
			end
		end
		if over then
			RunService:UnbindFromRenderStep(LENS)
		end
	end)
end

-- How much of the way from `aim` to `eye` is free of people (0..1), not counting `who` or anyone right beside the aim.
function SceneCamera.freeOfPeople(aim: Vector3, eye: Vector3, who: Model?): number
	local way = eye - aim
	local far = way.Magnitude
	local people = peopleAbout()
	for d = 2.5, far, 0.5 do
		local at = aim + way * (d / far)
		for _, person in ipairs(people) do
			if person.model ~= who and not isIn(person, aim, 0.5) and isIn(person, at, 0.6) then
				return math.clamp((d - 1.5) / far, 0.1, 1)
			end
		end
	end
	return 1
end

-- The scene's shot: `view` says every frame where the camera is, what it looks at and its lens. Returns the way to give it back.
-- (`hold`: the last picture stays this long first, for a scene that follows at once and takes it over: the coach walking up
-- made it a cut to the ordinary camera and back between the two, bench miss in Studio 2026-12-25)
function SceneCamera.take(view: View): (number, number?) -> ()
	shotToken += 1
	local mine = shotToken
	shot, letGoAt = view, nil
	start()
	keepLensClear(60, peopleAbout())
	local function giveBack(seconds: number, hold: number?)
		if shotToken ~= mine or shot == nil then
			return
		end
		if hold then
			task.delay(hold, giveBack, seconds)
			return
		end
		shot = nil
		-- (gliding back it went through the coach's head as he walked up to them, State meet in Studio 2026-12-24: a plain
		-- cut when someone is in the way)
		local camera = Workspace.CurrentCamera
		local people = peopleAbout()
		if last and camera then
			local home = if before then before.cf else clearHome(camera, camera.CFrame, people)
			if someoneBetween((last[1] :: CFrame).Position, home.Position, people) then
				seconds = 0.01
			end
		end
		letGoAt, letGoSeconds = os.clock(), math.max(seconds, 0.01)
		keepLensClear(letGoSeconds + 4, people)
	end
	return giveBack
end

-- New people have come into the scene since its shot began: they too stay clear of the lens (a spotter running in filled the
-- whole picture, bench miss in Studio 2026-12-26).
function SceneCamera.someoneCame()
	if shot then
		keepLensClear(60, peopleAbout())
	end
end

-- What is on the screen now, a scene's shot included: for a scene that starts from there instead of cutting.
function SceneCamera.shown(): (CFrame, number)
	local camera = Workspace.CurrentCamera
	if (shot or letGoAt) and last then
		return last[1] :: CFrame, last[2] :: number
	end
	return if camera then camera.CFrame else CFrame.identity, if camera then camera.FieldOfView else 70
end

local function felt(at: Vector3?): number
	local camera = Workspace.CurrentCamera
	if at == nil or camera == nil then
		return 1
	end
	return math.clamp(1 - ((camera.CFrame.Position - at).Magnitude - 14) / (HEARD_STUDS - 14), 0, 1)
end

function SceneCamera.shake(power: number, seconds: number, at: Vector3?)
	power *= felt(at)
	if power > 0.01 then
		table.insert(hits, { at = os.clock(), power = power, seconds = seconds })
		start()
	end
end

function SceneCamera.rumble(power: number, at: Vector3?)
	power *= felt(at)
	if power > 0.01 then
		trembling, trembledAt = power, os.clock()
		start()
	end
end

function SceneCamera.black(u: number)
	if u <= 0.001 then
		if cover then
			local gui = cover.Parent
			cover = nil
			if gui then
				gui:Destroy()
			end
		end
		return
	end
	if cover == nil then
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.IgnoreGuiInset, gui.DisplayOrder, gui.ResetOnSpawn = "SceneBlack", true, -50, false
		local frame = Instance.new("Frame")
		frame.Size, frame.BackgroundColor3, frame.BorderSizePixel = UDim2.fromScale(1, 1), Color3.new(), 0
		frame.Parent = gui
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		cover = frame
	end
	(cover :: Frame).BackgroundTransparency = 1 - math.min(u, 1)
end

return SceneCamera
