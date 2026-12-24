class_name Store
extends Node3D
## Begehbarer Laden: Raum, Einrichtung, Schiebetür, Regalfächer, Kasse, Schranken und Verkäufer aus einem
## StorePlan. Ursprung am Boden in der Mitte der Fassade, innen ist −Z, die Straße liegt bei +Z.
## Steht in derselben .glb auch das Haus (Shell, Roof, Sign, Panes, Glow), stellt der Laden es mit auf.
## Wer etwas nimmt oder bezahlt, fragt den Host (StoreSync, world.stores).

const KIT := "store_kit.glb"
const GROUP := &"stores"
const SIGHT := 80.0                         ## bis hier sieht man durch die Fenster hinein (m)
const NEAR := 26.0                          ## bis hier leben Verkäufer, Bildschirme und Drehteller
const READ := 17.0                          ## bis hier Schriften
const POLL := 0.25
const SLIDE_S := 5.0
const ALARM_S := 2.6
## Verkäufer: Farbe, Gespräch, Hut (Form aus hats.glb) mit Farben; ohne Hut trägt er Hat und Apron aus der .glb des Ladens
const CLERKS := {
	StoreShelf.BLITZBYTE: {"color": Color("8fb8d8"), "hat": &"headset", "main": Color("3a3f55"), "accent": Color("ffcf4a"), "dialog": &"clerk_blitzbyte"},
	StoreShelf.RACKLORD: {"color": Color("f0a884"), "dialog": &"clerk_racklord"},
	StoreShelf.BLISS: {"color": Color("8fc29a"), "dialog": &"clerk_bliss"},
	StoreShelf.FROSTBYTE: {"color": Color("a9d6f2"), "dialog": &"clerk_frostbyte"},
}

var id: StringName
var plan: StorePlan
var world: Node
var door: StoreDoor
var till: StoreTill
var bays: Array[StoreBay] = []
var far: Array[Node3D] = []                 ## leuchtende Öffnungen, solange der Raum ausgeblendet ist

var _inside := Node3D.new()
var _labels := {}                           ## Text-id → Label3D
var _slides: Array = []
var _gates: Array[Node3D] = []
var _gate_light: OmniLight3D
var _turner := Node3D.new()                 ## Drehteller mit der Karte des Monats
var _shown := &""
var _clerk: Node3D
var _clerk_visual: BlobVisual
var _spot: TalkSpot
var _rest := 0.0
var _time := 0.0
var _poll := 0.0
var _alarm := 0.0
var _near := true
var _seen := true


func _init(store: StringName) -> void:
	id = store
	plan = StorePlan.of(store)
	name = "Laden_%s" % store
	add_to_group(GROUP)
	var file: String = StorePlan.FILES[store]
	for part: StringName in [&"Shell", &"Roof", &"Sign", &"Panes"]:
		if ModelShelf.has(file, part):
			add_child(ModelShelf.take(file, part))
	if ModelShelf.has(file, &"Glow"):
		var glow := ModelShelf.take(file, &"Glow")
		add_child(glow)
		far.append(shadeless(glow))
	_inside.name = "Innen"
	add_child(_inside)
	_inside.add_child(ModelShelf.take(file, &"Room"))   # Putz und Boden behalten ihre Struktur
	for part: StringName in [&"Inside", &"Lamps"]:
		var mi := ModelShelf.take(file, part)
		BakedMesh.bake(mi)
		_inside.add_child(mi)
		if part == &"Lamps":
			shadeless(mi)
	door = StoreDoor.new()
	add_child(door)                                     # bleibt aus der Ferne sichtbar
	door.opened.connect(_on_door)
	_build_texts()
	_build_lights()
	Wear.add_all(_inside, plan.decals)
	_build_gates()
	for bay in plan.bays:
		if bay.item != &"":
			var b := StoreBay.new(self, bay)
			bays.append(b)
			_inside.add_child(b)
	till = StoreTill.new(self, plan.spot("till"), Vector2(plan.extra("till", 0, 2.5), plan.extra("till", 1, 0.8)))
	_inside.add_child(till)
	if plan.spots.has("show"):
		_turner.transform = plan.spot("show")
		_turner.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_inside.add_child(_turner)
	_build_clerk()
	_build_collision()


func _ready() -> void:
	world = get_tree().get_first_node_in_group(&"world")
	for n in far:
		n.visible = false
	if world and world.get("stores"):
		world.stores.add(self)
	_refresh()


## Lage auf seiner Parzelle (TownPlan, Art „store“): Fassade an der Vorderkante, Straße bei +Z
static func place(lot: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(lot.yaw)), Vector3(lot.pos.x, float(lot.height), lot.pos.y)).translated_local(Vector3(0, 0, float(lot.size.y) * 0.5))


## Außenlampen, wie PorchLights.add_building() sie nimmt
func porch() -> Array:
	return plan.spots_like("porch_").map(func(k: String) -> Array: return [plan.spot(k).origin, Vector3.BACK])


## Einrichtung, die aus der Ferne ausgeblendet wird
func inside() -> Node3D:
	return _inside


func sync() -> StoreSync:
	return world.stores


func bay_for(item: StringName) -> StoreBay:
	for b in bays:
		if b.item == item:
			return b
	return null


## Leuchtendes und Glas werfen keinen Schatten
static func shadeless(mi: MeshInstance3D) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- Schilder -------------------------------------------------------------------------------------

func _build_texts() -> void:
	var words := StoreTexts.of(id)
	_slides = StoreTexts.slides(id)
	for key: String in plan.texts:
		var at: Array = plan.texts[key]
		# Schilder mit zwei Seiten heißen „…_0“ und „…_1“ und tragen denselben Text, wenn es nur einen gibt
		var word: Array = words.get(key, words.get(key.trim_suffix("_0").trim_suffix("_1"), ["", &"title", StoreTexts.DARK]))
		if key.begins_with("bay_"):
			word = ["", &"title", StoreTexts.LIGHT]
		elif key.begins_with("tv_") or key == "till":
			word = ["", &"title" if key != "till" else &"mono", Color("dff4ff") if key != "till" else StoreTexts.NEON]
		elif key == "clock":
			word = ["", &"mono", StoreTexts.DARK]
		var l := Shapes.label(word[0], 64, word[2])
		l.name = "Text_%s" % key
		l.font = UiKit.font(word[1])
		l.outline_size = 0
		l.double_sided = false
		l.shaded = not (key.begins_with("tv_") or key.begins_with("neon") or key.begins_with("ac_") or key in ["till", "thermostat"])
		l.position = Vector3(at[0], at[1], at[2])
		l.rotation = Vector3(at[4], at[3], 0)
		l.visibility_range_end = READ * (1.7 if key.begins_with("hang_") or key.begins_with("neon") else 1.0)
		l.set_meta(&"room", Vector2(at[5], at[6]))
		_inside.add_child(l)
		_labels[key] = l
		_write(key, word[0])


func _write(key: String, text: String) -> void:
	var l: Label3D = _labels.get(key)
	if l == null or (l.text == text and l.has_meta(&"fits")):
		return
	l.text = text
	l.set_meta(&"fits", true)
	var room: Vector2 = l.get_meta(&"room")
	if text != "":
		SlotMachineVisual.fit(l, room.x, room.y)


# --- Licht ----------------------------------------------------------------------------------------

func _build_lights() -> void:
	var size := Vector3(plan.half * 2.0, plan.ceiling, plan.front - plan.back)
	RoomLight.add(_inside, size + Vector3.ONE * 0.1, Vector3(0, plan.ceiling * 0.5, (plan.front + plan.back) * 0.5), 0.5)
	for key in plan.spots_like("lamp_"):
		var l := OmniLight3D.new()
		l.position = plan.spot(key).origin
		l.light_color = Color("fff1dc") if id != StoreShelf.FROSTBYTE else Color("e4f3ff")
		l.light_energy = plan.extra(key, 0, 1.0)
		l.omni_range = plan.extra(key, 1, 5.0)
		l.omni_attenuation = 0.9
		l.distance_fade_enabled = true
		l.distance_fade_begin = SIGHT - 10.0
		l.distance_fade_length = 10.0
		_inside.add_child(l)


# --- Warensicherung -------------------------------------------------------------------------------

func _build_gates() -> void:
	for key in plan.spots_like("gate_"):
		var g := ModelShelf.take(KIT, &"Gate")
		BakedMesh.bake(g)
		g.transform = plan.spot(key)
		g.add_child(shadeless(ModelShelf.take(KIT, &"GateLamp")))
		_inside.add_child(g)
		_gates.append(g)
	_gate_light = OmniLight3D.new()
	_gate_light.position = Vector3(0, 1.7, float((plan.spots.get("gate_0", [0, 0, -1.5]) as Array)[2]))
	_gate_light.light_color = Color("ff3b2f")
	_gate_light.omni_range = 4.5
	_gate_light.visible = false
	_inside.add_child(_gate_light)


## Unbezahltes in der Schranke: Es piept und blinkt bei allen.
func alarm() -> void:
	_alarm = ALARM_S
	Sfx.play("alarm", to_global(_gate_light.position), -9.0, 1.35)


func _blink(delta: float) -> void:
	if _alarm <= 0.0:
		return
	_alarm = maxf(_alarm - delta, 0.0)
	var on := _alarm > 0.0 and fposmod(_alarm, 0.36) < 0.2
	_gate_light.visible = _alarm > 0.0
	_gate_light.light_energy = 2.4 if on else 0.0


# --- Verkäufer ------------------------------------------------------------------------------------

func _build_clerk() -> void:
	if not CLERKS.has(id) or not plan.spots.has("clerk"):
		return
	var look: Dictionary = CLERKS[id]
	_clerk = Node3D.new()
	_clerk.name = "Verkaeufer"
	_clerk.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var at := plan.spot("clerk")
	_clerk.position = at.origin
	_rest = at.basis.get_euler().y + PI                 # der Punkt zeigt zur Kundschaft (+Z), ein Blob schaut nach −Z
	_clerk.rotation.y = _rest
	_inside.add_child(_clerk)
	_clerk_visual = BlobVisual.new(look.color, _clerk)
	_clerk_visual.ready.connect(_dress.bind(look), CONNECT_ONE_SHOT)
	_clerk.add_child(_clerk_visual)
	_spot = TalkSpot.new(look.dialog, "store/%s" % id)
	_clerk.add_child(_spot)


func _dress(look: Dictionary) -> void:
	var model := _clerk_visual.model
	var file: String = StorePlan.FILES[id]
	if look.has("hat"):
		var h := HatData.new()
		h.id = &"clerk"
		h.shape = look.hat
		h.color = look.main
		h.accent = look.accent
		model.wear(h)
	elif ModelShelf.has(file, &"Hat"):
		if model.antenna:
			model.antenna.visible = false
		model.pivot.add_child(ModelShelf.take(file, &"Hat"))
	if ModelShelf.has(file, &"Apron"):
		model.pivot.add_child(ModelShelf.take(file, &"Apron"))
	for mi in ModelLib.meshes(_clerk):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Schaut den an, mit dem er spricht, sonst den nächsten Kunden an der Kasse, sonst geradeaus.
func _move_clerk(delta: float) -> void:
	if _clerk == null:
		return
	var goal := _spot.facing(_rest) - global_rotation.y if _spot.partner().is_finite() else _rest
	if goal == _rest:
		var best := 3.4
		for b: Node3D in get_tree().get_nodes_in_group(&"blobs"):
			var d := _clerk.global_position.distance_to(b.global_position)
			if d < best:
				best = d
				var to := to_local(b.global_position) - _clerk.position
				goal = atan2(-to.x, -to.z)
	_clerk.rotation.y = lerp_angle(_clerk.rotation.y, goal, 1.0 - exp(-6.0 * delta))


# --- Ablauf ---------------------------------------------------------------------------------------

func _on_door() -> void:
	if _near:
		Sfx.play("bell", door.global_position + Vector3.UP * 2.4, -15.0, 1.5)


func _process(delta: float) -> void:
	_time += delta
	_blink(delta)
	if _near:
		_move_clerk(delta)
		_turner.rotation.y += delta * 0.5
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = POLL
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(to_global(Vector3(0, 1.5, plan.back * 0.5))) if cam else 0.0
	_set_near(d < NEAR, d < SIGHT)
	if _near:
		_refresh()


func _set_near(near: bool, seen: bool) -> void:
	if near != _near:
		_near = near
		door.set_process(near)
		if _clerk:
			_clerk.visible = near
			_clerk_visual.set_process(near)
	if seen != _seen:
		_seen = seen
		_inside.visible = seen
		for n in far:
			n.visible = not seen


## Alles, was sich mit der Simulation ändert: Ware, Preise, Kasse, Uhr, Bildschirme.
func _refresh() -> void:
	var best := &""
	var dearest := -1.0
	for i in bays.size():
		var bay := bays[i]
		bay.refresh()
		var o := bay.offer()
		_write("bay_%d" % i, tr("COMING SOON") if o.is_empty() else tr(String(o.name)))
		if o.is_empty():
			_write("tag_%d" % i, "")
			continue
		var left := int(o.get("stock", -1))
		var note := tr("sold out") if left == 0 else (tr("%d left") % left if left > 0 else tr("plenty left"))
		_write("tag_%d" % i, "%s\n%s" % [Fmt.money(StoreShelf.price(o)), note])
		if float(o.price) > dearest:
			dearest = o.price
			best = bay.item
	if plan.spots.has("show") and best != _shown:
		_shown = best
		for c in _turner.get_children():
			c.queue_free()
		var piece := StoreBay.exhibit(best, 0.62) if best != &"" else null
		if piece:
			_turner.add_child(piece)
	var bill := till.bill()
	_write("till", tr("WELCOME\nno refunds") if int(bill.count) == 0 else "%s\n%s" % [tr("1 item") if int(bill.count) == 1 else tr("%d items") % bill.count, Fmt.money(bill.total)])
	if Game.sim and _labels.has("clock"):
		_write("clock", Game.sim.clock.clock_text())
	for i in _slides.size():
		_write("tv_%d" % i, _slides[i][int(_time / SLIDE_S + i * 0.37) % (_slides[i] as Array).size()])


# --- Kollision ------------------------------------------------------------------------------------

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "Kollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var out := plan.outer                               # halbe Breite, Höhe, Tiefe
	var high := out.y
	var deep := out.z
	var gate := StoreDoor.HALF
	_span(body, Vector3(-out.x, -0.4, -deep), Vector3(out.x, StorePlan.FLOOR, 0.0))
	_span(body, Vector3(-out.x, plan.ceiling, -deep), Vector3(out.x, high, 0.0))
	_span(body, Vector3(-out.x, 0.0, -deep), Vector3(out.x, high, plan.back))      # Lager hinter der Rückwand
	_span(body, Vector3(-out.x, 0.0, plan.back), Vector3(-plan.half, high, 0.0))
	_span(body, Vector3(plan.half, 0.0, plan.back), Vector3(out.x, high, 0.0))
	_span(body, Vector3(-out.x, 0.0, plan.front), Vector3(-gate, high, 0.0))
	_span(body, Vector3(gate, 0.0, plan.front), Vector3(out.x, high, 0.0))
	_span(body, Vector3(-gate, 2.35, plan.front), Vector3(gate, high, 0.0))
	for s in plan.solids:
		_solid(body, s.at, s.size)
	for r in plan.rounds:
		var shape := CylinderShape3D.new()
		shape.radius = r.radius
		shape.height = r.height
		_collider(body, Transform3D(Basis(), r.at), shape)


func _span(body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	_solid(body, Transform3D(Basis(), (a + b) * 0.5), b - a)


func _solid(body: StaticBody3D, at: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_collider(body, at, shape)


func _collider(body: StaticBody3D, at: Transform3D, shape: Shape3D) -> void:
	var col := CollisionShape3D.new()
	col.shape = shape
	col.transform = at
	body.add_child(col)
