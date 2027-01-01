--!strict
--[[
	AuraPace
	Client / World

	How much of an aura each wearer gets on this screen, right now (GearGlow, ChakraCloak and QueenAura ask).

	WALKING IT IS CALM (user 2026-12-30: "calm down the walking trail, its so much that players cant even see themselves"): the
	flames stay where they were lit, so on the move all of them were left between the camera and the player's back. On the
	move there are fewer, they are smaller, gone sooner, keep most of the wearer's pace and are drawn behind the body. In the
	air the same, but they never follow a jump. Standing still the whole aura is there.

	ONLY THE NEAREST FEW HAVE ALL OF IT: this player first, then whoever is lifting, then by distance. On a phone, or while the
	picture runs slowly, fewer do. Nobody's clothes or body change with it.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))

local AuraPace = {}

-- { how many wearers, how much of the aura each has }, nearest first; everybody after that has none
local PC: { { number } } = { { 4, 1 }, { 4, 0.45 }, { 6, 0.2 } }
local SMALL: { { number } } = { { 1, 0.8 }, { 2, 0.4 } }
local FAR, FAR_SHARE = 45, 0.5
local RANK_SECONDS = 0.3
local WALKS, AIR = 4, 7 -- studs a second along the ground, and up or down
local CALM_AFTER = 0.25 -- seconds standing before the whole aura is back

-- How the flames are while moving: how many, how long they last, their size, how much of the wearer's pace they keep, how much
-- further behind the body they are drawn.
type Way = { rate: number, life: number, size: number, keeps: number, back: number }
local WAYS: { [string]: Way } = {
	still = { rate = 1, life = 1, size = 1, keeps = 0, back = 0 },
	walk = { rate = 0.4, life = 0.5, size = 0.6, keeps = 0.75, back = 2.2 },
	air = { rate = 0.25, life = 0.5, size = 0.6, keeps = 0, back = 2.2 },
	sit = { rate = 0.5, life = 0.6, size = 0.55, keeps = 0, back = 1.6 }, -- (full size they covered whoever sat in them, 2026-12-30)
}

-- A CLOSE SHROUD (Haruki Senpu's chakra cloak): small licks hugging the outline. They hide nobody, so they stay as many on the
-- move, and go along with the body instead of being left behind.
local CLOSE: { [string]: Way } = {
	still = { rate = 1, life = 1, size = 1, keeps = 0.6, back = 0 },
	walk = { rate = 1, life = 0.7, size = 0.95, keeps = 0.9, back = 0.5 },
	air = { rate = 0.9, life = 0.7, size = 0.95, keeps = 0.9, back = 0.5 },
	sit = { rate = 0.8, life = 0.9, size = 0.9, keeps = 0.6, back = 0.4 },
}

type One = { root: BasePart?, last: Vector3?, at: number, how: string, moved: number, asked: number, share: number, place: number }
local all: { [Model]: One } = {}
local slow = false -- (the picture runs slowly: AuraPace.isTight)
local rankedAt = 0

local function rootOf(figure: Model): BasePart?
	local root = figure:FindFirstChild("HumanoidRootPart") or figure:FindFirstChild("UpperTorso")
	return if root and root:IsA("BasePart") then root else nil
end

local function rank(now: number)
	rankedAt = now
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local own = Players.LocalPlayer.Character
	local list: { { one: One, order: number, away: number } } = {}
	for figure, one in pairs(all) do
		local root = one.root
		if now - one.asked > 1 or root == nil or root.Parent == nil then
			all[figure] = nil
			continue
		end
		local way = root.Position - eye
		local away = way.Magnitude
		local order = away
		if figure == own then
			order = 0
		else
			if figure:GetAttribute("MeetLift") ~= nil then
				order *= 0.5
			end
			if away > 12 and way:Dot(look) < 0 then
				order += 200 -- (behind the camera)
			end
		end
		table.insert(list, { one = one, order = order, away = away })
	end
	table.sort(list, function(a, b)
		return a.order < b.order
	end)
	local steps = if AuraPace.isTight() then SMALL else PC
	local step, used = 1, 0
	for i, entry in ipairs(list) do
		while steps[step] and used >= steps[step][1] do
			step, used = step + 1, 0
		end
		used += 1
		local share = if steps[step] then steps[step][2] else 0
		entry.one.share = share * (if entry.away > FAR then FAR_SHARE else 1)
		entry.one.place = i
	end
end

-- On a bench or a chair between lifts: the thighs lie flat and the back is upright. (In a lift the flames are as they were.)
local function sits(figure: Model): boolean
	if figure:GetAttribute("MeetLift") ~= nil then
		return false
	end
	local thigh, chest = figure:FindFirstChild("LeftUpperLeg"), figure:FindFirstChild("UpperTorso")
	return thigh ~= nil and chest ~= nil and thigh:IsA("BasePart") and chest:IsA("BasePart") and math.abs(thigh.CFrame.UpVector.Y) < 0.55
		and chest.CFrame.UpVector.Y > 0.7
end

local function of(figure: Model): One
	local now = os.clock()
	local one = all[figure]
	if one == nil then
		one = { root = rootOf(figure), last = nil, at = now, how = "still", moved = 0, asked = now, share = 0, place = 99 }
		all[figure] = one
		rankedAt = 0
	end
	one.asked = now
	local root = one.root
	if root and now - one.at >= 0.08 then
		local here = root.Position
		if one.last then
			local pace = (here - one.last) / (now - one.at)
			local how = if math.abs(pace.Y) > AIR then "air" elseif Vector3.new(pace.X, 0, pace.Z).Magnitude > WALKS then "walk" else "still"
			if how == "still" and sits(figure) then
				one.how = "sit"
			elseif how ~= "still" then
				one.how, one.moved = how, now
			elseif now - one.moved > CALM_AFTER then
				one.how = how
			end
		end
		one.last, one.at = here, now
	end
	if now - rankedAt > RANK_SECONDS then
		rank(now)
	end
	return one
end

-- 0..1 of its aura this wearer has now, and how near they are among all wearers (1 = first).
function AuraPace.share(figure: Model): (number, number)
	local one = of(figure)
	return one.share, one.place
end

-- "still", "walk", "air" or "sit".
function AuraPace.how(figure: Model): string
	return of(figure).how
end

-- A phone, or a picture that runs slowly.
function AuraPace.isTight(): boolean
	return slow or UIStyle.isTouchOnly()
end

local function scaled(sizes: NumberSequence, by: number): NumberSequence
	local points = {}
	for _, p in ipairs(sizes.Keypoints) do
		table.insert(points, NumberSequenceKeypoint.new(p.Time, p.Value * by, p.Envelope * by))
	end
	return NumberSequence.new(points)
end

type First = { life: NumberRange, size: NumberSequence, z: number, how: string }
local firsts: { [ParticleEmitter]: First } = setmetatable({}, { __mode = "k" }) :: any
-- Sets a flame for how its wearer moves; returns how many of its flames to let out (0..1). (`close`: one of a close shroud)
function AuraPace.tune(e: ParticleEmitter, figure: Model, close: boolean?): number
	local one = of(figure)
	if one.share <= 0 then
		return 0
	end
	local first = firsts[e]
	if first == nil then
		first = { life = e.Lifetime, size = e.Size, z = e.ZOffset, how = "" }
		firsts[e] = first
	end
	local way = (if close then CLOSE else WAYS)[one.how]
	if first.how ~= one.how then
		first.how = one.how
		e.Lifetime = NumberRange.new(first.life.Min * way.life, first.life.Max * way.life)
		e.Size = scaled(first.size, way.size)
		e.VelocityInheritance = way.keeps
		e.ZOffset = first.z - way.back
	end
	return one.share * way.rate
end

-- (slow = under 30 pictures a second for 2 seconds; over again after 6 seconds at 45 or more)
local mean, badFor, goodFor = 1 / 60, 0, 0
RunService.Heartbeat:Connect(function(dt: number)
	mean += (math.min(dt, 0.2) - mean) * 0.05
	badFor = if mean > 1 / 30 then badFor + dt else 0
	goodFor = if mean < 1 / 45 then goodFor + dt else 0
	if badFor > 2 then
		slow = true
	elseif goodFor > 6 then
		slow = false
	end
end)

return AuraPace
