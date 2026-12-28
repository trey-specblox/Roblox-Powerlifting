--!strict
--[[
	LiftAttemptController
	Client / Lifting

	The single client owner of a lift attempt: it shows whichever phase the server
	presents, routes input to that phase, and displays the verdicts the server
	sends back.

	It replaced two separate phase controllers. Having one owner matters for more
	than tidiness: the old pair each listened for input independently, which made
	behaviour depend on connection order, and each could request its own phase,
	which is how the skip-a-phase bypass existed.

	WHAT IT DECIDES: nothing. It renders what it is told and reports raw inputs. The
	phase verdict and the lift verdict both arrive from the server.

	TEMPORARY TESTING lives in client/Dev. This file exposes requestAttempt, and the
	real rack interaction will eventually call it the same way the debug trigger
	does now.

	THE BANNER at the top (phase name, NEXT phase, GOOD LIFT / NO LIFT) and the
	status line under it are built from UIStyle (client/UI), the one style of every
	screen: a slanted slab with a white edge and two slashes, black for a phase,
	yellow for the next phase, white with black text for a good lift and red with
	white text for a no lift. Each hides while it has no text.

	SIZES AND PLACE (user 2026-10-28: "centered, Bigger, Easier to read"): the
	banner text is 32 px (above UIStyle.TextSizes.heading), the status line a
	fixed TextSizes.body. Both are centred at the top and anchored at their top
	centre, and together stay inside the top ~110 px of the screen, clear of the
	minigame panels, which sit centred at 52% of the screen's height.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LiftingFolder = Shared:WaitForChild("Lifting")
local LiftAttempt = require(LiftingFolder:WaitForChild("LiftAttempt"))
local LiftingRemotes = require(LiftingFolder:WaitForChild("LiftingRemotes"))

local ControlInput = require(script.Parent.ControlInput)
local LiftTap = require(script.Parent.LiftTap)
local ControlUI = require(script.Parent.ControlUI)
local PowerUI = require(script.Parent.PowerUI)
local SequenceInput = require(script.Parent.SequenceInput)
local LetterPad = require(script.Parent.LetterPad)
local ButtonPad = require(script.Parent.ButtonPad)
local TypingUI = require(script.Parent.TypingUI)
local SkillCheckUI = require(script.Parent.SkillCheckUI)
-- How the lift feels: the grind, the grades, the lockout hit and the verdict's pop (display only).
local LiftJuice = require(script.Parent.LiftJuice)
local TouchControls = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("TouchControls"))
local Gamepad = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Gamepad"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local UIShapes = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIShapes"))
local C = UIStyle.Colours

local LiftAttemptController = {}

--[[
	The timing check's press key.

	Space is bound through ContextActionService only while a skill check is live, so
	it does not fight jumping the rest of the time. A tap anywhere or the left mouse
	button work too (LiftTap, user 2026-11-05); they are ignored for a moment at the
	start, because a skill check follows a game of clicking and that must not spill in.
	On a controller: A or the right trigger, as in the squat and the bench.
]]
local PRESS_KEY = Enum.KeyCode.Space
local PRESS_ACTION = "RpfLiftPhasePress"
local PAD_PRESS_ACTION = "RpfLiftPhasePadPress"
local SKILL_CHECK_TAP_IGNORE_SECONDS = 0.35

local SKILL_CHECK_PROMPT = if UIStyle.isTouchOnly() then "TAP IN THE ZONE" else "CLICK OR PRESS SPACE IN THE ZONE"
local function skillCheckPrompt()
	if Gamepad.active() then
		SkillCheckUI.setInstruction("PRESS " .. Gamepad.word("ButtonA") .. " IN THE ZONE", Gamepad.picture(Enum.KeyCode.ButtonA))
	else
		SkillCheckUI.setInstruction(SKILL_CHECK_PROMPT)
	end
end
-- The power phase wants volume, not timing, so its prompt says so plainly.
local POWER_PROMPT = if UIStyle.isTouchOnly() then "MASH, THEN HOLD WHEN TOLD" else "MASH TO BUILD POWER - HOLD WHEN TOLD TO HOLD"

local started = false
local remotes: LiftingRemotes.RemoteSet? = nil

-- The attempt the server last told us about.
local activeAttemptId: number? = nil
local activePhaseKind: string? = nil
local stopSkillCheckTap: (() -> ())? = nil

--[[
	Which phase UI is currently on screen, which is NOT the same as which phase is
	accepting input: a finished phase keeps its verdict visible for a moment.

	This controller owns phase-UI visibility outright. The UIs used to hide
	themselves on their own timers, and ControlUI's 2.5 second timer outlasted the
	orchestrator's 0.75 second inter-phase transition, so the depth check appeared
	on top of a control phase that had not cleared yet. Only the thing sequencing
	the phases can know when a UI is in the way.
]]
local shownPhaseKind: string? = nil

--[[
	The banner's looks: a phase on screen, the next phase coming, and the attempt's
	GOOD LIFT or NO LIFT (white and red, like a meet's lights).
]]
type BannerKind = "phase" | "next" | "good" | "noLift"

type BannerStyle = { slab: Color3, text: Color3, edge: Color3 }

local BANNER_STYLES: { [BannerKind]: BannerStyle } = {
	phase = { slab = C.ink, text = C.white, edge = C.yellow },
	next = { slab = C.yellow, text = C.ink, edge = C.white },
	good = { slab = C.white, text = C.ink, edge = C.ink },
	noLift = { slab = C.red, text = C.white, edge = C.white },
}

-- The banner's top edge, its height and text size, then the status line under it (pixels).
local BANNER_TOP = 14
local BANNER_HEIGHT = 50
local BANNER_LEAN = 15
-- After a good lift the minigame's panel stays this long.
local GOOD_LIFT_PANEL_SECONDS = 0.8
local BANNER_TEXT_SIZE = math.max(32, UIStyle.TextSizes.heading)
local STATUS_GAP = 14
local STATUS_HEIGHT = if UIStyle.isTouchOnly() then 40 else 32
local STATUS_TEXT_SIZE = if UIStyle.isTouchOnly() then 25 else UIStyle.TextSizes.body

type BannerParts = {
	fill: Frame,
	edge: Frame,
}

local bannerLabel: TextLabel? = nil
local bannerParts: BannerParts? = nil
local statusLabel: TextLabel? = nil

-- Set by the dev trigger (or later, the rack) so the HUD can show context.
local lastRequestedPercent = 1.0

--[[
	Builds the banner and the status line. Both size themselves to their text
	(AutomaticSize) and hide while their text is empty.
]]
local function buildBanner(parent: Instance): (TextLabel, BannerParts, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "LiftAttemptBanner"
	UIStyle.fitToScreen(gui) -- shrink on short screens so nothing overlaps
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent

	-- The slab: a slanted tag, like the panels' headings (UIStyle.titleTag), as wide as its words.
	local slab = UIStyle.frame(gui, "Banner", UDim2.new(0.5, 0, 0, BANNER_TOP), UDim2.fromOffset(200, BANNER_HEIGHT), C.ink)
	slab.AnchorPoint = Vector2.new(0.5, 0)
	slab.BackgroundTransparency = 1
	slab.Visible = false
	local edge = UIShapes.slant(slab, "Edge", UDim2.fromOffset(0, 0), 200, BANNER_HEIGHT, C.yellow, BANNER_LEAN)
	edge.Size = UDim2.fromScale(1, 1)
	local fill = UIShapes.slant(slab, "Fill", UDim2.fromOffset(3.5, 3), 193, BANNER_HEIGHT - 6, C.ink, BANNER_LEAN - 1.5)
	fill.Size = UDim2.new(1, -7, 1, -6)
	fill.ZIndex = 2

	local banner = UIStyle.label(slab, "Text", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.white, UIStyle.heading(),
		Enum.TextXAlignment.Center)
	banner.TextScaled = false
	banner.TextWrapped = false
	banner.TextSize = BANNER_TEXT_SIZE
	banner.ZIndex = 3
	-- (TextBounds is in real pixels: the screen's own scale is taken out again)
	local function fitToWords()
		local scale = if slab.AbsoluteSize.Y > 0 then slab.AbsoluteSize.Y / BANNER_HEIGHT else 1
		slab.Size = UDim2.fromOffset(math.ceil(banner.TextBounds.X / scale) + 2 * BANNER_LEAN + 36, BANNER_HEIGHT)
	end
	banner:GetPropertyChangedSignal("TextBounds"):Connect(fitToWords)

	banner:GetPropertyChangedSignal("Text"):Connect(function()
		slab.Visible = banner.Text ~= ""
	end)

	--[[
		The status line: white text on a dark strip so it reads over the gym, at a
		FIXED size (like UIStyle.text, but on one line: the strip grows sideways
		with AutomaticSize, which wrapping would fight).
	]]
	local status = UIStyle.label(gui, "Status", UDim2.new(0.5, 0, 0, BANNER_TOP + BANNER_HEIGHT + STATUS_GAP),
		UDim2.fromOffset(0, STATUS_HEIGHT), C.white, UIStyle.font(Enum.FontWeight.Bold), Enum.TextXAlignment.Center)
	status.AnchorPoint = Vector2.new(0.5, 0)
	status.AutomaticSize = Enum.AutomaticSize.X
	status.TextScaled = false
	status.TextWrapped = false
	status.TextSize = STATUS_TEXT_SIZE
	status.BackgroundTransparency = 0.2
	status.BackgroundColor3 = C.navyDeep
	status.Visible = false
	UIStyle.stroke(status, C.white, 1, 0.6)
	local statusPadding = Instance.new("UIPadding")
	statusPadding.PaddingLeft = UDim.new(0, 16)
	statusPadding.PaddingRight = UDim.new(0, 16)
	statusPadding.Parent = status
	status:GetPropertyChangedSignal("Text"):Connect(function()
		status.Visible = status.Text ~= ""
	end)

	return banner, { fill = fill, edge = edge }, status
end

-- Sets the banner's text, and its look if `kind` is given (an empty text hides it).
local function setBanner(text: string, kind: BannerKind?)
	local label = bannerLabel
	local parts = bannerParts
	if label ~= nil and parts ~= nil then
		label.Text = text
		if kind ~= nil then
			local style = BANNER_STYLES[kind]
			parts.fill.BackgroundColor3 = style.slab
			parts.edge.BackgroundColor3 = style.edge
			label.TextColor3 = style.text
		end
	end
end

local function setStatus(text: string)
	local label = statusLabel
	if label ~= nil then
		label.Text = text
	end
end

--[[
	Stops the character jumping and moving while a phase is on screen.

	A phase needs clicking or precise timing, and a stray jump or walk gets in the
	way of both.
]]
local function setJumpEnabled(enabled: boolean)
	local character = Players.LocalPlayer.Character
	if character == nil then
		return
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid ~= nil then
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, enabled)
	end
end

local function bindPressKey()
	ContextActionService:BindActionAtPriority(
		PRESS_ACTION,
		function(_actionName, state)
			if state == Enum.UserInputState.Begin then
				SkillCheckUI.pressNow()
			end
			-- Sink, so Space does not also reach the default jump binding.
			return Enum.ContextActionResult.Sink
		end,
		false,
		Enum.ContextActionPriority.High.Value,
		PRESS_KEY
	)
	stopSkillCheckTap = LiftTap.listen(SkillCheckUI.pressNow, nil, SKILL_CHECK_TAP_IGNORE_SECONDS)
	local listensFrom = os.clock() + SKILL_CHECK_TAP_IGNORE_SECONDS
	ContextActionService:BindActionAtPriority(PAD_PRESS_ACTION, function(_, state)
		if state == Enum.UserInputState.Begin and os.clock() >= listensFrom then
			SkillCheckUI.pressNow()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)
	setJumpEnabled(false)
end

local function unbindPressKey()
	ContextActionService:UnbindAction(PRESS_ACTION)
	ContextActionService:UnbindAction(PAD_PRESS_ACTION)
	local stop = stopSkillCheckTap
	if stop then
		stopSkillCheckTap = nil
		stop()
	end
	setJumpEnabled(true)
end

-- The on-screen thumbstick and jump button: gone during a lift, so a tap anywhere reaches the minigame and nothing covers it.
local function setTouchControls(enabled: boolean)
	TouchControls.hide("Lift", not enabled)
end

--[[
	Releases every input binding. Called whenever a phase or attempt ends, so the
	player can never be left unable to move.
]]
local function releaseInput()
	unbindPressKey()
	ControlInput.unbind()
	SequenceInput.unbind()
	LetterPad.stop()
	ButtonPad.stop()
	activePhaseKind = nil
end

--[[
	Clears whichever phase UI is on screen.

	Idempotent, so it is safe to call defensively before showing a new phase.
]]
local function hidePhaseUI()
	if shownPhaseKind == LiftAttempt.PhaseKind.Control then
		ControlUI.hide()
	elseif shownPhaseKind == LiftAttempt.PhaseKind.Power then
		PowerUI.hide()
	elseif shownPhaseKind == LiftAttempt.PhaseKind.Typing then
		TypingUI.hide()
	elseif shownPhaseKind == LiftAttempt.PhaseKind.SkillCheck then
		SkillCheckUI.hide()
	end
	shownPhaseKind = nil
end

--[[
	Asks the server for a lift attempt.

	This is the only way an attempt begins. The debug trigger calls it now; a rack
	will call it later.
]]
function LiftAttemptController.requestAttempt(liftName: string, attemptPercent: number)
	local set = remotes
	if set == nil then
		return
	end

	-- The server rejects a second attempt anyway; this avoids the pointless message.
	if activeAttemptId ~= nil then
		return
	end

	lastRequestedPercent = attemptPercent
	set.requestLiftAttempt:FireServer(liftName, attemptPercent)
end

--[[
	True while an attempt is in progress, so the dev trigger can grey itself out.
]]
function LiftAttemptController.isAttemptActive(): boolean
	return activeAttemptId ~= nil
end

local function onPresentPhase(payload: any)
	local set = remotes
	if set == nil then
		return
	end

	--[[
		Nothing from a previous phase may survive into this one. By the time the
		server presents a phase, the one before it has already been resolved and
		cleared, so this is a guarantee rather than a cleanup.
	]]
	hidePhaseUI()

	--[[
		Input is released for the same reason the UI is cleared: nothing from a
		previous phase may survive into this one.

		This matters most for the typing pull, which OWNS the whole alphabet through
		ContextActionService while it runs. An alphabet binding surviving into the
		lockout would swallow every letter and leave the built-in camera controls
		dead, so the release is unconditional rather than conditional on which phase
		just ended.
	]]
	releaseInput()

	activeAttemptId = payload.attemptId
	activePhaseKind = payload.kind
	shownPhaseKind = payload.kind
	setTouchControls(false)

	local challenge = payload.challenge
	-- (a new player's dream shows the huge bar's number, never their own light weight: World/DreamScene)
	local dreamKg = Players.LocalPlayer:GetAttribute("DreamShownKg")
	if typeof(dreamKg) == "number" then
		challenge.attemptWeightKg = dreamKg
	end
	LiftJuice.beginPhase(challenge.phase, challenge.intensityPercent)

	setBanner(
		string.format("%s  %d / %d", challenge.displayName or payload.phaseName, payload.phaseIndex, payload.phaseCount),
		"phase"
	)
	-- A meet attempt above the lifter's proven weight shows its Scale challenge on its own (GAME_DESIGN 33.4).
	local scaleBonus = payload.scaleChallengeBonus
	setStatus(string.format(
		"%.1f kg  -  %.0f%% of forecasted max  -  difficulty %.0f%s",
		challenge.attemptWeightKg,
		challenge.intensityPercent,
		challenge.baseDifficulty,
		if scaleBonus and scaleBonus > 0 then string.format("  -  unproven weight +%.0f", scaleBonus) else ""
	))
	-- On a phone the typing panel takes the top of the screen, above LetterPad: nothing else fits there.
	if payload.kind == LiftAttempt.PhaseKind.Typing and UIStyle.isTouchOnly() then
		setBanner("")
		setStatus("")
	end

	if payload.kind == LiftAttempt.PhaseKind.Control then
		ControlUI.setInstruction(ControlInput.promptText())
		ControlInput.bind(ControlUI.registerImpulse)
		setJumpEnabled(false)

		ControlUI.run(challenge, function(clickTimes)
			ControlInput.unbind()
			setJumpEnabled(true)
			set.reportPhaseInput:FireServer(payload.attemptId, LiftAttempt.PhaseKind.Control, clickTimes)
		end)
	elseif payload.kind == LiftAttempt.PhaseKind.Power then
		--[[
			The power phase reuses ControlInput, which is the project's one abstract
			impulse action. Both phases want "the player produced an input right now"
			and neither cares which device sent it, so mobile, tablet and console
			support arrives for the bench at the same time it arrives for the squat.
		]]
		--[[
			The power phase binds BOTH directions, because its hold windows need to
			know when the input went back up. The squat's control phase binds only
			presses, so its behaviour is untouched by this.
		]]
		PowerUI.setInstruction(
			if Gamepad.active() then "PRESS " .. Gamepad.word("ButtonA") .. " FAST - HOLD IT WHEN TOLD TO HOLD" else POWER_PROMPT
		)
		ControlInput.bind(PowerUI.registerPress, PowerUI.registerRelease)
		setJumpEnabled(false)

		PowerUI.run(challenge, function(inputEvents)
			ControlInput.unbind()
			setJumpEnabled(true)
			set.reportPhaseInput:FireServer(payload.attemptId, LiftAttempt.PhaseKind.Power, inputEvents)
		end)
	elseif payload.kind == LiftAttempt.PhaseKind.Typing then
		--[[
			The typing pull uses SequenceInput, which produces abstract TOKENS rather
			than keyboard letters. The simulation compares strings and never asks which
			vocabulary they came from, so a gamepad or touch vocabulary can be added
			later without touching the authoritative model.

			Jump stays disabled as in every other phase: a letter key is not Space, but
			the lockout press that follows is.
		]]
		local hooks: TypingUI.Hooks? = nil
		if ButtonPad.isWanted() then
			-- A controller: press the buttons the row shows, like a rhythm game (user 2026-12-28).
			TypingUI.setInstruction(ButtonPad.promptText())
			local signs = ButtonPad.start(TypingUI.registerToken, challenge)
			hooks = { onHit = ButtonPad.hit, onMiss = ButtonPad.miss, signs = signs, onPlace = ButtonPad.at }
		elseif LetterPad.isWanted() then
			-- No typing on a phone: four big letters (user 2026-12-27).
			TypingUI.setInstruction(LetterPad.promptText())
			LetterPad.start(TypingUI.registerToken)
			hooks = { onHit = LetterPad.hit, onMiss = LetterPad.miss, onNext = LetterPad.next }
		else
			TypingUI.setInstruction(SequenceInput.promptText())
			SequenceInput.bind(TypingUI.registerToken)
		end
		setJumpEnabled(false)

		TypingUI.run(challenge, function(tokenEvents)
			SequenceInput.unbind()
			LetterPad.stop()
			ButtonPad.stop()
			setJumpEnabled(true)
			set.reportPhaseInput:FireServer(payload.attemptId, LiftAttempt.PhaseKind.Typing, tokenEvents)
		end, hooks)
	else
		skillCheckPrompt()
		bindPressKey()

		SkillCheckUI.run(challenge, function(pressTimeSeconds)
			unbindPressKey()
			set.reportPhaseInput:FireServer(payload.attemptId, LiftAttempt.PhaseKind.SkillCheck, pressTimeSeconds)
		end)
	end
end

local function onAnnouncePhaseResult(payload: any)
	-- Ignore anything belonging to an attempt we are not showing.
	if activeAttemptId ~= nil and payload.attemptId ~= activeAttemptId then
		return
	end

	releaseInput()
	LiftJuice.endPhase()

	if payload.passed and payload.hasNextPhase then
		--[[
			Another phase is coming, and the server is holding its transition beat
			right now. The finished phase's gameplay UI must be gone BEFORE that beat
			elapses, so it is cleared immediately rather than left to fade on a timer
			of its own. Its verdict moves to the banner, which is the one surface that
			persists across phases.
		]]
		hidePhaseUI()
		-- Named by the server from the next phase's config, so a bench says PRESS
		-- where a squat says DEPTH.
		setBanner(payload.nextPhaseDisplayName or "NEXT", "next")
		setStatus(payload.verdict)
		return
	end

	--[[
		The attempt is ending. The phase's own verdict is more specific than the
		attempt banner's ("NO LIFT - LOST CONTROL" versus just "NO LIFT"), so it stays
		on screen and is cleared when the result hold expires.
	]]
	if payload.kind == LiftAttempt.PhaseKind.Control then
		ControlUI.showVerdict(payload.verdict, payload.passed, "server: " .. tostring(payload.detail))
	elseif payload.kind == LiftAttempt.PhaseKind.Power then
		PowerUI.showVerdict(payload.verdict, payload.passed, "server: " .. tostring(payload.detail))
	elseif payload.kind == LiftAttempt.PhaseKind.Typing then
		TypingUI.showVerdict(payload.verdict, payload.passed, "server: " .. tostring(payload.detail))
	else
		SkillCheckUI.showVerdict(payload.verdict, payload.passed)
	end
end

local function onAnnounceAttemptResult(payload: any)
	releaseInput()
	activeAttemptId = nil
	setTouchControls(true)

	local passed = payload.verdict == LiftAttempt.Verdict.GoodLift
	local kind: BannerKind = if passed then "good" else "noLift"

	setBanner(payload.verdictText, kind)
	LiftJuice.verdict(passed, if bannerParts then bannerParts.slab else nil)
	setStatus(string.format(
		"%s  %.1f kg  (%.0f%%)%s",
		payload.liftName,
		(Players.LocalPlayer:GetAttribute("DreamShownKg") :: number?) or payload.attemptWeightKg,
		payload.attemptPercent * 100,
		if payload.failedPhase then "  -  failed " .. payload.failedPhase else ""
	))

	--[[
		The hold duration comes from the server, which is also what gates when a new
		attempt may start, so the UI clears at the same moment the player is freed
		rather than on a number this file picked.
	]]
	local holdSeconds = payload.resultHoldSeconds or 2.5
	-- A good lift: the minigame's panel goes as soon as its last word is read (the banner says GOOD LIFT), so nothing covers
	-- the lifter's lockout (Studio 2026-12-21). A miss keeps it: it says what went wrong.
	if passed then
		task.delay(math.min(GOOD_LIFT_PANEL_SECONDS, holdSeconds), function()
			if activeAttemptId == nil then
				hidePhaseUI()
			end
		end)
	end
	task.delay(holdSeconds, function()
		-- Only clear if nothing new has started since.
		if activeAttemptId == nil then
			hidePhaseUI()
			setBanner("")
			setStatus("")
		end
	end)
end

function LiftAttemptController.start()
	assert(not started, "[LiftAttemptController] start() must only be called once")
	started = true

	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	ControlUI.mount(playerGui, ControlInput.promptText())
	PowerUI.mount(playerGui, POWER_PROMPT)
	TypingUI.mount(playerGui, if LetterPad.isWanted() then LetterPad.promptText() else SequenceInput.promptText())
	LiftJuice.start()
	--[[
		The typing pull's input is a hidden, focusable TextBox rather than a set of
		keybinds, so it needs mounting like a UI even though the player never sees it.
		See SequenceInput for why text entry replaced per-key capture.
	]]
	SequenceInput.mount(playerGui)
	LetterPad.mount(playerGui)
	SkillCheckUI.mount(playerGui, SKILL_CHECK_PROMPT)
	bannerLabel, bannerParts, statusLabel = buildBanner(playerGui)

	-- SetStateEnabled applies to a Humanoid, and a respawn creates a new one.
	player.CharacterAdded:Connect(function()
		if activePhaseKind == nil then
			setJumpEnabled(true)
		end
		if activeAttemptId == nil then
			setTouchControls(true)
		end
	end)

	local set = LiftingRemotes.waitForClient(ReplicatedStorage)
	remotes = set

	set.presentPhase.OnClientEvent:Connect(onPresentPhase)
	set.announcePhaseResult.OnClientEvent:Connect(onAnnouncePhaseResult)
	set.announceAttemptResult.OnClientEvent:Connect(onAnnounceAttemptResult)

	print("[LiftAttemptController] ready")
end

return LiftAttemptController
