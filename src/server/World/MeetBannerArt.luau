--!strict
--[[
	MeetBannerArt
	Server / World

	Shows a meet's approved banner picture on a banner's cloth (user 2026-12-09, round 6 "Looks right", then
	"Yes, upload them", "Yes, put them up"; GAME_DESIGN §44.9). Every meet is in ROVILLE; each has its own badge
	(a blocky lifter in a singlet doing that meet's lift) on the meet's colour, with a faint row of real plates.

	Two pictures per meet (group images, ids also in art/materials/materials.json):
	- the WIDE banner (3 : 1) for long cloths; on a cloth wider than 3 : 1 it is centred and the rest of the cloth is
	  the banner's own background colour (never stretched);
	- the BADGE alone (transparent) for tall cloths (narrower than 2.2 : 1), centred on the meet's colour.
	It is a SurfaceGui lit like printed cloth (LightInfluence 1). Calling again on the same face replaces it, so a
	hall can switch pictures when its next meet's level changes.
]]

local MeetBannerArt = {}

export type MeetKey = "Local" | "Regional" | "State" | "Nationals"

local ART: { [string]: { banner: string, badge: string, bg: Color3 } } = {
	Local = { banner = "rbxassetid://73881446869539", badge = "rbxassetid://130777788608675", bg = Color3.fromRGB(30, 33, 39) },
	Regional = { banner = "rbxassetid://111356093089305", badge = "rbxassetid://79930015402178", bg = Color3.fromRGB(14, 32, 76) },
	State = { banner = "rbxassetid://83074540579083", badge = "rbxassetid://134818040661698", bg = Color3.fromRGB(110, 14, 21) },
	Nationals = { banner = "rbxassetid://79812067972756", badge = "rbxassetid://124459993120695", bg = Color3.fromRGB(46, 18, 92) },
}

-- Meet `key`'s pictures and colour (the wide banner, the transparent badge, the banner's own background colour).
function MeetBannerArt.art(key: MeetKey): { banner: string, badge: string, bg: Color3 }
	return ART[key] or ART.Local
end

-- The meet a level label belongs to ("LOCAL MEET", "REGIONAL MEET", "STATE MEET", "NATIONALS"); Local if unknown.
function MeetBannerArt.keyForLabel(label: string): MeetKey
	local up = string.upper(label)
	if string.find(up, "NATIONAL") then
		return "Nationals"
	elseif string.find(up, "STATE") then
		return "State"
	elseif string.find(up, "REGIONAL") then
		return "Regional"
	end
	return "Local"
end

-- The face's width and height in studs.
local function faceSize(part: BasePart, face: Enum.NormalId): (number, number)
	local s = part.Size
	if face == Enum.NormalId.Left or face == Enum.NormalId.Right then
		return s.Z, s.Y
	elseif face == Enum.NormalId.Top or face == Enum.NormalId.Bottom then
		return s.X, s.Z
	end
	return s.X, s.Y
end

-- Puts meet `key`'s picture on `face` of `cloth` (replacing any earlier one there); returns its SurfaceGui.
-- `badgeScale`: on a tall cloth, how much of it the badge fills (default 0.92).
function MeetBannerArt.show(cloth: BasePart, face: Enum.NormalId, key: MeetKey, badgeScale: number?): SurfaceGui
	local art = ART[key] or ART.Local
	local name = "MeetBannerArt_" .. face.Name
	local old = cloth:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local wide, high = faceSize(cloth, face)
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = math.clamp(math.floor(1024 / math.max(wide, 1)), 8, 60)
	gui.LightInfluence = 1
	gui.Brightness = 1
	gui.ZOffset = 2
	gui.ClipsDescendants = true
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = art.bg
	back.BorderSizePixel = 0
	back.Parent = gui
	local img = Instance.new("ImageLabel")
	img.Name = "Art"
	img.BackgroundTransparency = 1
	img.AnchorPoint = Vector2.new(0.5, 0.5)
	img.Position = UDim2.fromScale(0.5, 0.5)
	img.ScaleType = Enum.ScaleType.Fit
	if wide / math.max(high, 0.01) < 2.2 then
		img.Image = art.badge
		local fill = badgeScale or 0.92
		img.Size = UDim2.fromScale(fill, fill)
	else
		img.Image = art.banner
		img.Size = UDim2.fromScale(1, 1)
	end
	img.Parent = back
	gui.Parent = cloth
	return gui
end

return MeetBannerArt
