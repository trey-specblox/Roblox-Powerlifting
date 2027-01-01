--!strict
--[[
	MenuKeys
	Client / UI

	Whether a menu's hot key (MEETS M, STATS C, TELEPORT T, GEAR Y, EMOTES B) may open it right
	now. Not while the player types in a box, never during a lift attempt (user 2026-11-01: the
	deadlift's typing pull uses letters, and a menu popping open hid the lockout), and never on
	the lifter's turn at a meet.

	THE TURN (user 2026-11-18: "when someone is walking to the platform to lift, make sure the
	UI's disappear like the gear, teleport etc. and make sure keyboard players cant press a short
	cut-key to pop it up"): MeetLiftMoment calls setOnTurn(true) as the lifter walks out to the
	platform and setOnTurn(false) when the walk back is over. Meanwhile the side menus
	(HIDDEN_ON_TURN: their tabs and any panel open) are switched off and their keys do nothing.
	Anything that switches one back on meanwhile (the film look ending, MeetCinema) is held off
	and gets its way when the turn is over. The meet's own screen (scorecard, the turn's card)
	stays.

	LIFTING (user 2026-11-24, a phone: the luck chip "stays popped up during lifts"; "when someone is trying to lift
	the uis disappear"): the same screens go, plus the boost and luck chips and the quest tracker, during ANY lift
	attempt (the gym's lifts and practice too, LiftAttemptController.isAttemptActive), and come back as they were.

	PANELS AT THE BOTTOM (user 2026-11-29, the suit test: "It is very hard to click lift, because of the Panels below ...
	look at every panel that pops up, and make sure you cannot get blocked off from clicking a button"): while any panel
	in BAR_BLOCKERS is up (a meet's screen with its LIFT / CONFIRM buttons, the warm-up card, the practice panel, the cow's
	luck picks, the Kitchen's picker, the cutscenes' captions and SKIP, the cardio game), the bottom menu bar and the
	boost chips step aside, and come back as they were when it goes.

	CUTSCENES (Studio 2026-12-21: the bottom menu bar stood over the whole awards ceremony): while the film look is on
	(MeetCinema) the same screens stay away. It hides the meet's own panel, which was what kept the bar off, so the bar
	came back a moment into the scene.

	CHOOSING A WEIGHT (Studio 2026-12-21: a Stats screen left open before the meet stood over the weight chooser): as a meet
	starts, and as each choice opens, an open menu closes (MockMeetUI calls closeMenus), and no menu's key works while the
	chooser is up. Folded away with its -, the keys work again.

	Each screen is held off for any number of reasons at once (the turn, a lift, a conversation, a panel at the bottom) and
	gets its own way back only when none is left.

	Display only.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local LiftAttemptController = require(script.Parent.Parent:WaitForChild("Lifting"):WaitForChild("LiftAttemptController"))
local TouchControls = require(script.Parent:WaitForChild("TouchControls"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))

local MenuKeys = {}

-- The loading screen is up (ReplicatedFirst, LoadingScreen): no menu opens under it.
local function loadingScreen(): boolean
	return Players.LocalPlayer:GetAttribute("LoadingScreen") == true
end

-- The side menus' screens (their ScreenGui names): ADMIN, MEETS, COINS, STATS, TELEPORT, GEAR, EMOTES, and the shop.
-- Also the boost and luck chips (BoostBar, "Boosts"), the cow's luck screen ("Luck") and the quest tracker.
local apply: () -> ()
local HIDDEN_ON_TURN = { "AdminPanel", "MeetsTab", "Coins", "Stats", "Teleport", "Gear", "EmoteWheel", "Shop", "Store", "Settings", "Ranks",
	"Pass", "HudBar", "Boosts", "Luck", "QuestTracker", "MeetPicker", "NationalsQueue", "DailyRewards", "Quests", "InviteFriends", "Index",
	"Tutorial", "TutorialArrow" }

-- Panels that sit at the bottom of the screen, where the bottom menu bar is: ScreenGui name -> "" (the screen being on
-- with anything in it showing) or the name of the frame in it that is the panel (a screen that stays on all game and
-- shows or hides its panel: Luck and TrainingMenu are always on).
local BAR_BLOCKERS: { [string]: string } = {
	MockMeet = "", LocalMeet = "", LocalMeetWarmUp = "", NationalsMeetUI = "", TrainingMenu = "Panel", Luck = "Picks",
	Kitchen = "", SuitCutscene = "", ChefLine = "", ChefSceneSkip = "", CardioRhythm = "",
	LocalRoomZone = "Panel", Dream = "LiftPanel",
}
-- What steps aside for them: the bottom menu bar and the boost / luck chips.
local BAR_SCREENS = { "HudBar", "Boosts" }
-- And on a phone, for the rack's panel only: it is as wide as the screen there and reached the buttons on the left and the
-- SESSION GAINS card on the right (Studio 2026-12-27).
local PHONE_RACK_SCREENS = if UIStyle.isTouchOnly() then { "DailyRewards", "Quests", "InviteFriends", "Store", "QuestTracker", "Gains" } else {}

-- Off the screen for the whole of a meet, not only the turn (user 2026-12-20, the meet's screen was too crowded; coins
-- earned meanwhile show beside the meet's own strip, MeetStrip).
local HIDDEN_IN_MEET = { "Coins", "DailyRewards", "Quests", "InviteFriends", "Store" }

local onTurn = false
-- The meet screens (by ScreenGui name) that have the player in a meet now.
local inMeet: { [string]: boolean } = {}
-- Whether a lift attempt was running at the last check (and a conversation is open, a bottom panel is up).
local lifting = false
local talking = false
-- The scenes on now (setScene): name -> the one screen it keeps (its own), or "".
local scenes: { [string]: string } = {}
local barBlocked = false
-- The meet's weight chooser is up (MockMeetUI).
local choosing = false
-- How each menu that UIScreen doesn't dress closes itself (closeMenus).
local closers: { () -> () } = {}
-- A cutscene is on (its black bars are up).
local film = false
-- Each screen held off now: whether it should be on once nothing holds it off any more, and the watcher that keeps it off.
local wanted: { [ScreenGui]: boolean } = {}
local watchers: { [ScreenGui]: RBXScriptConnection } = {}

function MenuKeys.allowed(gameProcessed: boolean): boolean
	return not gameProcessed and UserInputService:GetFocusedTextBox() == nil
		and not LiftAttemptController.isAttemptActive() and not onTurn and not choosing
		and not loadingScreen()
end

-- Whether the lifter is on their turn at a meet (the side menus are hidden).
function MenuKeys.isOnTurn(): boolean
	return onTurn
end

-- Whether a lift is going on, and whether the scene of that name (setScene) is.
function MenuKeys.isLifting(): boolean
	return lifting
end

function MenuKeys.inScene(name: string): boolean
	return scenes[name] ~= nil
end

-- Whether something else has the player's screen now: their turn, a lift, a talk, a cutscene, or a panel at the bottom (a
-- rack's panel, the treadmill game, a meet's screen). A screen that opens by itself waits for this (Daily Rewards).
function MenuKeys.screenBusy(): boolean
	return onTurn or lifting or talking or film or barBlocked or choosing or loadingScreen()
end

-- Whether the player is in a meet (any of its screens is up).
function MenuKeys.isInMeet(): boolean
	return next(inMeet) ~= nil
end

-- Whether a full menu is open (its screen's Panel or Screen).
local FULL_MENUS = { "Shop", "Store", "Settings", "Ranks", "Pass", "Stats", "Gear", "Teleport", "Luck", "Kitchen", "EmoteWheel", "MeetPicker",
	"Quests", "Index", "DailyRewards", "AdminPanel", "PurchaseCard" }
function MenuKeys.menuOpen(): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	for _, name in ipairs(FULL_MENUS) do
		local screen = playerGui and playerGui:FindFirstChild(name)
		local panel = screen and (screen:FindFirstChild("Panel") or screen:FindFirstChild("Screen"))
		if panel and panel:IsA("GuiObject") and panel.Visible then
			return true
		end
	end
	return false
end

-- The weight chooser opened (`on`), or closed / was folded away.
function MenuKeys.setChoosing(on: boolean)
	if on == choosing then
		return
	end
	choosing = on
	TouchControls.hide("Choosing", on)
	apply()
end

-- A menu says how it closes, so a meet can close it (closeMenus).
function MenuKeys.onCloseMenus(close: () -> ())
	table.insert(closers, close)
end

-- Closes whatever menu is open: a meet needs the screen.
function MenuKeys.closeMenus()
	for _, close in ipairs(closers) do
		close()
	end
end

-- Holds off what should be off now (every HIDDEN_ON_TURN screen on the turn, while lifting or talking; the bar and the
-- chips while a bottom panel is up) and gives back, as they were, the screens nothing holds off any more.
function apply()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return
	end
	local off: { [string]: boolean } = {}
	if onTurn or lifting or talking or film then
		for _, name in ipairs(HIDDEN_ON_TURN) do
			off[name] = true
		end
		if not (onTurn or lifting) then
			for _, own in pairs(scenes) do
				off[own] = nil
			end
		end
	end
	-- (the quest list lay over the chooser's clock on a phone, Studio 2026-12-24)
	if choosing then
		off.QuestTracker = true
	end
	if barBlocked then
		for _, name in ipairs(BAR_SCREENS) do
			off[name] = true
		end
		local rack = playerGui:FindFirstChild("TrainingMenu")
		local panel = rack and rack:FindFirstChild(BAR_BLOCKERS.TrainingMenu, true)
		if panel and panel:IsA("GuiObject") and panel.Visible then
			for _, name in ipairs(PHONE_RACK_SCREENS) do
				off[name] = true
			end
		end
	end
	if next(inMeet) ~= nil then
		for _, name in ipairs(HIDDEN_IN_MEET) do
			off[name] = true
		end
	end
	for _, list in ipairs({ HIDDEN_ON_TURN, BAR_SCREENS, PHONE_RACK_SCREENS }) do
		for _, name in ipairs(list) do
			local gui = playerGui:FindFirstChild(name)
			if gui == nil or not gui:IsA("ScreenGui") then
				continue
			end
			local held = watchers[gui] ~= nil
			if off[name] and not held then
				wanted[gui] = gui.Enabled
				gui.Enabled = false
				watchers[gui] = gui:GetPropertyChangedSignal("Enabled"):Connect(function()
					if watchers[gui] and gui.Enabled then
						wanted[gui] = true
						gui.Enabled = false
					end
				end)
			elseif not off[name] and held then
				local connection = watchers[gui]
				watchers[gui] = nil
				connection:Disconnect()
				gui.Enabled = wanted[gui] == true
				wanted[gui] = nil
			end
		end
	end
	-- (screens destroyed while held off)
	for gui, connection in pairs(watchers) do
		if gui.Parent == nil then
			connection:Disconnect()
			watchers[gui] = nil
			wanted[gui] = nil
		end
	end
end

-- Whether any bottom panel is up now.
local function bottomPanelUp(): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	if playerGui == nil then
		return false
	elseif inMeet.MockMeet then
		-- (the whole mock meet: between a lift and its result none of its pieces shows, and the bar flashed up, play test 2027-01-01)
		return true
	end
	for name, frameName in pairs(BAR_BLOCKERS) do
		local gui = playerGui:FindFirstChild(name)
		if gui and gui:IsA("ScreenGui") and gui.Enabled then
			if frameName == "" then
				-- (on AND showing something: NationalsMeetUI stays on all game, its pieces hidden)
				for _, child in ipairs(gui:GetChildren()) do
					if child:IsA("GuiObject") and child.Visible then
						return true
					end
				end
				continue
			end
			local frame = gui:FindFirstChild(frameName, true)
			if frame and frame:IsA("GuiObject") and frame.Visible then
				return true
			end
		end
	end
	return false
end

-- Whether a cutscene has the screen now (MeetCinema's own ScreenGui; by name, as that module needs this folder).
local function filmOn(): boolean
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local gui = playerGui and playerGui:FindFirstChild("MeetCinema")
	return gui ~= nil and gui:IsA("ScreenGui") and gui.Enabled
end

-- The lifter's turn at a meet starts (`on`) or is over: the side menus go, or come back as they were.
function MenuKeys.setOnTurn(on: boolean)
	if on == onTurn then
		return
	end
	onTurn = on
	apply()
end

-- A meet starts or ends for the player on the meet screen `screen` (MockMeetController; the Mock Meet and the official
-- meets each have one).
function MenuKeys.setInMeet(screen: string, on: boolean)
	if (inMeet[screen] == true) == on then
		return
	end
	inMeet[screen] = if on then true else nil
	apply()
end

-- An NPC conversation opens (`on`) or closes (CoachDialogue: the coaches, the chef, the cow): the same screens step
-- aside, so nothing pokes out past the dialogue's panel (user 2026-11-24, a phone), and so do the news lines at the top
-- (RecordNews: meet calls, records), which sat over the panel; they come back as they were.
local newsWasOn: boolean? = nil
-- What has the screen: a dialogue or an opening (setTalking), and any scene by its name (setScene). One ending while
-- another is still on doesn't bring the menus back.
local dialogue = false
local function talkingChanged()
	local on = dialogue or next(scenes) ~= nil
	if on == talking then
		return
	end
	talking = on
	apply()
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local news = playerGui and playerGui:FindFirstChild("RecordNews")
	if news and news:IsA("ScreenGui") then
		if on then
			newsWasOn = news.Enabled
			news.Enabled = false
		elseif newsWasOn ~= nil then
			news.Enabled = newsWasOn
			newsWasOn = nil
		end
	end
end

function MenuKeys.setTalking(on: boolean)
	dialogue = on
	talkingChanged()
end

-- A scene with its own camera: the menus and chips are away and none opens by itself (the kitchen's cook and the luck
-- wheel kept the coins and Daily Rewards over them, Studio 2026-12-23). `ownScreen`: a listed screen the scene shows its
-- own words on (the wheel's result).
function MenuKeys.setScene(name: string, on: boolean, ownScreen: string?)
	scenes[name] = if on then ownScreen or "" else nil
	talkingChanged()
end

-- Every lift attempt hides them too, and every bottom panel the bar (checked ten times a second: a few lookups).
if RunService:IsClient() then
	local since = 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since < 0.1 then
			return
		end
		since = 0
		local now = LiftAttemptController.isAttemptActive()
		local blocked = bottomPanelUp()
		local filming = filmOn()
		if now ~= lifting or blocked ~= barBlocked or filming ~= film then
			lifting = now
			barBlocked = blocked
			film = filming
			apply()
		end
	end)
	-- A screen that is only made once something already holds the menus off is held off too: on a phone the REWARDS button came
	-- late and hung over the black loading screen and the dream (play test 2026-12-29).
	task.spawn(function()
		Players.LocalPlayer:WaitForChild("PlayerGui").ChildAdded:Connect(function(child)
			if child:IsA("ScreenGui") and (talking or film or lifting or onTurn or next(inMeet) ~= nil) then
				apply()
			end
		end)
	end)
end

return MenuKeys
