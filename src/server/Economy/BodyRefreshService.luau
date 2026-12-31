--!strict
--[[
	BodyRefreshService
	Server / Economy

	Shows a new body as soon as the lifter's weight calls for one (GAME_DESIGN §38.3, user 2026-11-18: "Yes, make it
	live"). Training moves the weight (PlayerDataService.onBodyweightChanged); when the build the lifter should have now
	(LifterBodyService.buildFor) differs from the body their character wears, the change waits until they are FREE and
	then the character is made again where it stands: the normal spawn path (GearService) gives it the new body, its
	clothes and gear.

	FREE means none of: lifting in a meet or a Mock Meet, a lift attempt, held in place (a rack pose, a meet platform),
	seated, posed at a training rack, on a cardio machine, dead. The weight only moves while training at a rack, so in
	practice the new body shows the moment the lifter steps away from it.

	Never more than one remake per player every MIN_SECONDS_BETWEEN, and a body that still doesn't match after a remake
	(a build whose model couldn't load) is left alone until the weight changes again: never a respawn loop.

	The LIVE MUSCLE BODY (ClothesConfig.MuscleLiveEnabled / the Studio switch) also grows with the lift numbers: training
	that raises a Competition Number (PlayerDataService.onCompetitionNumberChanged) is checked the same way, and the
	character is remade once the body it should have has grown a whole step (MuscleBody STEP, 0.05 of a lift's range) -
	LifterBodyService.wantedLook vs wornLook. In Studio, changing the test attributes (LifterMuscleBody,
	LifterMuscleStats) remakes everyone too.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local MockMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MockMeetConfig"))
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))

local ClothesRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("ClothesRemotes"))

local ServerFolder = script.Parent.Parent
local PlayerDataService = require(ServerFolder:WaitForChild("PlayerData"):WaitForChild("PlayerDataService"))
local LiftAttemptService = require(ServerFolder:WaitForChild("Lifting"):WaitForChild("LiftAttemptService"))
local LifterBodyService = require(script.Parent:WaitForChild("LifterBodyService"))

local BodyRefreshService = {}

local CHECK_SECONDS = 1
local SETTLE_TRIES, SETTLE_SECONDS = 20, 2
local MIN_SECONDS_BETWEEN = 8 -- (was 20 with a full respawn; growing in place is light)
-- Character attributes that mean "busy with a machine, a rack or a meet lift" (TeleportService uses the first two).
-- Not "StationBarKg": that one only picks the rep sound and is never cleared, so it would block forever.
local BUSY_ATTRIBUTES = { "CardioMachine", "StationPose", "MeetLift" }

local started = false
-- Players whose body should change: the look they should get (LifterBodyService.wantedLook).
local pending: { [Player]: string } = {}
local lastRemade: { [Player]: number } = {}
-- The look each player was last remade for: if the body still doesn't match it afterwards (it couldn't be made), the
-- same look is never tried again - only a different one.
local lastTried: { [Player]: string } = {}

-- Players whose own screen has lost their body: made anew once they are free (never more often than AGAIN_SECONDS, longer each time).
local AGAIN_SECONDS, AGAIN_MOST = 10, 120
local lostBody: { [Player]: boolean } = {}
local again: { [Player]: { at: number, times: number } } = {}

local function isFree(player: Player): boolean
	if player:GetAttribute(LocalMeetConfig.PlatformAttribute) ~= nil or player:GetAttribute(MockMeetConfig.SlotAttribute) ~= nil then
		return false
	end
	if LiftAttemptService.isAttemptActive(player) then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or humanoid == nil or humanoid.Health <= 0 or root == nil or not root:IsA("BasePart") then
		return false
	end
	if root.Anchored or humanoid.Sit then
		return false
	end
	for _, attribute in ipairs(BUSY_ATTRIBUTES) do
		if character:GetAttribute(attribute) ~= nil then
			return false
		end
	end
	return true
end

-- Makes the character again where it stands (the spawn path gives it the body of its weight now). A muscle body that
-- only grew (its lifts or weight class moved, same build) grows IN PLACE instead: no respawn (LifterBodyService.regrow).
local function remake(player: Player)
	lastRemade[player] = os.clock()
	if LifterBodyService.regrow(player) then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return
	end
	local standing = root.CFrame
	lastRemade[player] = os.clock()
	local connection: RBXScriptConnection? = nil
	connection = player.CharacterAdded:Connect(function(new)
		if connection then
			connection:Disconnect()
		end
		local newRoot = new:WaitForChild("HumanoidRootPart", 10)
		if newRoot and new.Parent then
			new:PivotTo(standing)
		end
	end)
	local ok, problem = pcall(function()
		player:LoadCharacter()
	end)
	if not ok then
		if connection then
			connection:Disconnect()
		end
		warn("[BodyRefreshService] could not remake " .. player.Name .. ": " .. tostring(problem))
	end
end

--[[
	`player`'s own game says it has lost their body (client World/MuscleWearGate: an outfit with a head and nobody in it, user
	2026-12-30). A mesh made while the game runs is sent once, and copies of a lost one are lost with it, so the body gets new
	ones where it stands. Looks only.
]]
function BodyRefreshService.again(player: Player)
	lostBody[player] = true
end

local function checkLost()
	for player in pairs(lostBody) do
		local last = again[player]
		local wait = if last then math.min(AGAIN_SECONDS * 1.6 ^ last.times, AGAIN_MOST) else 0
		if player.Parent == nil then
			lostBody[player] = nil
		elseif (last == nil or os.clock() - last.at > wait) and isFree(player) then
			lostBody[player] = nil
			again[player] = { at = os.clock(), times = if last and os.clock() - last.at < 600 then last.times + 1 else 0 }
			lastRemade[player] = os.clock()
			print("[BodyRefreshService] " .. player.Name .. "'s screen lost their body: made anew")
			task.spawn(LifterBodyService.regrow, player, nil, true)
		end
	end
end

local function check()
	for player, build in pairs(pending) do
		if not player.Parent then
			pending[player] = nil
			continue
		end
		local character = player.Character
		if not LifterBodyService.hasBody(character) or LifterBodyService.wornLook(character) == build
			or lastTried[player] == build then
			-- No lifter body to swap, or it already matches (a respawn got there first).
			pending[player] = nil
			continue
		end
		if os.clock() - (lastRemade[player] or -math.huge) < MIN_SECONDS_BETWEEN or not isFree(player) then
			continue
		end
		pending[player] = nil
		lastTried[player] = build
		remake(player)
	end
end

-- Notes whether `player`'s body should change (their weight or lift numbers moved).
local function recheck(player: Player)
	if not player.Parent or not LifterBodyService.hasBody(player.Character) then
		return
	end
	local look = LifterBodyService.wantedLook(player)
	if look ~= LifterBodyService.wornLook(player.Character) then
		pending[player] = look
	else
		pending[player] = nil
		lastTried[player] = nil
	end
end

-- The admin panel's BODY page changed what `player` should look like (LifterBodyService.setPreview): show it as soon as
-- they are free, with no waiting gap (admins skip every cooldown) and even if that look was tried before.
function BodyRefreshService.refreshNow(player: Player)
	lastTried[player] = nil
	lastRemade[player] = nil
	recheck(player)
end

--[[
	Until `player` really stands in the body their own numbers call for. For the end of the tutorial's dream (World/TutorialService):
	its future self is the biggest body there is, and a swap that failed once (a new character that moment, a server with
	everything being made at once) was never tried again, so a beginner went on as a 105 kg champion (user 2026-12-28, on the
	lava scene: "he was naked and buff. when hes just a beginner"). Returns whether they do. Yields.
]]
function BodyRefreshService.settle(player: Player): boolean
	for try = 1, SETTLE_TRIES do
		if player.Parent == nil then
			return false
		end
		local character = player.Character
		if LifterBodyService.hasBody(character) then
			if LifterBodyService.wornLook(character) == LifterBodyService.wantedLook(player) then
				return true
			end
			if not LifterBodyService.regrow(player) and try % 3 == 0 and isFree(player) then
				remake(player)
			end
		end
		task.wait(SETTLE_SECONDS)
	end
	warn("[BodyRefreshService] " .. player.Name .. " is still not in their own body")
	return false
end

function BodyRefreshService.start()
	if started then
		return
	end
	started = true
	PlayerDataService.onBodyweightChanged(recheck)
	PlayerDataService.onCompetitionNumberChanged(recheck)
	if RunService:IsStudio() then
		-- (the muscle body's test switch and test levels: a change shows on everyone at once, the 20 s gap still applies)
		for _, attribute in ipairs({ ClothesConfig.MuscleBodyAttribute, ClothesConfig.MuscleStatsAttribute,
			ClothesConfig.MuscleClassAttribute }) do
			Workspace:GetAttributeChangedSignal(attribute):Connect(function()
				for _, player in ipairs(Players:GetPlayers()) do
					lastTried[player] = nil
					recheck(player)
				end
			end)
		end
	end
	ClothesRemotes.createOnServer(ReplicatedStorage).missing.OnServerEvent:Connect(function(player: Player, figure: any, names: any)
		if figure == player.Character and typeof(names) == "table" and names[1] == ClothesConfig.BodyLost then
			BodyRefreshService.again(player)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lostBody[player], again[player] = nil, nil
		pending[player] = nil
		lastRemade[player] = nil
		lastTried[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			check()
			checkLost()
		end
	end)
end

return BodyRefreshService
