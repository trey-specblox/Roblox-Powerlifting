--!strict
--[[
	MeetPanelParts
	Client / Meet

	The look of the meet's own panels (user 2026-12-20, mock 2 "looks good", References/Meet Panels): the Ken game's
	Stocks / Macros screens (References/UI Study.md) in the game's own colours and typeface. A gold frame with two cut
	corners, slanted rows, the picked row yellow, a cut-out title. Used by MeetChooser, MeetStrip and MockMeetUI.

	The shapes themselves are UI/UIShapes.

	Display only.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local UIShapes = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIShapes"))
local C = UIStyle.Colours

local MeetPanelParts = {}

MeetPanelParts.Colours = {
	yellow = C.yellow,
	white = C.white,
	ink = C.ink,
	muted = Color3.fromRGB(154, 166, 204),
	red = Color3.fromRGB(255, 120, 130),
	redFill = Color3.fromRGB(226, 46, 56),
	green = Color3.fromRGB(61, 220, 132),
	purple = Color3.fromRGB(196, 140, 255),
	row = Color3.fromRGB(26, 34, 66),
	key = Color3.fromRGB(28, 39, 82),
	empty = Color3.fromRGB(40, 52, 95),
	deep = Color3.fromRGB(3, 5, 12),
	-- The places: gold, silver, bronze, and everyone else.
	places = { Color3.fromRGB(248, 200, 52), Color3.fromRGB(206, 214, 226), Color3.fromRGB(214, 146, 88) },
	noPlace = Color3.fromRGB(74, 85, 120),
	-- How hard a weight is, easiest first.
	hard = { Color3.fromRGB(61, 220, 132), Color3.fromRGB(198, 217, 58), Color3.fromRGB(250, 206, 36),
		Color3.fromRGB(255, 138, 42), Color3.fromRGB(238, 59, 72) },
}
local P = MeetPanelParts.Colours

function MeetPanelParts.frame(parent: Instance, name: string, x: number, y: number, w: number, h: number,
	colour: Color3?): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.Position = UDim2.fromOffset(x, y)
	made.Size = UDim2.fromOffset(w, h)
	made.BorderSizePixel = 0
	if colour then
		made.BackgroundColor3 = colour
	else
		made.BackgroundTransparency = 1
	end
	made.Parent = parent
	return made
end
local frame = MeetPanelParts.frame

-- One line of text at most `size` tall, shrunk only when it would not fit its box (never cut off, never wrapped).
function MeetPanelParts.text(parent: Instance, name: string, x: number, y: number, w: number, h: number, size: number,
	colour: Color3?, align: Enum.TextXAlignment?, plain: boolean?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = UDim2.fromOffset(x, y)
	label.Size = UDim2.fromOffset(w, h)
	label.Text = ""
	label.TextColor3 = colour or P.white
	label.FontFace = if plain then UIStyle.font(Enum.FontWeight.Bold) else UIStyle.heading()
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.TextScaled = true -- (this needs TextWrapped, which it switches on)
	label.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.MinTextSize = 6
	limit.Parent = label
	return label
end
local text = MeetPanelParts.text

-- A slanted bar, leaning `lean` pixels ("/ /"). Recolour it with BackgroundColor3; make it see-through with fade().
function MeetPanelParts.slant(parent: Instance, name: string, x: number, y: number, w: number, h: number, colour: Color3,
	lean: number?): Frame
	return UIShapes.slant(parent, name, UDim2.fromOffset(x, y), w, h, colour, lean)
end
local slant = MeetPanelParts.slant
MeetPanelParts.fade = UIShapes.fade

export type Panel = {
	holder: Frame,
	-- Put the content in it.
	body: Frame,
	resize: (w: number, h: number) -> (),
}

-- The panel: a gold frame with cut corners round a dark navy body. Place it by its holder.
function MeetPanelParts.panel(parent: Instance, name: string, w: number, h: number): Panel
	local holder = frame(parent, name, 0, 0, w, h)
	UIShapes.cutFill(holder, UIShapes.FrameThick - 1, UIShapes.Cut - 2, UIShapes.Navy[1], UIShapes.Navy[2])
	UIShapes.goldFrame(holder, UIShapes.Cut, UIShapes.FrameThick)
	-- (the content sits in a clear frame over them)
	local content = frame(holder, "Content", 0, 0, w, h)
	content.ZIndex = 2
	local function resize(newW: number, newH: number)
		holder.Size = UDim2.fromOffset(newW, newH)
		content.Size = holder.Size
	end
	return { holder = holder, body = content, resize = resize }
end

-- "WHAT YOU NEED //  ----------   a quiet note": a labelled area of a panel.
function MeetPanelParts.section(parent: Instance, x: number, y: number, w: number, title: string, titleW: number,
	note: string?): (TextLabel, TextLabel)
	local label = text(parent, "SectionTitle", x, y, titleW, 24, 20)
	label.Text = title
	UIStyle.slashes(parent, UDim2.fromOffset(x + titleW + 6, y + 3), 17)
	local noteLabel = text(parent, "SectionNote", x + titleW + 40, y + 2, w - titleW - 40, 20, 15, P.muted,
		Enum.TextXAlignment.Right, true)
	noteLabel.Text = note or ""
	return label, noteLabel
end

-- The cut-out title: each letter in its own tilted box, white on black and black on white in turn, `h` tall.
-- set() rebuilds it and returns how wide it came out.
export type Title = { holder: Frame, set: (word: string) -> number }
local TILTS = { -7, 3, -4, 5, -3, 4, -5, 3 }
local DROPS = { 0, 3, -2, 2, -3, 1, -2, 2 }
function MeetPanelParts.title(parent: Instance, x: number, y: number, h: number): Title
	local holder = frame(parent, "Title", x, y, 10, h)
	holder.ZIndex = 5
	local shown, width = "", 0
	return {
		holder = holder,
		set = function(word: string): number
			if word == shown then
				return width
			end
			shown = word
			holder:ClearAllChildren()
			-- A long word (DEADLIFT) in smaller letters, so the attempts still fit beside it.
			local tall = if #word > 6 then h * 0.8 else h
			local at = 0
			for index = 1, #word do
				local letter = string.sub(word, index, index)
				local light = index % 2 == 1
				local w = math.floor(tall * (if letter == "I" then 0.5 else 0.8))
				local box = frame(holder, "Letter" .. index, at + w / 2, h / 2 + DROPS[(index - 1) % #DROPS + 1], w, tall,
					if light then P.white else P.ink)
				box.AnchorPoint = Vector2.new(0.5, 0.5)
				box.Rotation = TILTS[(index - 1) % #TILTS + 1]
				box.ZIndex = 5
				UIStyle.stroke(box, if light then P.ink else P.white, 2.5)
				local label = text(box, "Text", 0, 0, w, tall, tall * 0.86, if light then P.ink else P.white,
					Enum.TextXAlignment.Center)
				label.Text = letter
				label.ZIndex = 5
				at += w - 1
			end
			width = at
			holder.Size = UDim2.fromOffset(at, h)
			return at
		end,
	}
end

-- Makes `item` answer the mouse: it grows a little under it and springs when pressed. (Not UIMotion.hover: its outline is
-- a plain box, which shows round a slanted shape. UIMotion.hoverAll leaves alone anything with its own UIScale.)
function MeetPanelParts.springy(button: GuiButton, grow: number?)
	local scale = Instance.new("UIScale")
	scale.Parent = button
	local function to(value: number, seconds: number, style: Enum.EasingStyle?)
		TweenService:Create(scale, TweenInfo.new(seconds, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = value }):Play()
	end
	local big = grow or 1.02
	button.MouseEnter:Connect(function()
		to(big, 0.1)
	end)
	button.MouseLeave:Connect(function()
		to(1, 0.12)
	end)
	button.Activated:Connect(function()
		scale.Scale = 0.95
		to(1, 0.25, Enum.EasingStyle.Back)
	end)
end

-- A clear button over a drawn shape, anchored in its middle so it grows about it.
function MeetPanelParts.button(parent: Instance, name: string, x: number, y: number, w: number, h: number,
	onClick: () -> (), grow: number?): TextButton
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundTransparency = 1
	button.Text = ""
	button.AutoButtonColor = false
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = UDim2.fromOffset(x + w / 2, y + h / 2)
	button.Size = UDim2.fromOffset(w, h)
	button.Parent = parent
	MeetPanelParts.springy(button, grow)
	button.Activated:Connect(onClick)
	return button
end

-- "1ST", "2ND", "23RD".
function MeetPanelParts.ordinal(place: number): string
	local suffix = "TH"
	if place % 100 < 11 or place % 100 > 13 then
		suffix = if place % 10 == 1 then "ST" elseif place % 10 == 2 then "ND" elseif place % 10 == 3 then "RD" else "TH"
	end
	return tostring(place) .. suffix
end

function MeetPanelParts.placeColour(place: number?): Color3
	return if place then P.places[place] or P.noPlace else P.noPlace
end

-- Dark words on gold, silver and bronze; white on the rest.
function MeetPanelParts.placeInk(place: number?): Color3
	return if place and place <= 3 then P.ink else P.white
end

function MeetPanelParts.kg(kg: number): string
	return if math.abs(kg - math.floor(kg + 0.5)) < 1e-6 then string.format("%d", math.floor(kg + 0.5))
		else string.format("%.1f", kg)
end

-- "Omar (CPU)" -> "OMAR".
function MeetPanelParts.shortName(name: string): string
	return string.upper((string.gsub(name, "%s*%(CPU%)$", "")))
end

-- Whether to show key hints: the player is on a keyboard now.
function MeetPanelParts.onKeyboard(): boolean
	return not UIStyle.isTouchOnly() and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end

------------------------------------------------------------------------------------------------------------------------
-- A lifter's head

local LIFTER_FOLDERS = { "LocalMeetComputerLifters", "FilmActors" }

-- The body of a lifter in this meet, by their name on the standings.
local function bodyOf(name: string): Model?
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Name == name or player.DisplayName == name then
			return player.Character
		end
	end
	for _, folderName in ipairs(LIFTER_FOLDERS) do
		local folder = Workspace:FindFirstChild(folderName)
		local body = folder and folder:FindFirstChild(name)
		if body and body:IsA("Model") then
			return body
		end
	end
	return nil
end

export type Head = { holder: Frame, set: (name: string?) -> () }

-- What is on a lifter's head: each accessory (hair, hats, glasses) fastened to one of the head's own attachments.
local function headWear(body: Model, head: BasePart): { BasePart }
	local list: { BasePart } = {}
	for _, item in ipairs(body:GetChildren()) do
		local handle = item:IsA("Accessory") and item:FindFirstChild("Handle")
		if handle and handle:IsA("BasePart") then
			for _, point in ipairs(handle:GetChildren()) do
				if point:IsA("Attachment") and head:FindFirstChild(point.Name) then
					table.insert(list, handle)
					break
				end
			end
		end
	end
	return list
end

--[[
	A small picture of a lifter's OWN head (user 2026-12-21: "make sure its the head of the users character"): a copy of the
	head they have in the hall, in its skin colour, with their hair, hat and glasses, seen from the front. Copied again only
	when something on it changed, so it costs nothing while it stands there.
]]
function MeetPanelParts.head(parent: Instance, x: number, y: number, size: number): Head
	local holder = frame(parent, "Head", x, y, size, size, Color3.fromRGB(72, 92, 158))
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, math.floor(size * 0.24))
	round.Parent = holder
	UIStyle.stroke(holder, P.ink, 2)
	local view = Instance.new("ViewportFrame")
	view.Name = "View"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(200, 200, 204)
	view.LightColor = Color3.fromRGB(130, 130, 128)
	view.LightDirection = Vector3.new(0.35, -0.6, 1)
	view.Parent = holder
	local corner = round:Clone()
	corner.Parent = view
	local camera = Instance.new("Camera")
	camera.FieldOfView = 20
	camera.Parent = view
	view.CurrentCamera = camera
	-- What is copied now: the head itself, its colour, and what is on it.
	local shown = ""
	local function copyOf(source: BasePart, at: CFrame)
		local copy = source:Clone()
		for _, inside in ipairs(copy:GetDescendants()) do
			if not (inside:IsA("SpecialMesh") or inside:IsA("Decal") or inside:IsA("SurfaceAppearance")
				or inside:IsA("FaceControls")) then
				inside:Destroy()
			end
		end
		copy.Anchored = true
		copy.Transparency = source.Transparency
		copy.LocalTransparencyModifier = 0
		copy.CFrame = at
		copy.Parent = view
	end
	-- The head: its face picture is drawn on white, and in the hall Roblox tints it with the skin colour. These small views
	-- don't (every head came out white, Studio 2026-12-21), so the same mesh is drawn as a SpecialMesh, whose VertexColor does.
	local function copyHead(head: BasePart)
		if not (head:IsA("MeshPart") and head.TextureID ~= "" and head:FindFirstChildOfClass("SurfaceAppearance") == nil) then
			copyOf(head, CFrame.identity)
			return
		end
		local copy = Instance.new("Part")
		copy.Name = "Head"
		copy.Anchored = true
		copy.Size = head.Size
		copy.Color = head.Color
		copy.CFrame = CFrame.identity
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = head.MeshId
		mesh.TextureId = head.TextureID
		mesh.Scale = head.Size / head.MeshSize
		mesh.VertexColor = Vector3.new(head.Color.R, head.Color.G, head.Color.B)
		mesh.Parent = copy
		copy.Parent = view
	end
	return {
		holder = holder,
		set = function(name: string?)
			holder.Visible = name ~= nil
			if name == nil then
				return
			end
			local body = bodyOf(name)
			local head = body and body:FindFirstChild("Head")
			local wear = if body and head and head:IsA("BasePart") then headWear(body, head) else {}
			-- (nothing yet, e.g. a body still on its way: tried again at the next redraw)
			local key = if head and head:IsA("BasePart")
				then string.format("%s %s %s %d", name, head.Color:ToHex(), if head:IsA("MeshPart") then head.TextureID else "", #wear)
				else ""
			if key == shown then
				return
			end
			shown = key
			for _, child in ipairs(view:GetChildren()) do
				if child:IsA("BasePart") then
					child:Destroy()
				end
			end
			if not (head and head:IsA("BasePart")) then
				return
			end
			copyHead(head)
			for _, handle in ipairs(wear) do
				copyOf(handle, head.CFrame:ToObjectSpace(handle.CFrame))
			end
			-- (the face looks along -Z; with hair the picture stands back a little, so it isn't cut at the brow)
			local room = if #wear > 0 then 0.62 else 0.52
			local reach = math.max(head.Size.X, head.Size.Y) * room / math.tan(math.rad(camera.FieldOfView / 2))
			camera.CFrame = CFrame.lookAt(Vector3.new(0, 0.04, -reach - head.Size.Z / 2), Vector3.new(0, 0.04, 0))
		end,
	}
end

-- Five small slanted bars and a word: how hard a weight is.
export type Meter = { set: (level: number, word: string, dark: boolean) -> () }
function MeetPanelParts.meter(parent: Instance, x: number, y: number, w: number, wordSize: number?): Meter
	local bars: { Frame } = {}
	for index = 1, 5 do
		bars[index] = slant(parent, "Bar_" .. index, x + (index - 1) * 18, y, 19, 13, P.empty, 4)
	end
	local label = text(parent, "Word", x + 1, y + (if wordSize then 15 else 17), w, if wordSize then wordSize + 4 else 18, wordSize or 15)
	return {
		set = function(level: number, word: string, dark: boolean)
			for index, bar in ipairs(bars) do
				bar.Visible = level > 0
				bar.BackgroundColor3 = if index <= level then (if dark then P.ink else P.hard[level])
					elseif dark then Color3.fromRGB(205, 166, 24) else P.empty
			end
			label.Text = word
			label.TextColor3 = if dark then P.ink elseif level > 0 then P.hard[level] else P.muted
		end,
	}
end

return MeetPanelParts
