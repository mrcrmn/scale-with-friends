class_name StartOptions
extends Node
## Startargumente, die in der fertigen Welt etwas auslösen (Liste in CLAUDE.md): Klappen, Sitzplatz,
## Werkzeug, Testblob, Apps, Minigame … Meist mit kurzer Wartezeit, damit vorher alles steht.

const TOOLS: Array[StringName] = [&"akkuschrauber", &"cuttermesser", &"antistatik_armband"]

var world: Node


func _init(w: Node) -> void:
	world = w
	name = "StartOptions"


func _ready() -> void:
	set_process(Args.drive > 0.0)


## --drive: Autopilot folgt der nächsten Straße.
func _process(_delta: float) -> void:
	var van: Van = world.van
	if van and not van.auto_input.is_empty():
		var fwd := -van.global_transform.basis.z
		var p := Vector2(van.global_position.x, van.global_position.z)
		van.auto_input.steer = RoadPilot.steer(world.valley.roads, p, Vector2(fwd.x, fwd.z).normalized())


func _after(seconds: float, action: Callable) -> void:
	get_tree().create_timer(seconds).timeout.connect(action)


## Die Welt ist aufgebaut (beim Gast noch ohne eigenen Blob, der kommt mit dem Snapshot).
func world_ready() -> void:
	if (Args.trunk != "" or Args.open != "") and (not multiplayer.has_multiplayer_peer() or multiplayer.is_server()):
		_after(0.3, _set_panels)
	if Args.explode > 0.0:
		world.van.model.explosion = Args.explode
	if Args.laptop != "":
		_after(0.6, _open_laptop)
	if Args.phone != "":
		_after(0.8, func() -> void:
			if world.phone:
				world.phone.open(StringName(Args.phone)))
	if Args.wardrobe:
		_after(0.8, func() -> void:
			if world.garage and world.garage.mirror and world.local_blob:
				world.garage.mirror.open_for(world.local_blob))
	if Args.friends:
		_after(0.8, world.open_friends.bind(true))


## Der eigene Blob steht bei xf.
func blob_ready(xf: Transform3D) -> void:
	var blob: Blob = world.local_blob
	if Args.flop:
		_after(1.5, func() -> void: blob.flop())
	if Args.seat >= 0 and world.van:
		_after(0.5, _take_seat)
	if Args.tools:
		_after(0.5, _give.bind(TOOLS))
	if Args.kit and Net.is_host():
		_after(1.0, _carry_rack_kit)
	if Args.gas:
		_after(0.5, _inhale)
	if Args.minigame != &"":
		_after(0.8, func() -> void:
			_give([&"akkuschrauber", &"antistatik_armband"])
			world.rack_work.practice(Args.minigame, Args.minigame_bot))
	if Args.dummy:
		_add_dummy(xf)


func _give(ids: Array[StringName]) -> void:
	for id in ids:
		world.local_blob.inventory.add(world.make_item(id))


## --trunk und --open: Klappen des Vans beim Start setzen.
func _set_panels() -> void:
	if Args.trunk != "":
		world.sync.request_panel(Van.Flap.TRUNK, Args.trunk == "open")
	for what in Args.open.split(",", false):
		for p: String in Van.Flap:
			if what == "all" or what == p.to_lower():
				world.sync.request_panel(Van.Flap[p], true)


## --seat mit --carcam, --drive und --bail
func _take_seat() -> void:
	world.sync.request_seat(Args.seat)
	world.local_blob._outside_cam = Args.car_cam
	if Args.drive > 0.0:
		world.van.auto_input = {"throttle": Args.drive, "steer": 0.0}
	if Args.bail >= 0.0:
		_after(Args.bail, func() -> void: world.sync.request_seat(-1))


## --kit: Bausatz in die Hände, Werkzeug in die Taschen, dann E drücken.
func _carry_rack_kit() -> void:
	var blob: Blob = world.local_blob
	if not Args.tools:
		_give(TOOLS)
	blob.pick_up(world.spawn_prop(world.make_item(&"rack_kit"), Transform3D(blob.global_basis, blob.hold_point())))
	_after(2.0, blob.interact)


## --gas: Flasche in die Hand und nach zwei Sekunden ein Zug, der Testblob macht mit.
func _inhale() -> void:
	var blob: Blob = world.local_blob
	var bottle: ItemInstance = world.make_item(&"lachgas")
	blob.inventory.add(bottle)
	blob.inventory.select(blob.inventory.hotbar.find(bottle))
	_after(2.0, func() -> void:
		blob.inhale(bottle)
		if world.blobs.has(99):
			(world.blobs[99] as Blob).gas.start())


## --dummy: Testblob, der den Spieler anschaut, damit man Gesicht und Wackeln sieht.
func _add_dummy(xf: Transform3D) -> void:
	var blob: Blob = world.local_blob
	var d: Blob = world.spawn_blob(99, false, Transform3D(Basis(Vector3.UP, PI), xf.origin + Vector3(0.6, 0, -3.4 if Args.gas else -1.7)))
	d.visual.set_name_tag("Dummy")
	d.set_meta("dummy", true)
	if Args.hat != "":
		d.set_look(Palette.blob(2), StringName(Args.hat))
	blob.look_pitch = -0.25
	# Nach kurzer Zeit einen Server in die Hände legen: zeigt Tragepose und Durchhängen
	if Net.is_host() and not Args.gas:
		_after(1.0, func() -> void:
			blob.pick_up(world.spawn_prop(world.make_item(&"server_racklord_2u"), Transform3D(Basis(), blob.hold_point()))))


## --laptop [app] und --scroll: GaragOS sofort öffnen (zum Prüfen und für Screenshots).
func _open_laptop() -> void:
	var laptop: Laptop = world.garage.laptop
	if world.local_blob == null or laptop == null:
		return
	laptop.open(world.local_blob, StringName(Args.laptop) if Args.laptop != "1" else &"")
	if Args.scroll > 0:
		_after(0.8, func() -> void: laptop.os.scroll_to(Args.scroll))
