--!strict
--[[
	ChakraCloak
	Client / World

	The Gold Gale set's cloak is alive (user 2026-12-25: "have it like an actual animated chakra cloak"). The gear itself is the
	cloak: gold light runs up over every piece of the set, all the time. The thin ragged shell of flame round the body is
	GearGlow's (SHROUD). There is NO cape (user 2026-12-31: "i dont know what this cape thing is it doesnt fit his body").

	IT NEVER GOES OUT (user 2026-12-31: "sometimes the chakra animated affect thing on the gear just turns off, make sure that does
	not happen"): the pieces are looked at again every time, so one that comes later or is built anew is lit too; a slow picture
	or a phone moves it less often, but never stops it on this player; a scene that puts the flames out leaves the gear lit; and
	this player's own light stays for as long as the set is worn, wherever the camera goes. It hides only with the piece it is on.

	Looks only, on this player's screen, for every wearer near the camera (GearGlow finds them and asks `keep`).
	The picture: art/scripts/make_senpu_cloak_01.py. Nobody's body or garment is changed.

	PERFORMANCE: four textures a piece, no parts. Moving a texture on a body makes Roblox build that whole body again: with ten
	wearers in the hall that was 6 ms of every frame (2026-12-30). So it runs only on the nearest MOVING, a few times a second
	and never two of them in one frame; the next ones are lit and lie still, up to LIT.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GearSkinConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GearSkinConfig"))
local AuraPace = require(script.Parent:WaitForChild("AuraPace"))

local ChakraCloak = {}

local FLOW = "rbxassetid://91778156302846"
local GOLD = Color3.fromRGB(255, 196, 66)
local NAME = "CloakFlow"
local FACES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }
-- (tight: a phone, or a slow picture)
local MOVING, MOVING_TIGHT = 3, 1 -- wearers whose light runs
local LIT, LIT_TIGHT = 10, 5 -- wearers who are lit at all
local RATE, RATE_NEXT, RATE_TIGHT = 15, 10, 10 -- times a second: the nearest wearer, the next ones, the nearest when tight
local GONE_SECONDS = 2 -- not asked for this long: taken off (this player's own: only when the set is off)

type Lit = { texture: Texture, tile: number, i: number }
type Cloak = { figure: Model, pieces: { [BasePart]: { Lit } }, hidden: { [BasePart]: boolean }, count: number, asked: number, place: number, movedAt: number }
local cloaks: { [Model]: Cloak } = {}
local stepping: RBXScriptConnection? = nil

local function dim(lits: { Lit })
	for _, lit in ipairs(lits) do
		lit.texture:Destroy()
	end
end

local function drop(cloak: Cloak)
	for _, lits in pairs(cloak.pieces) do
		dim(lits)
	end
	cloaks[cloak.figure] = nil
end

local function light(cloak: Cloak, piece: BasePart)
	for _, old in ipairs(piece:GetChildren()) do
		if old:IsA("Texture") and old.Name == NAME then
			old:Destroy()
		end
	end
	local lits: { Lit } = {}
	local tile = if piece.Name == "MuscleSinglet" then 1.9 else 1.1
	for _, face in ipairs(FACES) do
		cloak.count += 1
		local texture = Instance.new("Texture")
		texture.Name, texture.Texture, texture.Face = NAME, FLOW, face
		texture.StudsPerTileU, texture.StudsPerTileV = tile, tile * 1.25
		texture.OffsetStudsU, texture.OffsetStudsV = math.random() * tile, math.random() * tile
		texture.Color3, texture.Transparency = GOLD, 0.5
		texture.Parent = piece
		table.insert(lits, { texture = texture, tile = tile * 1.25, i = cloak.count })
	end
	cloak.pieces[piece] = lits
	cloak.hidden[piece] = nil :: any
end

-- Still this player's own set? (the singlet is there, and made of it)
local function stillMine(cloak: Cloak): boolean
	if cloak.figure ~= Players.LocalPlayer.Character then
		return false
	end
	for piece in pairs(cloak.pieces) do
		if piece.Name == "MuscleSinglet" and piece:IsDescendantOf(cloak.figure) then
			local skin = GearSkinConfig.find(piece:GetAttribute(GearSkinConfig.SkinAttribute))
			return skin ~= nil and skin.gale == true
		end
	end
	return false
end

-- (a picture on a part shows also when the part does not: it is hidden and seen with its piece, the same frame)
local function follow(cloak: Cloak)
	for piece, lits in pairs(cloak.pieces) do
		local hidden = piece.Transparency >= 1 or piece.LocalTransparencyModifier >= 1
		if cloak.hidden[piece] ~= hidden then
			cloak.hidden[piece] = hidden
			for _, lit in ipairs(lits) do
				lit.texture.Transparency = if hidden then 1 else 0.5
			end
		end
	end
end

local function run(cloak: Cloak, now: number)
	cloak.movedAt = now
	for piece, lits in pairs(cloak.pieces) do
		if cloak.hidden[piece] then
			continue
		end
		for _, lit in ipairs(lits) do
			lit.texture.OffsetStudsV = (now * (1.5 + 0.25 * (lit.i % 3))) % lit.tile
			lit.texture.Transparency = 0.5 - 0.16 * math.sin(now * 2.1 + lit.i)
		end
	end
end

local function step()
	local now = os.clock()
	local tight = AuraPace.isTight()
	local due: Cloak?, late = nil, 0
	for _, cloak in pairs(cloaks) do
		if not cloak.figure:IsDescendantOf(Workspace) or (now - cloak.asked > GONE_SECONDS and not stillMine(cloak)) then
			drop(cloak)
			continue
		end
		follow(cloak)
		if cloak.place <= (if tight then MOVING_TIGHT else MOVING) then
			local rate = if tight then RATE_TIGHT elseif cloak.place == 1 then RATE else RATE_NEXT
			local over = (now - cloak.movedAt) * rate
			if over >= 1 and over > late then
				due, late = cloak, over
			end
		end
	end
	-- (one a frame)
	if due then
		run(due, now)
	end
	if next(cloaks) == nil and stepping then
		stepping:Disconnect()
		stepping = nil
	end
end

-- `figure` wears it now, `pieces` all of the set that is to be seen: asked again and again, for as long as it is.
function ChakraCloak.keep(figure: Model, pieces: { BasePart })
	local cloak = cloaks[figure]
	local _, place = AuraPace.share(figure)
	-- (one more may keep it than may get it, so two at the same distance do not take turns; 99: not ranked yet)
	if place ~= 99 and place > (if AuraPace.isTight() then LIT_TIGHT else LIT) + (if cloak then 1 else 0) then
		if cloak then
			drop(cloak)
		end
		return
	end
	if cloak == nil then
		cloak = { figure = figure, pieces = {}, hidden = {}, count = 0, asked = 0, place = place, movedAt = 0 }
		cloaks[figure] = cloak
	end
	cloak.asked, cloak.place = os.clock(), place
	for _, piece in ipairs(pieces) do
		local lits = cloak.pieces[piece]
		if lits == nil or lits[1].texture.Parent ~= piece then
			light(cloak, piece)
		end
	end
	for piece, lits in pairs(cloak.pieces) do
		if piece.Parent == nil then
			dim(lits)
			cloak.pieces[piece] = nil
			cloak.hidden[piece] = nil :: any
		end
	end
	if stepping == nil then
		stepping = RunService.PreRender:Connect(step)
	end
end

return ChakraCloak
