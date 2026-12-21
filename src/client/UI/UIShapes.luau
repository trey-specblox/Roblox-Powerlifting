--!strict
--[[
	UIShapes
	Client / UI

	The shapes of the game's panels (user 2026-12-20, the meet's new panels: "looks good, can replace all panels that have
	this with the same style"): slanted bars and panels with two cut corners in a gold frame, after the Ken game's screens
	(References/UI Study.md, References/Meet Panels). UIStyle.panel, UIStyle.titleTag and the meet's MeetPanelParts draw
	with them.

	SLANTED SHAPES WITHOUT PICTURES. Roblox has no slanted frame, so a UIGradient hides part of a plain one: its
	transparency jumps from 1 to 0 along a tilted line. Nothing to upload, and it scales with the panel. A tilted gradient
	only reaches as far as the frame's shorter way across (measured in Studio 2026-12-20: its length is the smaller of
	w / cos and h / sin), so a long bar is a plain middle with a slanted cap at each end, and a panel is plain blocks with
	two cut corner pieces. Such a shape can't have a UIStroke (that would draw the full box): an edge is a slightly bigger
	shape behind it, and a panel's gold frame is thin bars of its own.

	Display only.
]]

local UIShapes = {}

-- How far a slanted cap reaches in under the middle, so no hairline shows between them when the panel is scaled.
local OVERLAP = 3
-- A panel's cut corners and the thickness of its gold frame, in pixels.
UIShapes.Cut = 26
UIShapes.FrameThick = 4
UIShapes.Gold = { Color3.fromRGB(255, 226, 120), Color3.fromRGB(205, 144, 20) }
UIShapes.Navy = { Color3.fromRGB(22, 30, 70), Color3.fromRGB(7, 9, 24) }

local function piece(parent: Instance, name: string, position: UDim2, size: UDim2, colour: Color3): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.Position = position
	made.Size = size
	made.BorderSizePixel = 0
	made.BackgroundColor3 = colour
	made.Parent = parent
	return made
end

-- A clear frame to group pieces in.
local function group(parent: Instance, name: string, position: UDim2, size: UDim2): Frame
	local made = piece(parent, name, position, size, Color3.new(1, 1, 1))
	made.BackgroundTransparency = 1
	return made
end

-- One hard edge across the middle of a frame, at `degrees`: hidden before it (`hideFirst`) or after it. `at` moves it off
-- the middle, as a share of the gradient's length.
local function halfHidden(target: Frame, degrees: number, hideFirst: boolean, soft: number, at: number?)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = degrees
	local middle = 0.5 + (at or 0)
	local first, second = if hideFirst then 1 else 0, if hideFirst then 0 else 1
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, first),
		NumberSequenceKeypoint.new(middle - soft, first),
		NumberSequenceKeypoint.new(middle + soft, second),
		NumberSequenceKeypoint.new(1, second),
	})
	gradient.Parent = target
end

--[[
	A slanted bar `w` x `h`, leaning `lean` pixels ("/ /"). Recolour it with BackgroundColor3; make it see-through with
	fade(). Put words in it as children: they draw over it. It may be made wider or narrower later (not taller: the lean is
	worked out for `h`).
]]
function UIShapes.slant(parent: Instance, name: string, position: UDim2, w: number, h: number, colour: Color3,
	lean: number?): Frame
	local slope = lean or 14
	local holder = group(parent, name, position, UDim2.fromOffset(w, h))
	holder.BackgroundColor3 = colour
	local angle = math.deg(math.atan(slope / h))
	piece(holder, "Middle", UDim2.fromOffset(slope, 0), UDim2.new(1, -2 * slope, 0, h), colour)
	-- (each cap: `slope` wide plus the overlap, its edge running corner to corner of the slope part)
	local capW = slope + OVERLAP
	local cos = math.cos(math.rad(angle))
	local length = math.min(capW / cos, h / math.sin(math.rad(angle)))
	local off = OVERLAP / 2 * cos / length
	local soft = math.min(0.35 / length, 0.2)
	halfHidden(piece(holder, "Left", UDim2.fromOffset(0, 0), UDim2.fromOffset(capW, h), colour), angle, true, soft, -off)
	halfHidden(piece(holder, "Right", UDim2.new(1, -capW, 0, 0), UDim2.fromOffset(capW, h), colour), angle, false, soft, off)
	holder:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
		for _, part in ipairs({ "Middle", "Left", "Right" }) do
			local found = holder:FindFirstChild(part)
			if found and found:IsA("Frame") then
				found.BackgroundColor3 = holder.BackgroundColor3
			end
		end
	end)
	return holder
end

-- Makes a slanted bar see-through (0 solid, 1 gone).
function UIShapes.fade(bar: Frame, amount: number)
	for _, name in ipairs({ "Middle", "Left", "Right" }) do
		local found = bar:FindFirstChild(name)
		if found and found:IsA("Frame") then
			found.BackgroundTransparency = amount
		end
	end
end

--[[
	The inside of a panel, filling `parent` but for `inset` pixels round it, with its top-right and bottom-left corners cut
	off at 45 degrees and coloured top to bottom. It follows its parent's size by itself.
]]
function UIShapes.cutFill(parent: Instance, inset: number, cut: number, top: Color3, bottom: Color3): Frame
	local holder = group(parent, "Fill", UDim2.fromOffset(inset, inset), UDim2.new(1, -2 * inset, 1, -2 * inset))
	-- The top without its right corner, the full-width middle, the bottom without its left corner. (Each a pixel into the
	-- next, so no hairline shows between them; UIShapes.seeThrough takes that back, or it would show as a darker line.)
	piece(holder, "BandTop", UDim2.fromOffset(0, 0), UDim2.new(1, -cut, 0, cut + 1), top)
	local middle = piece(holder, "BandMiddle", UDim2.fromOffset(0, cut), UDim2.new(1, 0, 1, -2 * cut), Color3.new(1, 1, 1))
	local shade = Instance.new("UIGradient")
	shade.Rotation = 90
	shade.Color = ColorSequence.new(top, bottom)
	shade.Parent = middle
	piece(holder, "BandBottom", UDim2.new(0, cut, 1, -cut - 1), UDim2.new(1, -cut, 0, cut + 1), bottom)
	-- (the top-right corner piece keeps its lower left half, the bottom-left one its upper right)
	local soft = 0.35 / (cut * math.sqrt(2))
	halfHidden(piece(holder, "CornerTop", UDim2.new(1, -cut - 0.5, 0, 0), UDim2.fromOffset(cut, cut), top), -45, false, soft)
	halfHidden(piece(holder, "CornerBottom", UDim2.new(0, 0.5, 1, -cut), UDim2.fromOffset(cut, cut), bottom), -45, true, soft)
	holder:SetAttribute("Cut", cut)
	return holder
end

-- Makes a cutFill see-through (0 solid, 1 clear).
function UIShapes.seeThrough(fill: Instance, amount: number)
	local cut = fill:GetAttribute("Cut")
	local lap = if amount > 0 then 0 else 1
	for _, part in ipairs(fill:GetChildren()) do
		if part:IsA("Frame") then
			part.BackgroundTransparency = amount
			if typeof(cut) == "number" then
				if part.Name == "BandTop" then
					part.Size = UDim2.new(1, -cut, 0, cut + lap)
				elseif part.Name == "BandBottom" then
					part.Position = UDim2.new(0, cut, 1, -cut - lap)
					part.Size = UDim2.new(1, -cut, 0, cut + lap)
				end
			end
		end
	end
end

-- The gold frame round a panel of that shape: thin bars, nothing behind the panel, so it stays gold when the panel is
-- see-through. It follows its parent's size by itself.
function UIShapes.goldFrame(parent: Instance, cut: number, thick: number, colours: { Color3 }?): Frame
	local gold = colours or UIShapes.Gold
	local holder = group(parent, "GoldFrame", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1))
	local function side(name: string, position: UDim2, size: UDim2)
		local bar = piece(holder, name, position, size, Color3.new(1, 1, 1))
		local shade = Instance.new("UIGradient")
		shade.Rotation = 90
		shade.Color = ColorSequence.new(gold[1], gold[2])
		shade.Parent = bar
	end
	piece(holder, "Top", UDim2.fromOffset(0, 0), UDim2.new(1, -cut, 0, thick), gold[1])
	piece(holder, "Bottom", UDim2.new(0, cut, 1, -thick), UDim2.new(1, -cut, 0, thick), gold[2])
	side("Left", UDim2.fromOffset(0, 0), UDim2.new(0, thick, 1, -cut))
	side("Right", UDim2.new(1, -thick, 0, cut), UDim2.new(0, thick, 1, -cut))
	-- The two cut corners: bars turned 45 degrees, their outer edge running corner to corner.
	local inward = thick / 2 * math.sqrt(0.5)
	for _, corner in ipairs({
		{ name = "CutTop", at = UDim2.new(1, -cut / 2 - inward, 0, cut / 2 + inward), colour = gold[1] },
		{ name = "CutBottom", at = UDim2.new(0, cut / 2 + inward, 1, -cut / 2 - inward), colour = gold[2] },
	}) do
		local bar = piece(holder, corner.name, corner.at, UDim2.fromOffset(cut * math.sqrt(2) - 1, thick), corner.colour)
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Rotation = 45
	end
	return holder
end

return UIShapes
