--!strict
--[[
	SpotterSquash
	Client / Meet

	The platform's spotters squashed flat where they stand, and sprung back to full height (user 2026-12-25, on Sun Wukong's miss:
	"it would also be funny if the spotters are smushed"). A copy of each is what is seen, pressed about the floor under the
	spotter; the real one goes on doing its job out of sight (MeetSpotterAnimator), so at full height the two are the same
	picture and nobody sees them change places. Looks only, on this screen.

		press(at, studs)   everyone within `studs` of `at` is flat from now on
		show()             a wobble, and the sound of it: as whatever pressed them comes off
		pop(index)         number `index` springs back up; all of them do by themselves after a while

	PERFORMANCE: three figures of about 25 parts, for some five seconds of one lifter's miss.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local MeetSpotterAnimator = require(script.Parent:WaitForChild("MeetSpotterAnimator"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))

local SpotterSquash = {}

local FLAT, WIDE = 0.17, 1.5 -- (of their height, and of their width)
local BACK_BY_THEMSELVES = 6.5
-- (ElevenLabs, art/scripts/make_wukong_sound.py; ids in art/ui/wukong/wukong_uploads.json)
local SQUASH_SOUND, POP_SOUND = "rbxassetid://94133411980982", "rbxassetid://131947153689527"

-- (`at`, `floor`: as they were when it landed on them: flat, they stay there, whatever the real one goes on to do)
type Pair = { real: BasePart, copy: BasePart, size: Vector3, at: CFrame, over: number }
type Flat = { floor: Vector3, spotter: Model, model: Model, pairs: { Pair }, was: { [any]: number }, face: any, shownAt: number?, popAt: number? }
local flats: { Flat } = {}
local stepping: RBXScriptConnection? = nil
local pressedAt = 0

local function undo(flat: Flat)
	for item, before in pairs(flat.was) do
		item.Transparency = before
	end
	flat.model:Destroy()
end

local function play(flat: Flat, id: string, volume: number, speed: number)
	local root = flat.spotter:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local sound = Instance.new("Sound")
		sound.SoundId, sound.Volume, sound.PlaybackSpeed = id, volume, speed
		sound.RollOffMinDistance, sound.RollOffMaxDistance = 18, 90
		sound.Parent = root
		sound:Play()
		Debris:AddItem(sound, 4)
	end
end

-- Flat, the clothes lie a little over the skin, or it shows through them in patches: white edges, then the cloth, then prints.
local function overSkin(name: string): number
	if string.find(name, "Print", 1, true) then
		return 0.11
	end
	return if string.find(name, "__", 1, true) then (if string.find(name, "White", 1, true) then 0.05 else 0.08) else 0
end

local function floorOf(spotter: Model): Vector3
	local root, feet = MeetSpotterAnimator.standing(spotter)
	local at = if root then root.Position else spotter:GetPivot().Position
	return Vector3.new(at.X, if root then feet else at.Y - 3, at.Z)
end

-- `home`: 0 where they were pressed, 1 where the real one is now
local function place(flat: Flat, tall: number, wide: number, hop: number, home: number)
	local floor = if home > 0 then flat.floor:Lerp(floorOf(flat.spotter), home) else flat.floor
	local press = Vector3.new(wide, tall, wide)
	for _, pair in ipairs(flat.pairs) do
		local cf = if home > 0 then pair.at:Lerp(pair.real.CFrame, home) else pair.at
		-- (each part's own axes pressed too, so a raised arm goes flat with the rest)
		local x, y, z = cf.XVector * press, cf.YVector * press, cf.ZVector * press
		local up = y.Unit
		local back = z - up * z:Dot(up)
		back = if back.Magnitude > 1e-3 then back.Unit else cf.ZVector
		pair.copy.Size = Vector3.new(pair.size.X * x.Magnitude, pair.size.Y * y.Magnitude, pair.size.Z * z.Magnitude)
		pair.copy.CFrame = CFrame.fromMatrix(floor + (cf.Position - floor) * press + Vector3.new(0, hop + pair.over * math.clamp(1 - tall, 0, 1), 0), up:Cross(back), up, back)
	end
end

local function step()
	local now = os.clock()
	for i = #flats, 1, -1 do
		local flat = flats[i]
		if not flat.spotter:IsDescendantOf(Workspace) then
			flat.model:Destroy()
			table.remove(flats, i)
			continue
		end
		if flat.popAt == nil and now - pressedAt > BACK_BY_THEMSELVES + i * 0.25 then
			flat.popAt = now
		end
		if flat.popAt and now >= flat.popAt then
			local u = now - flat.popAt
			if u > 0.75 then
				undo(flat)
				table.remove(flats, i)
				continue
			end
			-- up past their height, and the spring goes out of it
			local spring = 1 - math.exp(-7 * u) * math.cos(17 * u)
			local still = math.clamp((0.75 - u) / 0.15, 0, 1)
			local tall = 1 + (FLAT - 1) * (1 - spring) * still
			place(flat, math.max(tall, FLAT), 1 + (WIDE - 1) * (1 - spring) * still, 1.1 * math.sin(math.pi * math.clamp(u / 0.34, 0, 1)), math.clamp(u / 0.5, 0, 1) ^ 2)
			SceneFigure.face(flat.face, "gasp", "calm", math.clamp(u / 0.6, 0, 1))
		else
			local a = if flat.shownAt then now - flat.shownAt else 0
			local wobble = if flat.shownAt then 0.35 * math.exp(-3.2 * a) * math.sin(a * 24 + i) else 0
			place(flat, FLAT * (1 + wobble), WIDE * (1 - 0.25 * wobble), 0, 0)
		end
	end
	if #flats == 0 and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

-- (`stand`, `room`: where the lifter will be let out, and how far from it a flat one lies at least: the one who had come in to
-- catch them was a mat under their feet, and sprang up through them, State meet in Studio 2026-12-25)
local function clearOf(floor: Vector3, stand: CFrame?, room: number?): Vector3
	if stand == nil or room == nil then
		return Vector3.zero
	end
	local off = Vector3.new(floor.X - stand.X, 0, floor.Z - stand.Z)
	if off.Magnitude >= room then
		return Vector3.zero
	end
	local behind = -Vector3.new(stand.LookVector.X, 0, stand.LookVector.Z)
	local way = if off.Magnitude > room * 0.6 then off.Unit elseif behind.Magnitude > 0.1 then behind.Unit else Vector3.zAxis
	return Vector3.new(stand.X, floor.Y, stand.Z) + way * room - floor
end

function SpotterSquash.press(at: Vector3, studs: number, stand: CFrame?, room: number?)
	for _, flat in ipairs(flats) do
		undo(flat)
	end
	table.clear(flats)
	for _, spotter in ipairs(SenpuKit.spottersNear(at, studs)) do
		-- (each part told by a number: a copy's list of parts is not always in the same order)
		local reals: { [any]: BasePart } = {}
		local was: { [any]: number } = {}
		for i, real in ipairs(spotter:GetDescendants()) do
			if real:IsA("BasePart") then
				reals[i] = real
				real:SetAttribute("Squash", i)
			end
			if real:IsA("BasePart") or real:IsA("Decal") then
				was[real] = real.Transparency
			end
		end
		local model = spotter:Clone()
		for _, tag in ipairs(CollectionService:GetTags(model)) do
			CollectionService:RemoveTag(model, tag)
		end
		model.Name = "FlatSpotter"
		local floor = floorOf(spotter)
		local aside = clearOf(floor, stand, room)
		local copies = model:GetDescendants()
		local list: { Pair } = {}
		for _, copy in ipairs(copies) do
			if copy:IsA("BasePart") then
				copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow = true, false, false, false, false
				local real = reals[copy:GetAttribute("Squash")]
				if real then
					table.insert(list, { real = real, copy = copy, size = real.Size, at = real.CFrame + aside, over = overSkin(real.Name) })
				end
			end
		end
		for _, item in ipairs(copies) do
			if item:IsA("JointInstance") or item:IsA("Constraint") or item:IsA("WeldConstraint") or item:IsA("Humanoid") or item:IsA("LuaSourceContainer") then
				item:Destroy()
			end
		end
		local head = model:FindFirstChild("Head")
		local face = { face = head and head:FindFirstChildOfClass("FaceControls") }
		SceneFigure.face(face :: any, "calm", "gasp", 1)
		for item in pairs(was) do
			item.Transparency = 1
		end
		local flat: Flat = { floor = floor + aside, spotter = spotter, model = model, pairs = list, was = was, face = face, shownAt = nil, popAt = nil }
		place(flat, FLAT, WIDE, 0, 0)
		model.Parent = Workspace
		table.insert(flats, flat)
	end
	pressedAt = os.clock()
	if #flats > 0 and stepping == nil then
		stepping = RunService.RenderStepped:Connect(step)
	end
end

function SpotterSquash.show()
	for i, flat in ipairs(flats) do
		flat.shownAt = os.clock()
		if i == 1 then
			play(flat, SQUASH_SOUND, 1.1, 1)
		end
	end
end

function SpotterSquash.pop(index: number)
	-- (counted among those still flat: whoever is up already has gone from the list)
	local waiting = 0
	for _, flat in ipairs(flats) do
		if flat.popAt == nil then
			waiting += 1
			if waiting == index then
				flat.popAt = os.clock()
				play(flat, POP_SOUND, 1, 0.92 + 0.1 * #flats)
				return
			end
		end
	end
end

return SpotterSquash
