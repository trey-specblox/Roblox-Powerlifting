--!strict
--[[
	LeaderboardScreen
	Server / World

	A leaderboard drawn on a standing board in the game's ONE UI style (StyledScreen: navy fading darker, a faint grid,
	a white frame, a slanted black tag with a white edge, yellow accents, heavy italic Montserrat, a small CENTRAL mark).

	User 2026-12-07 on the Hercules Hold board (then a cream Community Centre sign with one plain line of text): "its too
	bland ... my reference leaderboard has, placement, photo of user, username, then number i want it like that, also
	styleize the leaderboard in a way that our game is styled. Make sure its standing tho." So every row is its own
	glossy bar: the placement in a chip (gold, silver and bronze for the top three), the lifter's round headshot, the
	username, and the number in yellow on the right. Only the reference's LAYOUT is copied, never its look.

	The rows are made once and only their text and pictures change afterwards, so a refresh never flashes. Spots nobody
	holds yet stay on the board, dimmed, so it reads as a top list from the first entry on.

	EVERY LEADERBOARD (user 2026-12-07, on the finished Hercules Hold board: "Yes, looks good, Do the same thing for
	every Leaderboard"): the Hercules Hold, the Champions Walk's class boards and MOST ROBUX SPENT board, and the
	treadmill rhythm game's two wall screens all draw with this module. The heading is laid out in pixels from the
	screen's real size, so the slanted tag clears the white frame on a tall board and on a wide one alike.

	THE HEADING IS A BARBELL (user 2026-12-07, with a reference and close-ups of the slanted title boxes: "i dont like
	how some of these boxes just have dead space, lets replace the box with with like a barbell, and "59kg" in the
	middle. something like my reference"): competition plates (red, blue, yellow) and a collar at each end, the bar
	running in to the title, and the title in the bar's middle, as wide as its words and no wider. The line under it is
	centred between two short yellow rules, and each number sits in a dark pill, as on the reference. The slanted black
	tag stays the game's heading everywhere else.

	Looks only: the server that owns the numbers calls setRows with what it already has.

	FROM FAR AWAY (measured 2026-12-28): one board is about 75 draw calls, and the walk's nine, far too small to read from
	the gym's front door, were half of everything drawn there. So a board made with `build` has two pictures on it: the
	full one, shown up to DETAIL_STUDS from the camera, and a plain one behind it (the same colours, heading and bars
	with no outlines, corners, faces or small words: a few draw calls) that is all there is past that.
]]

local StyledScreen = require(script.Parent:WaitForChild("StyledScreen"))

local LeaderboardScreen = {}

local S = StyledScreen.Colours
local FAMILY = "rbxasset://fonts/families/Montserrat.json"

local BAR_TOP = Color3.fromRGB(38, 54, 116)
local BAR_BOTTOM = Color3.fromRGB(17, 26, 64)
local STEEL = Color3.fromRGB(200, 206, 220)
local PLATE_BLUE = Color3.fromRGB(58, 122, 232)
local MEDALS = { Color3.fromRGB(250, 206, 36), Color3.fromRGB(204, 210, 224), Color3.fromRGB(216, 142, 86) }

export type Row = { userId: number, name: string, value: string }

export type Options = {
	title: string,
	subtitle: string?,
	footer: string?,
	rows: number, -- how many places the board shows
	mark: string?, -- (no longer drawn: the heading is a barbell since 2026-12-07; kept so callers need no change)
	pixelsPerStud: number?, -- 60 by default
}

export type Handle = {
	gui: SurfaceGui,
	setRows: (rows: { Row }) -> (),
	setSubtitle: (text: string) -> (),
	-- `warn` draws the line in red (Studio's "TEST BOARD" note).
	setFooter: (text: string, warn: boolean?) -> (),
}

type RowParts = {
	bar: Frame,
	edge: UIStroke,
	chip: Frame,
	rank: TextLabel,
	face: Frame,
	photo: ImageLabel,
	initial: TextLabel,
	name: TextLabel,
	value: TextLabel,
	pill: Frame?, -- the dark pill behind the number (not on the short, stacked bars)
}

local function box(parent: Instance, name: string, position: UDim2, size: UDim2, colour: Color3, rotation: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BorderSizePixel = 0
	f.BackgroundColor3 = colour
	f.Position = position
	f.Size = size
	f.Rotation = rotation or 0
	f.Parent = parent
	return f
end

local function text(parent: Instance, name: string, position: UDim2, size: UDim2, colour: Color3, heavy: boolean,
	align: Enum.TextXAlignment?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.TextColor3 = colour
	label.TextScaled = true
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.FontFace = if heavy
		then Font.new(FAMILY, Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
		else Font.new(FAMILY, Enum.FontWeight.Bold)
	label.Parent = parent
	return label
end

local function round(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
end

local function stroke(parent: Instance, colour: Color3, thickness: number, transparency: number?): UIStroke
	local s = Instance.new("UIStroke")
	s.Color = colour
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- One row's bar and everything on it, in pixels: its left, top, width and height on the screen.
local function buildRow(parent: Instance, place: number, x: number, y: number, width: number, height: number): RowParts
	local bar = box(parent, "Row_" .. place, UDim2.fromOffset(x, y), UDim2.fromOffset(width, height), Color3.new(1, 1, 1))
	round(bar, 0.28)
	local gloss = Instance.new("UIGradient")
	gloss.Rotation = 90
	gloss.Color = ColorSequence.new(BAR_TOP, BAR_BOTTOM)
	gloss.Parent = bar
	local edge = stroke(bar, S.grid, 2, 0.25)

	-- (laid out from the bar's own size, so nothing overlaps on a narrow bar: chip, photo, name, number)
	-- (a SHORT bar, the wide wall screens' two columns: the name goes over the number, or ten letters had 10 pixels)
	local stacked = width < height * 6.5
	local pad = math.max(3, math.floor(height * 0.13))
	local chipW = math.floor(height * (if stacked then 0.8 else 1.05))
	local chip = box(bar, "Place", UDim2.fromOffset(pad, pad), UDim2.fromOffset(chipW, height - 2 * pad), S.ink)
	round(chip, 0.3)
	stroke(chip, S.white, 1.5, 0.35)
	local rank = text(chip, "Number", UDim2.fromScale(0.08, 0.1), UDim2.fromScale(0.84, 0.8), S.white, true,
		Enum.TextXAlignment.Center)
	rank.Text = tostring(place)

	-- the lifter's round headshot (a letter on a dark disc until, or when, there is no picture)
	local photoSize = height - 2 * math.max(2, math.floor(height * 0.08))
	local photoX = pad + chipW + pad
	local face = box(bar, "Photo", UDim2.fromOffset(photoX, (height - photoSize) // 2), UDim2.fromOffset(photoSize, photoSize),
		S.ink)
	round(face, 0.5)
	stroke(face, S.white, 2)
	local initial = text(face, "Initial", UDim2.fromScale(0.2, 0.16), UDim2.fromScale(0.6, 0.68), S.yellow, true,
		Enum.TextXAlignment.Center)
	local photo = Instance.new("ImageLabel")
	photo.Name = "Headshot"
	photo.BackgroundTransparency = 1
	photo.Size = UDim2.fromScale(1, 1)
	photo.ScaleType = Enum.ScaleType.Crop
	photo.Parent = face
	round(photo, 0.5)

	local nameX = photoX + photoSize + pad + 3
	local name: TextLabel, value: TextLabel
	local pill: Frame? = nil
	if stacked then
		local room = math.max(10, width - nameX - pad - 2)
		name = text(bar, "Username", UDim2.fromOffset(nameX, math.floor(height * 0.1)),
			UDim2.fromOffset(room, math.floor(height * 0.36)), S.white, false)
		value = text(bar, "Value", UDim2.fromOffset(nameX, math.floor(height * 0.47)),
			UDim2.fromOffset(room, math.floor(height * 0.45)), S.yellow, true)
	else
		local valueW = math.max(math.floor(width * 0.26), math.floor(height * 2.2))
		local textH = math.floor(height * 0.6)
		name = text(bar, "Username", UDim2.fromOffset(nameX, (height - textH) // 2),
			UDim2.fromOffset(math.max(10, width - nameX - valueW - 2 * pad), textH), S.white, false)
		local valueH = math.floor(height * 0.72)
		local made = box(bar, "ValuePill", UDim2.fromOffset(width - valueW - pad, (height - valueH) // 2),
			UDim2.fromOffset(valueW, valueH), S.ink)
		round(made, 0.5)
		pill = made
		value = text(made, "Value", UDim2.fromScale(0.08, 0.1), UDim2.fromScale(0.84, 0.8), S.yellow, true,
			Enum.TextXAlignment.Center)
	end
	name.TextTruncate = Enum.TextTruncate.AtEnd
	return { bar = bar, edge = edge, chip = chip, rank = rank, face = face, photo = photo, initial = initial, name = name,
		value = value, pill = pill }
end

-- The screen's size in pixels (its part's face x the pixels per stud); a guess if it cannot be worked out.
local function canvasSize(gui: SurfaceGui): Vector2
	if gui.SizingMode == Enum.SurfaceGuiSizingMode.FixedSize then
		return gui.CanvasSize
	end
	local part = gui.Adornee or gui.Parent
	if part and part:IsA("BasePart") then
		local axis = Vector3.FromNormalId(gui.Face)
		local size = part.Size
		local width = if math.abs(axis.X) > 0.5 then size.Z else size.X
		local height = if math.abs(axis.Y) > 0.5 then size.Z else size.Y
		return Vector2.new(width, height) * gui.PixelsPerStud
	end
	return Vector2.new(450, 588)
end

local DETAIL_STUDS = 60 -- the full board is drawn up to here (a name is under 2 points high on a phone past it)
local FRAME = 12 -- the white frame's inner edge from the screen's edge, pixels

--[[
	Draws the leaderboard into `gui` (a SurfaceGui already on its part) and returns a handle: setRows fills the places
	from the top (rows past `options.rows` are ignored; places with no row are shown as open spots).
]]
function LeaderboardScreen.fill(gui: SurfaceGui, options: Options, plain: SurfaceGui?): Handle
	gui.LightInfluence = 0
	gui.Brightness = 1.3
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	local canvas = canvasSize(gui)
	local W, H = canvas.X, canvas.Y

	local back = box(gui, "Back", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), S.navy)
	back.ClipsDescendants = true
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(S.navy, S.navyDeep)
	shade.Parent = back
	local cell = math.max(24, math.floor(math.min(W, H) / 12))
	for x = cell, W - 2, cell do
		box(back, "GridV", UDim2.fromOffset(x, 0), UDim2.new(0, 2, 1, 0), S.grid).BackgroundTransparency = 0.86
	end
	for y = cell, H - 2, cell do
		box(back, "GridH", UDim2.fromOffset(0, y), UDim2.new(1, 0, 0, 2), S.grid).BackgroundTransparency = 0.86
	end
	local frame = box(back, "Frame", UDim2.fromOffset(8, 8), UDim2.new(1, -16, 1, -16), S.navy)
	frame.BackgroundTransparency = 1
	stroke(frame, S.white, 4)

	-- THE HEADING: A BARBELL WITH THE TITLE IN ITS MIDDLE, in pixels. From each end inwards: the sleeve's stub, a
	-- yellow, a blue and a red plate, a collar, then the bar running in to the title.
	local side = FRAME + math.floor(W * 0.035)
	local headH = math.max(34, math.floor(H * (if W > H then 0.15 else 0.105))) -- the big plate's height
	local headTop = FRAME + 8
	local midY = headTop + headH // 2
	local plateW = math.max(6, math.floor(headH * 0.2))
	local barH = math.max(4, math.floor(headH * 0.1))
	local PIECES = {
		{ name = "Sleeve", width = plateW, height = math.floor(headH * 0.2), colour = STEEL, plate = false },
		{ name = "PlateSmall", width = plateW, height = math.floor(headH * 0.56), colour = S.yellow, plate = true },
		{ name = "PlateMid", width = plateW, height = math.floor(headH * 0.8), colour = PLATE_BLUE, plate = true },
		{ name = "PlateBig", width = plateW, height = headH, colour = S.red, plate = true },
		{ name = "Collar", width = math.floor(plateW * 0.7), height = math.floor(headH * 0.3), colour = S.white, plate = false },
	}
	local endW = 0 -- one end's width
	for _, piece in ipairs(PIECES) do
		endW += piece.width + 2
	end
	for _, sideSign in ipairs({ -1, 1 }) do
		local x = if sideSign < 0 then side else W - side
		for _, piece in ipairs(PIECES) do
			local left = if sideSign < 0 then x else x - piece.width
			if plain then
				box(plain, piece.name, UDim2.fromOffset(left, midY - piece.height // 2), UDim2.fromOffset(piece.width, piece.height),
					piece.colour)
			end
			local f = box(back, piece.name .. (if sideSign < 0 then "L" else "R"), UDim2.fromOffset(left, midY - piece.height // 2),
				UDim2.fromOffset(piece.width, piece.height), piece.colour)
			round(f, if piece.plate then 0.3 else 0.2)
			if piece.plate then
				stroke(f, S.ink, 2, 0.2)
				-- (a rounded edge: lighter down its middle)
				local shine = Instance.new("UIGradient")
				shine.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.new(0.72, 0.72, 0.72)), ColorSequenceKeypoint.new(0.45, Color3.new(1, 1, 1)),
					ColorSequenceKeypoint.new(1, Color3.new(0.6, 0.6, 0.6)),
				})
				shine.Parent = f
			end
			x -= sideSign * (piece.width + 2)
		end
	end
	-- the title, as wide as its words (about 0.62 of a heavy italic letter's height each), the bar stopping short of it
	local room = W - 2 * side - 2 * endW - 16
	local titleH = math.floor(headH * 0.62)
	local wordsW = math.min(room, math.floor(#options.title * titleH * 0.62))
	local title = text(back, "Title", UDim2.fromOffset((W - room) // 2, midY - titleH // 2), UDim2.fromOffset(room, titleH),
		S.white, true, Enum.TextXAlignment.Center)
	title.Text = options.title
	if plain then
		title:Clone().Parent = plain
	end
	local outline = Instance.new("UIStroke")
	outline.Color = S.ink
	outline.Thickness = 3
	outline.Parent = title
	local barReach = math.max(0, (room - wordsW) // 2 + 8 - 10)
	for _, sideSign in ipairs({ -1, 1 }) do
		local inner = if sideSign < 0 then side + endW else W - side - endW - barReach
		if barReach > 4 then
			local piece = box(back, if sideSign < 0 then "BarL" else "BarR", UDim2.fromOffset(inner, midY - barH // 2),
				UDim2.fromOffset(barReach, barH), STEEL)
			if plain then
				piece:Clone().Parent = plain
			end
			round(piece, 0.5)
		end
	end

	-- the line under it, centred between two short yellow rules that stop short of its words
	local subH = math.max(14, math.floor(H * 0.03))
	local subTop = headTop + headH + 7
	local subW = W - 2 * side - 12
	local subtitle = text(back, "Subtitle", UDim2.fromOffset(side + 6, subTop), UDim2.fromOffset(subW, subH), S.yellow, false,
		Enum.TextXAlignment.Center)
	local ruleL = box(back, "RuleL", UDim2.fromOffset(side + 6, subTop + subH // 2 - 1), UDim2.fromOffset(10, 2), S.yellow)
	local ruleR = box(back, "RuleR", UDim2.fromOffset(side + 6, subTop + subH // 2 - 1), UDim2.fromOffset(10, 2), S.yellow)
	local function writeSubtitle(words: string)
		subtitle.Text = words
		local wide = math.min(subW, math.floor(#words * subH * 0.66))
		local rule = math.clamp((subW - wide) // 2 - 10, 0, math.floor(W * 0.12))
		ruleL.Visible = rule > 6 and #words > 0
		ruleR.Visible = ruleL.Visible
		ruleL.Size = UDim2.fromOffset(rule, 2)
		ruleR.Size = UDim2.fromOffset(rule, 2)
		ruleL.Position = UDim2.fromOffset(W // 2 - wide // 2 - 10 - rule, subTop + subH // 2 - 1)
		ruleR.Position = UDim2.fromOffset(W // 2 + wide // 2 + 10, subTop + subH // 2 - 1)
	end
	writeSubtitle(options.subtitle or "")

	local footH = math.max(14, math.floor(H * 0.03))
	local footTop = H - FRAME - 8 - footH
	local footer = text(back, "Footer", UDim2.fromOffset(side, footTop), UDim2.fromOffset(math.floor((W - 2 * side) * 0.68), footH),
		S.muted, false)
	footer.Text = options.footer or ""
	local central = text(back, "Central", UDim2.fromOffset(W - side, footTop + footH), UDim2.fromOffset(
		math.floor((W - 2 * side) * 0.28), math.floor(footH * 1.2)), S.muted, true, Enum.TextXAlignment.Right)
	central.AnchorPoint = Vector2.new(1, 1)
	central.Text = "CENTRAL"

	-- the rows, between the heading and the footer: one column on a tall board, two on a wide screen (there ten rows
	-- in one column were too thin to read a name or see a face)
	local first, last = subTop + subH + 8, footTop - 6
	local columns = if W > H * 1.1 then 2 else 1
	local perColumn = math.ceil(options.rows / columns)
	local step = (last - first) / perColumn
	local gap = math.floor(W * 0.02)
	local barW = math.floor((W - 2 * side - (columns - 1) * gap) / columns)
	local rows: { RowParts } = {}
	local plainBars: { Frame } = {}
	for place = 1, options.rows do
		local column = (place - 1) // perColumn
		local index = (place - 1) % perColumn
		rows[place] = buildRow(back, place, side + column * (barW + gap), math.floor(first + index * step), barW,
			math.floor(step * 0.86))
		if plain then
			plainBars[place] = box(plain, "Row_" .. place, rows[place].bar.Position, rows[place].bar.Size, BAR_BOTTOM:Lerp(BAR_TOP, 0.4))
		end
	end

	local handle = {} :: Handle
	handle.gui = gui
	handle.setSubtitle = writeSubtitle
	handle.setFooter = function(newText: string, warn: boolean?)
		footer.Text = newText
		footer.TextColor3 = if warn then S.red else S.muted
	end
	handle.setRows = function(list: { Row })
		for place, parts in ipairs(rows) do
			local row = list[place]
			local medal = MEDALS[place]
			if plainBars[place] then
				plainBars[place].BackgroundTransparency = if row then 0 else 0.6
			end
			if row then
				parts.bar.BackgroundTransparency = 0
				parts.edge.Color = if place == 1 then S.yellow else S.grid
				parts.edge.Thickness = if place == 1 then 3 else 2
				parts.edge.Transparency = if place == 1 then 0 else 0.25
				parts.chip.BackgroundColor3 = medal or S.ink
				parts.chip.BackgroundTransparency = 0
				parts.rank.TextColor3 = if medal then S.ink else S.white
				parts.rank.TextTransparency = 0
				parts.face.Visible = true
				parts.initial.Text = string.upper(string.sub(row.name, 1, 1))
				-- (Studio's test players have ids below 1 and no picture: the letter stays)
				parts.photo.Image = if row.userId > 0
					then string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150", row.userId)
					else ""
				parts.name.Text = row.name
				parts.name.TextColor3 = S.white
				parts.name.TextTransparency = 0
				parts.value.Text = row.value
				if parts.pill then
					parts.pill.Visible = true
				end
			else
				parts.bar.BackgroundTransparency = 0.6
				parts.edge.Color = S.grid
				parts.edge.Thickness = 2
				parts.edge.Transparency = 0.7
				parts.chip.BackgroundColor3 = S.ink
				parts.chip.BackgroundTransparency = 0.4
				parts.rank.TextColor3 = S.muted
				parts.rank.TextTransparency = 0.2
				parts.face.Visible = false
				parts.photo.Image = ""
				parts.name.Text = "OPEN SPOT"
				parts.name.TextColor3 = S.muted
				parts.name.TextTransparency = 0.45
				parts.value.Text = ""
				if parts.pill then
					parts.pill.Visible = false
				end
			end
		end
	end
	handle.setRows({})
	return handle
end

-- A new SurfaceGui on `face` of `part` (`options.pixelsPerStud`, 60 by default) with the leaderboard drawn in it.
function LeaderboardScreen.build(part: BasePart, face: Enum.NormalId, options: Options): Handle
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Leaderboard"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = options.pixelsPerStud or 60
	gui.Parent = part
	-- (the plain picture behind it, for a camera further off: see FROM FAR AWAY at the top)
	local plain = gui:Clone()
	plain.Name = "FromFar"
	plain.LightInfluence = 0
	plain.Brightness = 1.3
	plain.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	box(plain, "Edge", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), S.navy)
	box(plain, "White", UDim2.fromOffset(4, 4), UDim2.new(1, -8, 1, -8), S.white)
	box(plain, "Back", UDim2.fromOffset(8, 8), UDim2.new(1, -16, 1, -16), S.navy:Lerp(S.navyDeep, 0.5))
	plain.Parent = part
	gui.ZOffset = 1
	gui.MaxDistance = DETAIL_STUDS
	return LeaderboardScreen.fill(gui, options, plain)
end

-- The standing board's pieces (the ClassBoard model from CampusWalk_01) in the game's colours.
local BOARD_LOOK: { [string]: { colour: Color3, material: Enum.Material } } = {
	ClassBoard_Posts = { colour = Color3.fromRGB(46, 50, 62), material = Enum.Material.Metal },
	ClassBoard_Frame = { colour = Color3.fromRGB(14, 16, 24), material = Enum.Material.Metal },
	ClassBoard_Back = { colour = Color3.fromRGB(26, 30, 44), material = Enum.Material.Metal },
	ClassBoard_Cap = { colour = Color3.fromRGB(14, 22, 54), material = Enum.Material.SmoothPlastic },
	ClassBoard_Trim = { colour = Color3.fromRGB(250, 206, 36), material = Enum.Material.Metal },
	ClassBoard_Glow = { colour = Color3.fromRGB(255, 214, 70), material = Enum.Material.Neon },
}

--[[
	Recolours one standing ClassBoard (the copy given, never the template) from the Community Centre's cream and brick
	to the game's navy, dark steel and yellow, so the frame matches the screen in it.
]]
function LeaderboardScreen.dressBoard(board: Instance)
	for pieceName, look in pairs(BOARD_LOOK) do
		local piece = board:FindFirstChild(pieceName, true)
		if piece and piece:IsA("BasePart") then
			piece.Color = look.colour
			piece.Material = look.material
		end
	end
end

return LeaderboardScreen
