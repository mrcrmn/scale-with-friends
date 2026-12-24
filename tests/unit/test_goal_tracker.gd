extends GutTest
## Zielführung in der Welt: nächster Punkt, lose Teile und ihre Art (ohne echte Welt).


## Nur das, was der GoalTracker von der Welt liest
class FakeWorld extends Node:
	var local_blob: Blob = null
	var garage: Garage = null
	var hall: Hall = null
	var shop: Shop = null
	var list: Array[Prop] = []

	func all_props() -> Array[Prop]:
		return list


var world: FakeWorld
var tracker: GoalTracker
var _uid := 0


func before_each() -> void:
	world = autofree(FakeWorld.new())
	tracker = autofree(GoalTracker.new(world))


func _prop(id: StringName, pos: Vector3) -> Prop:
	_uid += 1
	var p := Prop.create(ItemInstance.new(ItemDB.get_item(id), _uid))
	p.position = pos
	add_child_autofree(p)
	world.list.append(p)
	return p


func test_naechster_punkt() -> void:
	assert_eq(tracker._nearest([]), Vector3.INF, "nichts da")
	assert_eq(tracker._nearest([Vector3(5, 0, 0), Vector3(0, 0, -2), Vector3(3, 0, 0)]), Vector3(0, 0, -2))


func test_lose_teile_ohne_getragene() -> void:
	var near := _prop(&"gpu_verdia", Vector3(1, 0, 0))
	_prop(&"gpu_verdia", Vector3(4, 0, 0))
	assert_eq(tracker._loose_props().size(), 2)
	near.grab(1, Vector3.ZERO, 0.0)
	assert_eq(tracker._loose_props().size(), 1)


func test_art_der_teile() -> void:
	var want := {&"gpu_verdia": &"gpu", &"server_racklord_2u": &"server", &"kiste_server": GoalGuide.SERVER_CRATE,
		&"karton_gpu": GoalGuide.GPU_CRATE, &"cuttermesser": GoalGuide.CUTTER, &"akkuschrauber": GoalGuide.TOOL,
		&"rack_kit": GoalGuide.RACK_KIT, &"fan_frostbyte": &""}
	for id: StringName in want:
		assert_eq(GoalTracker._loose_key(_prop(id, Vector3.ZERO)), want[id], id)


func test_paket_mit_werkzeug_hat_einen_eigenen_schluessel() -> void:
	var p := _prop(&"paket", Vector3(2, 0, 0))
	assert_eq(GoalTracker._loose_key(p), &"", "leeres Paket ist kein Ziel")
	p.item.extra = Deliveries.pack([{"id": &"lachgas", "condition": 1.0, "order": 1}]).extra
	assert_eq(GoalTracker._loose_key(p), &"", "ohne Werkzeug auch nicht")
	p.item.extra = Deliveries.pack([{"id": &"lachgas", "condition": 1.0, "order": 1},
		{"id": &"akkuschrauber", "condition": 1.0, "order": 2}]).extra
	assert_eq(GoalTracker._loose_key(p), GoalGuide.TOOL_PARCEL)
	assert_eq(int(tracker.facts({}).loose.tool_parcel), 1)


func test_lage_zaehlt_die_losen_teile() -> void:
	_prop(&"gpu_verdia", Vector3.ZERO)
	_prop(&"gpu_verdia", Vector3.ONE)
	_prop(&"kiste_server", Vector3.ONE)
	var f := tracker.facts({"circuits": [{"tripped": false}, {"tripped": true}]})
	assert_eq(int(f.loose.gpu), 2)
	assert_eq(int(f.loose.server_crate), 1)
	assert_true(f.tripped)
	assert_eq(f.hall_free, 0)


## Bezahlte Ware beim Händler heißt „abholen“, nicht „auspacken“; angefasst zählt sie wieder als Kiste.
func test_abholware_wird_erst_geholt() -> void:
	world.shop = add_child_autofree(Shop.new())
	_prop(&"kiste_server", world.shop.pickup_transform(0).origin)
	var snap := {"orders": [{"status": OrderBook.ANGEKOMMEN, "kind": SelfPickup.KIND, "qty": 1, "name": "R2", "shop": SelfPickup.SHOP}]}
	assert_eq(tracker.facts(snap).loose.server_crate, 0)
	snap.orders[0].status = OrderBook.ERHALTEN
	assert_eq(tracker.facts(snap).loose.server_crate, 1)
