class_name WorldBake
extends RefCounted
## Vorberechnetes für den Aufbau der Welt. Straßennetze, Natur und die Plätze der Deko folgen nur aus der
## Karte und festen Seeds, kommen also bei jedem Start gleich heraus. tools/build_world.gd rechnet sie einmal
## und legt sie in FILE ab; die Welt liest sie nur noch.
##
## Wer etwas ablegen will, ruft plan() oder nets() auf und gibt die Rechnung mit. Außerhalb der Welt (Tests,
## Werkzeuge) wird immer gerechnet.
##
## Gegen veraltete Daten: Startet das Projekt aus den Quellen und passt der Stempel in STAMP nicht mehr zu den
## Skripten in SOURCES, rechnet die Welt wie früher selbst. tools/check.sh rechnet zusätzlich alles nach und
## vergleicht den Inhalt, denn ein fertiges Spiel verlässt sich auf die Datei.

enum Mode { OFF, USE, RECORD }

const FILE := "res://world/bake/world.res"
const STAMP := "res://world/bake/world.stamp"
const TOOL := "$GODOT --headless --path . -s tools/build_world.gd"
## Woraus die Daten entstehen: ganze Ordner, sonst einzelne Dateien
const SOURCES: Array[String] = ["res://world/terrain/", "res://world/ground/", "res://world/variants/", "res://data/variants/",
	"res://world/bake/", "res://core/palette.gd", "res://world/road_builder.gd", "res://world/road_structures.gd",
	"res://world/landmarks.gd", "res://world/water.gd",
	"res://world/decor/decor.gd", "res://world/decor/decor_spots.gd", "res://world/decor/city_plan.gd",
	"res://world/decor/country_plan.gd", "res://world/decor/country_decor.gd", "res://world/decor/garden_plan.gd",
	"res://world/decor/industry_plan.gd", "res://world/decor/parking_plan.gd", "res://world/decor/shops_plan.gd",
	"res://world/decor/outdoor_plan.gd", "res://world/decor/walls_plan.gd", "res://world/decor/yard_plan.gd",
	"res://world/decor/backs_plan.gd", "res://world/renewables/renewables_plan.gd", "res://world/renewables/solar_line_plan.gd",
	"res://world/renewables/dc_battery_plan.gd"]

static var mode := Mode.OFF
static var _parts := {}          ## wie BakedWorld.parts


## Vor dem Aufbau der Welt. Zeichnet das Werkzeug gerade auf, bleibt es dabei.
static func open() -> void:
	if mode == Mode.RECORD or not ResourceLoader.exists(FILE):
		return
	if OS.has_feature("editor") and read_stamp() != stamp():
		print("WORLD Vorberechnetes passt nicht mehr zum Code, rechne selbst. Neu erzeugen: %s" % TOOL)
		return
	use((load(FILE) as BakedWorld).parts)


static func use(parts: Dictionary) -> void:
	_parts = parts
	mode = Mode.USE


## Nach dem Aufbau.
static func close() -> void:
	if mode == Mode.USE:
		mode = Mode.OFF
		_parts = {}


## Alles rechnen und aufheben, bis stop_recording() es herausgibt.
static func record() -> void:
	mode = Mode.RECORD
	_parts = {}


static func stop_recording() -> Dictionary:
	var out := _parts
	mode = Mode.OFF
	_parts = {}
	return out


## Füllt fields von target: aus der Datei oder mit work. Was die Rechnung in spots belegt, kommt auch aus der
## Datei wieder an seinen Platz.
static func plan(key: String, target: Object, fields: Array[StringName], work: Callable, spots: DecorSpots = null) -> void:
	if mode == Mode.USE and _parts.has(key):
		var saved: Array = unpack(_parts[key])
		_thaw(saved[0])
		for i in fields.size():
			target.set(fields[i], saved[0][i])
		if spots:
			spots.add_places(saved[1])
		return
	var before := spots.count_places() if spots and mode == Mode.RECORD else []
	work.call()
	if mode == Mode.RECORD:
		var values := fields.map(func(f: StringName) -> Variant: return target.get(f))
		_parts[key] = pack([values, spots.places_since(before) if spots else []])


## Netze für Boden und Markierungen: aus der Datei oder aus work (func() -> Array[GroundMesh]).
static func nets(key: String, work: Callable) -> Array[GroundMesh]:
	var out: Array[GroundMesh] = []
	if mode == Mode.USE and _parts.has(key):
		for fields: Array in unpack(_parts[key]):
			out.append(GroundMesh.of(fields))
		return out
	out = work.call()
	if mode == Mode.RECORD:
		_parts[key] = pack(out.map(func(g: GroundMesh) -> Array: return g.fields()))
	return out


# --- Packen -----------------------------------------------------------------------------------

static func pack(value: Variant) -> Array:
	var raw := var_to_bytes(_freeze(value))
	return [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD)]


static func unpack(part: Array) -> Variant:
	BuildPulse.beat()
	return bytes_to_var((part[1] as PackedByteArray).decompress(part[0], FileAccess.COMPRESSION_ZSTD))


## Kopie ohne Objekte. Ablegen lassen sich, jeweils nur unter diesem Namen im Eintrag, siehe _thaw():
## „form“ (VariantForm) als [Familie, Nummer], „data“ (Resource mit eigener Datei) als [Pfad] und „track“
## (CountryPlan.Track) als seine Felder.
static func _freeze(value: Variant) -> Variant:
	if value is Dictionary or value is Array:
		var out: Variant = value.duplicate()
		for k: Variant in value if value is Dictionary else range(value.size()):
			out[k] = _freeze(value[k])
		return out
	if value is VariantForm:
		for id: StringName in Variants.ids():
			var at := Variants.family(id).forms.find(value)
			if at >= 0:
				return [id, at]
	elif value is CountryPlan.Track:
		return value.fields()
	elif value is Resource and value.resource_path.get_extension() in ["tres", "res"]:
		return [value.resource_path]
	if value is Object or value is Callable:
		push_error("WorldBake: %s lässt sich nicht ablegen" % value)
		return null
	return value


static func _thaw(value: Variant) -> void:
	if value is Dictionary:
		for k: Variant in value:
			var v: Variant = value[k]
			if v is Dictionary:
				_thaw(v)
			elif v is Array:
				match str(k):
					"form":
						value[k] = Variants.family(v[0]).forms[v[1]]
					"data":
						value[k] = load(v[0])
					"track":
						value[k] = CountryPlan.Track.of(v)
					_:
						_thaw(v)
	elif value.get_typed_builtin() in [TYPE_NIL, TYPE_DICTIONARY, TYPE_ARRAY]:
		for v: Variant in value:
			if v is Dictionary or v is Array:
				_thaw(v)


# --- Stempel ----------------------------------------------------------------------------------

static func read_stamp() -> String:
	return FileAccess.get_file_as_string(STAMP).strip_edges() if FileAccess.file_exists(STAMP) else ""


## Prüfsumme über den Inhalt aller SOURCES.
static func stamp() -> String:
	var sums := ""
	for source in SOURCES:
		for path in _files(source):
			sums += FileAccess.get_md5(path)
	return sums.md5_text()


static func _files(source: String) -> Array[String]:
	if not source.ends_with("/"):
		return [source]
	var out: Array[String] = []
	for f in DirAccess.get_files_at(source):
		if f.ends_with(".gd") or f.ends_with(".tres"):
			out.append(source + f)
	out.sort()
	return out
