extends GutTest
## Host-Seite der Rack-Arbeit: einbauen, zurückgeben, ausbauen, umziehen, aufbauen (ohne echte Welt).


class FakeSync extends Node:
	var given := []
	var fx := []
	var built := []

	func give_item(peer: int, item: ItemInstance) -> void:
		given.append([peer, item.uid])

	func fx_all(kind: StringName, _pos: Vector3, _args: Array) -> void:
		fx.append(kind)

	func host_rack_built(rack_i: int) -> void:
		built.append(rack_i)


class FakeCords extends Node:
	var built := []

	func host_rack_built(rack_i: int) -> void:
		built.append(rack_i)


class FakeWorld extends Node:
	var racks: Array[Rack] = []
	var props := {}
	var sync := FakeSync.new()
	var cords := FakeCords.new()
	var claimed := []

	func rack_at(i: int) -> Rack:
		return racks[i] if i >= 0 and i < racks.size() else null

	func prop(uid: int) -> Prop:
		return props.get(uid)

	func remove_prop(p: Prop) -> void:
		props.erase(p.uid())

	func spawn_prop(item: ItemInstance, xf: Transform3D) -> Prop:
		var p := Prop.create(item)
		p.transform = xf
		add_child(p)
		props[item.uid] = p
		return p

	func claim_delivery(p: Prop) -> void:
		claimed.append(p.uid())

	func report_setup() -> void:
		pass


var world: FakeWorld
var rack: Rack
var work: RackWork


func before_each() -> void:
	world = add_child_autofree(FakeWorld.new())
	world.add_child(world.sync)
	world.add_child(world.cords)
	rack = Rack.new()
	world.add_child(rack)
	world.racks.append(rack)
	work = RackWork.new(world)
	world.add_child(work)


func _item(id: StringName, uid: int) -> ItemInstance:
	return ItemInstance.new(ItemDB.get_item(id), uid)


func _server(uid: int) -> Dictionary:
	var it := _item(&"server_racklord_2u", uid)
	world.spawn_prop(it, Transform3D())
	return it.to_dict()


func test_server_und_gpu_einbauen() -> void:
	work.host_install(1, &"server", 0, 1, _server(10), 0.9)
	assert_true(rack.model.devices.has(10))
	assert_false(world.props.has(10), "steckt jetzt im Rack")
	work.host_install(1, &"gpu", 0, 10, _item(&"gpu_verdia", 11).to_dict(), 0.8, true)
	assert_eq(rack.model.devices[10].gpus.size(), 1)
	assert_true(rack.model.devices[10].gpus[0].damaged)
	assert_eq(world.sync.fx.size(), 2, "beide Male klackt es")
	assert_eq(world.sync.given, [])


func test_was_nicht_passt_bleibt_oder_kommt_zurueck() -> void:
	work.host_install(1, &"server", 0, 1, _server(10), 0.9)
	work.host_install(1, &"server", 0, 1, _server(20), 0.9)
	assert_true(world.props.has(20), "Platz belegt: Server bleibt liegen")
	work.host_install(7, &"gpu", 0, 99, _item(&"gpu_verdia", 11).to_dict(), 0.8)
	assert_eq(world.sync.given, [[7, 11]], "kein solcher Server: GPU zurück an den Spieler")
	work.host_install(7, &"gpu", 5, 10, _item(&"gpu_verdia", 12).to_dict(), 0.8)
	assert_eq(world.sync.given.size(), 1, "unbekanntes Rack: nichts passiert")


func test_ohne_rack_gibt_es_nur_die_gpu_zurueck() -> void:
	rack.set_built(false)
	work.host_install(1, &"server", 0, 1, _server(10), 0.9)
	assert_true(world.props.has(10))
	assert_true(rack.model.devices.is_empty())
	work.host_install(3, &"gpu", 0, 10, _item(&"gpu_verdia", 11).to_dict(), 0.8)
	assert_eq(world.sync.given, [[3, 11]])


func test_umzug_nimmt_die_gpus_mit() -> void:
	work.host_install(1, &"server", 0, 1, _server(10), 0.9)
	work.host_install(1, &"gpu", 0, 10, _item(&"gpu_verdia", 11).to_dict(), 0.8)
	work.host_uninstall(0, 10)
	assert_true(rack.model.devices.is_empty())
	var p: Prop = world.props[10]
	assert_eq(p.item.gpus().size(), 1, "GPU reist im Server mit")
	work.host_install(1, &"server", 0, 5, p.item.to_dict(), 0.7)
	assert_eq(rack.model.devices[10].unit, 5)
	assert_eq(int(rack.model.devices[10].gpus[0].uid), 11)


func test_voller_server_tauscht_die_karte() -> void:
	work.host_install(1, &"server", 0, 1, _server(10), 0.9)
	var slots := rack.model.free_gpu_slots(10)
	for i in slots:
		work.host_install(1, &"gpu", 0, 10, _item(&"gpu_verdia", 100 + i).to_dict(), 0.5 if i == 1 else 0.9)
	assert_eq(rack.swap_candidate(10), 101, "die schwächste Karte weicht")
	work.host_install(4, &"gpu", 0, 10, _item(&"gpu_verdia_tri", 50).to_dict().merged({"swap": 101}), 0.9)
	assert_true(rack.model.has_gpu(10, 50))
	assert_false(rack.model.has_gpu(10, 101))
	assert_eq(world.sync.given, [[4, 101]], "die alte Karte bekommt, wer getauscht hat")
	work.host_install(4, &"gpu", 0, 10, _item(&"gpu_verdia_tri", 51).to_dict().merged({"swap": 101}), 0.9)
	assert_eq(world.sync.given, [[4, 101], [4, 51]], "schon getauscht: die neue kommt zurück")


func test_bausatz_baut_das_rack_einmal_auf() -> void:
	rack.set_built(false)
	world.spawn_prop(_item(&"rack_kit", 30), Transform3D())
	world.spawn_prop(_item(&"gpu_verdia", 31), Transform3D())
	work.host_build_rack(0, 31)
	assert_false(rack.built, "eine GPU ist kein Bausatz")
	work.host_build_rack(0, 30)
	assert_true(rack.built)
	assert_eq([world.claimed, world.sync.built], [[30], [0]])
	assert_eq(world.cords.built, [0], "das neue Rack bekommt sein Stromkabel")
	assert_false(world.props.has(30))
