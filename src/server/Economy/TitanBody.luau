--!strict
--[[
	TitanBody
	Server / Economy

	The body a player swells up to when they drink Titan Fuel (client Meet/ShowMoves TheTitanFuel, Meet/BodySwell): their own, at the
	biggest weight class and fully trained, in the clothes and gear they have on. It waits in ReplicatedStorage under their UserId, so
	that everybody near sees the same giant.

		TitanBody.prepare(player)           begins making it (Roblox's buying window is open: there is time)
		TitanBody.wait(player, seconds)     whether it is there, after waiting `seconds` at most
		TitanBody.clear(player, since)      once its scene is over; not one asked for again after `since` (os.clock)

	Looks only: nothing is saved, and their real body is never touched. Without it a copy of their own body swells instead.
	PERFORMANCE: the body itself is made once for the whole server (MuscleBody keeps it), about 6 seconds of work spread over many
	frames; the clothes once for each buyer.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LifterBodyService = require(script.Parent:WaitForChild("LifterBodyService"))
local StoreConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("StoreConfig"))

local TitanBody = {}

local KEEP_SECONDS = 180 -- (a buying window that was closed again)
local BIG = { classKg = 120, levels = Vector3.one }

type Making = { holder: Folder, done: boolean, from: number }
local making: { [Player]: Making } = {}
local watching = false

local function folder(): Folder
	local found = ReplicatedStorage:FindFirstChild(StoreConfig.TitanBodies)
	if found and found:IsA("Folder") then
		return found
	end
	local made = Instance.new("Folder")
	made.Name = StoreConfig.TitanBodies
	made.Parent = ReplicatedStorage
	return made
end

function TitanBody.clear(player: Player, since: number?)
	local mine = making[player]
	if mine and (since == nil or mine.from <= since) then
		making[player] = nil
		mine.holder:Destroy()
	end
end

function TitanBody.prepare(player: Player)
	if not watching then
		watching = true
		Players.PlayerRemoving:Connect(function(leaving)
			TitanBody.clear(leaving)
		end)
	end
	local old = making[player]
	if old then
		old.from = os.clock()
		return
	end
	local holder = Instance.new("Folder")
	holder.Name = tostring(player.UserId)
	holder.Parent = folder()
	local mine: Making = { holder = holder, done = false, from = os.clock() }
	making[player] = mine
	task.spawn(function()
		local ok, figure = pcall(LifterBodyService.ownFigure, player, holder, { big = BIG })
		if not ok then
			warn("[TitanBody] " .. tostring(figure))
		end
		if making[player] == mine then
			if ok and figure then
				figure.Name = "Giant"
			end
			mine.done = true
		end
	end)
	task.spawn(function()
		while making[player] == mine and os.clock() - mine.from < KEEP_SECONDS do
			task.wait(5)
		end
		if making[player] == mine then
			TitanBody.clear(player)
		end
	end)
end

function TitanBody.wait(player: Player, seconds: number): boolean
	TitanBody.prepare(player)
	local mine, from = making[player], os.clock()
	while mine and making[player] == mine and not mine.done and os.clock() - from < seconds do
		task.wait(0.1)
	end
	return mine ~= nil and mine.done and mine.holder:FindFirstChild("Giant") ~= nil
end

return TitanBody
