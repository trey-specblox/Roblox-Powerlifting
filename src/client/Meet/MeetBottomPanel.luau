--!strict
--[[
	MeetBottomPanel
	Client / Meet

	Keeps the meet screen's bottom panel (the verdict, MEET OVER and the total) out of the way while something else needs
	that part of the screen: the awards' cards (LocalMeetAwards) and the trophy flying into the INVENTORY button
	(PodiumFloatSpin). UIs never overlap. Several can ask at once; the panel is back when the last one is done.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local MeetBottomPanel = {}

local asking = 0
local wasVisible = true
local panel: GuiObject? = nil
local holding: RBXScriptConnection? = nil

local function letGo()
	if holding then
		holding:Disconnect()
		holding = nil
	end
	if panel and panel.Parent then
		panel.Visible = wasVisible
	end
	panel = nil
end

-- Hides the bottom panel until the returned function is called.
function MeetBottomPanel.clear(): () -> ()
	asking += 1
	if holding == nil then
		local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		local meet = playerGui and playerGui:FindFirstChild("LocalMeet")
		local found = meet and meet:FindFirstChild("Action")
		if found and found:IsA("GuiObject") then
			panel, wasVisible = found, found.Visible
			-- (every frame: the meet screen redraws it on its own when the standings change)
			holding = RunService.RenderStepped:Connect(function()
				(found :: GuiObject).Visible = false
			end)
		end
	end
	local done = false
	return function()
		if done then
			return
		end
		done = true
		asking -= 1
		if asking == 0 then
			letGo()
		end
	end
end

return MeetBottomPanel
