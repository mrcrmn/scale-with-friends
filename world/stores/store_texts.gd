class_name StoreTexts
extends RefCounted
## Schilder, Plakate und Bildschirme in den Läden: id wie in tools/blender/store_*.py → [Text, Schriftart, Farbe].
## Fächer („bay_“, „tag_“), Kasse und Uhr beschriftet Store selbst.

const DARK := Color("2b2a38")
const LIGHT := Color("f4efe4")
const RED := Color("b03a2a")
const NEON := Color("8dffb8")
const CHALK := Color("f2ead8")
const BLUE := Color("234b80")
const COLD := Color("9be4ff")


static func of(store: StringName) -> Dictionary:
	match store:
		StoreShelf.BLITZBYTE:
			return _blitzbyte()
		StoreShelf.RACKLORD:
			return _racklord()
		StoreShelf.BLISS:
			return _bliss()
		StoreShelf.FROSTBYTE:
			return _frostbyte()
	return {}


## Bildschirme, die ihre Texte wechseln: je Bildschirm eine Liste
static func slides(store: StringName) -> Array:
	if store != StoreShelf.BLITZBYTE:
		return []
	return [
		[_t("NOW WITH\n12% MORE %"), _t("UP TO 4× FASTER*\n*than a potato")],
		[_t("DLSS 11\nimagines the whole game"), _t("FRAME GENERATION\nwe also generate reviews")],
		[_t("RAY TRACING\nthe rays are real,\nthe price is not"), _t("WARMS UP TO 40 m²")],
		[_t("TRADE IN YOUR OLD CARD\nfor emotional support"), _t("FINANCE IT\n0% interest\nfrom your family")],
		[_t("BENCHMARK OF THE DAY\nmelts cheese in 14 s"), _t("NOW IN BLACK\nand also darker black")],
		[_t("PLEASE DO NOT\ntrain models on the\ndemo units"), _t("THE MORE YOU BUY\nthe more you bought")],
	]


static func _t(text: String) -> String:
	return TranslationServer.translate(text)


static func _blitzbyte() -> Dictionary:
	return {
		"show": [_t("CARD OF THE MONTH\nDo not touch. It is worth more than you."), &"title", LIGHT],
		"aisle_0": [_t("CABLES, VARIOUS\nyou will need the other one"), &"title", DARK],
		"aisle_1": [_t("THINGS WITH LEDs\n+3 fps per colour"), &"title", DARK],
		"limit": [_t("MAX. 6 GPUs\nPER HYPE CYCLE"), &"title", Color("ffcf6b")],
		"queue": [_t("PLEASE QUEUE\n(FIFO)"), &"title", DARK],
		"bin": [_t("LAST GEN BIN\nlast month's future"), &"title", LIGHT],
		"staff": [_t("STAFF ONLY\n(he is on break)"), &"title", DARK],
		"cooler": [_t("LIQUID COOLING\nfor customers"), &"title", Color("3b6f94")],
		"hang_gpus": [_t("GRAPHICS CARDS"), &"title", LIGHT],
		"hang_till": [_t("REGISTER OF DOOM"), &"title", LIGHT],
		"poster_heat": [_t("BUY 2\nHEAT YOUR\nHOME\nFREE\n\nwinter offer,\nalso valid in July"), &"title", DARK],
		"poster_hype": [_t("IT'S NOT\nA BUBBLE\n\nit's a very round\nopportunity"), &"title", RED],
		"poster_ram": [_t("RAM PRICES\nWENT UP\nWHILE YOU\nREAD THIS"), &"title", DARK],
		"poster_wanted": [_t("WANTED\nour delivery of\nMarch 2024\n\nreward: €5\nstore credit"), &"title", Color("6b4a2f")],
		"camera": [_t("SMILE!\nYou are training data"), &"title", DARK],
	}


static func _racklord() -> Dictionary:
	return {
		"menu_a": [_t("ANTIPASTI\nPatch cable carpaccio\nFried switch, medium\nGarlic bread with ECC"), &"body", CHALK],
		"menu_b": [_t("FROM THE OVEN\nMargherita 1U, thin crust\nRackLord 2U, double cheese\nDeskjockey 4U, family size"), &"body", CHALK],
		"menu_c": [_t("DOLCI\nTiRAIDmisu (serves 5,\nor 4 if one fails)\nCannoli, Cat 6"), &"body", CHALK],
		"toppings": [_t("TOPPINGS: RAM · SSD · BASIL · EXTRA CORES · REGRET"), &"title", CHALK],
		"dolci": [_t("PLEASE DO NOT FEED THE CLUSTER"), &"title", CHALK],
		"show": [_t("SERVER OF THE DAY\nbaked this morning"), &"title", CHALK],
		"oven": [_t("STONE-BAKED SERVERS SINCE 2019"), &"title", CHALK],
		"oven_temp": [_t("409 °C\n(conflict)"), &"mono", DARK],
		"scooter": [_t("DELIVERY\nin 30 min\nor 404"), &"title", RED],
		"fridge": [_t("COLD BOOT"), &"title", RED],
		"barrel": [_t("DATA LAKE\nvintage 2021"), &"title", CHALK],
		"cellar": [_t("CELLAR: DATA ONLY"), &"title", DARK],
		"poster_nonna": [_t("NONNA\nour first\nsysadmin\n\nshe never\nneeded a backup"), &"title", DARK],
		"poster_pisa": [_t("GREETINGS FROM\nPCI-E-SA\n\nit leans,\nbut it is up"), &"title", BLUE],
		"poster_uptime": [_t("99.9%\nUPTIME\n\n0.1% siesta"), &"title", DARK],
		"poster_delivery": [_t("CARRY IT YOURSELF\nAND SAVE 15%\n\nthe chef respects that"), &"title", Color("2f6b45")],
		"poster_stars": [_t("★★★☆☆\n\n\"Hot. Loud.\nCrispy.\"\n\nrack review"), &"title", RED],
		"camera": [_t("Mamma mia,\nyou are on camera"), &"title", DARK],
	}


static func _bliss() -> Dictionary:
	return {
		"hang_tier_a": [_t("HOBBY\nfor weekends"), &"title", LIGHT],
		"hang_tier_b": [_t("PRO\nfor invoices"), &"title", LIGHT],
		"hang_tier_c": [_t("INDUSTRIAL\nfor lawsuits"), &"title", LIGHT],
		"hang_aisle": [_t("AISLE 1: EVERYTHING"), &"title", LIGHT],
		"hang_paint": [_t("PAINT\nand consequences"), &"title", LIGHT],
		"hang_exit": [_t("TILL → EXIT → REGRET"), &"title", LIGHT],
		"show": [_t("TOOL OF THE MONTH\nthe axe is not included"), &"title", DARK],
		"finished": [_t("ASSEMBLED BY STAFF\n4 screws left over"), &"title", DARK],
		"paint": [_t("50 SHADES OF SERVER ROOM"), &"title", LIGHT],
		"tub": [_t("LIQUID COOLING\nhome edition, duck included"), &"title", BLUE],
		"lane_a": ["4", &"title", DARK],
		"lane_b": ["4", &"title", DARK],
		"lane_c": ["4", &"title", DARK],
		"wurst": [_t("BRATWURST AS A SERVICE"), &"title", LIGHT],
		"wurst_menu": [_t("Basic: sausage\nPro: sausage + bun\nEnterprise: call us"), &"body", CHALK],
		"lumber": [_t("WOOD, LOGS AND LOG FILES"), &"title", LIGHT],
		"saw": [_t("DAYS SINCE LAST ACCIDENT: 0.4\nsawdust is free, fingers are not"), &"title", DARK],
		"cement": [_t("HARDENED\nINFRASTRUCTURE"), &"title", DARK],
		"mixer": [_t("ANY COLOUR YOU LIKE\nit comes out beige"), &"title", BLUE],
		"poster_measure": [_t("MEASURE\nTWICE\n\nCUT ONCE\n\nBUY\nAGAIN"), &"title", DARK],
		"poster_pro": [_t("YOU DON'T\nNEED A\nPROFESSIONAL\n\nyou need\nthree trips\nto us"), &"title", Color("c4581f")],
		"poster_workshop": [_t("WORKSHOP: SATURDAY\nbuild your own rack\n\nSUNDAY\nfind your own rack"), &"title", BLUE],
		"camera": [_t("We watch you\nmeasure once"), &"title", DARK],
	}


static func _frostbyte() -> Dictionary:
	var out := {
		"show": [_t("COOLEST UNIT IN TOWN\nliterally"), &"title", LIGHT],
		"chest": [_t("FROZEN ASSETS"), &"title", LIGHT],
		"hang_cold": [_t("THINGS THAT BLOW"), &"title", LIGHT],
		"hang_igloo": [_t("PAY HERE BEFORE IT MELTS"), &"title", LIGHT],
		"fan": [_t("THE HURRICANE · hold on to your hat"), &"title", LIGHT],
		"cocoa": [_t("HOT COCOA\nemergency only"), &"title", RED],
		"cocoa_menu": [_t("hot\nhotter\nlawsuit\n\nno iced\ncocoa"), &"body", CHALK],
		"acs": [_t("NO TWO AGREE. THAT IS CALLED CONSENSUS."), &"title", LIGHT],
		"bin": [_t("SOFT TOYS & HARD FANS\nmind the bear"), &"title", BLUE],
		"cold_store": [_t("COLD STORAGE\nbackups of 2009"), &"title", DARK],
		"crates": [_t("FISH / FANS"), &"title", DARK],
		"thermostat": ["-18.0", &"mono", COLD],
		"do_not_touch": [_t("DO NOT TOUCH"), &"title", LIGHT],
		"poster_summer": [_t("SUMMER\nIS A\nCHOICE\n\na bad one"), &"title", DARK],
		"poster_bear": [_t("ALL OUR FANS\nLOVE US"), &"title", BLUE],
		"poster_quiet": [_t("ONLY 71 dB\n\n\"WHAT?\"\nsatisfied customer"), &"title", BLUE],
		"camera": [_t("Freeze!\nYou are on camera"), &"title", DARK],
	}
	for i in 9:
		out["ac_%d" % i] = ["%d°" % [16, 24, 18, 21, -4, 17, 30, 16, 19][i], &"mono", COLD]
	return out
