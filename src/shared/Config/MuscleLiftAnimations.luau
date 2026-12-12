--!strict
--[[
	MuscleLiftAnimations
	Shared / Config

	THE MUSCLE BODY'S OWN LIFTS (user 2026-12-08: "all animations should be based off the muscle bodies"; 2026-12-09:
	"have the bodies for the game to be only muscle"; GAME_DESIGN.md 38.2). The muscle body stands on its own skeleton,
	a different one for each weight class, so the cartoon body's lift animations do not fit it (the bar ran through its
	hips). Its lifts are solved for each body by art/scripts/station_animations.py and setup_animations.py with
	LIFTER_RIG=v2, kept in art/animations/Muscle, and uploaded with the user's OK ("Yes upload them", 2026-12-09).

	One SET per solved body: "<kg>_plain" (untrained) and "<kg>_max" (fully trained). Each has the three reps (the same
	6-second loop, stage times and bar windows as StationAnimationConfig's), the three meet set-ups and the squat
	re-racks, the sumo deadlift (reps.DeadliftSumo, setups.DeadliftSumo / _B), and eight of them every missed lift in all
	four styles. A lifter gets the set of the NEAREST solved class, "max" when their three lift levels average a half or
	more. Looks only: nothing here affects training or results.

	WRITTEN BY art/scripts/make_muscle_lift_config.py from art/animations/Muscle/uploaded_ids.txt. Do not edit the ids
	by hand: append the new upload's line to that file and run the script again.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))

local MuscleLiftAnimations = {}

export type Set = {
	reps: { [string]: string },
	setups: { [string]: string },
	reracks: { [string]: string },
	-- This body's own missed lifts, "<Style>_<Lift>_<part>" (Default_Squat_1, Grinder_DeadliftSumo_2); nil = not made for
	-- this class: failFor takes the nearest class that has them.
	fails: { [string]: string }?,
	-- Where the racked BENCH bar sits for this body, studs above the rack's floor: just under its own lockout
	-- (station_animations.py BAR_REST_BENCH_Y). Nil = not known: StationVisuals keeps its own rule.
	benchBarRest: number?,
}

MuscleLiftAnimations.Sets = {
	["53_plain"] = {
		reps = { Squat = "rbxassetid://74894468538325", Bench = "rbxassetid://86827357164182", Deadlift = "rbxassetid://77274898549036", DeadliftSumo = "rbxassetid://119063387498026" },
		setups = { Squat = "rbxassetid://129980502835559", Bench = "rbxassetid://115652879115566", Deadlift = "rbxassetid://123877023357294", DeadliftSumo = "rbxassetid://113226047181024", DeadliftSumo_B = "rbxassetid://121839747916641" },
		reracks = { Squat = "rbxassetid://122675453549741", Bench = "rbxassetid://118287850186513" },
		fails = {
			Bailout_Bench_1 = "rbxassetid://128029633114737",
			Bailout_Bench_2 = "rbxassetid://107853063384388",
			Bailout_DeadliftSumo_1 = "rbxassetid://96374977207821",
			Bailout_DeadliftSumo_2 = "rbxassetid://72293703170479",
			Bailout_Deadlift_1 = "rbxassetid://130099493055974",
			Bailout_Deadlift_2 = "rbxassetid://122515181945877",
			Bailout_Squat_1 = "rbxassetid://105239325259738",
			Bailout_Squat_2 = "rbxassetid://120201263411978",
			Default_Bench_1 = "rbxassetid://107631168609429",
			Default_Bench_2 = "rbxassetid://100209024468126",
			Default_DeadliftSumo_1 = "rbxassetid://138826081543761",
			Default_DeadliftSumo_2 = "rbxassetid://133318981460251",
			Default_Deadlift_1 = "rbxassetid://113218549534376",
			Default_Deadlift_2 = "rbxassetid://139443999214540",
			Default_Squat_1 = "rbxassetid://116175863853112",
			Default_Squat_2 = "rbxassetid://93832059353083",
			Dramatic_Bench_1 = "rbxassetid://118657231571821",
			Dramatic_Bench_2 = "rbxassetid://96357293265311",
			Dramatic_DeadliftSumo_1 = "rbxassetid://71082651127498",
			Dramatic_DeadliftSumo_2 = "rbxassetid://71020639806299",
			Dramatic_Deadlift_1 = "rbxassetid://93251415201892",
			Dramatic_Deadlift_2 = "rbxassetid://88290807330375",
			Dramatic_Squat_1 = "rbxassetid://123483017609631",
			Dramatic_Squat_2 = "rbxassetid://113941467317719",
			Grinder_Bench_1 = "rbxassetid://70677174245277",
			Grinder_Bench_2 = "rbxassetid://78761967375886",
			Grinder_DeadliftSumo_1 = "rbxassetid://83620518447200",
			Grinder_DeadliftSumo_2 = "rbxassetid://95239566434104",
			Grinder_Deadlift_1 = "rbxassetid://85453155094738",
			Grinder_Deadlift_2 = "rbxassetid://115601760144570",
			Grinder_Squat_1 = "rbxassetid://73143163974849",
			Grinder_Squat_2 = "rbxassetid://116808794051342",
		},
		benchBarRest = 3.201,
	},
	["53_max"] = {
		reps = { Squat = "rbxassetid://133241695991332", Bench = "rbxassetid://99743434587817", Deadlift = "rbxassetid://99541202424000", DeadliftSumo = "rbxassetid://106089792913972" },
		setups = { Squat = "rbxassetid://127724711636226", Bench = "rbxassetid://91205324387309", Deadlift = "rbxassetid://125394651336776", DeadliftSumo = "rbxassetid://121727901710040", DeadliftSumo_B = "rbxassetid://85663656008300" },
		reracks = { Squat = "rbxassetid://129201134416945", Bench = "rbxassetid://103767056670397" },
		fails = {
			Bailout_Bench_1 = "rbxassetid://93748651232354",
			Bailout_Bench_2 = "rbxassetid://105061708654846",
			Bailout_DeadliftSumo_1 = "rbxassetid://128205056225404",
			Bailout_DeadliftSumo_2 = "rbxassetid://71970904389259",
			Bailout_Deadlift_1 = "rbxassetid://82930654131993",
			Bailout_Deadlift_2 = "rbxassetid://109771993009524",
			Bailout_Squat_1 = "rbxassetid://119804649248970",
			Bailout_Squat_2 = "rbxassetid://79092232052293",
			Default_Bench_1 = "rbxassetid://90679433001466",
			Default_Bench_2 = "rbxassetid://119057660733369",
			Default_DeadliftSumo_1 = "rbxassetid://108548945121771",
			Default_DeadliftSumo_2 = "rbxassetid://121317918574903",
			Default_Deadlift_1 = "rbxassetid://114106479431305",
			Default_Deadlift_2 = "rbxassetid://101589485911049",
			Default_Squat_1 = "rbxassetid://105600664515750",
			Default_Squat_2 = "rbxassetid://139703739727686",
			Dramatic_Bench_1 = "rbxassetid://124215203931673",
			Dramatic_Bench_2 = "rbxassetid://132482923770965",
			Dramatic_DeadliftSumo_1 = "rbxassetid://118677146556710",
			Dramatic_DeadliftSumo_2 = "rbxassetid://140377674066772",
			Dramatic_Deadlift_1 = "rbxassetid://134748472382039",
			Dramatic_Deadlift_2 = "rbxassetid://104126238212430",
			Dramatic_Squat_1 = "rbxassetid://89797272265857",
			Dramatic_Squat_2 = "rbxassetid://77259668685728",
			Grinder_Bench_1 = "rbxassetid://117689045719120",
			Grinder_Bench_2 = "rbxassetid://137562273007073",
			Grinder_DeadliftSumo_1 = "rbxassetid://101791202822807",
			Grinder_DeadliftSumo_2 = "rbxassetid://75693118550142",
			Grinder_Deadlift_1 = "rbxassetid://72479837849224",
			Grinder_Deadlift_2 = "rbxassetid://106638884554417",
			Grinder_Squat_1 = "rbxassetid://104585933753594",
			Grinder_Squat_2 = "rbxassetid://103384103259289",
		},
		benchBarRest = 3.262,
	},
	["59_plain"] = {
		reps = { Squat = "rbxassetid://126673000441853", Bench = "rbxassetid://123547942772866", Deadlift = "rbxassetid://130253535238560", DeadliftSumo = "rbxassetid://130532850402103" },
		setups = { Squat = "rbxassetid://76058132938834", Bench = "rbxassetid://101603101974312", Deadlift = "rbxassetid://84140601594403", DeadliftSumo = "rbxassetid://92418560188591", DeadliftSumo_B = "rbxassetid://115224666912132" },
		reracks = { Squat = "rbxassetid://80522043017313", Bench = "rbxassetid://93197101237376" },
		fails = {
			Bailout_Bench_1 = "rbxassetid://89084824305349",
			Bailout_Bench_2 = "rbxassetid://125714270876081",
			Bailout_DeadliftSumo_1 = "rbxassetid://98508956395070",
			Bailout_DeadliftSumo_2 = "rbxassetid://85773664640663",
			Bailout_Deadlift_1 = "rbxassetid://117885504058223",
			Bailout_Deadlift_2 = "rbxassetid://71285893379820",
			Bailout_Squat_1 = "rbxassetid://127608381857840",
			Bailout_Squat_2 = "rbxassetid://92048304970678",
			Default_Bench_1 = "rbxassetid://105265150318544",
			Default_Bench_2 = "rbxassetid://97560357603097",
			Default_DeadliftSumo_1 = "rbxassetid://70507439629148",
			Default_DeadliftSumo_2 = "rbxassetid://139554947344396",
			Default_Deadlift_1 = "rbxassetid://109274856062729",
			Default_Deadlift_2 = "rbxassetid://128858023975646",
			Default_Squat_1 = "rbxassetid://101908194383170",
			Default_Squat_2 = "rbxassetid://103993451099845",
			Dramatic_Bench_1 = "rbxassetid://133150023051889",
			Dramatic_Bench_2 = "rbxassetid://98356197261759",
			Dramatic_DeadliftSumo_1 = "rbxassetid://80906351479745",
			Dramatic_DeadliftSumo_2 = "rbxassetid://108388124882529",
			Dramatic_Deadlift_1 = "rbxassetid://120811412372171",
			Dramatic_Deadlift_2 = "rbxassetid://95226109877536",
			Dramatic_Squat_1 = "rbxassetid://125903926490249",
			Dramatic_Squat_2 = "rbxassetid://111561686663744",
			Grinder_Bench_1 = "rbxassetid://94840112101993",
			Grinder_Bench_2 = "rbxassetid://129055058934810",
			Grinder_DeadliftSumo_1 = "rbxassetid://96185666085879",
			Grinder_DeadliftSumo_2 = "rbxassetid://137203718685996",
			Grinder_Deadlift_1 = "rbxassetid://98125105009489",
			Grinder_Deadlift_2 = "rbxassetid://75010856907832",
			Grinder_Squat_1 = "rbxassetid://132773571361070",
			Grinder_Squat_2 = "rbxassetid://98088204771058",
		},
		benchBarRest = 3.409,
	},
	["59_max"] = {
		reps = { Squat = "rbxassetid://130203998638219", Bench = "rbxassetid://92494745071165", Deadlift = "rbxassetid://125350391305518", DeadliftSumo = "rbxassetid://108025923671360" },
		setups = { Squat = "rbxassetid://125600286287300", Bench = "rbxassetid://84205768560210", Deadlift = "rbxassetid://122000733938934", DeadliftSumo = "rbxassetid://74862834508790", DeadliftSumo_B = "rbxassetid://86250520841777" },
		reracks = { Squat = "rbxassetid://122059965036453", Bench = "rbxassetid://139625399453077" },
		fails = {
			Bailout_Bench_1 = "rbxassetid://87803491509345",
			Bailout_Bench_2 = "rbxassetid://88554105315398",
			Bailout_DeadliftSumo_1 = "rbxassetid://120709552925617",
			Bailout_DeadliftSumo_2 = "rbxassetid://124348393952279",
			Bailout_Deadlift_1 = "rbxassetid://90423719912663",
			Bailout_Deadlift_2 = "rbxassetid://122472484149893",
			Bailout_Squat_1 = "rbxassetid://98529137168267",
			Bailout_Squat_2 = "rbxassetid://103619936944243",
			Default_Bench_1 = "rbxassetid://126362029045427",
			Default_Bench_2 = "rbxassetid://102360284567895",
			Default_DeadliftSumo_1 = "rbxassetid://131019415904934",
			Default_DeadliftSumo_2 = "rbxassetid://90425763590112",
			Default_Deadlift_1 = "rbxassetid://100207920829449",
			Default_Deadlift_2 = "rbxassetid://82890711544563",
			Default_Squat_1 = "rbxassetid://119716536704755",
			Default_Squat_2 = "rbxassetid://89154089385043",
			Dramatic_Bench_1 = "rbxassetid://121803962360167",
			Dramatic_Bench_2 = "rbxassetid://90887464281427",
			Dramatic_DeadliftSumo_1 = "rbxassetid://93211361027667",
			Dramatic_DeadliftSumo_2 = "rbxassetid://103437217582182",
			Dramatic_Deadlift_1 = "rbxassetid://93370686167482",
			Dramatic_Deadlift_2 = "rbxassetid://95317231009132",
			Dramatic_Squat_1 = "rbxassetid://114326704567214",
			Dramatic_Squat_2 = "rbxassetid://131959893329566",
			Grinder_Bench_1 = "rbxassetid://123090891524671",
			Grinder_Bench_2 = "rbxassetid://130916509900193",
			Grinder_DeadliftSumo_1 = "rbxassetid://114960613420736",
			Grinder_DeadliftSumo_2 = "rbxassetid://133155208335012",
			Grinder_Deadlift_1 = "rbxassetid://127774440702340",
			Grinder_Deadlift_2 = "rbxassetid://84008766412057",
			Grinder_Squat_1 = "rbxassetid://77896973285019",
			Grinder_Squat_2 = "rbxassetid://92011221459100",
		},
		benchBarRest = 3.467,
	},
	["66_plain"] = {
		reps = { Squat = "rbxassetid://88376141882624", Bench = "rbxassetid://95016188412601", Deadlift = "rbxassetid://123929541233619", DeadliftSumo = "rbxassetid://124941410379627" },
		setups = { Squat = "rbxassetid://118852964033783", Bench = "rbxassetid://97430073976693", Deadlift = "rbxassetid://139732333467586", DeadliftSumo = "rbxassetid://128943711421653", DeadliftSumo_B = "rbxassetid://132552644562738" },
		reracks = { Squat = "rbxassetid://127853032899229", Bench = "rbxassetid://95520822329071" },
		benchBarRest = 3.480,
	},
	["66_max"] = {
		reps = { Squat = "rbxassetid://127889024777507", Bench = "rbxassetid://127688974874601", Deadlift = "rbxassetid://116519289598475", DeadliftSumo = "rbxassetid://119609157050358" },
		setups = { Squat = "rbxassetid://108967417845881", Bench = "rbxassetid://129322404395122", Deadlift = "rbxassetid://74819733553508", DeadliftSumo = "rbxassetid://138624424032912", DeadliftSumo_B = "rbxassetid://95203276091531" },
		reracks = { Squat = "rbxassetid://106676504475246", Bench = "rbxassetid://140154378176318" },
		benchBarRest = 3.563,
	},
	["74_plain"] = {
		reps = { Squat = "rbxassetid://122037912077294", Bench = "rbxassetid://93369530032088", Deadlift = "rbxassetid://140097651695181", DeadliftSumo = "rbxassetid://139193697704176" },
		setups = { Squat = "rbxassetid://104493413348932", Bench = "rbxassetid://125094833105132", Deadlift = "rbxassetid://124625814328930", DeadliftSumo = "rbxassetid://139272687341345", DeadliftSumo_B = "rbxassetid://71384818192090" },
		reracks = { Squat = "rbxassetid://83730086995716", Bench = "rbxassetid://94113960336419" },
		benchBarRest = 3.531,
	},
	["74_max"] = {
		reps = { Squat = "rbxassetid://94979490927798", Bench = "rbxassetid://106799879616606", Deadlift = "rbxassetid://94717369932237", DeadliftSumo = "rbxassetid://105800488082741" },
		setups = { Squat = "rbxassetid://116743464338356", Bench = "rbxassetid://84946224321330", Deadlift = "rbxassetid://123364262713027", DeadliftSumo = "rbxassetid://137747961816560", DeadliftSumo_B = "rbxassetid://86416487120866" },
		reracks = { Squat = "rbxassetid://86745590855591", Bench = "rbxassetid://121942991181284" },
		benchBarRest = 3.667,
	},
	["83_plain"] = {
		reps = { Squat = "rbxassetid://117686272158655", Bench = "rbxassetid://100750891899325", Deadlift = "rbxassetid://123653949634510", DeadliftSumo = "rbxassetid://90268943407752" },
		setups = { Squat = "rbxassetid://81417577304695", Bench = "rbxassetid://116379761321978", Deadlift = "rbxassetid://74511048766069", DeadliftSumo = "rbxassetid://80643497868756", DeadliftSumo_B = "rbxassetid://111768830297264" },
		reracks = { Squat = "rbxassetid://106150546105301", Bench = "rbxassetid://76720086359181" },
		fails = {
			Bailout_Bench_1 = "rbxassetid://126962866546516",
			Bailout_Bench_2 = "rbxassetid://77226736703906",
			Bailout_DeadliftSumo_1 = "rbxassetid://135949190402189",
			Bailout_DeadliftSumo_2 = "rbxassetid://86466808494278",
			Bailout_Deadlift_1 = "rbxassetid://130886873599098",
			Bailout_Deadlift_2 = "rbxassetid://105083682931506",
			Bailout_Squat_1 = "rbxassetid://75095034289907",
			Bailout_Squat_2 = "rbxassetid://120807448242726",
			Default_Bench_1 = "rbxassetid://117264555754157",
			Default_Bench_2 = "rbxassetid://84864055845869",
			Default_DeadliftSumo_1 = "rbxassetid://81846705651725",
			Default_DeadliftSumo_2 = "rbxassetid://126637133316332",
			Default_Deadlift_1 = "rbxassetid://113783159446830",
			Default_Deadlift_2 = "rbxassetid://101539464465494",
			Default_Squat_1 = "rbxassetid://74797471567493",
			Default_Squat_2 = "rbxassetid://96847187070575",
			Dramatic_Bench_1 = "rbxassetid://109652906534525",
			Dramatic_Bench_2 = "rbxassetid://133666236411857",
			Dramatic_DeadliftSumo_1 = "rbxassetid://86034939172389",
			Dramatic_DeadliftSumo_2 = "rbxassetid://132382935762695",
			Dramatic_Deadlift_1 = "rbxassetid://127779194307245",
			Dramatic_Deadlift_2 = "rbxassetid://126118120629501",
			Dramatic_Squat_1 = "rbxassetid://84570539816881",
			Dramatic_Squat_2 = "rbxassetid://113369801948995",
			Grinder_Bench_1 = "rbxassetid://81893333267253",
			Grinder_Bench_2 = "rbxassetid://91573830816202",
			Grinder_DeadliftSumo_1 = "rbxassetid://108525587907197",
			Grinder_DeadliftSumo_2 = "rbxassetid://92372707854210",
			Grinder_Deadlift_1 = "rbxassetid://77035722308830",
			Grinder_Deadlift_2 = "rbxassetid://92891847977340",
			Grinder_Squat_1 = "rbxassetid://95004522178606",
			Grinder_Squat_2 = "rbxassetid://81208252524146",
		},
		benchBarRest = 3.615,
	},
	["83_max"] = {
		reps = { Squat = "rbxassetid://80363586268007", Bench = "rbxassetid://97677012088023", Deadlift = "rbxassetid://70789643188995", DeadliftSumo = "rbxassetid://104390149398412" },
		setups = { Squat = "rbxassetid://139317552268113", Bench = "rbxassetid://89960333563176", Deadlift = "rbxassetid://93393390613320", DeadliftSumo = "rbxassetid://118598416487870", DeadliftSumo_B = "rbxassetid://73723434536496" },
		reracks = { Squat = "rbxassetid://89839398421993", Bench = "rbxassetid://107426912716974" },
		fails = {
			Bailout_Bench_1 = "rbxassetid://91403903421702",
			Bailout_Bench_2 = "rbxassetid://92767688729255",
			Bailout_DeadliftSumo_1 = "rbxassetid://121024393957556",
			Bailout_DeadliftSumo_2 = "rbxassetid://118566313731368",
			Bailout_Deadlift_1 = "rbxassetid://70844699189908",
			Bailout_Deadlift_2 = "rbxassetid://126834568798602",
			Bailout_Squat_1 = "rbxassetid://109668837336370",
			Bailout_Squat_2 = "rbxassetid://136263324639719",
			Default_Bench_1 = "rbxassetid://115959482232740",
			Default_Bench_2 = "rbxassetid://104439847251564",
			Default_DeadliftSumo_1 = "rbxassetid://85901865284143",
			Default_DeadliftSumo_2 = "rbxassetid://93073691478608",
			Default_Deadlift_1 = "rbxassetid://136565243345418",
			Default_Deadlift_2 = "rbxassetid://137219950622367",
			Default_Squat_1 = "rbxassetid://136420968426808",
			Default_Squat_2 = "rbxassetid://118568138848228",
			Dramatic_Bench_1 = "rbxassetid://137572916936355",
			Dramatic_Bench_2 = "rbxassetid://138699567768338",
			Dramatic_DeadliftSumo_1 = "rbxassetid://74375182407512",
			Dramatic_DeadliftSumo_2 = "rbxassetid://71593514256002",
			Dramatic_Deadlift_1 = "rbxassetid://96966836068322",
			Dramatic_Deadlift_2 = "rbxassetid://90566631529398",
			Dramatic_Squat_1 = "rbxassetid://110397412608910",
			Dramatic_Squat_2 = "rbxassetid://75187108982323",
			Grinder_Bench_1 = "rbxassetid://78911477899352",
			Grinder_Bench_2 = "rbxassetid://139832627110967",
			Grinder_DeadliftSumo_1 = "rbxassetid://98737006575360",
			Grinder_DeadliftSumo_2 = "rbxassetid://124307723852739",
			Grinder_Deadlift_1 = "rbxassetid://98764282318473",
			Grinder_Deadlift_2 = "rbxassetid://139243281685259",
			Grinder_Squat_1 = "rbxassetid://120821384637564",
			Grinder_Squat_2 = "rbxassetid://127629345365457",
		},
		benchBarRest = 3.745,
	},
	["93_plain"] = {
		reps = { Squat = "rbxassetid://95067560145733", Bench = "rbxassetid://122843206118045", Deadlift = "rbxassetid://94329834354215", DeadliftSumo = "rbxassetid://88585220074542" },
		setups = { Squat = "rbxassetid://109726097605351", Bench = "rbxassetid://132905139838194", Deadlift = "rbxassetid://87861020493297", DeadliftSumo = "rbxassetid://127408807615307", DeadliftSumo_B = "rbxassetid://103182697304081" },
		reracks = { Squat = "rbxassetid://78732320672060", Bench = "rbxassetid://73727840197638" },
		benchBarRest = 3.686,
	},
	["93_max"] = {
		reps = { Squat = "rbxassetid://104495894573955", Bench = "rbxassetid://119279443783451", Deadlift = "rbxassetid://113352766419057", DeadliftSumo = "rbxassetid://81415573901095" },
		setups = { Squat = "rbxassetid://132884751212440", Bench = "rbxassetid://81630113401570", Deadlift = "rbxassetid://126938131067016", DeadliftSumo = "rbxassetid://131057485094201", DeadliftSumo_B = "rbxassetid://80398748748013" },
		reracks = { Squat = "rbxassetid://124237776629019", Bench = "rbxassetid://72319631561198" },
		benchBarRest = 3.878,
	},
	["105_plain"] = {
		reps = { Squat = "rbxassetid://79027662280885", Bench = "rbxassetid://97298998868040", Deadlift = "rbxassetid://140353021193749", DeadliftSumo = "rbxassetid://71272439092275" },
		setups = { Squat = "rbxassetid://106736601255163", Bench = "rbxassetid://98825323421195", Deadlift = "rbxassetid://138541921011085", DeadliftSumo = "rbxassetid://128376824650858", DeadliftSumo_B = "rbxassetid://96983729946091" },
		reracks = { Squat = "rbxassetid://137981752319053", Bench = "rbxassetid://94737847246159" },
		benchBarRest = 3.754,
	},
	["105_max"] = {
		reps = { Squat = "rbxassetid://77981392633705", Bench = "rbxassetid://93376175866504", Deadlift = "rbxassetid://73028590051078", DeadliftSumo = "rbxassetid://103772607986157" },
		setups = { Squat = "rbxassetid://127640414568353", Bench = "rbxassetid://136107891932980", Deadlift = "rbxassetid://70572841677008", DeadliftSumo = "rbxassetid://137806874117025", DeadliftSumo_B = "rbxassetid://114476129046805" },
		reracks = { Squat = "rbxassetid://115061518360356", Bench = "rbxassetid://112202010421217" },
		benchBarRest = 4.027,
	},
	["120_plain"] = {
		reps = { Squat = "rbxassetid://139074446730029", Bench = "rbxassetid://75516793202378", Deadlift = "rbxassetid://80219620066324", DeadliftSumo = "rbxassetid://72465390231712" },
		setups = { Squat = "rbxassetid://71633025507965", Bench = "rbxassetid://112191161660934", Deadlift = "rbxassetid://90646213100812", DeadliftSumo = "rbxassetid://122383877724922", DeadliftSumo_B = "rbxassetid://129899880023769" },
		reracks = { Squat = "rbxassetid://117207929364260", Bench = "rbxassetid://106280394120231" },
		fails = {
			Bailout_Bench_1 = "rbxassetid://116596903343081",
			Bailout_Bench_2 = "rbxassetid://134998374214030",
			Bailout_DeadliftSumo_1 = "rbxassetid://109489171885499",
			Bailout_DeadliftSumo_2 = "rbxassetid://111918279733460",
			Bailout_Deadlift_1 = "rbxassetid://72888982101544",
			Bailout_Deadlift_2 = "rbxassetid://106429141501027",
			Bailout_Squat_1 = "rbxassetid://78118861817899",
			Bailout_Squat_2 = "rbxassetid://114732860230583",
			Default_Bench_1 = "rbxassetid://121753221426341",
			Default_Bench_2 = "rbxassetid://123847645831819",
			Default_DeadliftSumo_1 = "rbxassetid://94732069402731",
			Default_DeadliftSumo_2 = "rbxassetid://118450463307446",
			Default_Deadlift_1 = "rbxassetid://80289736085560",
			Default_Deadlift_2 = "rbxassetid://137505292401207",
			Default_Squat_1 = "rbxassetid://105070563183896",
			Default_Squat_2 = "rbxassetid://102346688319825",
			Dramatic_Bench_1 = "rbxassetid://94803043303587",
			Dramatic_Bench_2 = "rbxassetid://91110202171937",
			Dramatic_DeadliftSumo_1 = "rbxassetid://102253030967851",
			Dramatic_DeadliftSumo_2 = "rbxassetid://85847127558199",
			Dramatic_Deadlift_1 = "rbxassetid://110167921140229",
			Dramatic_Deadlift_2 = "rbxassetid://74623603965906",
			Dramatic_Squat_1 = "rbxassetid://91251023259003",
			Dramatic_Squat_2 = "rbxassetid://108375101374729",
			Grinder_Bench_1 = "rbxassetid://109537548100742",
			Grinder_Bench_2 = "rbxassetid://106934129755361",
			Grinder_DeadliftSumo_1 = "rbxassetid://86774381583868",
			Grinder_DeadliftSumo_2 = "rbxassetid://138408065623534",
			Grinder_Deadlift_1 = "rbxassetid://124215105027694",
			Grinder_Deadlift_2 = "rbxassetid://109441362755622",
			Grinder_Squat_1 = "rbxassetid://72796613243980",
			Grinder_Squat_2 = "rbxassetid://75519157406496",
		},
		benchBarRest = 3.815,
	},
	["120_max"] = {
		reps = { Squat = "rbxassetid://99334579480627", Bench = "rbxassetid://86490369638745", Deadlift = "rbxassetid://139398023927957", DeadliftSumo = "rbxassetid://79895794442653" },
		setups = { Squat = "rbxassetid://105736098618857", Bench = "rbxassetid://128377144332892", Deadlift = "rbxassetid://100320813494499", DeadliftSumo = "rbxassetid://96503695442113", DeadliftSumo_B = "rbxassetid://100601726679596" },
		reracks = { Squat = "rbxassetid://97602006010680", Bench = "rbxassetid://133271777170682" },
		fails = {
			Bailout_Bench_1 = "rbxassetid://112141624316176",
			Bailout_Bench_2 = "rbxassetid://86296621301215",
			Bailout_DeadliftSumo_1 = "rbxassetid://135721461391506",
			Bailout_DeadliftSumo_2 = "rbxassetid://91072410712829",
			Bailout_Deadlift_1 = "rbxassetid://110549449496760",
			Bailout_Deadlift_2 = "rbxassetid://102483298218146",
			Bailout_Squat_1 = "rbxassetid://70797390721318",
			Bailout_Squat_2 = "rbxassetid://89955845960565",
			Default_Bench_1 = "rbxassetid://109696653910013",
			Default_Bench_2 = "rbxassetid://85948992099633",
			Default_DeadliftSumo_1 = "rbxassetid://84025367264096",
			Default_DeadliftSumo_2 = "rbxassetid://75011088228314",
			Default_Deadlift_1 = "rbxassetid://128235828584491",
			Default_Deadlift_2 = "rbxassetid://70946091059234",
			Default_Squat_1 = "rbxassetid://121554289854474",
			Default_Squat_2 = "rbxassetid://123623308810402",
			Dramatic_Bench_1 = "rbxassetid://100036432337875",
			Dramatic_Bench_2 = "rbxassetid://83115812164318",
			Dramatic_DeadliftSumo_1 = "rbxassetid://83122714361681",
			Dramatic_DeadliftSumo_2 = "rbxassetid://111214741041912",
			Dramatic_Deadlift_1 = "rbxassetid://118462831685900",
			Dramatic_Deadlift_2 = "rbxassetid://121680629491669",
			Dramatic_Squat_1 = "rbxassetid://126590675430533",
			Dramatic_Squat_2 = "rbxassetid://94687908823389",
			Grinder_Bench_1 = "rbxassetid://140712294346522",
			Grinder_Bench_2 = "rbxassetid://111496913481576",
			Grinder_DeadliftSumo_1 = "rbxassetid://99442162326984",
			Grinder_DeadliftSumo_2 = "rbxassetid://122521662747641",
			Grinder_Deadlift_1 = "rbxassetid://79719267589609",
			Grinder_Deadlift_2 = "rbxassetid://105849651646247",
			Grinder_Squat_1 = "rbxassetid://93702327236540",
			Grinder_Squat_2 = "rbxassetid://114853393626197",
		},
		benchBarRest = 4.243,
	},
} :: { [string]: Set }

-- The weight classes that have a set, lightest first.
MuscleLiftAnimations.Classes = { 53, 59, 66, 74, 83, 93, 105, 120 }

-- The set for a weight class (its kg) and the three lift levels (each 0..1), or nil when none is uploaded: the
-- nearest solved class, "max" when the levels average a half or more (else "plain", or whichever of the two exists).
function MuscleLiftAnimations.setFor(classKg: number?, levels: Vector3?): Set?
	local kg: number = if classKg then classKg else 59
	local trained = levels ~= nil and (levels.X + levels.Y + levels.Z) / 3 >= 0.5
	local best: number? = nil
	for _, solved in ipairs(MuscleLiftAnimations.Classes) do
		if best == nil or math.abs(solved - kg) < math.abs(best - kg) then
			best = solved
		end
	end
	if best == nil then
		return nil
	end
	local first = if trained then "max" else "plain"
	local second = if trained then "plain" else "max"
	return MuscleLiftAnimations.Sets[string.format("%d_%s", best, first)]
		or MuscleLiftAnimations.Sets[string.format("%d_%s", best, second)]
end

-- The set for `character`, or nil when it is not a muscle body (or nothing is uploaded).
function MuscleLiftAnimations.forCharacter(character: Instance): Set?
	if character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return nil
	end
	local kg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	return MuscleLiftAnimations.setFor(if typeof(kg) == "number" then kg else nil,
		if typeof(levels) == "Vector3" then levels else nil)
end

-- `character`'s own rep of `lift`, or nil (not a muscle body, or that rep is not uploaded).
function MuscleLiftAnimations.repFor(character: Instance, lift: string): string?
	local set = MuscleLiftAnimations.forCharacter(character)
	local id = set and set.reps[lift]
	return if id and id ~= "" then id else nil
end

-- `character`'s own animation of the missed lift `key` ("Default_Squat_1": StationAnimationConfig.failKey), or nil (not
-- a muscle body, or not uploaded). Eight bodies have misses; the classes between them borrow the nearest one's, which is
-- within a few hundredths of a stud of their own height.
function MuscleLiftAnimations.failFor(character: Instance, key: string?): string?
	local own = MuscleLiftAnimations.forCharacter(character)
	if own == nil or key == nil then
		return nil
	end
	local kg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	local at: number = if typeof(kg) == "number" then kg else 59
	local build = if typeof(levels) == "Vector3" and (levels.X + levels.Y + levels.Z) / 3 >= 0.5 then "max" else "plain"
	local best: string?, bestGap = nil, math.huge
	for _, solved in ipairs(MuscleLiftAnimations.Classes) do
		local set = MuscleLiftAnimations.Sets[string.format("%d_%s", solved, build)]
		local id = set and set.fails and set.fails[key]
		if id and id ~= "" and math.abs(solved - at) < bestGap then
			best, bestGap = id, math.abs(solved - at)
		end
	end
	return best
end

-- Every muscle body rep of `lift`, for telling which animation is playing (StationAnimationConfig.repIdsFor).
function MuscleLiftAnimations.repIds(lift: string): { string }
	local ids = {}
	for _, set in pairs(MuscleLiftAnimations.Sets) do
		for _, name in ipairs(if lift == "Deadlift" then { lift, "DeadliftSumo" } else { lift }) do
			local id = set.reps[name]
			if id and id ~= "" then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

return MuscleLiftAnimations
