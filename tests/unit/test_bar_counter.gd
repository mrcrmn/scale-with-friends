extends GutTest
## Tresen im Casino: Karte durchblättern, volle Hände und volle Hotbar, Bestellung geht an FunSync.

class FakeHud extends Node:
	var said: Array[String] = []
	func toast(text: String, _c: Color) -> void:
		said.append(text)

class FakeFun extends Node:
	var orders: Array[StringName] = []
	func order_drink(id: StringName) -> void:
		orders.append(id)

class FakeWorld extends Node:
	var hud := FakeHud.new()
	var fun := FakeFun.new()
	func _init() -> void:
		add_child(hud)
		add_child(fun)

var world: FakeWorld
var bar: BarCounter
var blob: Blob


func before_each() -> void:
	world = autofree(FakeWorld.new())
	bar = autofree(BarCounter.new(world))
	blob = autofree(Blob.new())


func test_x_blaettert_durch_die_ganze_karte() -> void:
	var seen: Array[StringName] = []
	for i in BarTab.MENU.size():
		seen.append(bar.drink().id)
		assert_string_contains(bar.interaction_prompt(blob), Fmt.money(bar.drink().price))
		bar.inspect(blob)
	assert_eq(seen, BarTab.MENU)
	assert_eq(bar.drink().id, BarTab.MENU[0], "am Ende geht es von vorn los")


func test_e_bestellt_das_gewaehlte_getraenk() -> void:
	bar.inspect(blob)
	bar.interact(blob)
	assert_eq(world.fun.orders, [BarTab.MENU[1]] as Array[StringName])


func test_volle_hotbar_kostet_nichts() -> void:
	for i in Inventory.HOTBAR_SIZE:
		assert_true(blob.inventory.add(ItemInstance.new(bar.drink(), 100 + i)))
	bar.interact(blob)
	assert_eq(world.fun.orders.size(), 0)
	assert_eq(world.hud.said.size(), 1, "sagt, warum")


func test_mit_einer_kiste_in_den_haenden_gibt_es_nichts() -> void:
	blob.carried = autofree(Prop.new())
	bar.interact(blob)
	assert_eq(world.fun.orders.size(), 0)
	blob.carried = null


## Casino und Bar haben je einen Tresen: Bedient wird am nächsten, aber nur in Reichweite.
func test_der_host_bedient_am_naechsten_tresen() -> void:
	add_child(world)
	var pub := Node3D.new()
	world.add_child(pub)
	pub.global_position = Vector3(100, 0, 0)
	var there := BarCounter.new(world, [Bar.COUNTER, Bar.KEEPER_ROOM])
	pub.add_child(there)
	world.add_child(bar)
	var all: Array[Node] = [bar, there]
	var at := pub.to_global(Bar.COUNTER.get_center() + Vector3(0, 0, -1.2))
	assert_eq(BarCounter.serving(all, at, 6.0), there)
	assert_eq(BarCounter.serving(all, bar.to_global(BarCounter.MIDDLE), 6.0), bar)
	assert_null(BarCounter.serving(all, Vector3(50, 0, 0), 6.0))
	world.remove_child(bar)
	remove_child(world)
