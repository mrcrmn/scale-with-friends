extends GutTest
## Rack aufbauen: leerer Platz nimmt nichts an, mit Bausatz und Akkuschrauber geht es los.


class FakeBlob:
	extends Node
	var carried: Prop
	var inventory := Inventory.new()
	var focus_point := Vector3.INF


var _rack: Rack
var _blob: FakeBlob


func before_each() -> void:
	_rack = Rack.new()
	_rack.built = false
	add_child_autofree(_rack)
	_blob = FakeBlob.new()
	add_child_autofree(_blob)


func test_leerer_platz_nimmt_nichts_an() -> void:
	assert_false(_rack.available(), "ohne Rack kein Einbau")
	assert_string_contains(_rack.interaction_prompt(_blob), "laptop")


func test_bausatz_braucht_den_akkuschrauber() -> void:
	var kit := Prop.create(ItemInstance.new(ItemDB.get_item(&"rack_kit"), 7))
	add_child_autofree(kit)
	_blob.carried = kit
	assert_string_contains(_rack.interaction_prompt(_blob), "drill")
	watch_signals(_rack)
	_rack.interact(_blob)
	assert_signal_not_emitted(_rack, "build_requested", "ohne Werkzeug passiert nichts")
	_blob.inventory.add(ItemInstance.new(ItemDB.get_item(&"akkuschrauber"), 8))
	assert_eq(_rack.interaction_prompt(_blob), "E: Build the rack")
	_rack.interact(_blob)
	assert_signal_emitted(_rack, "build_requested")


func test_aufgebaut_steht_es_wieder_bereit() -> void:
	_rack.set_built(true)
	assert_true(_rack.available())
	assert_false(_rack.get_node("Spot").visible, "Klebeband verschwindet")
	assert_true(_rack.get_node("Frame").visible)
