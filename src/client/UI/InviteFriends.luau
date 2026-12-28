--!strict
--[[
	InviteFriends
	Client / UI

	The INVITE button (user 2026-12-27), under REWARDS and QUESTS, the same size and make, in green: it opens Roblox's own
	invite window. One small line beside it says what a friend is worth, only when it is pressed: "+10%" coins from meets while a
	friend is in the server (FriendBonusConfig, GAME_DESIGN §53). It says it again when a friend comes in, with their name.
	(User 2026-12-28: no "+10%" tag on the button and no big card.)

	An account that can't send invites (a young player's settings, for one) gets no window: the button then says so, and
	friends who join by themselves still count.

	The two people on it are drawn here (no picture to load). Display only: the server decides who is a friend and the pay.
	It hides with the other two buttons (MenuKeys, UIPhone, BattlePassMenu).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local DailyRewardConfig = require(Config:WaitForChild("DailyRewardConfig"))
local FriendBonusConfig = require(Config:WaitForChild("FriendBonusConfig"))
local FunnelConfig = require(Config:WaitForChild("FunnelConfig"))
local MeetSoundConfig = require(Config:WaitForChild("MeetSoundConfig"))

local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local C = UIStyle.Colours
local make = UIFancy.make

local InviteFriends = {}

local GREEN_TOP = Color3.fromRGB(104, 222, 96)
local GREEN_BOTTOM = Color3.fromRGB(22, 142, 62)
local ON_GREEN = Color3.fromRGB(30, 170, 74)
local MESSAGE_SECONDS = 7
-- A phone draws all of this at under half size, so its line has bigger words (about 10 points there).
local PHONE = UIStyle.isTouchOnly()

local started = false

local function gradient(target: GuiObject, top: Color3, bottom: Color3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom), Parent = target })
end

-- One person, head and shoulders, `size` tall.
local function person(parent: Instance, x: number, y: number, size: number, colour: Color3, z: number)
	local head = make("Frame", { Name = "Head", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size * 0.5, size * 0.5), BackgroundColor3 = colour, BorderSizePixel = 0, ZIndex = z + 1, Parent = parent })
	UIFancy.corner(head, UDim.new(0.5, 0))
	UIFancy.outline(head, 2)
	local body = make("Frame", { Name = "Body", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(x, y + size * 0.54),
		Size = UDim2.fromOffset(size * 0.86, size * 0.46), BackgroundColor3 = colour, BorderSizePixel = 0, ZIndex = z, Parent = parent })
	UIFancy.corner(body, UDim.new(0.45, 0))
	UIFancy.outline(body, 2)
end

-- (the pass's bar clank for a press; the rewards' chime for a friend arriving)
local PRESS = MeetSoundConfig.Cues.BarRack
local ARRIVED = DailyRewardConfig.ClaimSound

local function play(cue: { id: string, volume: number })
	local sound = make("Sound", { SoundId = cue.id, Volume = cue.volume, Parent = SoundService })
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(8, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

function InviteFriends.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local percent = FriendBonusConfig.percentText()

	local gui = make("ScreenGui", { Name = "InviteFriends", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 6 })
	UIStyle.fitToScreen(gui)

	local tab = make("TextButton", { Name = "Tab", Position = UDim2.fromOffset(12, if PHONE then 214 else 224), Size = UDim2.fromOffset(150, 52), BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false, Parent = gui })
	local face = make("Frame", { Name = "Face", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, Parent = tab })
	UIFancy.corner(face, UDim.new(0, 12))
	gradient(face, GREEN_TOP, GREEN_BOTTOM)
	UIFancy.outline(face, 3)
	local faceScale = make("UIScale", { Parent = face })
	person(face, 36, 9, 30, Color3.fromRGB(190, 226, 255), 2)
	person(face, 20, 12, 32, UIFancy.White, 4)
	local tabWords = UIFancy.words(face, "Words", UDim2.fromOffset(52, 0), UDim2.new(1, -56, 1, 0), 22, 2.5)
	tabWords.Text = "INVITE"
	-- The line beside the button: what a friend is worth, who came, or why there is no window.
	local message = make("Frame", { Name = "Message", Position = if PHONE then UDim2.fromOffset(172, 216) else UDim2.fromOffset(12, 284), -- (a PC: under it, the meet hall's MEETS list is beside it)
		Size = if PHONE then UDim2.fromOffset(470, 48) else UDim2.fromOffset(180, 84), BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.12, BorderSizePixel = 0, Visible = false, Parent = gui })
	UIFancy.corner(message, UDim.new(0, 12))
	UIFancy.outline(message, 2, ON_GREEN)
	local messageWords = UIFancy.words(message, "Words", UDim2.fromOffset(12, 0), UDim2.new(1, -24, 1, 0), if PHONE then 26 else 21, 2)
	messageWords.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = if PHONE then 26 else 21, Parent = messageWords })
	local shown = 0
	local function say(text: string)
		shown += 1
		local mine = shown
		messageWords.Text = text
		message.Visible = true
		task.delay(MESSAGE_SECONDS, function()
			if shown == mine then
				message.Visible = false
			end
		end)
	end

	local function swell(size: number)
		TweenService:Create(faceScale, TweenInfo.new(0.12), { Scale = size }):Play()
	end
	tab.MouseEnter:Connect(function()
		swell(1.05)
	end)
	tab.MouseLeave:Connect(function()
		swell(1)
	end)

	local asking = false
	tab.Activated:Connect(function()
		if asking then
			return
		end
		asking = true
		play({ id = PRESS.id, volume = 0.4 })
		swell(0.95)
		task.delay(0.1, swell, 1)
		local steps = ReplicatedStorage:FindFirstChild(FunnelConfig.RemoteName)
		if steps and steps:IsA("RemoteEvent") then
			steps:FireServer(FunnelConfig.ScreenSteps.InvitePressed)
		end
		say("YOU GET " .. string.gsub(percent, "%+", "") .. " MORE COINS FROM MEETS WITH THEM!")
		local ok, can = pcall(function()
			return SocialService:CanSendGameInviteAsync(player)
		end)
		local opened = false
		if ok and can then
			opened = pcall(function()
				local options = Instance.new("ExperienceInviteOptions")
				options.PromptMessage = percent .. " coins from every meet together!"
				SocialService:PromptGameInvite(player, options)
			end)
		end
		if not opened then
			say("NO INVITES HERE. A FRIEND WHO JOINS STILL GIVES YOU " .. percent .. " COINS FROM MEETS")
		end
		asking = false
	end)

	local before = 0
	local function showFriends()
		local here = player:GetAttribute(FriendBonusConfig.Attribute)
		local count = if typeof(here) == "number" then here else 0
		if count > before then
			local name = player:GetAttribute(FriendBonusConfig.NameAttribute)
			say(string.upper(if typeof(name) == "string" and count == 1 then name else "ANOTHER FRIEND") .. " IS HERE: " .. percent .. " COINS FROM EVERY MEET")
			play(ARRIVED)
		end
		before = count
	end
	player:GetAttributeChangedSignal(FriendBonusConfig.Attribute):Connect(showFriends)
	showFriends()

	gui.Parent = player:WaitForChild("PlayerGui")
end

return InviteFriends
