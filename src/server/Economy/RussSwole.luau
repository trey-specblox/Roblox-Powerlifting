--!strict
--[[
	RussSwole
	Server / Economy

	Builds RUSS SWOLE (shared Config/RussSwoleConfig) and keeps him dancing. CelebrationSpinService puts him on his spot and gives
	him the prompt that opens the spin.

	PERFORMANCE: one muscle body like any other gym person's.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CelebrationConfig = require(ConfigFolder:WaitForChild("CelebrationConfig"))
local RussSwoleConfig = require(ConfigFolder:WaitForChild("RussSwoleConfig"))

local ServerFolder = script.Parent.Parent
local LifterBodyService = require(script.Parent:WaitForChild("LifterBodyService"))
local LifterBuild = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Economy"):WaitForChild("LifterBuild"))
local MeetFigures = require(ServerFolder:WaitForChild("Meet"):WaitForChild("MeetFigures"))
local MuscleBody = require(script.Parent:WaitForChild("MuscleBody"))

local RussSwole = {}

local BLEND = 0.35 -- seconds one move goes over into the next
-- Always dancing: each move as many times as it says, then the next.
local function dance(figure: Model)
	local humanoid = figure:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if animator == nil then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local tracks: { AnimationTrack } = {}
	local times: { number } = {}
	for _, move in ipairs(RussSwoleConfig.Dances) do
		local animation = Instance.new("Animation")
		animation.Name, animation.AnimationId = move.name, "rbxassetid://" .. move.id
		local ok, track = pcall(function()
			return (animator :: Animator):LoadAnimation(animation)
		end)
		if ok and track then
			track.Looped, track.Priority = true, Enum.AnimationPriority.Action
			table.insert(tracks, track)
			table.insert(times, move.times)
		end
	end
	task.spawn(function()
		local now = 0
		while figure.Parent and #tracks > 0 do
			local last = tracks[now]
			now = now % #tracks + 1
			local track = tracks[now]
			local waited = 0
			while track.Length == 0 and waited < 10 do -- (not here yet: the move before goes on)
				waited += task.wait(0.1)
			end
			track:Play(BLEND)
			if last and last ~= track then
				last:Stop(BLEND)
			end
			task.wait(math.max(track.Length * times[now] - (if #tracks > 1 then BLEND else 0), 1))
		end
	end)
end

function RussSwole.build(parent: Instance, name: string, at: Vector3, forward: Vector3): Model?
	MuscleBody.letPlayersFirst()
	local body = RussSwoleConfig.Body
	local figure = MeetFigures.person(parent, name, RussSwoleConfig.Skin, RussSwoleConfig.Looks :: any, at, forward, nil, function(made)
		return LifterBodyService.prepareMember(made, LifterBuild.BuildRules.Spotter, body.classKg, body.level, RussSwoleConfig.Wears :: any)
	end)
	if figure == nil then
		return nil
	end
	local head, humanoid = figure:FindFirstChild("Head"), figure:FindFirstChildOfClass("Humanoid")
	local scale = humanoid and humanoid:FindFirstChild("HeadScale")
	if head and head:IsA("BasePart") then
		local look = RussSwoleConfig.Headband
		MeetFigures.wearHeadwear(figure, head, look, if scale and scale:IsA("NumberValue") then scale.Value else nil)
		local worn = figure:FindFirstChild("Headwear")
		for _, piece in ipairs(if worn then worn:GetChildren() else {}) do
			local weld = piece:FindFirstChildOfClass("Weld")
			local short = string.match(piece.Name, "_(.+)$")
			if short == nil or look.colours[short] == nil or weld == nil or not piece:IsA("BasePart") then
				piece:Destroy()
				continue
			end
			weld.C0 = CFrame.new(0, -look.down * head.Size.Y, 0) * weld.C0
			if short == "Band" then
				local up = weld.C0:VectorToObjectSpace(Vector3.yAxis) -- (whichever of its own sides stands up)
				local high = Vector3.new(math.abs(up.X), math.abs(up.Y), math.abs(up.Z))
				piece.Size *= Vector3.one * look.round + high * (look.tall - look.round)
			else
				weld.C0 += Vector3.new(0, 0, weld.C0.Z * (look.round - 1))
			end
		end
	end
	MeetFigures.giveNameTag(figure, string.upper(CelebrationConfig.Spin.npcName), 118, 60) -- (the store tells players to look for him)
	dance(figure)
	return figure
end

return RussSwole
