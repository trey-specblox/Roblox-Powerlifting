--!strict
--[[
	CentreStyle
	Server / World

	The Community Center's OWN look for its screens, plaques and floating name (user 2026-12-03: "this little sign thing
	that you keep reusing, Switch it up, give it its own personality"; GAME_DESIGN 44.6 "warm civic"): an exception to
	the game's one UI style (StyledScreen's navy boards and slanted black tags), used only by CommunityCentre.luau.

	  - cream panels (a soft vertical shade), a dark-brown inner edge with round corners, a terracotta header pill with
	    cream lettering, a teal diamond divider (the UI kit's Decor.divider idea), dark-brown lines with teal diamond
	    bullets, a small CENTRAL mark
	  - engraved name plaques (dark-brown writing straight on the brass piece)
	  - portrait panels: a warm dark frame-fill with a cream oval and a silhouette until there is a champion's picture
	  - the floating name: big cream letters outlined in dark brown (no box behind them), a terracotta ribbon under them
	    with teal diamonds at its ends, and the building's parts under it separated by teal diamonds.
	Palette from the UI kit's warm "Dusty Trail" set (cream F3DFB9, terracotta B5451B, dark brown 4A2A12) with the
	building's own teal (008A8C). Montserrat, upright (no italics, no slant). Handles match StyledScreen's (setTag,
	setLines), so CommunityCentre swaps one for the other.
]]

local CentreStyle = {}

CentreStyle.Colours = {
	cream = Color3.fromRGB(243, 223, 185),
	creamLight = Color3.fromRGB(250, 238, 214),
	creamDeep = Color3.fromRGB(230, 205, 160),
	terracotta = Color3.fromRGB(181, 69, 27),
	terracottaDeep = Color3.fromRGB(150, 54, 20),
	teal = Color3.fromRGB(0, 138, 140),
	brown = Color3.fromRGB(74, 42, 18),
	portrait = Color3.fromRGB(44, 32, 26),
	silhouette = Color3.fromRGB(110, 82, 58),
}
local C = CentreStyle.Colours
local FAMILY = "rbxasset://fonts/families/Montserrat.json"

export type Handle = {
	gui: SurfaceGui,
	setTag: (text: string) -> (),
	setLines: (lines: { string }) -> (),
}

local function frame(parent: Instance, name: string, position: UDim2, size: UDim2, colour: Color3, rotation: number?): Frame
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

local function corner(parent: Instance, scale: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
end

local function stroke(parent: Instance, colour: Color3, thickness: number, transparency: number?)
	local s = Instance.new("UIStroke")
	s.Color = colour
	s.Thickness = thickness
	s.Transparency = transparency or 0
	s.Parent = parent
	return s
end

local function label(parent: Instance, name: string, position: UDim2, size: UDim2, colour: Color3,
	weight: Enum.FontWeight, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = name
	l.BackgroundTransparency = 1
	l.Position = position
	l.Size = size
	l.TextColor3 = colour
	l.TextScaled = true
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.FontFace = Font.new(FAMILY, weight)
	l.Parent = parent
	return l
end

-- A small diamond (a square turned 45 degrees), its middle at `position`, `size` tall (a share of the parent's height).
local function diamond(parent: Instance, name: string, position: UDim2, size: number, colour: Color3): Frame
	local d = frame(parent, name, position, UDim2.fromScale(size, size), colour, 45)
	d.AnchorPoint = Vector2.new(0.5, 0.5)
	d.SizeConstraint = Enum.SizeConstraint.RelativeYY
	return d
end

local function surface(part: BasePart, face: Enum.NormalId, pixelsPerStud: number, name: string): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = pixelsPerStud
	gui.LightInfluence = 0
	gui.Brightness = 1.15
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = part
	return gui
end

--[[
	A screen in the Community Center's style on `face` of `part`: a header (`tag`) and lines. Returns a handle to change
	them (the screens take turns between pages).
]]
function CentreStyle.screen(part: BasePart, face: Enum.NormalId, tag: string, lines: { string },
	pixelsPerStud: number?): Handle
	local gui = surface(part, face, pixelsPerStud or 40, "CentreWriting")
	local back = frame(gui, "Back", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.cream)
	back.ClipsDescendants = true
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(C.creamLight, C.creamDeep)
	shade.Parent = back
	local edge = frame(back, "Edge", UDim2.new(0, 10, 0, 10), UDim2.new(1, -20, 1, -20), C.cream)
	edge.BackgroundTransparency = 1
	corner(edge, 0.05)
	stroke(edge, C.brown, 5)

	-- The header pill, a little teal diamond at each end of it.
	local pill = frame(back, "Header", UDim2.fromScale(0.5, 0.07), UDim2.fromScale(0.78, 0.2), C.terracotta)
	pill.AnchorPoint = Vector2.new(0.5, 0)
	corner(pill, 0.5)
	stroke(pill, C.terracottaDeep, 3)
	local tagText = label(pill, "Text", UDim2.fromScale(0.1, 0.14), UDim2.fromScale(0.8, 0.72), C.creamLight,
		Enum.FontWeight.ExtraBold)
	tagText.Text = tag
	-- (not on a tall, narrow screen: there they overlapped the pill, the map totem, Studio 2026-12-03)
	local axis = Vector3.FromNormalId(face)
	local s = part.Size
	local width = if math.abs(axis.X) > 0.5 then s.Z else s.X
	local height = if math.abs(axis.Y) > 0.5 then s.Z else s.Y
	if width >= height then
		diamond(back, "HeaderDiamondL", UDim2.fromScale(0.07, 0.17), 0.05, C.teal)
		diamond(back, "HeaderDiamondR", UDim2.fromScale(0.93, 0.17), 0.05, C.teal)
	end
	-- The divider under it: a fading teal line with a diamond in its middle.
	local line = frame(back, "Divider", UDim2.fromScale(0.2, 0.315), UDim2.new(0.6, 0, 0, 4), C.teal)
	local fade = Instance.new("UIGradient")
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0), NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = line
	diamond(back, "DividerDiamond", UDim2.fromScale(0.5, 0.315), 0.04, C.teal)

	local linesHolder = Instance.new("Frame")
	linesHolder.Name = "Lines"
	linesHolder.BackgroundTransparency = 1
	linesHolder.Position = UDim2.fromScale(0, 0.37)
	linesHolder.Size = UDim2.fromScale(1, 0.52)
	linesHolder.Parent = back

	local mark = label(back, "Central", UDim2.fromScale(0.94, 0.95), UDim2.fromScale(0.2, 0.07), C.terracotta,
		Enum.FontWeight.ExtraBold, Enum.TextXAlignment.Right)
	mark.AnchorPoint = Vector2.new(1, 1)
	mark.Text = "CENTRAL"

	local handle = {} :: Handle
	handle.gui = gui
	handle.setTag = function(newTag: string)
		tagText.Text = newTag
	end
	handle.setLines = function(newLines: { string })
		linesHolder:ClearAllChildren()
		local share = 1 / math.max(2, #newLines)
		for index, text in ipairs(newLines) do
			local y = (index - 1) * share
			diamond(linesHolder, "Bullet_" .. index, UDim2.fromScale(0.1, y + share * 0.5), share * 0.32, C.teal)
			local l = label(linesHolder, "Line_" .. index, UDim2.fromScale(0.14, y + share * 0.14),
				UDim2.fromScale(0.78, share * 0.72), C.brown, Enum.FontWeight.SemiBold, Enum.TextXAlignment.Left)
			l.Text = text
		end
	end
	handle.setLines(lines)
	return handle
end

-- Engraved writing on a brass plaque (`face` of the plaque piece): a name and a smaller line under it.
function CentreStyle.plaque(part: BasePart, face: Enum.NormalId, title: string, subtitle: string, pixelsPerStud: number?)
	local gui = surface(part, face, pixelsPerStud or 80, "CentrePlaque")
	gui.Brightness = 1
	local t = label(gui, "Title", UDim2.fromScale(0.06, 0.08), UDim2.fromScale(0.88, 0.5), C.brown, Enum.FontWeight.ExtraBold)
	t.Text = title
	local s = label(gui, "Subtitle", UDim2.fromScale(0.1, 0.6), UDim2.fromScale(0.8, 0.3), C.brown, Enum.FontWeight.SemiBold)
	s.Text = subtitle
end

-- A portrait panel until there is a champion's picture: a warm dark fill, a cream oval, a silhouette, a caption.
function CentreStyle.portrait(part: BasePart, face: Enum.NormalId, caption: string, pixelsPerStud: number?)
	local gui = surface(part, face, pixelsPerStud or 60, "CentrePortrait")
	local back = frame(gui, "Back", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), C.portrait)
	local oval = frame(back, "Oval", UDim2.fromScale(0.5, 0.44), UDim2.fromScale(0.62, 0.74), C.cream)
	oval.AnchorPoint = Vector2.new(0.5, 0.5)
	oval.ClipsDescendants = true
	corner(oval, 0.5)
	stroke(oval, C.terracotta, 4)
	local head = frame(oval, "Head", UDim2.fromScale(0.5, 0.36), UDim2.fromScale(0.34, 0.34), C.silhouette)
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.SizeConstraint = Enum.SizeConstraint.RelativeXX
	corner(head, 0.5)
	local shoulders = frame(oval, "Shoulders", UDim2.fromScale(0.5, 0.92), UDim2.fromScale(0.86, 0.5), C.silhouette)
	shoulders.AnchorPoint = Vector2.new(0.5, 0.5)
	corner(shoulders, 0.45)
	local c = label(back, "Caption", UDim2.fromScale(0.08, 0.84), UDim2.fromScale(0.84, 0.12), C.cream, Enum.FontWeight.Bold)
	c.Text = caption
end

--[[
	The building's floating name ON TOP of it (building names are floating text, never boards): `name` in big cream
	letters outlined dark brown, a terracotta ribbon under it, and `parts` (the building's areas) in a row under that,
	teal diamonds between them. Its bottom sits `gap` studs above `roofY`, over `front` (only X and Z are used); sized
	`widthStuds` x `heightStuds`, seen from up to `maxDistance` studs. The invisible anchor goes in `parent`.
]]
function CentreStyle.floatAbove(parent: Instance, front: Vector3, roofY: number, name: string, parts: { string },
	widthStuds: number, heightStuds: number, gap: number, maxDistance: number): BillboardGui
	local anchor = Instance.new("Part")
	anchor.Name = "FloatingSignAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	anchor.Position = Vector3.new(front.X, roofY + gap + heightStuds / 2, front.Z)
	anchor.Parent = parent

	local gui = Instance.new("BillboardGui")
	gui.Name = "CentreFloatingName"
	gui.Size = UDim2.fromScale(widthStuds, heightStuds)
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui.MaxDistance = maxDistance
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = anchor

	local title = label(gui, "Name", UDim2.fromScale(0.02, 0.02), UDim2.fromScale(0.96, 0.52), C.creamLight,
		Enum.FontWeight.Heavy)
	title.Text = name
	stroke(title, C.brown, 5)
	local warm = Instance.new("UIGradient")
	warm.Rotation = 90
	warm.Color = ColorSequence.new(C.creamLight, C.cream)
	warm.Parent = title

	local ribbon = frame(gui, "Ribbon", UDim2.fromScale(0.5, 0.58), UDim2.fromScale(0.66, 0.09), C.terracotta)
	ribbon.AnchorPoint = Vector2.new(0.5, 0.5)
	corner(ribbon, 0.5)
	stroke(ribbon, C.brown, 3)
	diamond(gui, "RibbonDiamondL", UDim2.fromScale(0.13, 0.58), 0.12, C.teal)
	diamond(gui, "RibbonDiamondR", UDim2.fromScale(0.87, 0.58), 0.12, C.teal)

	-- Each word's room in the row by its length (so "HALL OF FAME" stays on one line, Studio 2026-12-03), one line each.
	local count = #parts
	local total = 0
	for _, text in ipairs(parts) do
		total += #text + 3
	end
	local x = 0.06
	for index, text in ipairs(parts) do
		local slot = 0.88 * (#text + 3) / math.max(1, total)
		local l = label(gui, "Part_" .. index, UDim2.fromScale(x + slot * 0.1, 0.7), UDim2.fromScale(slot * 0.8, 0.22),
			C.creamLight, Enum.FontWeight.ExtraBold)
		l.TextWrapped = false
		l.Text = text
		stroke(l, C.brown, 3.5)
		x += slot
		if index < count then
			diamond(gui, "PartDiamond_" .. index, UDim2.fromScale(x, 0.81), 0.08, C.teal)
		end
	end
	return gui
end

return CentreStyle
