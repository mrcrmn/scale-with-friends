class_name Palette
## Farben und Materialien im Stil „Soft Toy Tech“: Pastell, matt, weicher Randlicht-Schimmer.

const GRASS := Color("a8d5a2")
const GRASS_DARK := Color("8fc49a")
const ROAD := Color("a3a1b8")
const ROAD_LINE := Color("f6f1e7")
const CREAM := Color("f3e3c7")
const CONCRETE := Color("d9d2c5")
const ROOF := Color("e8a598")
const WOOD := Color("d8a878")
const CARDBOARD := Color("d9b48f")
const TAPE := Color("f2d17a")
const RACK := Color("4a4e69")
const RACK_RAIL := Color("8a8fb0")
const SERVER := Color("6c7a9c")
const SERVER_FRONT := Color("9aa6c7")
const PCB := Color("74c69d")
const GPU := Color("5c5f7a")
const KOMBI := Color("8ec5e8")
const KOMBI_TRIM := Color("f6f1e7")
const GLASS := Color(0.75, 0.9, 1.0, 0.45)
const TIRE := Color("4d4a57")
const SHOP := Color("c7b8ea")
const SHOP_SIGN := Color("ffb4a2")
const ZONE := Color("ffe29a")
const LED_GREEN := Color("7dffb0")
const LED_YELLOW := Color("ffe066")
const LED_RED := Color("ff7b7b")
const SKY_TOP := Color("8ecdf0")
const SKY_HORIZON := Color("fde2c8")
const WHITE := Color("fbf8f2")
const INK := Color("3b3a4a")

## Blob-Farben in Beitrittsreihenfolge
const BLOBS: Array[Color] = [Color("ff9aa2"), Color("8fd8d2"), Color("b5a6f0"), Color("ffd28a")]

const TOOLS := {
	"akkuschrauber": Color("f2a65a"),
	"cuttermesser": Color("f7d774"),
	"antistatik_armband": Color("9ad0c2"),
}

static var _cache := {}


## Mattes Spielzeug-Material, gecacht pro Farbe.
static func mat(color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f" % [color.to_html(), glow]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.78
	m.metallic_specular = 0.3
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	m.rim_enabled = true
	m.rim = 0.35
	m.rim_tint = 0.6
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.1
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	_cache[key] = m
	return m


## Unbeleuchtetes Material für Markierungen und UI in 3D.
static func flat(color: Color) -> StandardMaterial3D:
	var key := "flat|%s" % color.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_cache[key] = m
	return m


static func blob(index: int) -> Color:
	return BLOBS[posmod(index, BLOBS.size())]
