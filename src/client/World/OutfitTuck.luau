--!strict
--[[
	OutfitTuck
	Client / World

	Fades a worn outfit's big pieces (those marked "Tuck": a long coat, an oar, a lantern) out while their wearer's
	character says "OutfitTucked" (server World/OutfitTuckService: lifting, sitting, riding), and back in after. The
	clothes under a coat are always on, so nobody is ever half dressed. Looks only, on every player's own screen.

	PERFORMANCE: nothing runs unless an outfit is changing over or is tucked.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))

local TUCKED = "OutfitTucked"
local FADE = 0.35

local OutfitTuck = {}

type Outfit = { figure: Instance, pieces: { BasePart }, lights: { Light }, hidden: number, tucked: boolean, listen: { RBXScriptConnection } }
-- The figures whose coat a scene shows although it is tucked away (OutfitTuck.show).
local shown: { [Instance]: boolean } = {}
local outfits: { [Instance]: Outfit } = {}
local started = false

local function take(o: Outfit, d: Instance)
	if d:IsA("BasePart") and d:GetAttribute("Tuck") == true then
		table.insert(o.pieces, d)
	elseif d:IsA("Light") and d.Parent and d.Parent:GetAttribute("Tuck") == true then
		table.insert(o.lights, d)
	end
end

local function add(folder: Instance)
	local figure = folder.Parent
	if figure == nil or outfits[folder] then
		return
	end
	local tucked = figure:GetAttribute(TUCKED) == true
	local o: Outfit = { figure = figure, pieces = {}, lights = {}, hidden = if tucked then 1 else 0, tucked = tucked, listen = {} }
	outfits[folder] = o
	for _, d in ipairs(folder:GetDescendants()) do
		take(o, d)
	end
	table.insert(o.listen, folder.DescendantAdded:Connect(function(d)
		take(o, d)
	end))
	table.insert(o.listen, figure:GetAttributeChangedSignal(TUCKED):Connect(function()
		o.tucked = figure:GetAttribute(TUCKED) == true
	end))
end

local function remove(folder: Instance)
	local o = outfits[folder]
	if o then
		outfits[folder] = nil
		for _, connection in ipairs(o.listen) do
			connection:Disconnect()
		end
	end
end

--[[
	A scene (client Meet/SetMoves) shows a figure's tucked coat, or gives it back: at once, for it happens out of sight or as
	the coat goes. What is carried with it (the oar on the back, the lantern) stays away: the scene has its own.
]]
function OutfitTuck.show(figure: Instance, on: boolean)
	if (shown[figure] == true) == on then
		return
	end
	shown[figure] = if on then true else nil
	for _, o in pairs(outfits) do
		if o.figure == figure then
			for _, piece in ipairs(o.pieces) do
				local coat = piece:GetAttribute("Solid") ~= true or piece:GetAttribute("TuckWorn") == true
				piece.LocalTransparencyModifier = if on then (if coat then 0 else 1) else (if o.tucked then 1 else 0)
			end
			for _, light in ipairs(o.lights) do
				light.Enabled = not on and not o.tucked
			end
			o.hidden = if o.tucked then 1 else 0
		end
	end
end

-- While a scene shows a tucked coat: how much of it is there (1 = all, 0 = gone), to let it go softly.
function OutfitTuck.fade(figure: Instance, there: number)
	if not shown[figure] then
		return
	end
	for _, o in pairs(outfits) do
		if o.figure == figure and o.tucked then
			for _, piece in ipairs(o.pieces) do
				if piece:GetAttribute("Solid") ~= true or piece:GetAttribute("TuckWorn") == true then
					piece.LocalTransparencyModifier = 1 - there
				end
			end
		end
	end
end

function OutfitTuck.start()
	if started then
		return
	end
	started = true
	CollectionService:GetInstanceAddedSignal(ClothesConfig.OutfitTag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(ClothesConfig.OutfitTag):Connect(remove)
	for _, folder in ipairs(CollectionService:GetTagged(ClothesConfig.OutfitTag)) do
		add(folder)
	end
	RunService.PreRender:Connect(function(dt)
		for _, o in pairs(outfits) do
			if shown[o.figure] then
				continue
			end
			local to = if o.tucked then 1 else 0
			if o.hidden == to and to == 0 or #o.pieces == 0 then
				continue
			end
			-- (all the way there it stays there: it must not flicker while it is away)
			o.hidden = if to == 1 then math.min(1, o.hidden + dt / FADE) else math.max(0, o.hidden - dt / FADE)
			for _, piece in ipairs(o.pieces) do
				piece.LocalTransparencyModifier = o.hidden
			end
			for _, light in ipairs(o.lights) do
				light.Enabled = o.hidden < 0.5
			end
		end
	end)
end

return OutfitTuck
