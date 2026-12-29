--!strict
--[[
	FigureShadows
	Client / World

	A person throws a shadow only where the sun reaches them. A dressed muscle body is about 90,000 triangles, and the
	graphics card draws it up to four times more for its shadow. Indoors (the gym, the restaurant, every meet hall) no sun
	gets in, so that shadow is never seen: measured in the play test of 2026-12-29 it was 535,000 of the gym's 1.55 million
	triangles, and the picture was the same without it. Under the gym's roof windows and outside people keep their shadow.

	Close-fitting clothes (shirt, shorts, singlet, sleeves, wraps, belt) never throw one of their own: the body under them
	already throws the same.

	A scene with its own shadow-throwing lamp (the dream's bedroom) tags its folder SceneTag: while it is there, everybody
	keeps their shadow. Looks only, on this player's own screen; nothing is ever sent.

	PERFORMANCE: a few people are looked at every STEP seconds (two or three rays each), nothing every frame.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local FigureShadows = {}

FigureShadows.SceneTag = "ShadowScene"

local STEP = 0.25
local EACH = 6 -- people looked at each step
local FAR = 180 -- studs from the camera: nobody sees a shadow that small
local DARK = 0.5 -- a sun weaker than this (the dark meet halls) throws no shadow anyone can see
local REACH = 400 -- how far a roof can be along the sun's direction

local CLOSE_FITTING: { [string]: boolean } = {
	MuscleTop = true, MuscleShorts = true, MuscleSinglet = true, MuscleJoggers = true, MuscleBelt = true,
	LeftSleeve = true, RightSleeve = true, LeftKneeSleeve = true, RightKneeSleeve = true,
	LeftWristWrap = true, RightWristWrap = true,
}

type Figure = { model: Model, off: { [BasePart]: boolean } }
local figures: { Figure } = {}
local known: { [Instance]: boolean } = {}
local started = false

local function add(d: Instance)
	if not (d:IsA("Humanoid") or d:IsA("AnimationController")) then
		return
	end
	local model = d.Parent
	if model and model:IsA("Model") and not known[model] then
		known[model] = true
		table.insert(figures, { model = model, off = {} })
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.IgnoreWater = true

local function inSun(from: Vector3, model: Model): boolean
	if Lighting.Brightness < DARK then
		return false
	end
	local toLight = Lighting:GetSunDirection()
	if toLight.Y <= 0 then
		toLight = Lighting:GetMoonDirection()
	end
	local skip: { Instance } = { model }
	for _ = 1, 8 do
		params.FilterDescendantsInstances = skip
		local hit = Workspace:Raycast(from, toLight * REACH, params)
		if hit == nil then
			return true
		end
		local part = hit.Instance :: BasePart
		local owner = part:FindFirstAncestorWhichIsA("Model")
		if part:IsA("Terrain") or (part.CastShadow and part.Transparency < 0.3 and not (owner and known[owner])) then
			return false
		end
		table.insert(skip, part) -- (glass, something with no shadow, another person: the light goes on)
	end
	return true
end

local function look(figure: Figure, eye: Vector3, scene: boolean)
	local model = figure.model
	local root = model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("Head") or model.PrimaryPart
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local at = root.Position
	local wanted = scene or ((at - eye).Magnitude < FAR and (inSun(at + Vector3.new(0, 2.5, 0), model) or inSun(at - Vector3.new(0, 1.5, 0), model)))
	local torso = model:FindFirstChild("UpperTorso")
	local bodyThrows = torso ~= nil and torso:IsA("BasePart") and torso.Transparency < 1
	for part in pairs(figure.off) do
		if part.Parent == nil then
			figure.off[part] = nil
		elseif wanted and not (bodyThrows and CLOSE_FITTING[part.Name]) then
			figure.off[part] = nil
			part.CastShadow = true
		end
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BasePart") and d.CastShadow and (not wanted or (bodyThrows and CLOSE_FITTING[d.Name])) then
			figure.off[d] = true
			d.CastShadow = false
		end
	end
end

function FigureShadows.start()
	if started then
		return
	end
	started = true
	Workspace.DescendantAdded:Connect(add)
	for _, d in ipairs(Workspace:GetDescendants()) do
		add(d)
	end
	local at = 0
	while true do
		task.wait(STEP)
		local camera = Workspace.CurrentCamera
		if camera and #figures > 0 then
			local eye = camera.CFrame.Position
			local scene = #CollectionService:GetTagged(FigureShadows.SceneTag) > 0
			local own = Players.LocalPlayer.Character
			for _ = 1, math.min(EACH, #figures) do
				at = at % #figures + 1
				local figure = figures[at]
				if not figure.model:IsDescendantOf(Workspace) then
					-- (gone, or streamed out: it is taken up again when it comes back)
					known[figure.model] = nil
					figures[at] = figures[#figures]
					figures[#figures] = nil
					if #figures == 0 then
						break
					end
				else
					look(figure, eye, scene)
				end
			end
			-- (the player walks in and out of doors: looked at every step)
			if own and known[own] then
				for _, figure in ipairs(figures) do
					if figure.model == own then
						look(figure, eye, scene)
						break
					end
				end
			end
		end
	end
end

return FigureShadows
