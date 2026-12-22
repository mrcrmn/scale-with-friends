class_name PowerStationLook
extends RefCounted
## Farben und Zustände des Kraftwerks, ohne Nodes. Die Reihenfolge der Farben ist die Nummer im UV des
## Modells (COLORS in tools/blender/power_station_parts.py); test_power_station.gd vergleicht beide.

enum Lamp { NONE, LAMP, RED, GREEN, AMBER, BLUE, SCREEN, WINDOW, BEACON }
enum Wear { NONE, STONE, METAL, SOFT }
enum Pattern { NONE, BRICK, TILES, SLABS, SEAMS, LIFTS, PLANKS }

const CODES := 64
## Name, neu, verfallen, Rauheit, Metall, Alterung, Muster
const COLORS: Array[Array] = [
	["shell", Color("ded5bd"), Color("a39b87"), 0.9, 0.0, Wear.STONE, Pattern.LIFTS],
	["wall", Color("e2d9c0"), Color("b0a88c"), 0.9, 0.0, Wear.STONE, Pattern.NONE],
	["wainscot", Color("4f938b"), Color("5a7a70"), 0.55, 0.0, Wear.STONE, Pattern.NONE],
	["brick", Color("b5654a"), Color("8c5846"), 0.9, 0.0, Wear.STONE, Pattern.BRICK],
	["steel", Color("356f70"), Color("4c6660"), 0.5, 0.15, Wear.METAL, Pattern.NONE],
	["rail", Color("efb02c"), Color("b48a3e"), 0.5, 0.1, Wear.METAL, Pattern.NONE],
	["hot", Color("dd6c38"), Color("a4603f"), 0.45, 0.1, Wear.METAL, Pattern.NONE],
	["cold", Color("4289b4"), Color("557a88"), 0.45, 0.1, Wear.METAL, Pattern.NONE],
	["pipe", Color("cfd2d2"), Color("9b978a"), 0.35, 0.55, Wear.METAL, Pattern.NONE],
	["case", Color("e6dcc3"), Color("aaa288"), 0.45, 0.1, Wear.METAL, Pattern.NONE],
	["blue", Color("345d85"), Color("465a69"), 0.45, 0.15, Wear.METAL, Pattern.NONE],
	["dark", Color("3a3f4a"), Color("3d3a38"), 0.6, 0.2, Wear.METAL, Pattern.NONE],
	["floor", Color("aca99c"), Color("858172"), 0.6, 0.0, Wear.STONE, Pattern.SLABS],
	["line", Color("f0b731"), Color("a8905a"), 0.7, 0.0, Wear.STONE, Pattern.NONE],
	["lino", Color("b98f5c"), Color("8c7655"), 0.4, 0.0, Wear.STONE, Pattern.TILES],
	["wood", Color("9c6d44"), Color("7b6250"), 0.6, 0.0, Wear.SOFT, Pattern.PLANKS],
	["roof", Color("637a80"), Color("76695c"), 0.55, 0.3, Wear.METAL, Pattern.SEAMS],
	["red", Color("d5493a"), Color("a1604e"), 0.6, 0.0, Wear.METAL, Pattern.NONE],
	["white", Color("ece6d6"), Color("b9b19c"), 0.6, 0.0, Wear.STONE, Pattern.NONE],
	["tile", Color("c4e0da"), Color("8fa394"), 0.25, 0.0, Wear.STONE, Pattern.TILES],
	["ink", Color("26262f"), Color("32302f"), 0.7, 0.0, Wear.NONE, Pattern.NONE],
	["zinc", Color("a8b0b6"), Color("857b6e"), 0.4, 0.6, Wear.METAL, Pattern.NONE],
	["copper", Color("c1764c"), Color("6f9683"), 0.35, 0.7, Wear.METAL, Pattern.NONE],
	["cream", Color("e8d8b2"), Color("b3a47f"), 0.6, 0.0, Wear.METAL, Pattern.NONE],
	["brand_a", Color("4d9ee6"), Color("5f7f8f"), 0.6, 0.0, Wear.STONE, Pattern.NONE],
	["brand_b", Color("ffcc4d"), Color("b09a63"), 0.6, 0.0, Wear.STONE, Pattern.NONE],
	["leaf", Color("5c8a34"), Color("5c8a34"), 0.9, 0.0, Wear.SOFT, Pattern.NONE],
	["leaf_dark", Color("3d6a2e"), Color("3d6a2e"), 0.9, 0.0, Wear.SOFT, Pattern.NONE],
	["moss", Color("6b7f3d"), Color("6b7f3d"), 1.0, 0.0, Wear.SOFT, Pattern.NONE],
	["bark", Color("6f543d"), Color("6f543d"), 0.95, 0.0, Wear.SOFT, Pattern.NONE],
	["rust", Color("8e5136"), Color("8e5136"), 0.9, 0.2, Wear.METAL, Pattern.NONE],
	["rubble", Color("9c9482"), Color("8f8775"), 0.95, 0.0, Wear.SOFT, Pattern.NONE],
	["plank", Color("b98a58"), Color("8b7055"), 0.8, 0.0, Wear.SOFT, Pattern.PLANKS],
	["tarp", Color("2f63ad"), Color("4a6a92"), 0.5, 0.0, Wear.SOFT, Pattern.NONE],
	["crane", Color("f2a51d"), Color("b9863c"), 0.45, 0.1, Wear.METAL, Pattern.NONE],
	["orange", Color("ee6a22"), Color("b86a44"), 0.6, 0.0, Wear.SOFT, Pattern.NONE],
	["net", Color("7d9a86"), Color("7d9a86"), 0.95, 0.0, Wear.NONE, Pattern.NONE],
	["paper", Color("e9e1c8"), Color("cbbf9f"), 0.9, 0.0, Wear.SOFT, Pattern.NONE],
	["l_lamp", Color("fff0cf"), Color("a8a18d"), 0.4, 0.0, Wear.SOFT, Pattern.NONE, Lamp.LAMP],
	["l_red", Color("ff3a26"), Color("7c3a33"), 0.4, 0.0, Wear.SOFT, Pattern.NONE, Lamp.RED],
	["l_green", Color("4de67d"), Color("4a6b52"), 0.4, 0.0, Wear.SOFT, Pattern.NONE, Lamp.GREEN],
	["l_amber", Color("ffa12e"), Color("82663f"), 0.4, 0.0, Wear.SOFT, Pattern.NONE, Lamp.AMBER],
	["l_blue", Color("42a5ff"), Color("47617a"), 0.4, 0.0, Wear.SOFT, Pattern.NONE, Lamp.BLUE],
	["l_screen", Color("76dbc0"), Color("43584f"), 0.3, 0.0, Wear.SOFT, Pattern.NONE, Lamp.SCREEN],
	["l_window", Color("ffd27f"), Color("6b7169"), 0.35, 0.0, Wear.SOFT, Pattern.NONE, Lamp.WINDOW],
	["l_beacon", Color("ff2d1f"), Color("80403a"), 0.4, 0.0, Wear.SOFT, Pattern.NONE, Lamp.BEACON],
	["duck", Color("ffcb1a"), Color("d8b13c"), 0.35, 0.0, Wear.NONE, Pattern.NONE],
	["cloth", Color("b34a40"), Color("8d5a4d"), 0.95, 0.0, Wear.SOFT, Pattern.NONE],
	["mud", Color("6b5743"), Color("6b5743"), 1.0, 0.0, Wear.SOFT, Pattern.NONE],
]

## Bauabschnitte der Restaurierung: von, bis (Baufortschritt)
const STAGES := {
	&"yard": Vector2(0.02, 0.22), &"hall": Vector2(0.10, 0.45), &"reactor": Vector2(0.38, 0.68),
	&"towers": Vector2(0.55, 0.92), &"stack": Vector2(0.80, 0.98),
}
const CLEARED := 0.12              ## ab hier ist das Gestrüpp weg (die Reste schrumpfen vorher)
const REGLAZED := 0.36             ## neue Scheiben
const ROOFED := 0.26               ## Hallendach geschlossen
const DOMED := 0.52                ## Kuppel geschlossen
const REWIRED := 0.90              ## Leitungen zum Umspannwerk
const HANDOVER := 0.97             ## Kran, Gerüst und Container sind weg

## Wie schnell ein Regler seinem Ziel folgt (je Sekunde): herauf, herunter
const RATES := {
	"spin": Vector2(0.10, 0.07), "glow": Vector2(0.25, 0.8), "rods": Vector2(0.16, 2.4), "steam": Vector2(0.25, 0.25),
	"lamps": Vector2(1.2, 3.0), "screens": Vector2(0.8, 2.0), "alarm": Vector2(6.0, 1.0), "murk": Vector2(0.2, 0.2),
	"barrier": Vector2(0.5, 0.5), "flood": Vector2(0.6, 1.5), "beacon": Vector2(2.0, 2.0), "ruin": Vector2(0.3, 0.3), "jets": Vector2(3.0, 0.6),
}
const FRESH_RATE := 0.12


static func names() -> Array:
	return COLORS.map(func(c: Array) -> String: return c[0])


## Tabellen für den Shader: Farben neu und alt (linear), Oberfläche (Rauheit, Metall, Lampe, Alterung × 10 + Muster).
static func tables(brand_a := Color.TRANSPARENT, brand_b := Color.TRANSPARENT) -> Dictionary:
	var fresh := PackedVector3Array()
	var old := PackedVector3Array()
	var surface := PackedVector4Array()
	for i in CODES:
		var c: Array = COLORS[mini(i, COLORS.size() - 1)]
		var lamp: int = c[7] if c.size() > 7 else 0
		var tone: Color = c[1]
		if c[0] == "brand_a" and brand_a.a > 0.0:
			tone = brand_a
		elif c[0] == "brand_b" and brand_b.a > 0.0:
			tone = brand_b
		if String(c[0]).begins_with("leaf"):
			tone = Palette.leaf(tone)
		elif lamp == 0:
			tone = Palette.natural(tone)
		fresh.append(_linear(tone))
		old.append(_linear(tone if String(c[0]).begins_with("leaf") else c[2] as Color))
		surface.append(Vector4(c[3], c[4], lamp, int(c[5]) * 10 + int(c[6])))
	return {"fresh_color": fresh, "old_color": old, "surface": surface}


static func _linear(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b)


## Alle Regler zu einem Zustand. amount: Baufortschritt, Fortschritt des Hochfahrens, Leistung oder
## (Notabschaltung) wie frisch die Störung ist.
static func params(state: StringName, amount: float) -> Dictionary:
	var a := clampf(amount, 0.0, 1.0)
	var p := {
		"fresh": {}, "ruin": 0.0, "roofed": true, "domed": true, "glazed": true, "wired": true, "site": false, "build": 1.0,
		"lamps": 1.0, "screens": 1.0, "beacon": 1.0, "steam": 0.0, "spin": 0.0, "glow": 0.12, "rods": 0.0, "alarm": 0.0,
		"murk": 0.0, "barrier": 1.0, "flood": 1.0, "jets": 0.0, "music": &"",
	}
	for id: StringName in STAGES:
		p.fresh[id] = 1.0
	match state:
		&"ruin":
			p.merge({"ruin": 1.0, "roofed": false, "domed": false, "glazed": false, "wired": false, "build": 0.0, "lamps": 0.0,
				"screens": 0.0, "beacon": 0.0, "glow": 0.0, "murk": 1.0, "barrier": 0.45, "flood": 0.0}, true)
			for id: StringName in STAGES:
				p.fresh[id] = 0.0
		&"building":
			for id: StringName in STAGES:
				var s: Vector2 = STAGES[id]
				p.fresh[id] = clampf(inverse_lerp(s.x, s.y, a), 0.0, 1.0)
			p.merge({"ruin": clampf(1.0 - a / CLEARED, 0.0, 1.0), "roofed": a >= ROOFED, "domed": a >= DOMED, "glazed": a >= REGLAZED,
				"wired": a >= REWIRED, "site": a < HANDOVER, "build": a, "lamps": 0.8, "screens": smoothstep(0.7, 0.9, a), "beacon": 1.0,
				"glow": 0.0, "murk": clampf(1.0 - (a - 0.5) * 5.0, 0.0, 1.0), "flood": smoothstep(0.85, 0.97, a)}, true)
		&"starting":
			p.merge({"spin": 0.75 * smoothstep(0.15, 1.0, a), "glow": 0.12 + 0.4 * a, "rods": 0.6 * a, "steam": 0.6 * smoothstep(0.45, 1.0, a)}, true)
		&"running":
			p.merge({"spin": 0.75 + 0.25 * a, "glow": 0.4 + 0.6 * a, "rods": 0.45 + 0.55 * a, "steam": 0.45 + 0.55 * a}, true)
		&"fault":
			var hot := smoothstep(0.0, 0.08, a)
			p.merge({"lamps": lerpf(0.8, 0.3, hot), "alarm": hot, "jets": smoothstep(0.35, 0.7, a), "beacon": 1.0 + hot, "flood": 1.0 - 0.7 * hot,
				"glow": 0.1 + 0.12 * a}, true)
	return p


## Anzeigen am Pult, solange das Spiel keine eigenen Werte schickt.
static func dials(state: StringName, amount: float) -> Dictionary:
	match state:
		&"idle", &"building":
			return {&"heat": 0.08, &"pressure": 0.05, &"water": 0.5, &"power": 0.0}
		&"starting":
			return {&"heat": 0.1 + 0.42 * amount, &"pressure": 0.05 + 0.45 * amount, &"water": 0.5, &"power": 0.4 * smoothstep(0.5, 1.0, amount)}
		&"running":
			return {&"heat": 0.4 + 0.24 * amount, &"pressure": 0.42 + 0.2 * amount, &"water": 0.55, &"power": 0.12 + 0.6 * amount}
		&"fault":
			return {&"heat": 0.35 + 0.6 * amount, &"pressure": 0.2 + 0.7 * amount, &"water": 0.45 - 0.35 * amount, &"power": 0.0}
	return {&"heat": 0.0, &"pressure": 0.0, &"water": 0.0, &"power": 0.0}
