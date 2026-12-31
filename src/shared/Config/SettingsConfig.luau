--!strict
--[[
	SettingsConfig
	Shared / Config

	THE SETTINGS PAGE (user 2026-12-30: "add settings so players can actually customize their thing like if they want to toggle
	skip on or off, music n if they want to mute certain things like celebration song or whatever"): every switch on it, in
	order. Everything starts ON; what is saved is only what a player turned OFF (PlayerProfileSchema `settings.off`, server
	SettingsService). MUSIC is the note button's own choice (MusicConfig), the same one on both.

	Each switch only changes what THIS player sees and hears (COLOURED NAME is the exception: how others see their name). To add one: a row here, then ask PlayerSettings.isOff(id) or give
	its sounds to PlayerSettings.put(sound, id) (client World/PlayerSettings). An id is saved: never rename or reuse one.
]]

local SettingsConfig = {}

-- `pass`: it does something only for who has that game pass (StoreConfig).
-- `attribute`: the same for what an attribute on the player says they have.
-- `hidden`: kept like the rest, but not on the page.
export type Setting = { id: string, name: string, text: string, pass: string?, attribute: string?, needs: string?, hidden: boolean? }

SettingsConfig.List = {
	{ id = "Skip", name = "SKIP OPENINGS", text = "Crates and spins show what you won at once", pass = "SkipSpin", needs = "Comes with SKIP SPIN in the STORE" },
	{ id = "Music", name = "MUSIC", text = "The songs in the gym, outside and at meets" },
	{ id = "SetSongs", name = "THEME SONGS", text = "The song that plays while someone wears a full anime set" },
	{ id = "Celebrations", name = "CELEBRATION SONGS", text = "Celebrations, fails, walk-outs and emotes" },
	{ id = "Voices", name = "VOICES", text = "Coaches, the announcer and people in the gym" },
	-- (the one switch other players see too: also on RANKS > TITLES, and on the card after buying)
	{ id = "GoldName", name = "COLOURED NAME", text = "Everybody sees your gold or rainbow name", attribute = "GoldName", needs = "PREMIUM: gold. PREMIUM PLUS: rainbow" },
	-- (gold or rainbow for who has both: only on RANKS > TITLES)
	{ id = "RainbowName", name = "RAINBOW NAME", text = "Rainbow, and not gold", attribute = "GoldName", hidden = true },
	{ id = "Crowd", name = "CROWD", text = "Cheers and chants. You always hear the referee" },
} :: { Setting }

SettingsConfig.RemoteName = "PlayerSettings"

-- On the Player: true while that switch is OFF.
function SettingsConfig.attribute(id: string): string
	return "SettingOff" .. id
end

-- A sound the SERVER makes says with this tag which switch it belongs to.
function SettingsConfig.soundTag(id: string): string
	return "SettingSound" .. id
end

-- Whether `id` is a switch kept in `settings.off`. Safe with anything a client or a save holds.
function SettingsConfig.isKept(id: any): boolean
	for _, setting in ipairs(SettingsConfig.List) do
		if setting.id == id and id ~= "Music" then
			return true
		end
	end
	return false
end

return SettingsConfig
