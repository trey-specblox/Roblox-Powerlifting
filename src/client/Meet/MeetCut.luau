--!strict
--[[
	MeetCut
	Client / Meet

	A quick dark cut between two places at a Local meet (user 2026-12-29, quicker Local meets): the picture goes dark, the
	lifter is moved meanwhile, and it opens again on the new shot. Nobody sees a body jump. The words on the screen stay
	(the dark lies under every other screen).

	Used by MeetLiftMoment (a 2nd attempt starts at the bar) and MeetSkipBack (SKIP on the walk back).
	Looks only. PERFORMANCE: one black square, made once.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local MeetCut = {}

local OUT_SECONDS, IN_SECONDS = 0.2, 0.35
-- Never dark for longer than this, whatever has not arrived.
local MOST_SECONDS = 2.8

local square: Frame? = nil
local turn = 0
local darkNow = false

local function made(): Frame
	local known = square
	if known and known.Parent and known.Parent.Parent then
		return known
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MeetCut"
	gui.DisplayOrder = -50
	gui.IgnoreGuiInset = true
	gui.ClipToDeviceSafeArea = false
	gui.ResetOnSpawn = false
	-- (StageClear: the cut has to work over a gear set's own scene too)
	gui:SetAttribute("StaysInScenes", true)
	local frame = Instance.new("Frame")
	frame.Name = "Dark"
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Active = false
	frame.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	square = frame
	return frame
end

-- Whether it is fully dark right now (a shot that starts now need not glide in: nobody sees it).
function MeetCut.isDark(): boolean
	return darkNow
end

--[[
	Dark, then `whenDark`, then open again once `ready` says so (asked every frame, at most MOST_SECONDS); `opening` just
	before it opens. A newer cut takes over from this one.
]]
function MeetCut.play(whenDark: (() -> ())?, ready: (() -> boolean)?, opening: (() -> ())?)
	turn += 1
	local mine = turn
	local frame = made()
	TweenService:Create(frame, TweenInfo.new(OUT_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { BackgroundTransparency = 0 }):Play()
	task.spawn(function()
		task.wait(OUT_SECONDS + 0.03)
		if turn ~= mine then
			return
		end
		darkNow = true
		-- (whatever goes wrong in here, the picture always opens again)
		local ok, problem = pcall(function()
			if whenDark then
				whenDark()
			end
			local since = os.clock()
			while turn == mine and ready and os.clock() - since < MOST_SECONDS and not ready() do
				task.wait()
			end
			if turn == mine and opening then
				opening()
				task.wait()
			end
		end)
		if not ok then
			warn("[MeetCut] " .. tostring(problem))
		end
		if turn ~= mine then
			return
		end
		darkNow = false
		TweenService:Create(frame, TweenInfo.new(IN_SECONDS, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { BackgroundTransparency = 1 }):Play()
	end)
end

return MeetCut
