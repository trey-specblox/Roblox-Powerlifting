--!strict
--[[
	SkinPreload
	Client / World

	Fetches the meshes and pictures of every plate design and bar skin somebody in this server wears as soon as they put it
	on, so it never shows plain white on a bar while its picture downloads (Studio 2026-12-27: about a second of white).
	The server puts a copy of each in ReplicatedStorage (Training/StationVisuals, PlateDesignConfig.ReadyFolder).

	PERFORMANCE: only what somebody wears; each one once.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlateDesignConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("PlateDesignConfig"))

local SkinPreload = {}

local function fetch(skin: Instance)
	task.spawn(function()
		-- (its parts may arrive a moment after it)
		task.wait(0.5)
		pcall(function()
			ContentProvider:PreloadAsync(skin:GetDescendants())
		end)
	end)
end

local function watch(folder: Instance)
	folder.ChildAdded:Connect(fetch)
	for _, skin in ipairs(folder:GetChildren()) do
		fetch(skin)
	end
end

function SkinPreload.start()
	local folder = ReplicatedStorage:FindFirstChild(PlateDesignConfig.ReadyFolder)
	if folder then
		watch(folder)
		return
	end
	-- (made by the server the first time somebody wears one)
	local waiting: RBXScriptConnection
	waiting = ReplicatedStorage.ChildAdded:Connect(function(child: Instance)
		if child.Name == PlateDesignConfig.ReadyFolder then
			waiting:Disconnect()
			watch(child)
		end
	end)
end

return SkinPreload
