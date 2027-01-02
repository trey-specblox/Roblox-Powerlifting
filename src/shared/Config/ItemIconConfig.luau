--!strict
--[[
	ItemIconConfig
	Shared / Config

	The gear items' pictures (user 2026-11-29: "Work on inventory item renders"; References/UI Study.md: "Pictures carry
	the screen. Big, crisp item art (renders), not small 3D views"). One clean render per ShopConfig item, in its own
	colours, from art/scripts/render_ui_icons_01.py "item:<id>" (belts: the approved lever belt; sleeves and wraps:
	art/scripts/build_item_gear_01.py; singlets: the shop's mannequin). Files and upload ids: art/ui/items/item_icons.json.

	GearPreview shows the picture wherever a gear item is drawn (the Inventory, its equipment slots, the Shop's reveal
	and reel, MY GEAR); an item with no picture here keeps the 3D preview.
]]

local ItemIconConfig = {}

-- ShopConfig item id -> image
ItemIconConfig.Icons = {
	belt_black = "rbxassetid://109684049456765",
	belt_forest = "rbxassetid://112341768847965",
	belt_gold = "rbxassetid://109230835963282",
	belt_royal = "rbxassetid://76928447341949",
	belt_violet = "rbxassetid://93142683953246",
	singlet_central = "rbxassetid://86057469861430",
	singlet_gold = "rbxassetid://98087138909660",
	singlet_red = "rbxassetid://88887253538896",
	singlet_teal = "rbxassetid://97148486775258",
	sleeves_black = "rbxassetid://111744679630303",
	sleeves_navy = "rbxassetid://138974208677253",
	sleeves_pink = "rbxassetid://122526190427884",
	sleeves_teal = "rbxassetid://116647171620068",
	wraps_blaze = "rbxassetid://70459736164349",
	wraps_classic = "rbxassetid://112233778941056",
	wraps_ice = "rbxassetid://113984562930285",
	wraps_lime = "rbxassetid://104887447820481",
	-- the rare suits, bench shirt and knee wraps (2026-11-29): the gear v15 models (art/scripts/build_cartoon_gear_08.py)
	-- on the Fit body, the bench shirt with the arms held out as the game holds them
	suit_squat = "rbxassetid://85326437613006",
	suit_deadlift = "rbxassetid://82546455616282",
	shirt_bench = "rbxassetid://138341092333553",
	wraps_knee_navy = "rbxassetid://79639096418623",
	wraps_knee_red = "rbxassetid://100532352889464",
	wraps_knee_grey = "rbxassetid://118263277102705",
	wraps_knee_green = "rbxassetid://103559058331816",
	-- the TTT singlet (2026-12-19): its outline filled with the front of its all-over print (art/scripts/make_ttt_item_icon_01.py)
	ttt_singlet = "rbxassetid://139134651827087",
	-- the Lava set (2026-12-24): the game's own rock and melt meshes (art/scripts/render_lava_icons_01.py)
	lava_belt = "rbxassetid://118229773205797",
	lava_singlet = "rbxassetid://127981196265101",
	lava_sleeves = "rbxassetid://111691818644992",
	lava_wrist_wraps = "rbxassetid://101708158507700",
	lava_knee_wraps = "rbxassetid://138486502358853",
	-- the Last Ferry set (2026-12-24): the game's own meshes and the set's props (art/scripts/render_set_icons_01.py)
	ferry_belt = "rbxassetid://118769225294689",
	ferry_singlet = "rbxassetid://124506477120262",
	ferry_sleeves = "rbxassetid://109179421525321",
	ferry_wrist_wraps = "rbxassetid://133549616932079",
	ferry_coat = "rbxassetid://126169151316069",
	ferry_mask = "rbxassetid://138060757730620",
	ferry_token = "rbxassetid://74054377694658",
	drum_belt = "rbxassetid://120971022332501",
	drum_singlet = "rbxassetid://115807489294681",
	drum_sleeves = "rbxassetid://83288547788064",
	drum_wrist_wraps = "rbxassetid://137329040063053",
	drum_coat = "rbxassetid://80731486787881",
	drum_ears = "rbxassetid://77635593477830",
	drum_key = "rbxassetid://120697523435782",
	ryo_belt = "rbxassetid://93079934181149",
	ryo_singlet = "rbxassetid://97527230616145",
	ryo_sleeves = "rbxassetid://134473978357928",
	ryo_wrist_wraps = "rbxassetid://114291188851861",
	ryo_robe = "rbxassetid://133593560835157",
	ryo_mask = "rbxassetid://110449425808788",
	ryo_badge = "rbxassetid://111702351737936",
	senpu_belt = "rbxassetid://80501666481890",
	senpu_singlet = "rbxassetid://88422000896599",
	senpu_sleeves = "rbxassetid://106059748472285",
	senpu_wrist_wraps = "rbxassetid://93437222365751",
	senpu_form = "rbxassetid://121957050920180",
	senpu_headband = "rbxassetid://105805208568732",
	-- the Golden King set's (art/scripts/render_set_icons_01.py wukong)
	wukong_belt = "rbxassetid://73915934929843",
	wukong_singlet = "rbxassetid://110305367293296",
	wukong_sleeves = "rbxassetid://75160227789742",
	wukong_wrist_wraps = "rbxassetid://137445152080073",
	wukong_form = "rbxassetid://125188386559911",
	wukong_circlet = "rbxassetid://138495473349304",
	-- the Warrior Queen set's (the same script, brunhild)
	brunhild_belt = "rbxassetid://97987167364195",
	brunhild_singlet = "rbxassetid://136495383203667",
	brunhild_sleeves = "rbxassetid://99545098602890",
	brunhild_wrist_wraps = "rbxassetid://112239585441829",
	brunhild_crown = "rbxassetid://127380874264950",
	-- the Winter Crate's Christmas gear (the same script, santa)
	santa_belt = "rbxassetid://122143464100090",
	santa_sleeves = "rbxassetid://119181889040972",
	santa_wrist_wraps = "rbxassetid://75010890879190",
	santa_singlet = "rbxassetid://73008170645566",
	santa_hat = "rbxassetid://100537207740456",
	-- the ten crate fits (2027-01-01, art/scripts/render_crate_looks_01.py icons)
	belt_chalk = "rbxassetid://73507878849767",
	singlet_chalk = "rbxassetid://111896061285009",
	sleeves_chalk = "rbxassetid://123055747806529",
	wraps_chalk = "rbxassetid://133626020389365",
	belt_gymclass = "rbxassetid://103699798763261",
	singlet_gymclass = "rbxassetid://88728509932391",
	sleeves_gymclass = "rbxassetid://113742506218673",
	wraps_gymclass = "rbxassetid://140594519942384",
	belt_denim = "rbxassetid://129341810570510",
	singlet_denim = "rbxassetid://71433657629172",
	sleeves_denim = "rbxassetid://111163840024292",
	wraps_denim = "rbxassetid://137308893109114",
	belt_melon = "rbxassetid://77214228956136",
	singlet_melon = "rbxassetid://84739790133139",
	sleeves_melon = "rbxassetid://100100297656704",
	wraps_melon = "rbxassetid://126483342736791",
	belt_camo = "rbxassetid://104191959058220",
	singlet_camo = "rbxassetid://76125555453022",
	sleeves_camo = "rbxassetid://93288637815054",
	wraps_camo = "rbxassetid://128545603194137",
	belt_pitlane = "rbxassetid://138185905899365",
	singlet_pitlane = "rbxassetid://114450037921219",
	sleeves_pitlane = "rbxassetid://105786982622854",
	wraps_pitlane = "rbxassetid://88593703947235",
	belt_blossom = "rbxassetid://92444146003767",
	singlet_blossom = "rbxassetid://137056393405465",
	sleeves_blossom = "rbxassetid://105048195116866",
	wraps_blossom = "rbxassetid://79521007947510",
	belt_koi = "rbxassetid://119634183255654",
	singlet_koi = "rbxassetid://114754829788067",
	sleeves_koi = "rbxassetid://130928248988851",
	wraps_koi = "rbxassetid://116710879633772",
	belt_space = "rbxassetid://78845944346087",
	singlet_space = "rbxassetid://74437745503148",
	sleeves_space = "rbxassetid://130816845538250",
	wraps_space = "rbxassetid://116099215312949",
	belt_glass = "rbxassetid://76658947949166",
	singlet_glass = "rbxassetid://119144098995252",
	sleeves_glass = "rbxassetid://111631926672814",
	wraps_glass = "rbxassetid://83355063671557",
} :: { [string]: string }

function ItemIconConfig.icon(itemId: string): string?
	return ItemIconConfig.Icons[itemId]
end

return ItemIconConfig
