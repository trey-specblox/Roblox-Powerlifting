--!strict
--[[
	StageClear
	Client / World

	What stands in the way of a scene the player's own lifter acts out at a meet, out of the picture on their own screen while it
	runs. Each returns what puts everything back. Used by Meet/CelebrationCinema and Meet/ShadowLeaves.

		rack(root, params?)   the platform's rack and its spotters near `root` (and out of the camera's own checks)
		later(back)           gives the screens back in a moment, or to the next scene if one starts first (no flash between two)
		screens()             every menu, card and name tag, as in a film
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local RACK_NAME = "CompetitionRack"
local RACK_STUDS = 12
local SPOTTER_TAG = "MeetSpotter"
local SPOTTER_STUDS = 18

local StageClear = {}

-- What the scene before still has to give back (StageClear.later).
local owed: (() -> ())? = nil
local function settle()
	local back = owed
	owed = nil
	if back then
		back()
	end
end

-- (`rackOnly`: the spotters stay in the picture)
function StageClear.rack(root: BasePart, params: RaycastParams?, rackOnly: boolean?): () -> ()
	settle()
	local racks: { [Instance]: boolean } = {}
	for _, near in ipairs(Workspace:GetPartBoundsInRadius(root.Position, RACK_STUDS)) do
		local rack = near:FindFirstAncestor(RACK_NAME)
		if rack then
			racks[rack] = true
		end
	end
	for _, spotter in ipairs(CollectionService:GetTagged(SPOTTER_TAG)) do
		if not rackOnly and spotter:IsA("Model") and (spotter:GetPivot().Position - root.Position).Magnitude < SPOTTER_STUDS then
			racks[spotter] = true
		end
	end
	local hidden: { [Instance]: number } = {}
	local screens: { SurfaceGui } = {}
	for rack in pairs(racks) do
		if params then
			params:AddToFilter(rack)
		end
		for _, item in ipairs(rack:GetDescendants()) do
			if item:IsA("BasePart") or item:IsA("Decal") then
				hidden[item] = (item :: any).LocalTransparencyModifier;
				(item :: any).LocalTransparencyModifier = 1
			elseif item:IsA("SurfaceGui") and item.Enabled then
				item.Enabled = false
				table.insert(screens, item)
			end
		end
	end
	return function()
		for item, was in pairs(hidden) do
			(item :: any).LocalTransparencyModifier = was
		end
		for _, screen in ipairs(screens) do
			screen.Enabled = true
		end
	end
end

-- The lift's own panels open themselves for every lift: one hidden here never comes back with the rest (a miss closes it
-- meanwhile, and it stood on the screen until the next lift: State meet in Studio, 2026-12-25).
local LIFT_PANELS = { ControlUI = true, PowerUI = true, TypingUI = true, SkillCheckUI = true, LetterPad = true }

function StageClear.later(back: () -> ())
	settle()
	owed = back
	task.delay(0.7, function()
		if owed == back then
			owed = nil
			back()
		end
	end)
end

-- (`keep`: a screen that stays, by name; so does one with the attribute "StaysInScenes")
function StageClear.screens(keep: string?): () -> ()
	settle()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local wanted: { [LayerCollector]: boolean } = {}
	local watchers: { RBXScriptConnection } = {}
	local open = true
	local all: { Instance } = CollectionService:GetTagged("CallerBubble")
	for _, gui in ipairs(if playerGui then playerGui:GetChildren() else {}) do
		table.insert(all, gui)
	end
	for _, gui in ipairs(all) do
		if gui.Name ~= "SceneBlack" and gui.Name ~= keep and gui:GetAttribute("StaysInScenes") ~= true and (gui:IsA("ScreenGui") or gui:IsA("BillboardGui")) and gui.Enabled then
			wanted[gui] = LIFT_PANELS[gui.Name] == nil or nil
			gui.Enabled = false
			-- (their own code may turn them on or off meanwhile: what it wants is kept for when the scene is over)
			table.insert(watchers, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
				if open and gui.Enabled then
					gui.Enabled = false
				end
			end))
		end
	end
	return function()
		if not open then
			return
		end
		open = false
		for _, watcher in ipairs(watchers) do
			watcher:Disconnect()
		end
		for gui in pairs(wanted) do
			if gui.Parent then
				gui.Enabled = true
			end
		end
	end
end

return StageClear
