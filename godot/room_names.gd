extends RefCounted

const ADJECTIVES='''
ancient arcane astral azure amber ashen arctic autumnal alabaster armored ageless awakened abyssal airy alpine audacious
brave blazing blessed bright brooding bronze bold boundless broken bitter black blue bloodless booming brilliant bristling
crimson crystal cursed celestial cloudy cunning cold copper crowned courageous crackling crooked charmed colossal cobalt concealed
dark daring dawnlit deep divine dreadful drifting dreamless dusky dusty drowned dazzling distant dormant dire draconic
elder emerald enchanted endless eternal eerie emberlit exalted elusive elegant enigmatic ethereal everlasting electric echoing evergreen
fabled fallen fearless fiery fierce flaming floating forgotten frozen frosty feral fleet forsaken fractured faithful formidable
gentle gilded glacial gleaming glorious glowing golden grand green grim grizzled guarded gallant ghostly giant granite
hallowed haunted hidden high hollow holy hungry hushed heroic honed horned howling humble hardened heavy hazy
icy immortal infernal infinite invisible iron ivory iridescent imperial intrepid invincible indigo isolated immense illuminated inspired
jade jeweled jolly jagged joyous jubilant keen kingly kind kindred knowing knightly knotted legendary luminous lost
lunar lonely lucky little lofty lush limpid loud long lithe mighty misty magical moonless molten mysterious
moonlit mossy mystic majestic marbled masked merry magnificent nameless noble northern nimble nocturnal obsidian old opalescent
pale primal proud purple phantom peaceful piercing perilous radiant restless royal ruby ruined rugged roaring runic
sacred savage scarlet secret shadowed shining silent silver skyward sleeping snowy spectral starry stormy swift sturdy
thorny thunderous timeless tranquil titanic towering twisted turquoise untamed unbroken unseen valiant verdant violet vigilant victorious
wandering weary wild wise wintery wicked windy wondrous wooden wrathful whispering white wailing watchful young zealous
'''
const NOUNS='''
abbey acorn alchemist altar amulet anchor angel anvil archer archway armor arrow assassin atlas axe adventurer
badger basilisk beacon bear bell blade boon bow bridge brook buckler bard bat banshee banner barrow
castle cavern centaur chalice charm chimera citadel cliff cloak cloud cobra compass crown crystal captain canyon
dagger dawn demon desert diamond dragon drake dream druid dungeon dusk dwarf dryad dolphin dune destiny
eagle earth echo elder elf ember emperor enchantress engine eye emerald eclipse explorer elemental empress expedition
falcon fang fawn feather fire flame flask forest forge fortress fountain fox frost fairy field flameheart
gate gem ghost giant glacier goblin golem griffin grove guardian guild gryphon gauntlet garden gale gargoyle
hammer harbor harp hawk heart helm hero hill hollow horn hound hunter hydra hearth horse horizon
imp isle ivy jewel keeper king knight kraken lance lantern legend lich lion labyrinth lake leviathan
mage mantle map marsh meadow mermaid meteor mirror mist moon mountain mushroom mace mask minotaur monk
night nymph oasis ocean ogre oracle orb owl oak outpost onyx otter orc phoenix pirate portal
pact paladin peak pearl pegasus potion priest prince princess prophecy pyramid quest queen quiver raven ranger
relic ridge river rogue rose rune ruins ring raider rapids realm reef rook rampart reaper road
sage sanctuary serpent shadow shard shield shrine skeleton spear spirit star stone storm sword scroll spell
talisman temple thief thunder tiger titan tower trail treasure troll tree turtle unicorn valley vault village
wand warden warrior waterfall whale wind wing witch wizard wolf wonder world wraith wyvern yeti zephyr
'''

var adjectives=ADJECTIVES.replace('\n',' ').split(' ',false)
var nouns=NOUNS.replace('\n',' ').split(' ',false)

func valid(code):
	var words=code.split('-')
	return words.size()==2 and words[0] in adjectives and words[1] in nouns

func generate(rooms):
	var start=randi() & 65535
	for attempt in rooms.size()+1:
		var number=(start+attempt) & 65535
		var name=adjectives[number>>8]+'-'+nouns[number & 255]
		if not rooms.has(name): return name
	return ''
