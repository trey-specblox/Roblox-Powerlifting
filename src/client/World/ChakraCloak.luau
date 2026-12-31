--!strict
--[[
	ChakraCloak
	Client / World

	The Gold Gale set's cloak is alive (user 2026-12-25: "it's not like an aura or a cloak, it's just still the color orange,
	have it like an actual animated chakra cloak"):

		the flow    gold light running up over every piece of the set, all the time
		the cloak   strips of streaming flame from the shoulder blades and the hips down to the calves, open at the front. Each
		            hangs from the body and swings behind it: a small spring, so it trails a walk and settles in a squat

	Looks only, on this player's screen, for every wearer near the camera (GearGlow finds them and asks `keep`).
	The pictures: art/scripts/make_senpu_cloak_01.py. Nobody's body or garment is changed.

	PERFORMANCE: thirteen beams and twenty textures a wearer, no parts, nothing beyond NEAR studs, and only the nearest few have it.
	Moving a texture on a body makes Roblox build that whole body again: with ten wearers in the hall that was 6 ms of every frame
	(2026-12-30). So the light runs only on the nearest wearer, FLOW_RATE times a second; on the others it lies still.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AuraPace = require(script.Parent:WaitForChild("AuraPace"))

local ChakraCloak = {}

local V = Vector3.new
local STREAM, FLOW = "rbxassetid://102405182667053", "rbxassetid://91778156302846"
local NEAR = 75
local MOST, MOST_TIGHT = 3, 1 -- wearers with a cloak at once (tight: a phone, or a slow picture)
local FLOW_RATE = 15
local WALKING = 0.65 -- how much of it is seen on the move
local GOLD, FIRE, EMBER = Color3.fromRGB(255, 196, 66), Color3.fromRGB(255, 116, 8), Color3.fromRGB(220, 40, 0)

-- The strips: where round the body (degrees from the middle of the back), from the shoulder blades or the hips, how far down (1 =
-- the calf), how wide at the top and at the hem, how far the hem stands off.
type Strip = { round: number, high: boolean, long: number, top: number, hem: number, off: number }
local STRIPS: { Strip } = {
	{ round = 0, high = true, long = 1.0, top = 1.5, hem = 2.3, off = 1.0 },
	{ round = -30, high = true, long = 0.98, top = 1.35, hem = 2.2, off = 1.05 }, { round = 30, high = true, long = 0.98, top = 1.35, hem = 2.2, off = 1.05 },
	-- (over the shoulders and out past the arms: what is seen of it from the front)
	{ round = -56, high = true, long = 0.92, top = 1.2, hem = 2.0, off = 1.25 }, { round = 56, high = true, long = 0.92, top = 1.2, hem = 2.0, off = 1.25 },
	-- the hips, round to the front, open in the middle
	{ round = -20, high = false, long = 0.96, top = 1.3, hem = 1.9, off = 0.70 }, { round = 20, high = false, long = 0.96, top = 1.3, hem = 1.9, off = 0.70 },
	{ round = -64, high = false, long = 0.94, top = 1.25, hem = 1.9, off = 0.95 }, { round = 64, high = false, long = 0.94, top = 1.25, hem = 1.9, off = 0.95 },
	{ round = -98, high = false, long = 0.88, top = 1.15, hem = 1.7, off = 0.90 }, { round = 98, high = false, long = 0.88, top = 1.15, hem = 1.7, off = 0.90 },
	{ round = -126, high = false, long = 0.76, top = 0.9, hem = 1.25, off = 0.70 }, { round = 126, high = false, long = 0.76, top = 0.9, hem = 1.25, off = 0.70 },
}
local FACES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }

type Hung = { how: Strip, top: Attachment, hem: Attachment, beam: Beam, at: Vector3?, going: Vector3 }
type Cloak = { figure: Model, garment: BasePart, hung: { Hung }, flow: { Texture }, there: number, share: number, drawn: number, seed: number, place: number, flowAt: number, flowed: number }
local cloaks: { [Model]: Cloak } = {}
local stepping: RBXScriptConnection? = nil

local function sheer(share: number): NumberSequence
	local function at(a: number): number
		return 1 - (1 - a) * share
	end
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.04, at(0)), NumberSequenceKeypoint.new(0.66, at(0)),
		NumberSequenceKeypoint.new(0.87, at(0.4)), NumberSequenceKeypoint.new(1, 1) })
end

local function drop(cloak: Cloak)
	for _, one in ipairs(cloak.hung) do
		one.beam:Destroy()
		one.top:Destroy()
		one.hem:Destroy()
	end
	for _, texture in ipairs(cloak.flow) do
		texture:Destroy()
	end
	if cloaks[cloak.figure] == cloak then
		cloaks[cloak.figure] = nil
	end
end

local function make(figure: Model, garment: BasePart, pieces: { BasePart }): Cloak?
	local chest, hips = figure:FindFirstChild("UpperTorso"), figure:FindFirstChild("LowerTorso")
	if not (chest and chest:IsA("BasePart") and hips and hips:IsA("BasePart")) then
		return nil
	end
	local cloak: Cloak = { figure = figure, garment = garment, hung = {}, flow = {}, there = os.clock(), share = 0, drawn = -1, seed = math.random() * 50,
		place = 99, flowAt = 0, flowed = -1 }
	for i, how in ipairs(STRIPS) do
		local from = if how.high then chest else hips
		local top, hem = Instance.new("Attachment"), Instance.new("Attachment")
		top.Name, hem.Name = "CloakTop", "CloakHem"
		top.Parent, hem.Parent = from, from
		local beam = Instance.new("Beam")
		beam.Name = "CloakStrip"
		beam.Attachment0, beam.Attachment1 = top, hem
		beam.Texture, beam.TextureMode, beam.TextureLength = STREAM, Enum.TextureMode.Static, 2.6
		beam.TextureSpeed = 1.1 + 0.13 * (i % 4)
		beam.Segments, beam.FaceCamera = 12, false
		beam.LightEmission, beam.LightInfluence, beam.Brightness = 0.05, 0, 1.25
		beam.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, GOLD), ColorSequenceKeypoint.new(0.45, FIRE), ColorSequenceKeypoint.new(1, EMBER) })
		beam.Parent = top
		table.insert(cloak.hung, { how = how, top = top, hem = hem, beam = beam, at = nil, going = Vector3.zero })
	end
	for _, piece in ipairs(pieces) do
		for _, old in ipairs(piece:GetChildren()) do
			if old:IsA("Texture") and old.Name == "CloakFlow" then
				old:Destroy()
			end
		end
		for _, face in ipairs(FACES) do
			local texture = Instance.new("Texture")
			texture.Name, texture.Texture, texture.Face = "CloakFlow", FLOW, face
			local tile = if piece == garment then 1.9 else 1.1
			texture.StudsPerTileU, texture.StudsPerTileV = tile, tile * 1.25
			texture.OffsetStudsU = math.random() * tile
			texture.Color3, texture.Transparency = GOLD, 1
			texture.Parent = piece
			table.insert(cloak.flow, texture)
		end
	end
	cloaks[figure] = cloak
	return cloak
end

local function hang(cloak: Cloak, now: number, dt: number)
	local figure = cloak.figure
	local chest, hips = figure:FindFirstChild("UpperTorso") :: BasePart, figure:FindFirstChild("LowerTorso") :: BasePart
	local head = figure:FindFirstChild("Head") :: BasePart?
	local foot = figure:FindFirstChild("LeftFoot") :: BasePart?
	local size = cloak.garment.Size
	local tall = hips.Size.Y + chest.Size.Y + (if head then head.Size.Y else 1.2)
	local k = tall / 4.6
	local legs = if foot then math.max(1.2, hips.Position.Y - foot.Position.Y) else 2.6 * k
	local floor = if foot then foot.Position.Y - 0.1 else hips.Position.Y - legs
	-- (on their back on the bench there is nowhere for it to hang)
	local lies = math.clamp((chest.CFrame.LookVector.Y - 0.45) / 0.3, 0, 1)
	local there = now - cloak.there < 0.3
	local want = if there then (1 - lies) * (if AuraPace.how(figure) == "still" then 1 else WALKING) else 0
	cloak.share += math.clamp(want - cloak.share, -dt * 5, dt * 2.5)
	local drawn = math.round(cloak.share * 10) / 10
	if drawn ~= cloak.drawn then
		cloak.drawn = drawn
		local fade = sheer(drawn)
		for _, one in ipairs(cloak.hung) do
			one.beam.Enabled = drawn > 0
			one.beam.Transparency = fade
		end
	end
	for i, one in ipairs(cloak.hung) do
		local how = one.how
		local from = if how.high then chest else hips
		local a = math.rad(how.round)
		-- (+Z is behind them)
		local out = V(math.sin(a), 0, math.cos(a))
		local side = V(math.cos(a), 0, -math.sin(a))
		local wide, deep = size.X * (if how.high then 0.40 else 0.36), size.Z * (if how.high then 0.47 else 0.43)
		local reach = V(out.X * wide, if how.high then 0.20 * chest.Size.Y else -0.10 * hips.Size.Y, out.Z * deep)
		local way = from.CFrame:VectorToWorldSpace(out)
		local across = from.CFrame:VectorToWorldSpace(side)
		local start = from.CFrame * reach
		local flatWay = V(way.X, 0, way.Z)
		flatWay = if flatWay.Magnitude > 0.05 then flatWay.Unit else way
		-- where its hem would hang, breathing
		local wave = now * 2.3 + cloak.seed + i * 1.7
		local lift = 0.16 * math.sin(wave) + 0.09 * math.sin(wave * 2.7 + 1)
		local bottom = math.max(floor + 0.35 * k, start.Y - (start.Y - floor) * how.long * 0.92)
		local goal = V(start.X, bottom + 0.30 * k * lift, start.Z) + flatWay * (how.off + 0.55 * lift) * k + across * 0.22 * k * math.sin(wave * 1.3 + 2)
		local at = one.at
		if at == nil or (at - goal).Magnitude > 7 then
			at = goal
			one.going = Vector3.zero
		end
		local pull = ((goal :: Vector3) - (at :: Vector3)) * 70 - one.going * 9
		one.going += pull * dt
		local nowAt = (at :: Vector3) + one.going * dt
		-- (never in through the legs, never under the floor)
		local inward = (nowAt - start):Dot(flatWay)
		if inward < 0.15 * k then
			nowAt += flatWay * (0.15 * k - inward)
		end
		if nowAt.Y < floor + 0.12 then
			nowAt = V(nowAt.X, floor + 0.12, nowAt.Z)
		end
		one.at = nowAt
		local far = (nowAt - start).Magnitude
		local down = (way * 0.75 - Vector3.yAxis * 0.65).Unit
		local along = (nowAt - start).Unit
		local ends = (along + flatWay * (0.25 + 0.35 * lift)).Unit
		local acrossTop = (across - down * across:Dot(down)).Unit
		local acrossHem = (across - ends * across:Dot(ends)).Unit
		one.top.WorldCFrame = CFrame.fromMatrix(start, down, acrossTop)
		one.hem.WorldCFrame = CFrame.fromMatrix(nowAt, ends, acrossHem)
		one.beam.CurveSize0, one.beam.CurveSize1 = far * 0.30, far * 0.30
		one.beam.Width0, one.beam.Width1 = how.top * size.X / 2.4, how.hem * size.X / 2.4 * (1 + 0.12 * math.sin(wave * 1.9))
	end
	local seen = if there then 1 else 0
	if cloak.place == 1 and there and not AuraPace.isTight() then
		if now - cloak.flowAt >= 1 / FLOW_RATE then
			cloak.flowAt, cloak.flowed = now, -1
			for i, texture in ipairs(cloak.flow) do
				local fast = 1.5 + 0.25 * (i % 3)
				texture.OffsetStudsV = (now * fast) % texture.StudsPerTileV
				texture.Transparency = 1 - (0.50 + 0.16 * math.sin(now * 2.1 + i))
			end
		end
	elseif cloak.flowed ~= seen then
		cloak.flowed = seen
		for _, texture in ipairs(cloak.flow) do
			texture.Transparency = 1 - 0.5 * seen
		end
	end
end

local function step(dt: number)
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local any = false
	for figure, cloak in pairs(cloaks) do
		if not cloak.garment:IsDescendantOf(Workspace) or now - cloak.there > 2 then
			drop(cloak)
		else
			any = true
			if camera and (camera.CFrame.Position - cloak.garment.Position).Magnitude < NEAR then
				hang(cloak, now, math.min(dt, 0.05))
			end
		end
	end
	if not any and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

-- `figure` wears it now, `garment` the singlet and `pieces` all of the set: asked again and again, for as long as it is to be seen.
function ChakraCloak.keep(figure: Model, garment: BasePart, pieces: { BasePart })
	local cloak = cloaks[figure]
	local _, place = AuraPace.share(figure)
	-- (one more may keep it than may get it, so two at the same distance do not take turns)
	if place > (if AuraPace.isTight() then MOST_TIGHT else MOST) + (if cloak then 1 else 0) then
		if cloak then
			drop(cloak)
		end
		return
	end
	if cloak and cloak.garment ~= garment then
		drop(cloak)
		cloak = nil :: any
	end
	if cloak == nil then
		cloak = make(figure, garment, pieces) :: any
	end
	if cloak then
		cloak.there = os.clock()
		cloak.place = place
		if stepping == nil then
			stepping = RunService.PreRender:Connect(step)
		end
	end
end

return ChakraCloak
