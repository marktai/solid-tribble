extends RefCounted

const THORN_TALENTS=['Wild Relay','Far Roots','Steel Briars']

const ROLES = {
	"Ranger": {
		"skill": "Arrow fan",
		"description": "Stop to pierce up to three foes with each basic arrow. Move or roll to reposition.",
		"passive": "Pierce while still", "hp": 95,
		"hit": 14,
		"rate": 8,
		"cd": 90,
		"talents": [
			"Volley",
			"Longshot",
			"Twinshot",
			"Quiver",
			"Pinning", "Trailblazer", "Deadeye"
		]
	},
	"Mage": {
		"skill": "Fire wall",
		"description": "Fire walls ignite every hero’s attacks. Walk through to carry fire for 2s.",
		"passive": "25% Sunburst", "chance": 25, "hp": 80,
		"hit": 25,
		"rate": 13,
		"cd": 135,
		"talents": [
			"Combustion",
			"Inferno",
			"Kindle",
			"Flashover",
			"Embers",
			"Supernova", "Crossfire", "Cinder Step"
		]
	},
	"Warden": {
		"skill": "Aegis",
		"description": "Knock back non-boss foes. Every third swing slams in a circle with double knockback.",
		"passive": "Slam every 3rd swing", "hp": 155,
		"hit": 36,
		"rate": 20,
		"cd": 132,
		"talents": [
			"Bastion",
			"Titan",
			"Aftershock",
			"Bulwark",
			"Momentum", "Fault Line", "Winter Bell"
		],
		"reach": 100,
		"halfArc": 1.3089969389957472
	},
	"Druid": {
		"skill": "Wild bloom",
		"description": "Thorns bounce at 100%, 50%, 25%… Anyone hitting Bloom marks can heal.",
		"passive": "Chain bounce", "hp": 115,
		"hit": 12,
		"rate": 10,
		"cd": 150,
		"talents": [
			"Grove",
			"Canopy",
			"Barbs",
			"Regrowth",
			"Bramble", "Wild Relay", "Far Roots", "Steel Briars", "Sap Flow", "Sporefall"
		]
	}
}

const MONSTERS={
	'Skitter': {speed=7.2,reach=30,hp=0.42,r=11,tip='Fast hatchlings rush the nearest hero.'},
	'Charger': {speed=3.8,reach=245,hp=1.35,r=19,tip='Sidestep the marked charge lane.'},
	'Sniper': {speed=3.0,reach=365,hp=0.85,r=15,tip='Snipers retreat and fire down a narrow lane.'},
	'Mender': {speed=3.4,reach=240,hp=1.05,r=16,tip='Focus Menders before they heal the pack.'},
	'Brood': {speed=2.7,reach=52,hp=1.35,r=22,tip='Brood shells split into two hatchlings.'},
	'Blinker': {speed=3.3,reach=230,hp=0.95,r=15,tip='Blinkers teleport behind you before striking.'},
	'Bomber': {speed=4.8,reach=65,hp=0.8,r=15,tip='Kill a Bomber during windup to stop the blast.'},
	'Bell': {speed=2.0,reach=120,hp=1.5,r=21,tip='Stay inside the quiet center of the red ring.'},
	'Bastion': {speed=2.5,reach=60,hp=1.6,r=22,tip='Flank Bastions or hit them while they swing.'}
}

const STAGES = [
	{
		"name": "The Pass",
		"floor": "#23384d", "effect": "pincer",
		"pack": [
			"Imp", "Charger", "Imp"
		],
		"hint": "Pincer waves close in from opposite sides. Slip between them."
	},
	{
		"name": "Lantern Wood",
		"floor": "#183c35", "effect": "lantern", "radius": 92,
		"sites": [Vector2(365,450),Vector2(900,245),Vector2(900,655),Vector2(1435,450)],
		"pack": [
			"Eye", "Sniper", "Imp", "Bomber"
		],
		"hint": "Gather by green lanterns to heal 4 HP each second."
	},
	{
		"name": "The Gatekeeper",
		"floor": "#38394c", "effect": "quake",
		"boss": "Golem",
		"hp": 720,
		"pack": [
			"Imp", "Charger", "Bastion"
		],
		"hint": "Quakes ripple outward. Dodge toward the center of the rings."
	},
	{
		"name": "Glass Marsh",
		"floor": "#15434c", "effect": "marsh", "radius": 105,
		"sites": [Vector2(465,450),Vector2(720,215),Vector2(1080,685),Vector2(1335,450),Vector2(905,390)],
		"pack": [
			"Wisp", "Brood", "Mender", "Eye"
		],
		"hint": "Blue pools slow ground enemies more than you. Dodge across them."
	},
	{
		"name": "Moonwell",
		"floor": "#272e58", "effect": "well", "radius": 105,
		"sites": [Vector2(465,450),Vector2(900,225),Vector2(900,675),Vector2(1335,450)],
		"pack": [
			"Eye", "Blinker", "Wisp", "Bell"
		],
		"hint": "Stand in violet moonwells to recharge your skill twice as fast."
	},
	{
		"name": "The Oracle",
		"floor": "#352953", "effect": "prism",
		"boss": "Oracle",
		"hp": 1150,
		"pack": [
			"Wisp", "Mender", "Sniper", "Blinker"
		],
		"hint": "Star beams fire in sequence. Step into a lane after it flashes."
	},
	{
		"name": "Coalworks",
		"floor": "#393533", "effect": "furnace",
		"pack": [
			"Brute", "Bastion", "Bomber", "Brood", "Charger"
		],
		"hint": "Furnace rows ignite in waves. Find the gap between vents."
	},
	{
		"name": "Cinder Gate",
		"floor": "#222b48", "effect": "gate", "radius": 68,
		"sites": [Vector2(475,450),Vector2(1325,450)],
		"pack": [
			"Eye", "Bell", "Mender", "Sniper", "Charger", "Blinker"
		],
		"hint": "Dodge inside a cyan gate to warp to its twin across the arena."
	},
	{
		"name": "The Ash King",
		"floor": "#30243e", "effect": "guard",
		"boss": "King",
		"hp": 1950,
		"pack": [
			"Imp", "Eye", "Bastion", "Bomber", "Bell", "Brood"
		],
		"hint": "Royal guards lead every third pack. Expect an elite with the King."
	}
]

const REACTIONS=['Firelink','Shatter','Briarbind','Forge','Wildfire','Renewal']


const RARITIES = ['Common','Uncommon','Legendary']
const TREASURE = {
	'Swift Charm': {tier=0,icon='SC',hint='+8% secondary skill recharge speed per stack.'},
	'Rune Fang': {tier=0,icon='RF',hint='+10% secondary skill damage per stack.'},
	'Quicklace': {tier=0,icon='QL',hint='Direct hits shave 1 tick per stack off dodge recharge.'},
	'Snowglass': {tier=1,icon='SG',hint='+25% damage per stack against rooted or slowed foes.'},
	'Echo Stone': {tier=1,icon='ES',hint='Hits in a grove or fire wall echo for 12 per stack in an area.'},
	'Venom Crown': {tier=2,icon='VC',hint='Mark foes on hit. On death release 45 damage per stack.'},
	'Flywheel': {tier=0,icon='FW',hint='+10% basic attack speed per stack.'},
	'Windstep': {tier=0,icon='WS',hint='+7% run speed per stack.'},
	'Ironbark': {tier=0,icon='IB',hint='+12 max HP and heal 12 on pickup.'},
	'Sun Lens': {tier=0,icon='SL',hint='+8% chance per stack to double a direct hit.'},
	'Needle': {tier=0,icon='ND',hint='+5% direct damage per stack.'},
	'Static Loop': {tier=1,icon='ST',hint='Every 4th hit arcs to a nearby foe for 18 per stack.'},
	'Tide Bell': {tier=1,icon='TB',hint='Every 8th direct hit heals 3 HP per stack.'},
	'Hourglass': {tier=1,icon='HG',hint='+15% skill recharge speed per stack.'},
	'Moonplate': {tier=1,icon='MP',hint='Reduce incoming damage by 2 per stack, minimum 1.'},
	'Nova Core': {tier=2,icon='NC',hint='Every 5th hit blasts nearby enemies for 42 per stack.'},
	'Phoenix Egg': {tier=2,icon='PE',hint='Each egg revives you once at half HP.'},
	'Revive': {tier=2,icon='+',hint='Revive downed allies now. If none remain, keep an egg.'},
	'Aurora': {tier=2,icon='AU',hint='Casting your skill shields the party for 1s per stack.'}
}

const TRIALS={
	'Hollow': {title='Soul harvest',hint='Kill 5 enemies inside the ring',radius=205,goal=5},
	'Vault': {title='Rune relay',hint='Touch 3 runes in order',radius=52,goal=3},
	'Quarry': {title='Twin seals',hint='Hold both seals 5s each · split or take turns',radius=92,goal=600},
	'Spire': {title='Star ferry',hint='Stay with the moving star for 12s',radius=115,goal=720},
	'Rift': {title='Bounty',hint='Slay the crowned elite',radius=45,goal=1},
	'Shrine': {title='Rally',hint='Gather inside the shrine for 7s',radius=138,goal=420}
}

const ROUTES = {
	"Hollow": {
		"icon": "✚",
		"threat": "Imp swarms",
		"foe": "Imp",
		"prize": "Heal 10 extra HP every 30s"
	},
	"Vault": {
		"icon": "◆",
		"threat": "Fast Wisp packs",
		"foe": "Wisp",
		"prize": "+2 chests and faster spawns"
	},
	"Quarry": {
		"icon": "⬟",
		"threat": "Armored Brutes",
		"foe": "Brute",
		"prize": "+8 max HP at 1:00"
	},
	"Spire": {
		"icon": "✦",
		"threat": "Eyes & meteor rain",
		"foe": "Eye",
		"hazard": "rain",
		"prize": "+6% damage at 1:00"
	},
	"Rift": {
		"icon": "✕",
		"threat": "Wisps & crossing fire",
		"foe": "Wisp",
		"hazard": "cross",
		"prize": "+9% damage at 1:00"
	},
	"Shrine": {
		"icon": "☾",
		"threat": "Eye sentries",
		"foe": "Eye",
		"prize": "Revive once this stage"
	}
}

const GIFTS = {
	'Trailblazer': 'Arrow fan marks enemies for 3s. The next basic arrow or allied hit detonates each mark for 24 area damage.',
	'Deadeye': 'Each enemy pierced increases that arrow’s remaining damage by 50%.',
	'Crossfire': 'Cast two perpendicular fire walls instead of one.',
	'Cinder Step': 'Blink leaves a burning wall at your starting point for 3 seconds.',
	'Fault Line': 'Slam roots non-boss enemies for 2 seconds. Hits from anyone can exploit the roots.',
	'Winter Bell': 'Aegis slows enemies it hits for 4 seconds. Your hammer deals 40% more to slowed enemies.',
	'Sap Flow': 'Each successful thorn bounce heals the most injured living hero for 3 HP.',
	'Sporefall': 'Your bounced thorns spread Bloom marks for 4s, enabling Barbs and party combos.',
	"Power": "Deal 35% more direct damage.",
	"Tempo": "Fire basic attacks 25% faster.",
	"Heart": "Gain 40 maximum health and heal 40.",
	"Blink": "Halve your dodge cooldown.",
	"Combustion": "Hits on your burns can explode: 20% for you, 60% for allies. Once per second.",
	"Inferno": "Fire walls last twice as long.",
	"Volley": "Fire two more arrows per fan.",
	"Bastion": "Aegis reaches 260 units and shields allies for twice as long.",
	"Grove": "Wild bloom heals twice as much and roots for three seconds.",
	"Longshot": "Arrows traveling at least 240 units deal 65% more damage.",
	"Twinshot": "Every third basic shot fires a second arrow for 80% damage.",
	"Quiver": "Dodging cuts 1 second off Arrow fan’s cooldown.",
	"Pinning": "Fan arrows root non-boss enemies for 1.5 seconds.",
	"Kindle": "Every firebolt ignites its target for 2 seconds.",
	"Flashover": "Casting Fire wall blasts enemies within 125 units for 45 damage.",
	"Embers": "Your burns tick for 9 damage instead of 5.",
	"Supernova": "Firebolts hitting burning targets splash 14 damage onto nearby enemies.",
	"Titan": "Increase hammer reach from 100 to 140 units.",
	"Aftershock": "Add 36 damage to Slam’s single circular hit.",
	"Bulwark": "Aegis also heals everyone it shields for 12 HP.",
	"Momentum": "Slam deals 180% of basic damage instead of 140%. Still every third swing.",
	"Canopy": "Expand Wild bloom’s radius from 145 to 220 units.",
	"Barbs": "Thorns deal 60% more damage to enemies marked by Wild bloom.",
	"Regrowth": "Every fifth thorn hit restores 6 HP to the most injured living hero.",
	"Bramble": "Thorns splash 10 damage onto other enemies within 100 units.",
	"Wild Relay": "Raise chain odds from 100 / 50 / 25% to 100 / 70 / 49%. Each later chance is 70% of the last.",
	"Far Roots": "Thorns can find their next target within 340 units instead of 235.",
	"Steel Briars": "Each bounce keeps 80% of the previous hit’s base damage instead of 60%.",
	"Haste": "Move 22% faster.",
	"Focus": "Reduce skill cooldown by 30%.",
	"Execution": "Deal 60% more direct damage below 35% enemy health.",
	"Spark": "Every fourth basic attack deals double damage.",
	"Reprisal": "Your dodge damages nearby enemies.",
	"Siphon": "Recover 2 HP on every sixth direct hit.",
	"Frost": "Direct hits slow non-boss enemies by 35%.",
	"Firelink": "Every fourth direct hit ignites. All fire-imbued hits deal double damage instead of +35%.",
	"Shatter": "Any hit marks for 3s. The next distinct attack bursts for 20 damage, or 35 from a teammate. Once per foe per second.",
	"Briarbind": "Every fifth hit roots non-bosses. Hit rooted or slowed foes for a 28 damage burst once per foe per second.",
	"Forge": "Casting any skill imbues you and nearby allies with fire for 2s. Attacks deal +35% and burn.",
	"Wildfire": "Every fifth hit burns. Killing a burning foe blasts nearby enemies for 30 and spreads the fire.",
	"Renewal": "Any skill heals the party for 6, or 12 with an ally nearby. Once every 4s for the party.",
	"Rally": "Everyone attacks 25% faster.",
	"Concord": "Everyone recharges their skill 20% faster.",
	"Sanctuary": "Everyone gains 35 maximum health and heals fully.",
	"Fury": "Everyone deals 25% more direct damage."
}

const FOE_PALETTE=['#180e24','#662038','#b62646','#f94856','#ffae80','#fff6cb','#823757']
const SPRITES = {
	'Skitter':{colors=FOE_PALETTE,rows=['','','','','.03..........30','..030..333..030','...20224442020','....022333220','..0021550551200','.031011222110130','.0..022222220..0','...03111111130','..03..03330..30','.03...0...0...30','.0.............0']},
	'Charger':{colors=FOE_PALETTE,rows=['','','04............40','0430........0340','0322003333002230','.03223444432230','..021333333120','.02221111112220','02321055005501230','03211000330001120','0122013443102210','..012244442210','..021133331120','.02220111102220','.01110111101110','..020......020','.0330......0330']},
	'Sniper':{colors=FOE_PALETTE,rows=['.......30','......0340','.....033230','....03211230','...0321111230','..032211112230','..021005500120','...0111331110','...022222223333340','..032104400000000','..0210333100','..021122210','..021011120','..031011130','.03200220230','.030.02..020','.....03..030']},
	'Mender':{colors=FOE_PALETTE,rows=['......0440','....00455400','...0455555540','....00455400','......0440','...0223333220','..032111111230','..021450054120','...011111110','..032224422230','.03220255202230','0321200440021230','00.0202222020.00','..032011110230','..021022220120','.03300300300330','..0...0..0...0']},
	'Brood':{colors=FOE_PALETTE,rows=['','','.....033330','...0332442330','..032223322230','.03211411411230','.02144322344120','0321132442311230','0213322552233120','0212222442222120','0321100000011230','.02204500540220','.01100000000110','0022222332222200','0310011111100130','00..02....20..00','...03......30']},
	'Blinker':{colors=FOE_PALETTE,rows=['.........04','.......0440','.....00430','....063220..03','...0631110030','..0621055520','..061110030','...0622330','..006111100','032661233366230','..0066333000','...06612230','..066100230','..060....30','.060....03','.0.....03','......03']},
	'Bomber':{colors=FOE_PALETTE,rows=['...........45','..........454','.........04','.......030','......01110','....022333220','...03244443220','..032111111220','..021055055120','..021111111120','..032223322230','...0233443320','....01233210','.....011110','....02200220','...0330..0330']},
	'Bell':{colors=FOE_PALETTE,rows=['......0330','.....030030','......0330','....02244220','...0233443320','...0322552230','..032111111230','..021540045120','..021111111120','.03222333322230','.02111111111120','0323444444443230','0333333333333330','0000000000000000','......0440','......0330']},
	'Bastion':{colors=FOE_PALETTE,rows=['..03...0330...03','..02300344300230','..0223333333220','...02324442320','...02111111120','...01055005510','..02222222222220','.0322100033444430','02231000032111230','01121000032141230','02221000032454230','01111000032141230','..022222032111230','..02111200322230','..0111110.03330','..03200230..0','..000..000']},
	"Mage": {
		"colors": [
			"#171729",
			"#524198",
			"#9672ed",
			"#ffd752",
			"#fff7af",
			"#543487"
		],
		"rows": [
			".........00",
			".......02220",
			"......023100..03",
			".....023210..0324",
			"....0222210..0433",
			"...011331110..030",
			"..02333322210.030",
			".0221111111110030",
			"...010000000..030",
			"...010404010..030",
			"....0100010...030",
			"...021333110.0330",
			"..02215551220030",
			".022131113112030",
			"0221132223111030",
			"0111111111110030",
			"..0000..0000..00"
		]
	},
	"Ranger": {
		"colors": [
			"#17182e",
			"#166062",
			"#23ad91",
			"#95efd0",
			"#ffedab",
			"#b9764d"
		],
		"rows": [
			"......00.....03",
			".....022000.03",
			"....023322203....",
			"...023222210.05",
			"..0232211110..05",
			"..0221100000..045",
			"..02100404010.005",
			"..02100000110.005",
			"...014444410..005",
			"..022111122000045",
			".0220155512244005",
			".021012221000.005",
			"02101544510...045",
			"01101222110...05",
			"01001510550..05",
			"...0100.010..0",
			"..0000..0000"
		]
	},
	"Warden": {
		"colors": [
			"#101c34",
			"#285282",
			"#4fa4dc",
			"#acecff",
			"#ffe67c"
		],
		"rows": [
			"......04440",
			".....044440",
			"....02233220",
			"...0233333220..000",
			"...0222444220.0332",
			"...0110000010.0222",
			"..02210404010.0010",
			".033321111120..010",
			"032223024420000210",
			"032423022220333210",
			"034443021120000010",
			"032423044440...010",
			"032223022220...010",
			".03230111110...010",
			"..03002200220",
			"....0332002330",
			"....0000000000"
		]
	},
	"Druid": {
		"colors": [
			"#0e2631",
			"#286762",
			"#77bf54",
			"#c9f66a",
			"#fff7cf",
			"#8e71d1"
		],
		"rows": [
			"..03.......03",
			"..0320...0230...03",
			"...032222230...023",
			"....0223320...0230",
			"...032255220.03530",
			"..0325100152035530",
			"..021044040100230",
			"..0210000010..010",
			"...032555230..010",
			"..023333332200310",
			".0321025521222310",
			"03210235532000110",
			"0300233553320.010",
			"...0232552320.010",
			"..023210012320010",
			"..00010..01000",
			"....000..000"
		]
	},
	"Wisp": {
		"colors": [
			"#260f24",
			"#74223a",
			"#de2749",
			"#ff655e",
			"#ffe3be"
		],
		"rows": [
			"",
			"",
			"........03",
			"......0230",
			".....02230..03",
			"...03233200320",
			"...0233322220",
			"..0321111220",
			"..0214404120",
			"...02111120",
			"....022220",
			".....0220",
			".....030",
			"....03"
		]
	},
	"Brute": {
		"colors": [
			"#260f24",
			"#74223a",
			"#de2749",
			"#ff655e",
			"#ffe3be"
		],
		"rows": [
			"",
			"..03........30",
			"..022000000220",
			"..012333333210",
			".02211111111220",
			"03321044004412330",
			"03221000000012230",
			"02221222222212220",
			"01110221111201110",
			"03230222222203230",
			"03230112221103230",
			"01110111111101110",
			"....02200220",
			"...0332002330",
			"...0000000000"
		]
	},
	"Golem": {
		"colors": [
			"#260f24",
			"#74223a",
			"#de2749",
			"#ff655e",
			"#ffe3be"
		],
		"rows": [
			"...033000000330",
			"..03222332222230",
			"..02221111112220",
			"..01114400441110",
			".0001200000021000",
			"032201222222102230",
			"022220112211022220",
			"011210023320012110",
			"032210034430012230",
			"032210023320012230",
			"022201111111102220",
			"011101222222101110",
			"....0222112220",
			"....0111001110",
			"...032210012230",
			"...000000000000"
		]
	},
	"Oracle": {
		"colors": [
			"#260f24",
			"#74223a",
			"#de2749",
			"#ff655e",
			"#ffe3be"
		],
		"rows": [
			"........04",
			"..03...0330...30",
			"..02300344300320",
			"..01233233233210",
			"...022222222220",
			"....0111111110",
			"...021444444120",
			"..02144000044120",
			"..02144033044120",
			"..02144000044120",
			"...021444444120",
			"....0111111110",
			"..03222222222230",
			".0321033003301230",
			".030..020020..030",
			".00...030030...00",
			"......00..00"
		]
	},
	"Imp": {
		"colors": [
			"#20132c",
			"#77304b",
			"#ce2541",
			"#ff675e",
			"#fff4aa"
		],
		"rows": [
			"",
			"",
			"..03........03",
			"..0320....0230",
			"..022200002220",
			"...0122222210",
			"...0223332220",
			"..021111111120",
			"..010440044010",
			"...0100000010",
			"..021111111120",
			".02102222210120",
			".01001111100010",
			"....0100010",
			"...010...010"
		]
	},
	"Eye": {
		"colors": [
			"#260f24",
			"#74223a",
			"#de2749",
			"#ff655e",
			"#ffe3be"
		],
		"rows": [
			"",
			"",
			"",
			".......03",
			"......0320",
			"..00.022210.00",
			".02201111110220",
			"001102333221100",
			"..010344432010",
			"..010340432010",
			"...1034443201",
			"....01222110",
			".....011110",
			"......010",
			".......0"
		]
	},
	"King": {
		"colors": [
			"#170e29",
			"#712b53",
			"#dd3c55",
			"#ff914b",
			"#ffec9c",
			"#473154"
		],
		"rows": [
			"..03....04....03",
			"..032..0340..230",
			"..02322343222320",
			"...034444444430",
			"...011111111110",
			"..01555555555510",
			".0210000000000120",
			"023100440044001320",
			"021510000000015120",
			"011551111111155110",
			".010553443355010",
			"02010503430501020",
			"03015000300051030",
			"01015111111151010",
			"..0155511155510",
			"..0511100011150",
			".055510...015550",
			"0000000...0000000"
		]
	}
}
