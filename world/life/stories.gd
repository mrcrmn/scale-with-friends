class_name Stories
extends RefCounted
## Die Geschichten hinter den Haustüren von Valley County. Jede gehört zu einem Bewohnertyp der Gärten
## (GardenPlan.TYPES), je Typ drei, damit Garten, Fassade, Fenster und Bewohner dasselbe erzählen.
## Household macht daraus einen Haushalt mit Tagesablauf, FacadePlan die Fassade, StoryPlan die Fenster.
##
## Eintrag: "type" Gartentyp, "name" Klingelschild, "card" Schild an der Tür, "line" die Geschichte in
## einem Satz, "day" [wach, geht, kommt, schläft] (geht = kommt: den ganzen Tag zu Hause),
## "walls"/"style" Farben und Art der Wand (0 Putz, 1 Schalung, 2 Klinker, 3 Schindeln), "roof",
## "door" Farbe von Tür und Läden, "down"/"up" Zimmer je Geschoss, "drapes" Vorhangarten,
## "cloth" ihre Farben, "sill" Dinge auf der Fensterbank, "seen" Gestalten im Fenster [Kachel, Art, von,
## bis], "people" Bewohner als Blobs [Farbe, was sie auf dem
## Kopf tragen (stories.glb), Größe, Haarfarbe], "acts" was sie wann draußen tun
## [Person, von, bis, Tätigkeit, Platz], "mood" wie gereizt sie auf das Brummen reagieren (0–1).

enum Room { LIVING, KITCHEN, BEDROOM, KIDS, STUDY, LIBRARY, JUNGLE, MUSIC, MOVING, RENO, RIG, HALL, OFFICE, MEETING, CAFE, STORE, ATTIC,
	SIGNALS, CATS, WORKSHOP }
enum Drape { NONE, CURTAINS, CAFE, LACE, BLIND, SLATS, FOIL, PLASTIC, BOARDS, SHUTTER, DRAWINGS, PILLOWS }
## Kacheln in rooms_cast: Gestalten und Dinge auf der Fensterbank
enum Cast { WALK, WALK2, WAVE, BINOCULARS, GUITAR, UPSET, WATERING, KID }
enum Sill { NONE = -1, PLANT, CACTUS, TULIPS, CAT_ORANGE, CAT_DARK, CAT_ASLEEP, BOOKS, CANDLES, ROUTER, TROPHY, DUCK, TELESCOPE, GOLDFISH, TEDDY, BOTTLES,
	GPU_SHRINE }
## Wie sich eine Gestalt im Zimmer bewegt
enum Move { STAND, PACE, SWAY }

const TABLE := {
	# --- Familien
	&"moving": {
		"type": &"family", "name": "The Boxleys", "card": "MOVING TOMORROW\n(since March)",
		"line": "The Boxleys have been moving out tomorrow since March.",
		"day": [7.0, 9.0, 16.5, 22.5], "walls": [Color("d9a45f"), Color("c98a5a")], "style": 0, "roof": Color("8c5a48"), "door": Color("3f7f8c"),
		"down": [Room.MOVING, Room.MOVING, Room.KITCHEN], "up": [Room.MOVING, Room.BEDROOM, Room.MOVING],
		"drapes": [Drape.NONE], "cloth": [Color("e6d3ae")], "sill": [Sill.NONE, Sill.TEDDY, Sill.NONE],
		"seen": [[Cast.WALK, Move.PACE, 17.0, 21.5]],
		"people": [[Color("c9935c"), [&"wear_tufts", &"wear_moustache"], 1.16, Color("4a3526")], [Color("9a7fa8"), [&"wear_ponytail"], 1.08, Color("a8502e")]],
		"acts": [[0, 9.0, 12.4, &"carry", &"cartons"], [1, 14.0, 17.6, &"carry", &"cartons"], [0, 17.8, 20.2, &"stand", &"lawn"]], "mood": 0.2,
	},
	&"xmas": {
		"type": &"family", "name": "The Yuletides", "card": "HO HO\nHOLD ON",
		"line": "The Yuletides will take the Christmas lights down next weekend. It is June.",
		"day": [7.2, 8.5, 16.0, 22.8], "walls": [Color("b4483f"), Color("3f7a58")], "style": 1, "roof": Color("5b5f66"), "door": Color("2f6b4a"),
		"down": [Room.LIVING, Room.KITCHEN, Room.LIVING], "up": [Room.KIDS, Room.BEDROOM, Room.KIDS],
		"drapes": [Drape.CURTAINS, Drape.CAFE], "cloth": [Color("c23b3b"), Color("e9dcc0")], "sill": [Sill.CANDLES, Sill.CANDLES, Sill.TEDDY],
		"seen": [[Cast.WAVE, Move.STAND, 18.0, 21.0], [Cast.KID, Move.PACE, 16.5, 20.0]],
		"people": [[Color("8fae7c"), [&"wear_santa"], 1.14, Color("ebe7de")]],
		"acts": [[0, 10.0, 13.0, &"stand", &"snowman"], [0, 15.0, 19.0, &"sit", &"porch"]], "mood": 0.2,
	},
	&"kids": {
		"type": &"family", "name": "The Hurlys (all 7)", "card": "BEWARE OF\nCHILDREN",
		"line": "Seven Hurlys live here, and one of them is escaping through the window.",
		"day": [6.2, 7.8, 14.5, 22.0], "walls": [Color("e2b23c"), Color("4f94a8")], "style": 0, "roof": Color("a8503c"), "door": Color("cf5a40"),
		"down": [Room.KITCHEN, Room.KIDS, Room.LIVING], "up": [Room.KIDS, Room.KIDS, Room.BEDROOM],
		"drapes": [Drape.DRAWINGS, Drape.NONE, Drape.DRAWINGS, Drape.CURTAINS], "cloth": [Color("e8894a"), Color("5fa0b8")],
		"sill": [Sill.TEDDY, Sill.DUCK, Sill.GOLDFISH, Sill.NONE],
		"seen": [[Cast.KID, Move.PACE, 6.5, 20.5], [Cast.KID, Move.SWAY, 15.0, 20.2]],
		"people": [[Color("d98a6a"), [&"wear_pigtails"], 0.78, Color("a8502e")], [Color("7ba3a0"), [&"wear_bun", &"wear_glasses"], 1.12, Color("4a3526")], [Color("c9b04f"), [&"wear_wild"], 0.7, Color("d9b25e")]],
		"acts": [[0, 9.0, 12.0, &"jump", &"lawn"], [2, 9.2, 12.2, &"jump", &"lawn2"], [0, 14.6, 19.6, &"jump", &"lawn"], [2, 15.0, 19.2, &"jump", &"lawn2"],
			[1, 16.0, 19.0, &"stand", &"door"]], "mood": 0.35,
	},
	# --- Gartenfreunde
	&"hedge": {
		"type": &"gardener", "name": "Edgar & Edna Trimble", "card": "WE SEE\nEVERYTHING",
		"line": "Edgar trims the hedge with nail scissors while Edna reports on the street.",
		"day": [5.8, 5.8, 5.8, 21.8], "walls": [Color("e8e0cc"), Color("d5dcc4")], "style": 0, "roof": Color("7d4a3e"), "door": Color("2f6248"),
		"down": [Room.LIVING, Room.KITCHEN, Room.LIBRARY], "up": [Room.BEDROOM, Room.STUDY, Room.BEDROOM],
		"drapes": [Drape.LACE], "cloth": [Color("f4f0e6")], "sill": [Sill.TULIPS, Sill.PLANT, Sill.TULIPS],
		"seen": [[Cast.BINOCULARS, Move.STAND, 7.0, 12.0], [Cast.BINOCULARS, Move.STAND, 13.0, 21.6]],
		"people": [[Color("a9b98a"), [&"wear_straw", &"wear_moustache"], 1.1, Color("c9c5bc")], [Color("c3a0ae"), [&"wear_bun", &"wear_glasses"], 1.06, Color("c9c5bc")]],
		"acts": [[0, 7.0, 11.5, &"trim", &"topiary"], [0, 14.0, 17.0, &"water", &"topiary"], [1, 9.0, 12.0, &"sit", &"porch"], [1, 14.5, 21.0, &"sit", &"porch"],
			[0, 17.5, 20.0, &"sit", &"porch2"]], "mood": 0.9,
	},
	&"ivy": {
		"type": &"gardener", "name": "Fern Overgrove", "card": "PLEASE WATER\nTHE HOUSE",
		"line": "Fern stopped fighting the ivy. The ivy has not stopped.",
		"day": [6.5, 6.5, 6.5, 23.0], "walls": [Color("c9b089"), Color("b89a78")], "style": 2, "roof": Color("6d5a4c"), "door": Color("6a4a7c"),
		"down": [Room.JUNGLE, Room.JUNGLE, Room.KITCHEN], "up": [Room.JUNGLE, Room.BEDROOM, Room.JUNGLE],
		"drapes": [Drape.NONE], "cloth": [Color("8fae7c")], "sill": [Sill.PLANT, Sill.CACTUS, Sill.PLANT, Sill.TULIPS],
		"seen": [[Cast.WATERING, Move.PACE, 8.0, 11.0], [Cast.WATERING, Move.STAND, 18.0, 22.0]],
		"people": [[Color("8f9f5e"), [&"wear_straw", &"wear_beard"], 1.13, Color("a8502e")]],
		"acts": [[0, 8.0, 12.5, &"water", &"wall"], [0, 15.0, 19.5, &"water", &"lawn"]], "mood": 0.4,
	},
	&"cats": {
		"type": &"gardener", "name": "Tabitha Purrcell + 11", "card": "11 CATS\n0 VACANCIES",
		"line": "Eleven cats live here. They allow Tabitha to stay.",
		"day": [7.5, 7.5, 7.5, 23.2], "walls": [Color("c06a72"), Color("7e8fb5")], "style": 3, "roof": Color("59617a"), "door": Color("e0b04a"),
		"down": [Room.CATS, Room.KITCHEN, Room.CATS], "up": [Room.CATS, Room.BEDROOM, Room.CATS],
		"drapes": [Drape.CAFE, Drape.NONE], "cloth": [Color("e8c7b0"), Color("d8b45a")], "sill": [Sill.CAT_ORANGE, Sill.CAT_DARK, Sill.CAT_ASLEEP],
		"seen": [[Cast.WAVE, Move.STAND, 17.0, 22.0]],
		"people": [[Color("b58ea6"), [&"wear_curls", &"wear_glasses"], 1.1, Color("a8502e")]],
		"acts": [[0, 9.0, 11.5, &"sit", &"porch"], [0, 16.0, 22.5, &"sit", &"porch"]], "mood": 0.6,
	},
	# --- Grillfans
	&"smoker": {
		"type": &"griller", "name": "Buck & Brenda Brisket", "card": "LOW & SLOW\n(so is Buck)",
		"line": "Buck started this brisket in 2021. It is nearly ready.",
		"day": [8.0, 8.0, 8.0, 23.5], "walls": [Color("8a5a3c"), Color("9c6e48")], "style": 1, "roof": Color("4e4a48"), "door": Color("b03a2e"),
		"down": [Room.LIVING, Room.KITCHEN, Room.LIVING], "up": [Room.BEDROOM, Room.STUDY, Room.BEDROOM],
		"drapes": [Drape.CAFE, Drape.BLIND], "cloth": [Color("b8463a"), Color("d9b56a")], "sill": [Sill.BOTTLES, Sill.TROPHY, Sill.BOTTLES],
		"seen": [[Cast.WALK, Move.PACE, 19.0, 23.0]],
		"people": [[Color("c4785a"), [&"wear_bandana", &"wear_moustache"], 1.2, Color("7c2c2a")], [Color("d0a25e"), [&"wear_ponytail"], 1.12, Color("2c2830")]],
		"acts": [[0, 9.0, 13.5, &"grill", &"smoker"], [0, 15.0, 21.0, &"grill", &"smoker"], [1, 16.0, 20.5, &"sit", &"porch"]], "mood": 0.1,
	},
	&"surfer": {
		"type": &"griller", "name": "Kai Drywell", "card": "GONE SURFING\n(next ocean: 412 km)",
		"line": "Kai surfs every day. The ocean is 412 km away.",
		"day": [10.0, 10.0, 10.0, 1.0], "walls": [Color("3f97a0"), Color("d98f4e")], "style": 1, "roof": Color("c9b48a"), "door": Color("e6a03c"),
		"down": [Room.LIVING, Room.KITCHEN, Room.LIVING], "up": [Room.BEDROOM, Room.LIVING, Room.BEDROOM],
		"drapes": [Drape.BLIND, Drape.NONE], "cloth": [Color("e9a94c"), Color("4aa0a8")], "sill": [Sill.CACTUS, Sill.DUCK, Sill.BOTTLES],
		"seen": [[Cast.WALK, Move.SWAY, 20.0, 24.0]],
		"people": [[Color("d9b06a"), [&"wear_curls", &"wear_shades"], 1.15, Color("d9b25e")]],
		"acts": [[0, 11.0, 14.0, &"surf", &"lawn"], [0, 15.0, 23.5, &"sit", &"porch"]], "mood": 0.0,
	},
	&"band": {
		"type": &"griller", "name": "Feedback Loop (band)", "card": "BAND PRACTICE\nALWAYS",
		"line": "Feedback Loop knows three chords and rehearses all of them until midnight.",
		"day": [11.0, 11.0, 11.0, 2.0], "walls": [Color("6a4a86"), Color("40567e")], "style": 0, "roof": Color("3f3c4a"), "door": Color("d9983a"),
		"down": [Room.MUSIC, Room.KITCHEN, Room.MUSIC], "up": [Room.MUSIC, Room.BEDROOM, Room.LIVING],
		"drapes": [Drape.NONE, Drape.CURTAINS], "cloth": [Color("8a3f5c"), Color("3c3a55")], "sill": [Sill.BOTTLES, Sill.NONE, Sill.TROPHY],
		"seen": [[Cast.GUITAR, Move.SWAY, 17.0, 24.0], [Cast.GUITAR, Move.SWAY, 14.0, 23.5]],
		"people": [[Color("a86a9c"), [&"wear_mohawk"], 1.15, Color("2c2830")], [Color("6f8fb0"), [&"wear_bandana", &"wear_shades"], 1.12, Color("2c2830")]],
		"acts": [[0, 12.0, 16.0, &"guitar", &"amps"], [0, 17.0, 22.5, &"guitar", &"amps"], [1, 17.5, 22.0, &"jump", &"lawn"]], "mood": 0.0,
	},
	# --- Bastler
	&"renovator": {
		"type": &"tinkerer", "name": "Randy Halfway", "card": "DONE BY FRIDAY\n(2019)",
		"line": "Randy has been finishing the house by Friday since 2019.",
		"day": [6.5, 6.5, 6.5, 23.6], "walls": [Color("cbb48e"), Color("c4a98c")], "fresh": Color("3f8f8a"), "style": 0, "roof": Color("9a5444"),
		"door": Color("8a6a4c"),
		"down": [Room.RENO, Room.RENO, Room.KITCHEN], "up": [Room.RENO, Room.BEDROOM, Room.RENO],
		"drapes": [Drape.PLASTIC, Drape.NONE, Drape.BOARDS], "cloth": [Color("d9b54a"), Color("a9825a")], "sill": [Sill.NONE],
		"seen": [[Cast.WALK, Move.PACE, 18.0, 23.4]],
		"people": [[Color("b9a27c"), [&"wear_hardhat", &"wear_moustache"], 1.16, Color("4a3526")]],
		"acts": [[0, 7.5, 12.0, &"paint", &"scaffold"], [0, 13.0, 18.0, &"paint", &"scaffold"], [0, 18.4, 20.4, &"stand", &"lawn"]], "mood": 0.3,
	},
	&"inventor": {
		"type": &"tinkerer", "name": "Dr. Ohma Wattson", "card": "DO NOT RING\n(seriously)",
		"line": "Dr. Wattson's doorbell is 40,000 volts. The mail is delivered from a distance.",
		"day": [9.0, 9.0, 9.0, 3.0], "walls": [Color("a4513c"), Color("8f6a4c")], "style": 2, "roof": Color("3f5a5c"), "door": Color("b87a3c"),
		"down": [Room.WORKSHOP, Room.STUDY, Room.LIBRARY], "up": [Room.STUDY, Room.WORKSHOP, Room.BEDROOM],
		"drapes": [Drape.NONE, Drape.SLATS], "cloth": [Color("b08a52"), Color("6d7a6a")], "sill": [Sill.BOTTLES, Sill.TELESCOPE, Sill.BOOKS],
		"seen": [[Cast.WALK, Move.PACE, 19.0, 2.8], [Cast.WAVE, Move.SWAY, 20.0, 23.0]],
		"people": [[Color("b8b39c"), [&"wear_wild", &"wear_goggles", &"wear_moustache"], 1.13, Color("ebe7de")]],
		"acts": [[0, 11.0, 15.0, &"tinker", &"rig"], [0, 16.0, 19.5, &"tinker", &"rig"]], "mood": 0.0,
	},
	&"boat": {
		"type": &"tinkerer", "name": "Captain Norbert Landlock", "card": "MEASURE TWICE\n(I did not)",
		"line": "Norbert built a boat in the living room. Then he measured the door.",
		"day": [6.0, 6.0, 6.0, 22.0], "walls": [Color("5f7f9c"), Color("d6cfc0")], "style": 1, "roof": Color("44506a"), "door": Color("c84f3c"),
		"down": [Room.WORKSHOP, Room.KITCHEN, Room.WORKSHOP], "up": [Room.BEDROOM, Room.LIBRARY, Room.BEDROOM],
		"drapes": [Drape.CAFE, Drape.BLIND], "cloth": [Color("e6dcc6"), Color("4f6f9c")], "sill": [Sill.GOLDFISH, Sill.TELESCOPE, Sill.DUCK],
		"seen": [[Cast.BINOCULARS, Move.STAND, 18.0, 21.8]],
		"people": [[Color("8ea2b4"), [&"wear_captain", &"wear_beard"], 1.17, Color("c9c5bc")]],
		"acts": [[0, 8.0, 12.0, &"tinker", &"boat"], [0, 14.0, 21.4, &"stand", &"boat"]], "mood": 0.4,
	},
	# --- Technikfans
	&"startup": {
		"type": &"techie", "name": "TOASTR.AI (stealth)", "card": "PIVOTING\nback in 5 min",
		"line": "Toastr.ai burned 4 million and one toast. The founders still live in the office.",
		"day": [10.0, 10.0, 10.0, 3.5], "walls": [Color("dcd8cc"), Color("b9c4c8")], "style": 0, "roof": Color("52565e"), "door": Color("e0713c"),
		"down": [Room.OFFICE, Room.MEETING, Room.OFFICE], "up": [Room.MEETING, Room.BEDROOM, Room.OFFICE],
		"drapes": [Drape.SLATS, Drape.NONE], "cloth": [Color("cfd2d2")], "sill": [Sill.ROUTER, Sill.TROPHY, Sill.DUCK],
		"seen": [[Cast.WALK, Move.PACE, 11.0, 3.0], [Cast.WALK, Move.PACE, 20.0, 1.0]],
		"people": [[Color("8f9fb8"), [&"wear_bun", &"wear_beard"], 1.12, Color("4a3526")], [Color("d59a72"), [&"wear_ponytail", &"wear_glasses"], 1.08, Color("2c2830")]],
		"acts": [[0, 12.0, 14.5, &"phone", &"lawn"], [1, 16.0, 18.5, &"phone", &"lawn2"], [0, 16.5, 20.0, &"phone", &"door"]], "mood": 0.1,
	},
	&"miner": {
		"type": &"techie", "name": "Chad Hashwell", "card": "NOT MINING.\nIT'S ART.",
		"line": "Chad heats the house with graphics cards and calls it a portfolio.",
		"day": [12.0, 12.0, 12.0, 5.0], "walls": [Color("46505c"), Color("5c5670")], "style": 0, "roof": Color("33363f"), "door": Color("46b0c8"),
		"down": [Room.RIG, Room.KITCHEN, Room.RIG], "up": [Room.RIG, Room.BEDROOM, Room.RIG],
		"drapes": [Drape.NONE, Drape.BLIND], "cloth": [Color("30343f"), Color("3f4a5c")], "sill": [Sill.GPU_SHRINE, Sill.ROUTER, Sill.NONE],
		"seen": [[Cast.WALK, Move.PACE, 14.0, 4.5]],
		"people": [[Color("7f8f9c"), [&"wear_tufts", &"wear_shades"], 1.15, Color("2c2830")]],
		"acts": [[0, 14.0, 16.5, &"tinker", &"fans"], [0, 18.0, 20.5, &"phone", &"lawn"]], "mood": 0.0,
	},
	&"signals": {
		"type": &"techie", "name": "A. Nonymous", "card": "I KNOW WHAT\nYOUR FRIDGE SAID",
		"line": "A. Nonymous listens to every fridge in the valley. The fridges are in on it.",
		"day": [13.0, 13.0, 13.0, 6.0], "walls": [Color("7d8a62"), Color("8c8470")], "style": 1, "roof": Color("4f564a"), "door": Color("54604a"),
		"down": [Room.SIGNALS, Room.KITCHEN, Room.SIGNALS], "up": [Room.SIGNALS, Room.SIGNALS, Room.BEDROOM],
		"drapes": [Drape.FOIL, Drape.FOIL, Drape.SLATS], "cloth": [Color("a9a08a")], "sill": [Sill.TELESCOPE, Sill.ROUTER, Sill.NONE],
		"seen": [[Cast.BINOCULARS, Move.STAND, 13.0, 5.5]],
		"people": [[Color("9c9a7c"), [&"wear_foil", &"wear_glasses"], 1.12, Color("4a3526")]],
		"acts": [[0, 15.0, 19.0, &"listen", &"lawn"]], "mood": 0.7,
	},
	# --- Ruhesuchende
	&"nightshift": {
		"type": &"quiet", "name": "Mort Nightingale", "card": "DAY SLEEPER\nshh",
		"line": "Mort works nights and sleeps days, or he would, if anyone let him.",
		"day": [17.0, 21.2, 6.4, 8.0], "walls": [Color("5a6a8c"), Color("6a6384")], "style": 3, "roof": Color("363c52"), "door": Color("d8c27a"),
		"down": [Room.LIVING, Room.KITCHEN, Room.LIBRARY], "up": [Room.BEDROOM, Room.BEDROOM, Room.STUDY],
		"drapes": [Drape.SHUTTER], "cloth": [Color("b4b2ac"), Color("9aa0ac")], "sill": [Sill.PLANT, Sill.BOOKS, Sill.NONE],
		"seen": [[Cast.WALK, Move.PACE, 17.5, 21.0]],
		"people": [[Color("8488a8"), [&"wear_nightcap"], 1.13, Color("2c2830")]],
		"acts": [[0, 6.4, 7.2, &"stand", &"door"], [0, 18.0, 20.6, &"sit", &"porch"]], "mood": 1.0,
	},
	&"grumbler": {
		"type": &"quiet", "name": "H. Grumbel", "card": "NO.",
		"line": "Mr. Grumbel has forbidden everything, including this sentence.",
		"day": [6.0, 6.0, 6.0, 22.0], "walls": [Color("a8a08e"), Color("9a9488")], "style": 0, "roof": Color("5c5650"), "door": Color("5a4c42"),
		"down": [Room.LIBRARY, Room.KITCHEN, Room.LIVING], "up": [Room.BEDROOM, Room.STUDY, Room.BEDROOM],
		"drapes": [Drape.SLATS, Drape.LACE], "cloth": [Color("c9c2b0"), Color("e0dac8")], "sill": [Sill.CACTUS, Sill.CACTUS, Sill.NONE],
		"seen": [[Cast.UPSET, Move.STAND, 6.5, 12.0], [Cast.BINOCULARS, Move.STAND, 12.5, 21.5]],
		"people": [[Color("a39c90"), [&"wear_tufts", &"wear_moustache"], 1.14, Color("c9c5bc")]],
		"acts": [[0, 8.0, 12.0, &"grump", &"lawn"], [0, 14.0, 21.4, &"grump", &"door"]], "mood": 1.0,
	},
	&"holiday": {
		"type": &"quiet", "name": "The Wanderleys", "card": "BACK IN 2 WEEKS\n(dated: April)",
		"line": "The Wanderleys are away. Only the timer switch keeps up appearances, at 19:00 sharp.",
		"day": [0.0, 0.0, 0.0, 0.0], "walls": [Color("cf8f6a"), Color("c9a03f")], "style": 0, "roof": Color("7a5a6a"), "door": Color("4a6a8c"),
		"down": [Room.LIVING, Room.KITCHEN, Room.LIBRARY], "up": [Room.BEDROOM, Room.STUDY, Room.BEDROOM],
		"drapes": [Drape.CURTAINS, Drape.BLIND], "cloth": [Color("d8c49c"), Color("8fa0a8")], "sill": [Sill.NONE, Sill.CACTUS, Sill.NONE],
		"seen": [], "people": [], "acts": [], "mood": 0.0,
	},
}

## Doris wohnt in Nr. 42 neben der Garage: Das Haus gehört zu garage.glb, die Fenster kommen von hier.
const DORIS := {
	"type": &"quiet", "name": "Doris", "card": "WE HAVE TEA",
	"line": "Doris has tea, a group chat and a cat that has not slept since Tuesday.",
	"day": [6.0, 6.0, 6.0, 22.4], "door": Color("c9695a"),
	"down": [Room.LIVING, Room.KITCHEN], "up": [Room.BEDROOM, Room.LIBRARY, Room.STUDY],
	"drapes": [Drape.LACE, Drape.CURTAINS], "cloth": [Color("f0e6d4"), Color("c98a7c")], "sill": [Sill.CAT_ORANGE, Sill.TULIPS, Sill.PLANT, Sill.BOOKS],
	"seen": [[Cast.BINOCULARS, Move.STAND, 7.0, 21.8]],
	"people": [[Color("c9a7b4"), [&"wear_curlers", &"wear_glasses"], 1.1, Color("c9c5bc")]],
	"acts": [], "mood": 1.0,
}

## Mieter der Bürohäuser, von unten nach oben
const TENANTS: Array[String] = ["Synergy Dynamics", "Vibe Check Labs", "Prompt & Partners", "Blockchain Bakery", "Agile Yoga LLC", "Moat Consulting",
	"Disrupt Dental", "PivotPoint", "Deck Doctors", "Hallucinate Inc.", "KPI & Sons", "Toastr.ai (vacated)"]


static func of_type(type: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in TABLE:
		if TABLE[id].type == type:
			out.append(id)
	return out


static func get_story(id: StringName) -> Dictionary:
	return DORIS if id == &"doris" else TABLE[id]
