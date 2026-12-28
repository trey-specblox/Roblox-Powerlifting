--!strict
--[[
	TouchControls
	Client / UI

	A phone's thumbstick and jump button: gone while anything on the screen needs their room (a lift, choosing the next weight
	from the bench, the opening dream). Each names its own reason, so one that ends can't bring them back over another
	(2026-12-28: the jump button lay on LOCK IN).
]]

local GuiService = game:GetService("GuiService")

local TouchControls = {}

local reasons: { [string]: boolean } = {}

function TouchControls.hide(reason: string, hidden: boolean)
	reasons[reason] = if hidden then true else nil
	GuiService.TouchControlsEnabled = next(reasons) == nil
end

return TouchControls
