--!strict
--[[
	MeetStrip
	Client / Meet

	WHERE YOU STAND, in one small strip at the top left (user 2026-12-20, mock 2 "looks good"; References/Meet Panels). It
	took the place of two big panels, the standings and the SCORECARD, which stood on both sides of the lifter:

		closed   the place, what the next place takes ("+2.5 KG TO PASS OMAR"), the nine attempts as small boxes (white made,
		         red missed, yellow outline next), the total and the points
		open     (tap it) everyone with their total, points and the kg it takes to pass them, and the player's own attempts
		         in kilograms. The final standings open by themselves

	THE COACH TALKING: while his speech bubble would stand under the closed strip, the strip slides out to the left and comes
	back when he is done or has moved (Studio 2026-12-21: it covered the start of his words after a deadlift).

	ON A PHONE (user 2026-12-21, two phone pictures: "the panels are huge tho for mobile it takes up a lottt of space"): the
	same strip, laid out smaller: no points column, and opened only the attempts of the lifts already begun. Open it covered
	72% of the screen's height and 41% of its width; now under half the height and a quarter of the width.

	Where nobody else lifts (the Mock Meet) it shows the lifter's own attempts and total.
	Drawn from the server's MeetState and Standings; it decides nothing.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MeetConfig"))
local CoinConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoinConfig"))
local MeetFolder = Shared:WaitForChild("Meet")
local MockMeetRemotes = require(MeetFolder:WaitForChild("MockMeetRemotes"))
local LocalMeetRemotes = require(MeetFolder:WaitForChild("LocalMeetRemotes"))

local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local MeetPanelParts = require(script.Parent:WaitForChild("MeetPanelParts"))
local MeetChoiceMath = require(script.Parent:WaitForChild("MeetChoiceMath"))
local P = MeetPanelParts.Colours

local MeetStrip = {}

export type Strip = {
	holder: Frame,
	draw: (state: MockMeetRemotes.MeetState?, standings: LocalMeetRemotes.Standings?) -> (),
	setOpen: (open: boolean) -> (),
	-- "+100 COINS  ·  GYM RECORD" beside the strip for a moment (the coin counter is off the screen during a meet).
	coins: (change: number, reason: string) -> (),
}

local TOUCH = UIStyle.isTouchOnly()
-- (a phone shrinks every screen to under half size, so its text is bigger in a smaller strip)
local W, CLOSED_H = if TOUCH then 480 else 548, if TOUCH then 86 else 92
-- (a phone has room for four lifters above the attempts)
local HEAD_H, ROW_STEP, ROWS = if TOUCH then 24 else 26, if TOUCH then 43 else 46, if TOUCH then 4 else 8
-- On a phone the news lines (GymRecordAnnouncer) run right across the top: the strip starts under them.
local TOP = if TOUCH then 100 else 12
local GRID_STEP = if TOUCH then 34 else 40
-- Where each piece of the table stands: x, width (and text size).
local ROW_X = if TOUCH then 16 else 20
local COL = if TOUCH
	then { tag = 60, place = 46, head = 66, name = { 104, 102 }, total = { 212, 84 }, pass = { 300, 138 }, size = 23, passSize = 20 }
	else { tag = 70, place = 52, head = 78, name = { 122, 114 }, total = { 242, 72 }, pass = { 402, 92 }, size = 20, passSize = 18 }
local CELL = if TOUCH then { x = 122, step = 108, w = 104, h = 28 } else { x = 134, step = 124, w = 118, h = 34 }
local COINS_SECONDS = 3
-- Making way for the coach's bubble: how often it looks, the room kept round the bubble (pixels), the slide, and how long
-- the bubble must have been clear before the strip comes back (he says a few lines in a row and the camera moves: at 1 s it
-- came and went four times after one squat, Studio 2026-12-21).
local LOOK_SECONDS, BUBBLE_ROOM, SLIDE_SECONDS, CLEAR_SECONDS = 0.05, 24, 0.16, 2.5

local text, frame, slant = MeetPanelParts.text, MeetPanelParts.frame, MeetPanelParts.slant
local CENTER, RIGHT = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right

-- Where the coach's speech bubble is on the screen now (pixels from the top of the game's view), or nil while he is quiet or
-- out of sight. His tag lives in the lifter's own PlayerGui during a meet (LocalMeetVenue.staffFor).
local function coachBubble(): (Vector2?, Vector2?)
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local camera = Workspace.CurrentCamera
	if playerGui == nil or camera == nil then
		return nil, nil
	end
	for _, tag in ipairs(playerGui:GetChildren()) do
		if not (tag:IsA("BillboardGui") and tag.Name == "CoachTag" and tag.Enabled) then
			continue
		end
		local bubble, on = tag:FindFirstChild("Bubble"), tag.Adornee
		if bubble and bubble:IsA("GuiObject") and bubble.Visible and on and on:IsA("BasePart") then
			local point = camera:WorldToViewportPoint(on.Position + camera.CFrame:VectorToWorldSpace(tag.StudsOffset))
			if point.Z > 0 then
				local size = Vector2.new(tag.Size.X.Offset, tag.Size.Y.Offset)
				local corner = Vector2.new(point.X, point.Y) - size / 2
				return corner, corner + Vector2.new(size.X, bubble.AbsoluteSize.Y)
			end
		end
	end
	return nil, nil
end

function MeetStrip.build(parent: Instance, name: string): Strip
	local holder = frame(parent, name, 14, TOP, W, CLOSED_H)
	-- (what slides away for the coach's bubble; the holder never moves)
	local inside = frame(holder, "Inside", 0, 0, W, CLOSED_H)
	local panel = MeetPanelParts.panel(inside, "Strip", W, CLOSED_H)
	local body = panel.body
	local me = Players.LocalPlayer

	-- ------------------------------------------------ the strip itself (also the top of the open table)
	local tile = if TOUCH then slant(body, "Tile", 18, 10, 92, CLOSED_H - 20, P.noPlace, 14)
		else slant(body, "Tile", 27, 10, 110, CLOSED_H - 22, P.noPlace, 17)
	local place = if TOUCH then text(tile, "Place", 12, 0, 68, CLOSED_H - 20, 32, P.ink, CENTER)
		else text(tile, "Place", 16, 0, 78, CLOSED_H - 22, 34, P.ink, CENTER)
	local nextLine = if TOUCH then text(body, "Next", 118, 10, 322, 30, 24) else text(body, "Next", 144, 12, 246, 28, 21)
	nextLine.RichText = true
	local total = if TOUCH then text(body, "Total", 330, 44, 112, 30, 25, P.white, RIGHT)
		else text(body, "Total", 392, 10, 130, 32, 27, P.white, RIGHT)
	local points = text(body, "Points", 392, 46, 112, 22, 17, P.muted, RIGHT, true)
	points.Visible = not TOUCH
	local arrow = if TOUCH then text(body, "Arrow", 444, 42, 24, 32, 28, P.yellow, CENTER)
		else text(body, "Arrow", 506, 45, 20, 24, 18, P.yellow, CENTER)
	local pips: { [string]: { Frame } } = {}
	local pipEdges: { [string]: { Frame } } = {}
	for column, lift in ipairs(MeetConfig.LiftOrder) do
		local x = if TOUCH then 118 + (column - 1) * 72 else 142 + (column - 1) * 86
		local step = if TOUCH then 17 else 20
		text(body, lift .. "Letter", x, if TOUCH then 45 else 50, 14, if TOUCH then 28 else 18, if TOUCH then 23 else 15, UIStyle.LiftColours[lift] or P.muted, CENTER).Text =
			string.upper(string.sub(lift, 1, 1))
		pips[lift], pipEdges[lift] = {}, {}
		for index = 1, MeetConfig.AttemptsPerLift do
			pipEdges[lift][index] = slant(body, "PipEdge", x + 15 + (index - 1) * step, 49, step + 4, 20, P.yellow, 5)
			pips[lift][index] = slant(body, "Pip", x + 17 + (index - 1) * step, 51, step, 16, P.empty, 4)
			pips[lift][index].ZIndex = 2
		end
	end

	-- ------------------------------------------------ opened: everyone, then your attempts
	local tableFrame = frame(body, "Table", 0, CLOSED_H, W, 10)
	tableFrame.Visible = false
	local heads = frame(tableFrame, "Heads", 0, 0, W, 20)
	local passHead: TextLabel
	for _, head in ipairs(if TOUCH
		then { { "LIFTER", 120, 112, false }, { "TOTAL", 228, 84, true }, { "TO PASS", 316, 138, true } } :: { { any } }
		else { { "LIFTER", 142, 120, false }, { "TOTAL", 262, 72, true }, { "POINTS", 340, 76, true },
			{ "TO PASS", 424, 100, true } } :: { { any } }) do
		passHead = text(heads, head[1], head[2], if TOUCH then -5 else 0, head[3], if TOUCH then 27 else 20, if TOUCH then 22 else 14, P.muted,
			if head[4] then RIGHT else nil, true)
		passHead.Text = head[1]
	end
	type RowUi = {
		holder: Frame, back: Frame, tag: Frame, place: TextLabel, head: MeetPanelParts.Head, name: TextLabel, total: TextLabel,
		points: TextLabel, pass: TextLabel,
	}
	local rows: { RowUi } = {}
	for index = 1, ROWS do
		local w, h = W - 2 * ROW_X, ROW_STEP - 5
		local row = frame(tableFrame, "Row_" .. index, ROW_X, HEAD_H + (index - 1) * ROW_STEP, w, h)
		rows[index] = {
			holder = row,
			back = slant(row, "Back", 0, 0, w, h, P.row, 9),
			tag = slant(row, "Tag", 0, 0, COL.tag, h, P.noPlace, 9),
			place = text(row, "Place", 8, 0, COL.place, h, COL.size + 1, P.ink, CENTER),
			head = MeetPanelParts.head(row, COL.head, 4, h - 8),
			name = text(row, "Name", COL.name[1], 0, COL.name[2], h, COL.size),
			total = text(row, "Total", COL.total[1], 0, COL.total[2], h, COL.size, P.white, RIGHT),
			points = text(row, "Points", 320, 0, 76, h, 20, P.white, RIGHT),
			pass = text(row, "Pass", COL.pass[1], 0, COL.pass[2], h, COL.passSize, P.white, RIGHT),
		}
		rows[index].points.Visible = not TOUCH
	end
	local grid = frame(tableFrame, "Attempts", ROW_X, 0, W - 2 * ROW_X, GRID_STEP * 3)
	local cells: { [string]: { { back: Frame, edge: Frame, label: TextLabel } } } = {}
	local lines: { [string]: Frame } = {}
	for line, lift in ipairs(MeetConfig.LiftOrder) do
		local holding = frame(grid, "Line_" .. lift, 0, (line - 1) * GRID_STEP, W - 2 * ROW_X, GRID_STEP)
		lines[lift] = holding
		text(holding, lift, 4, 0, CELL.x - 10, CELL.h, if TOUCH then 22 else 20, UIStyle.LiftColours[lift] or P.white).Text =
			string.upper(lift)
		cells[lift] = {}
		for index = 1, MeetConfig.AttemptsPerLift do
			local x = CELL.x + (index - 1) * CELL.step
			local edge = slant(holding, "Edge", x - 3, -3, CELL.w + 6, CELL.h + 6, P.yellow, 10)
			local back = slant(holding, "Cell", x, 0, CELL.w, CELL.h, P.empty, 8)
			back.ZIndex = 2
			local label = text(back, "Text", 8, 0, CELL.w - 16, CELL.h, if TOUCH then 22 else 20, P.muted, CENTER)
			cells[lift][index] = { back = back, edge = edge, label = label }
		end
	end

	-- ------------------------------------------------ coins, for a moment
	local coinTag = slant(holder, "Coins", 0, 0, 330, 40, P.ink, 10)
	coinTag.Visible = false
	local coinText = text(coinTag, "Text", 18, 2, 294, 36, 21, P.yellow, CENTER)
	coinText.RichText = true

	-- ------------------------------------------------ opening and closing
	local open = false
	local tableHeight = 0
	-- Out to the left for the coach's bubble.
	local away = false
	local OUT = -(W + 60)
	local function coinsAt(): UDim2
		return UDim2.fromOffset(W + 14 + (if away then OUT - 360 else 0), 6)
	end
	local function fit()
		local h = CLOSED_H + (if open then tableHeight else 0)
		panel.resize(W, h)
		inside.Size = UDim2.fromOffset(W, h)
		tableFrame.Visible = open
		arrow.Text = if open then "−" else "+"
		coinTag.Position = coinsAt()
	end
	local toggle = Instance.new("TextButton")
	toggle.Name = "Toggle"
	toggle.BackgroundTransparency = 1
	toggle.Text = ""
	toggle.Size = UDim2.fromOffset(W, CLOSED_H)
	toggle.ZIndex = 6
	toggle.Parent = body
	-- (its own UIScale: the screen's hover effects, UIMotion.hoverAll, leave it alone)
	Instance.new("UIScale").Parent = toggle

	local strip = { holder = holder } :: Strip
	strip.setOpen = function(wanted: boolean)
		if wanted == open then
			return
		end
		open = wanted
		fit()
	end
	toggle.Activated:Connect(function()
		strip.setOpen(not open)
	end)

	-- One note at a time, and only while the strip can be seen: coins often come in during the lift's verdict or the meet's
	-- end scene, when the meet's screen is away.
	local waiting: { string } = {}
	local telling = false
	local function onScreen(): boolean
		local gui = holder:FindFirstAncestorOfClass("ScreenGui")
		return holder.Visible and gui ~= nil and gui.Enabled and not away
	end
	strip.coins = function(change: number, reason: string)
		table.insert(waiting, string.format('%s%s COINS  <font color="#%s">%s</font>', if change >= 0 then "+" else "-",
			CoinConfig.format(math.abs(change)), P.white:ToHex(), string.upper(reason)))
		if telling then
			return
		end
		telling = true
		while #waiting > 0 and holder.Parent do
			if onScreen() then
				coinText.Text = table.remove(waiting, 1) :: string
				coinTag.Visible = true
				task.wait(COINS_SECONDS)
				coinTag.Visible = false
			end
			task.wait(0.2)
		end
		telling = false
	end

	-- ------------------------------------------------ drawing
	local function drawAttempts(state: MockMeetRemotes.MeetState)
		for _, lift in ipairs(MeetConfig.LiftOrder) do
			local taken = state.attempts[lift] or {}
			for index = 1, MeetConfig.AttemptsPerLift do
				local attempt = taken[index]
				local now = attempt == nil and state.lift == lift and state.attemptNumber == index and state.phase ~= "Done"
				local good = attempt ~= nil and attempt.result == "GoodLift"
				local missed = attempt ~= nil and not good and attempt.result ~= "Passed"
				local fill = if good then P.white elseif missed then P.redFill elseif now then P.deep else P.empty
				pips[lift][index].BackgroundColor3 = fill
				pipEdges[lift][index].Visible = now
				local cell = cells[lift][index]
				cell.back.BackgroundColor3 = fill
				cell.edge.Visible = now
				cell.label.Text = if attempt and attempt.result == "Passed" then "PASS"
					elseif attempt then MeetPanelParts.kg(attempt.weightKg)
					elseif now then (if state.declaredKg then MeetPanelParts.kg(state.declaredKg) else "NEXT")
					else ""
				cell.label.TextColor3 = if good then P.ink elseif missed then P.white elseif now then P.yellow else P.muted
			end
		end
	end

	strip.draw = function(state: MockMeetRemotes.MeetState?, standings: LocalMeetRemotes.Standings?)
		if state == nil then
			-- (the meet is over: a note not shown yet would come up in the next one)
			table.clear(waiting)
			return
		end
		if state.phase == "Done" then
			table.clear(waiting) -- (the meet's own card says what it paid)
		end
		drawAttempts(state)
		local ownTotal = if state.phase == "Done" and state.total then state.total else MeetChoiceMath.total(state)
		total.Text = MeetPanelParts.kg(ownTotal) .. " KG"
		local field, index = MeetChoiceMath.field(standings, me.UserId)
		local mine = if index then field[index] else nil
		-- (placed by kilograms, not points, inside a Nationals weight class)
		local byKg = state.level == "Nationals" and standings ~= nil and #field < #standings.rows
		local myPoints = if mine and mine.points then mine.points else MeetChoiceMath.points(state, ownTotal)
		points.Text = string.format("%.2f PTS", myPoints)
		local myPlace = mine and mine.place
		tile.BackgroundColor3 = MeetPanelParts.placeColour(myPlace)
		place.TextColor3 = MeetPanelParts.placeInk(myPlace)
		place.Text = if myPlace then MeetPanelParts.ordinal(myPlace) elseif mine and mine.status == "Bombed" then "OUT" else "—"

		-- What comes next, in a few words.
		local yellow = P.yellow:ToHex()
		local line: string
		if standings == nil or #field <= 1 then
			line = state.meetTitle or "YOUR MEET"
		elseif mine and mine.status == "Bombed" then
			line = "NO TOTAL TODAY"
		elseif standings.final then
			line = "FINAL STANDINGS"
		elseif mine == nil or myPlace == nil then
			line = "MAKE A LIFT TO GET A PLACE"
		elseif myPlace == 1 then
			local behind = field[(index :: number) + 1]
			line = if behind and behind.points and mine.points
				then string.format('<font color="#%s">+%.2f</font> AHEAD OF %s', yellow, mine.points - behind.points,
					MeetPanelParts.shortName(behind.name))
				else "YOU'RE IN THE LEAD"
		else
			local above = field[(index :: number) - 1]
			local kg = if above then MeetChoiceMath.toPass(mine, above, byKg) else nil
			line = if above and kg then string.format('<font color="#%s">+%s KG</font> TO PASS %s', yellow, MeetPanelParts.kg(kg),
					MeetPanelParts.shortName(above.name))
				else "YOU'RE IN " .. MeetPanelParts.ordinal(myPlace)
		end
		nextLine.Text = line

		-- The table: the top of the field; with more lifters than rows, the player's own row takes the last one.
		local count = if #field > 1 then math.min(#field, ROWS) else 0
		heads.Visible = count > 0
		-- (the last head: nobody is left to pass once it is over)
		passHead.Visible = not (standings ~= nil and standings.final)
		for at, ui in ipairs(rows) do
			local from = if at == count and index and index > count then index else at
			local data = if at <= count then field[from] else nil
			ui.holder.Visible = data ~= nil
			if data == nil then
				continue
			end
			local own = data.userId == me.UserId
			local words = if own then P.ink else P.white
			ui.back.BackgroundColor3 = if own then P.yellow else P.row
			ui.tag.BackgroundColor3 = MeetPanelParts.placeColour(data.place)
			ui.place.Text = if data.place then MeetPanelParts.ordinal(data.place) else "—"
			ui.place.TextColor3 = MeetPanelParts.placeInk(data.place)
			ui.head.set(data.name)
			ui.name.Text = if own then "YOU" else (string.gsub(data.name, "%s*%(CPU%)$", ""))
			ui.total.Text = MeetPanelParts.kg(data.subtotalKg)
			ui.points.Text = if data.points then string.format("%.2f", data.points) else "—"
			ui.name.TextColor3, ui.total.TextColor3, ui.points.TextColor3 = words, words, words
			ui.pass.TextColor3 = words
			if data.status == "Bombed" then
				ui.pass.Text, ui.pass.TextColor3 = "OUT", if own then P.ink else P.red
			elseif data.status == "Withdrawn" then
				ui.pass.Text, ui.pass.TextColor3 = "LEFT", P.muted
			elseif own or mine == nil or standings == nil or standings.final then
				ui.pass.Text = ""
			else
				local kg = MeetChoiceMath.toPass(mine, data, byKg)
				if kg then
					ui.pass.Text = "+" .. MeetPanelParts.kg(kg) .. " KG"
				elseif data.points or mine.points then
					ui.pass.Text, ui.pass.TextColor3 = "PASSED", P.green
				else
					ui.pass.Text = "—"
				end
			end
		end
		local top = if count > 0 then HEAD_H + count * ROW_STEP + 8 else 4
		grid.Position = UDim2.fromOffset(ROW_X, top)
		-- (on a phone only the lifts already begun; all of them once the meet is over)
		local shownLines = 0
		for _, lift in ipairs(MeetConfig.LiftOrder) do
			local begun = not TOUCH or state.phase == "Done" or state.lift == lift or #(state.attempts[lift] or {}) > 0
			lines[lift].Visible = begun
			if begun then
				lines[lift].Position = UDim2.fromOffset(0, shownLines * GRID_STEP)
				shownLines += 1
			end
		end
		tableHeight = top + shownLines * GRID_STEP + (if TOUCH then 10 else 14)
		if open then
			fit()
		end
	end

	fit()

	local function setAway(wanted: boolean)
		away = wanted
		local info = TweenInfo.new(SLIDE_SECONDS, Enum.EasingStyle.Quad, if wanted then Enum.EasingDirection.In
			else Enum.EasingDirection.Out)
		TweenService:Create(inside, info, { Position = UDim2.fromOffset(if wanted then OUT else 0, 0) }):Play()
		TweenService:Create(coinTag, info, { Position = coinsAt() }):Play()
	end
	-- (the holder itself never moves, so it always tells where the strip belongs)
	local function inTheWay(): boolean
		local from, to = coachBubble()
		if from == nil or to == nil then
			return false
		end
		local gui = holder:FindFirstAncestorOfClass("ScreenGui")
		local left = holder.AbsolutePosition + (if gui and gui.IgnoreGuiInset then Vector2.zero else GuiService:GetGuiInset())
		local scale = holder.AbsoluteSize.X / W
		local right = left + Vector2.new((W + (if coinTag.Visible then 344 else 0)) * scale, CLOSED_H * scale)
		return from.X - BUBBLE_ROOM < right.X and to.X + BUBBLE_ROOM > left.X
			and from.Y - BUBBLE_ROOM < right.Y and to.Y + BUBBLE_ROOM > left.Y
	end
	task.spawn(function()
		local lastInTheWay = 0
		while holder.Parent do
			task.wait(LOOK_SECONDS)
			local gui = holder:FindFirstAncestorOfClass("ScreenGui")
			if gui == nil or not gui.Enabled or not holder.Visible then
				continue
			end
			-- (opened by the player: they are reading it, it stays)
			local wanted = not open and inTheWay()
			if wanted then
				lastInTheWay = os.clock()
				if not away then
					setAway(true)
				end
			elseif away and os.clock() - lastInTheWay >= CLEAR_SECONDS then
				setAway(false)
			end
		end
	end)
	return strip
end

return MeetStrip
