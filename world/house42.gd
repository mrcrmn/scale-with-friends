class_name House42
extends Node3D
## Erdgeschoss von Nr. 42: die WG, in der die ganze Lobby schläft. Doris hat es möbliert vermietet und
## wohnt oben. Hülle und Dach gehören zu garage.glb; hier stehen Innenräume, Türen, Lampen, Texte und
## Kollision. Grundriss: HousePlan, Modell: tools/blender/build_house42.py, Netz: HouseSync.
##
## Zustand (state): je Tür aus HousePlan.DOORS ein Bit (offen), danach je Zimmer aus LIT eines (Licht).

const DORIS := "doris"                  ## ihr Schlüssel bei den Gesprächen (TalkSync)
const FILE := "house42.glb"
const POLL := 0.25
const READ := 9.0                        ## bis hier Texte (m)
const ROOM_PARTS := {&"hall": &"Hall", &"living": &"Living", &"kitchen": &"Kitchen", &"bath": &"Bath", &"guest": &"Guest", &"kids": &"Kids"}
const START := 0b000111_0110             ## Zimmertüren offen, Bad und Haustür zu; Licht in Flur, Wohnzimmer, Küche
const LAMP_COLOR := Color("ffd9a8")
const SHADE_GLOW := 1.5
const FROST_GLOW := 0.7
const AMBIENT := Vector2(0.10, 0.44)     ## Grundlicht nachts und am Tag
const LAYER := 11                        ## Zeichenebene des ersten Zimmers (Schatten nur im eigenen)
## Zusätzliche Zeichenebene für alles, was im Lampenlicht der WG Schatten wirft: Wände, Türen und wer
## drinnen steht. Ohne sie zeichnet jede Lampe Garage, Garten und Wiese in ihrer Reichweite mit.
const SHADE_LAYER := 17
## Doris' Katze: ab dieser Stunde liegt sie dort [Stunde, Ort, Drehung in Grad]
const CAT := [[0.0, Vector3(-1.42, 0.62, -2.95), 200.0], [6.5, Vector3(0.62, 0.1, -2.2), -60.0], [8.0, Vector3(-3.79, 0.53, 0.94), 75.0],
	[14.0, Vector3(-2.52, 0.79, 4.56), 160.0], [18.5, Vector3(-1.62, 0.108, 0.62), 30.0]]
const CAT_COLOR := Color("6d6873")        ## grau; die rote auf der Gartenbank ist die Schwester
## Uhren: [Mitte des Zifferblatts, Drehung in Grad, Länge Stunden- und Minutenzeiger, geht vor (Minuten)]
const CLOCKS := [[Vector3(-0.798, 1.8, -0.55), 90.0, 0.085, 0.13, 4.0], [Vector3(2.68, 1.98, 1.459), 0.0, 0.065, 0.098, 0.0]]

static var _shades := {}                 ## Name → [aus, an]

var state := 0
var seen := true                         ## echte Zimmer sichtbar? Sonst zeigen die Fenster HousePanes
var doors: Array[HouseDoor] = []
var _knocks := 0
var _inside := Node3D.new()              ## alles, was man nur aus der Nähe zeichnet
var _plug: MeshInstance3D
var _lamps := {}                         ## Zimmer → {"light", "mesh", "surface"}
var _frost := {}                         ## &"front"/&"doris" → [Netz, Fläche]
var _probe: ReflectionProbe
var _cat: MeshInstance3D
var _hands: Array[MeshInstance3D] = []   ## je Uhr Stunden- und Minutenzeiger
var _guests := {}                        ## Blobs im Haus, die schon Schatten werfen (Instanz-Nummer)
var _poll := 0.0
var _ambient := -1.0


func _init() -> void:
	name = "House42"
	transform = HousePlan.world_transform()
	_inside.name = "Innen"
	add_child(_inside)


func _ready() -> void:
	add_to_group("house42")
	_part(&"Sashes", self)
	_part(&"Glass", self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plug = _part(&"Plug", self)
	_plug.visible = false
	_build_rooms()
	_build_doors()
	_build_cat()
	_build_clocks()
	_build_collision()
	apply(START, true)
	_look()


# --- Schnittstelle ---------------------------------------------------------------------------------

## Die vier Bettplätze in der Welt: Mitte der Matratzenoberseite, -Z zeigt zum Kopfkissen.
func beds() -> Array[Transform3D]:
	return HousePlan.beds()


## Platz neben Bett i zum Aufstehen, Blick zur Zimmertür.
func bed_exit(i: int) -> Transform3D:
	return HousePlan.bed_exit(i)


static func door_bit(id: StringName) -> int:
	for i in HousePlan.DOORS.size():
		if HousePlan.DOORS[i].id == id:
			return i
	return -1


static func light_bit(room: StringName) -> int:
	return HousePlan.DOORS.size() + HousePlan.LIT.find(room)


static func bits() -> int:
	return HousePlan.DOORS.size() + HousePlan.LIT.size()


func is_on(bit: int) -> bool:
	return state & (1 << bit) != 0


## Tür oder Licht umstellen: fragt den Host.
func ask(bit: int, on: bool) -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w == null or w.get("house_sync") == null:
		return
	if not on and bit < doors.size() and not doors[bit].is_free():
		Sfx.play("ui_deny", null, -8.0)
		w.hud.toast(tr("Something is in the doorway"), Palette.ZONE)
		return
	w.house_sync.request(bit, on)


## Zustand vom Host übernehmen (auf allen Rechnern).
func apply(v: int, instant := false) -> void:
	var before := state
	state = v
	for i in doors.size():
		doors[i].set_open(is_on(i), instant)
	for room: StringName in _lamps:
		var bit := light_bit(room)
		_light(room, is_on(bit))
		if not instant and (before ^ v) & (1 << bit):
			Sfx.play("click", to_global(HousePlan.SWITCHES[room][0]), -10.0, 1.1 if is_on(bit) else 0.9)
	_glow(&"front", FROST_GLOW if is_on(light_bit(&"hall")) else 0.0)


## Ort einer Tür oder eines Schalters in der Welt (Reichweite auf dem Host).
func place_of(bit: int) -> Vector3:
	if bit < doors.size():
		return doors[bit].middle()
	return to_global(HousePlan.SWITCHES[HousePlan.LIT[bit - doors.size()]][0])


## An Doris' Tür klopfen: alle hören es. Ist sie wach, redet sie jedes zweite Mal länger durch die Tür
## (data/dialogs/doris.tres), sonst bekommt nur der eine Antwort, der klopft.
func knock() -> void:
	var w := get_tree().get_first_node_in_group("world")
	if w == null or w.get("sync") == null:
		return
	var at := to_global(HousePlan.DORIS_DOOR + Vector3(0, 1.3, 0.1))
	for i in 3:
		get_tree().create_timer(i * 0.17).timeout.connect(func() -> void:
			if is_instance_valid(w):
				w.sync.fx_any(&"sound", at, ["clack", -7.0, 0.62]))
	var line := HousePlan.doris_reply(_hours(), randi())
	_knocks += 1
	var chat := HousePlan.doris_awake(_hours()) and _knocks % 2 == 1 and w.get("talk") != null
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		if is_instance_valid(w) and chat and not w.talk.talks.has(DORIS):
			w.talk.start(DORIS)
		elif is_instance_valid(w) and w.hud:
			w.hud.toast(tr(line)))


## Unsichtbare Fläche zum Anschauen und Benutzen, an der niemand hängen bleibt.
static func touch(size: Vector3, at: Vector3) -> Area3D:
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.monitoring = false
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position = at
	area.add_child(col)
	return area


# --- Aufbau -----------------------------------------------------------------------------------------

func _part(model: StringName, to: Node3D) -> MeshInstance3D:
	var mi := ModelShelf.take(FILE, model)
	mi.set_meta(&"kept", HouseMesh.bake(mi, [&"wg_shade", &"wg_frost"]))
	to.add_child(mi)
	return mi


func _build_rooms() -> void:
	var shell := _part(&"Shell", _inside)
	_shades_here(shell)
	_texts(shell)
	var flat := _part(&"Switches", _inside)
	flat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in HousePlan.LIT.size():
		var room := HousePlan.LIT[i]
		var mi := _part(ROOM_PARTS[room], _inside)
		mi.layers = 1 << (LAYER + i - 1)
		_texts(mi)
		_build_lamp(room, i)
		var s := HouseSwitch.new(self, room)
		_inside.add_child(s)
	var mirror := MirrorSurface.pane(HousePlan.BATH_MIRROR_SIZE)      # über dem Waschtisch
	mirror.transform = Transform3D(Basis(Vector3.UP, PI), HousePlan.BATH_MIRROR)
	_inside.add_child(mirror)
	var boxes := HousePlan.bath_view()
	mirror.room = MirrorRoom.new(global_transform * boxes[0]).hole(global_transform * boxes[1], _bath_shut)
	_probe = RoomLight.add(_inside, Vector3(HousePlan.INNER.size.x + 0.1, HousePlan.CEILING - HousePlan.FLOOR + 0.1, HousePlan.INNER.size.y + 0.1),
			Vector3(0, (HousePlan.CEILING + HousePlan.FLOOR) * 0.5, 0), AMBIENT.y)


func _bath_shut() -> bool:
	var bit := House42.door_bit(&"bath")
	return bit < doors.size() and doors[bit].is_shut()


func _build_lamp(room: StringName, i: int) -> void:
	var mi := _part(StringName("Lamp" + String(ROOM_PARTS[room])), _inside)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # das Licht sitzt mitten darin
	var spec: Array = HousePlan.LAMPS[room]
	var l := OmniLight3D.new()
	l.name = "Licht_%s" % room
	l.position = spec[0]
	l.light_color = LAMP_COLOR
	l.light_energy = spec[1]
	l.omni_range = spec[2]
	l.omni_attenuation = 0.9
	l.light_specular = 0.3
	l.shadow_enabled = true
	l.shadow_caster_mask = 1 << (SHADE_LAYER - 1) | 1 << (LAYER + i - 1)
	_inside.add_child(l)
	_lamps[room] = {"light": l, "mesh": mi, "surface": (mi.get_meta(&"kept") as Dictionary).get(&"wg_shade", -1)}


func _build_doors() -> void:
	for i in HousePlan.DOORS.size():
		var front := i == 0
		var mi := ModelShelf.take(FILE, &"DoorFront" if front else &"DoorRoom")
		var kept := HouseMesh.bake(mi, [&"wg_shade", &"wg_frost"])
		_shades_here(mi)
		var d := HouseDoor.new(self, i, mi)
		(self if front else _inside).add_child(d)
		doors.append(d)
		if front:
			_frost[&"front"] = [mi, kept[&"wg_frost"]]
	var doris := _part(&"DoorDoris", _inside)
	_shades_here(doris)
	doris.position = HousePlan.DORIS_DOOR + Vector3(-0.54, 0, -0.04)
	_frost[&"doris"] = [doris, doris.get_meta(&"kept")[&"wg_frost"]]
	var knocker := HouseKnock.new()
	knocker.house = self
	knocker.position = HousePlan.DORIS_DOOR
	knocker.add_child(touch(Vector3(1.08, 2.08, 0.1), Vector3(0, 1.04, 0)))
	_inside.add_child(knocker)
	var talker := TalkSpot.new(&"doris", DORIS)
	talker.position = HousePlan.DORIS_DOOR + Vector3(0, 0, -0.7)   # hinter der Tür: Der Blick trifft zuerst den Klopfer
	talker.rotation.y = PI                   # Blick in den Flur
	_inside.add_child(talker)


static func _shades_here(mi: GeometryInstance3D) -> void:
	mi.layers |= 1 << (SHADE_LAYER - 1)


## Wer das Haus betritt, wirft dort Schatten.
func _watch_guests() -> void:
	for blob: Node3D in get_tree().get_nodes_in_group("blobs"):
		var id := blob.get_instance_id()
		var here := HousePlan.is_inside(to_local(blob.global_position), 0.8)
		if here and not _guests.has(id):
			for mi: GeometryInstance3D in blob.find_children("*", "GeometryInstance3D", true, false):
				_shades_here(mi)
		if here:
			_guests[id] = true
		else:
			_guests.erase(id)


## Lampenschirm oder Milchglas hell oder dunkel: [aus, an] teilen sich alle.
static func _glass(id: StringName) -> Array:
	if not _shades.has(id):
		var off := ModelLib.material(id)
		var on := off.duplicate() as StandardMaterial3D
		on.emission_enabled = true
		on.emission = Color("ffcf8f")
		on.emission_energy_multiplier = SHADE_GLOW if id == &"wg_shade" else FROST_GLOW
		_shades[id] = [off, on]
	return _shades[id]


func _light(room: StringName, on: bool) -> void:
	var lamp: Dictionary = _lamps[room]
	(lamp.light as OmniLight3D).visible = on
	if lamp.surface >= 0:
		(lamp.mesh as MeshInstance3D).set_surface_override_material(lamp.surface, _glass(&"wg_shade")[1 if on else 0])


func _glow(which: StringName, energy: float) -> void:
	var g: Array = _frost.get(which, [])
	if not g.is_empty():
		(g[0] as MeshInstance3D).set_surface_override_material(g[1], _glass(&"wg_frost")[1 if energy > 0.0 else 0])


func _build_cat() -> void:
	_cat = ModelShelf.take("stories.glb", &"cat_loaf")
	if _cat == null:
		return
	for s in _cat.mesh.get_surface_count():
		if _cat.mesh.surface_get_material(s).resource_name.trim_prefix("swf_") == "tint":
			_cat.set_surface_override_material(s, Palette.mat(CAT_COLOR))
	_cat.scale = Vector3.ONE * 1.2
	_inside.add_child(_cat)


func _build_clocks() -> void:
	for c: Array in CLOCKS:
		for k in 2:
			var length: float = c[2 + k]
			var box := BoxMesh.new()
			box.size = Vector3(0.013 - 0.004 * k, length + 0.02, 0.002)
			box.material = ModelLib.material("wg_black")
			var mi := MeshInstance3D.new()
			mi.mesh = box
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = READ
			_inside.add_child(mi)
			_hands.append(mi)


func _turn_clocks(h: float) -> void:
	for i in _hands.size():
		var c: Array = CLOCKS[i / 2]
		var now := h + float(c[4]) / 60.0
		var turn := fposmod(now, 12.0) / 12.0 if i % 2 == 0 else fposmod(now, 1.0)
		var b := Basis(Vector3.UP, deg_to_rad(c[1])) * Basis(Vector3.BACK, -TAU * turn)
		_hands[i].transform = Transform3D(b, c[0] + b * Vector3(0, float(c[2 + i % 2]) / 2.0 - 0.01, 0.002 + 0.003 * (i % 2)))


# --- Texte -------------------------------------------------------------------------------------------

## Name des Platzes (Extras in der .glb) → Text, Schrift, Farbe
func _lines() -> Dictionary:
	var ink := Color("2e2a38")
	var pen := Color("35507e")
	return {
		"rules": [tr("HOUSE RULES\n1. Shoes off.\n2. Rent on the first.\n3. Dishes are not a backlog.\n4. No servers in the bathtub.\n— Doris"), &"body", ink],
		"doris": [tr("DORIS · Upstairs, please knock"), &"title", ink],
		"timmy": [tr("TIMMY'S ROOM\nKEEP OUT"), &"title", Color("b03a2e")],
		"lights": [tr("Lights cost\nmoney, dears"), &"body", pen],
		"poster": [tr("SLEEP\nIS TECH DEBT"), &"title", Color("f0dfb4")],
		"milk": [tr("Whose oat\nmilk is this?"), &"body", ink],
		"chores": [tr("DISHES\nMon  nobody\nTue  you\nWed  Doris (!)\nThu  see Mon\nFri  the dishwasher\nwe'll buy after\nthe seed round"), &"body", ink],
		"rent": [tr("3 % equity\nis not rent.\n— Doris"), &"body", pen],
		"cereal": [tr("CLOUD\nFLAKES"), &"title", Color("2f5f9c")],
		"calendar": [tr("RENT DUE"), &"title", Color("b03a2e")],
		"meeting": [tr("This is not\na meeting room"), &"title", ink],
		"sampler": [tr("HOME SWEET\nHOME OFFICE"), &"title", Color("8c3f4a")],
		"moon": [tr("TO THE MOON (LITERALLY)"), &"title", Color("f0dfb4")],
		"desk": [tr("Timmy is at college.\nDo not touch\nthe rocket.\n— Doris"), &"body", pen],
		"number": [tr("42"), &"title", Color("b03a2e")],
	}


func _texts(part: MeshInstance3D) -> void:
	var places: Dictionary = (part.get_meta("extras", {}) as Dictionary).get("texts", {})
	var lines := _lines()
	for id: String in places:
		var at: Array = places[id]
		var line: Array = lines[id]
		var l := Shapes.label(line[0], 64, line[2])
		l.font = UiKit.font(line[1])
		l.outline_size = 0
		l.double_sided = false
		l.shaded = true
		l.position = Vector3(at[0], at[1], at[2])
		l.rotation = Vector3(at[4], at[3], 0)
		l.visibility_range_end = READ
		SlotMachineVisual.fit(l, at[5], at[6])
		part.add_child(l)


# --- Uhr und Nähe --------------------------------------------------------------------------------------

func _hours() -> float:
	return Game.sim.clock.hours if Game.sim else 12.0


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_look()


func _look() -> void:
	_poll = POLL
	var cam := get_viewport().get_camera_3d()
	var near := cam == null or HousePlan.sees(to_local(cam.global_position))
	if near != seen:
		seen = near
		_inside.visible = near
		_plug.visible = not near
	if not near:
		return
	var h := _hours()
	var day := smoothstep(5.5, 8.0, h) * (1.0 - smoothstep(18.5, 21.0, h))
	var ambient := lerpf(AMBIENT.x, AMBIENT.y, day)
	if absf(ambient - _ambient) > 0.008:
		_ambient = ambient
		_probe.ambient_color_energy = ambient
	_glow(&"doris", FROST_GLOW if HousePlan.doris_light(h) else 0.0)
	_turn_clocks(h)
	_watch_guests()
	if _cat:
		var spot: Array = CAT[0]
		for s: Array in CAT:
			if h >= float(s[0]):
				spot = s
		_cat.position = spot[1]
		_cat.rotation.y = deg_to_rad(spot[2])


# --- Kollision -----------------------------------------------------------------------------------------

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Kollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for b in HousePlan.wall_boxes() + HousePlan.furniture():
		_solid(body, b)
	var o := HousePlan.OUTER
	_solid(body, AABB(Vector3(-o.x * 0.5, -0.4, -o.y * 0.5), Vector3(o.x, 0.4 + HousePlan.FLOOR, o.y)))
	_solid(body, HousePlan.STEP)
	# Obergeschoss: Doris' Reich, nicht begehbar
	_solid(body, AABB(Vector3(-o.x * 0.5, HousePlan.CEILING, -o.y * 0.5), Vector3(o.x, HousePlan.EAVES - HousePlan.CEILING, o.y)))


func _solid(body: StaticBody3D, b: AABB) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = b.size
	col.shape = shape
	col.position = b.get_center()
	body.add_child(col)
