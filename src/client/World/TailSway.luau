--!strict
--[[
	TailSway
	Client / World

	A worn tail (WornPropConfig place "Tail": Sun Wukong's, and his outfit's on a player) is never still: it swings slowly
	from side to side, curls a little, and flicks now and then. One solid piece turned at its root on this screen only.
	PERFORMANCE: a few numbers a frame for each tail within NEAR studs; nothing for the others.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TAG = "WornTail"
local NEAR = 70

local TailSway = {}

type Tail = { part: BasePart, weld: Weld, onto: BasePart, rest: CFrame, root: CFrame, start: number }
local tails: { [Instance]: Tail } = {}

local function add(piece: Instance)
	if not piece:IsA("BasePart") or tails[piece] then
		return
	end
	local weld = piece:FindFirstChildWhichIsA("Weld") or piece:WaitForChild("Weld", 10)
	if weld == nil or not weld:IsA("Weld") then
		return
	end
	local onto = weld.Part0
	if onto == nil then
		return
	end
	-- (its root = the end next to the body: the lowest front edge of its own box, where the model's zero is)
	local rest = weld.C0
	local root = piece:GetAttribute("TailRoot")
	tails[piece] = { part = piece, weld = weld, onto = onto, rest = rest,
		root = CFrame.new(if typeof(root) == "Vector3" then root else rest.Position), start = os.clock() - math.random() * 9 }
end

function TailSway.start()
	for _, piece in ipairs(CollectionService:GetTagged(TAG)) do
		task.spawn(add, piece)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(piece)
		tails[piece] = nil
	end)
	RunService.PreSimulation:Connect(function()
		local camera = Workspace.CurrentCamera
		if camera == nil or next(tails) == nil then
			return
		end
		local eye, now = camera.CFrame.Position, os.clock()
		for _, tail in pairs(tails) do
			if (tail.onto.Position - eye).Magnitude < NEAR then
				local t = now - tail.start
				local flick = math.max(0, math.sin(t * 0.7)) ^ 14 * math.sin(t * 9)
				local swing = CFrame.Angles(math.rad(4 * math.sin(t * 0.9 + 1)), math.rad(15 * math.sin(t * 1.3) + 13 * flick), math.rad(7 * math.sin(t * 1.3 + 0.7)))
				tail.weld.C0 = tail.root * swing * tail.root:Inverse() * tail.rest
			end
		end
	end)
end

return TailSway
