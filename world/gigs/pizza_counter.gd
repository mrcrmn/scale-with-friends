class_name PizzaCounter
extends Area3D
## Ausgabe der Trattoria, links neben der Belagtheke: E nimmt eine Tour an und gleich den Stapel in die
## Hände. Unter der Wärmelampe stehen die Kartons, die noch warten, an der Leiste hängen die Zettel dazu.

const AT := Vector3(-1.72, 0.0, -5.7)    ## im Raum des Ladens (tools/blender/store_racklord.py: links von der Belagtheke)
const SIZE := Vector3(0.96, 1.0, 0.66)
const PLATE := Vector3(-0.10, 0.979, 0.02)
const REACH_UP := 0.55                   ## so hoch über der Platte zählt der Blick noch
const POLL := 0.3

var _gigs: GigSync
var _boxes: Array[Node3D] = []
var _slips: Array[Label3D] = []
var _lamp: MeshInstance3D
var _light := OmniLight3D.new()
var _poll := 0.0


func _init(gigs: GigSync) -> void:
	_gigs = gigs
	name = "Pizzaausgabe"
	position = AT + Vector3.UP * StorePlan.FLOOR
	collision_layer = 1
	collision_mask = 0
	monitoring = false
	add_child(_box(Vector3(SIZE.x, SIZE.y + REACH_UP, SIZE.z)))
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(_box(SIZE - Vector3(0.04, 0.02, 0.04)))
	add_child(body)
	var table := ModelShelf.take(PizzaStack.FILE, &"pizza_pass")
	add_child(table)
	_lamp = Store.shadeless(table.find_child("pizza_lamp", true, false))
	_light.light_color = Color("ffb36b")
	_light.light_energy = 0.9
	_light.omni_range = 1.7
	_light.position = Vector3(-0.10, 1.56, 0.04)
	add_child(_light)
	_build_desk()
	for i in 3:
		var pile := ItemVisual.build(ItemDB.get_item(PizzaStack.ID))
		pile.position = PLATE + Vector3(0.006 * (i % 2), 0.0385 + PizzaStack.PITCH * i, 0.004 * i)
		pile.rotation.y = [0.03, -0.04, 0.02][i]
		add_child(pile)
		_boxes.append(pile)
		var slip := PizzaStack.text("", 26, Palette.INK)
		slip.position = Vector3(-0.31 + i * 0.235, 1.262 - 0.004 * i, -0.2505)
		slip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		slip.width = 180.0
		add_child(slip)
		_slips.append(slip)


static func _box(size: Vector3) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.position.y = size.y * 0.5
	return col


func _build_desk() -> void:
	var desk := ModelShelf.take(PizzaStack.FILE, &"pizza_desk")
	desk.position = Vector3(0.315, 0.97, 0.12)
	desk.rotation.y = -0.22
	add_child(desk)
	var job := _job()
	var note := Node3D.new()
	note.position = Vector3(0, 0.124, -0.0105)
	note.rotation.x = -0.16
	desk.add_child(note)
	var head := PizzaStack.text(job.title.to_upper(), 19, Color("a8392b"))
	head.position = Vector3(0, 0.052, 0.0)
	var body := PizzaStack.text(tr("drivers wanted\n%s a door, tips are yours\n(ours broke down in March)") % Fmt.money(job.pay), 14, Palette.INK)
	body.position = Vector3(0, 0.008, 0.0)
	note.add_child(head)
	note.add_child(body)


static func _job() -> GigData:
	return (Game.sim.gigs if Game.sim else GigBoard.new()).find(GigBoard.PIZZA)


func _process(delta: float) -> void:
	_poll -= delta
	if _poll > 0.0 or not is_visible_in_tree():
		return
	_poll = POLL
	refresh()


## Kartons und Zettel: was noch wartet, vor der Tour ein Vorgeschmack auf die nächste
func refresh() -> void:
	if Game.sim == null:
		return
	var run := Game.sim.gigs.run
	var open := _refusal() == ""
	var waiting := run.count(PizzaRun.State.COUNTER) if run else (_job().pieces if open else 0)
	for i in _boxes.size():
		_boxes[i].visible = i < waiting
	_lamp.visible = waiting > 0
	_light.visible = waiting > 0
	for i in _slips.size():
		var words := ""
		if run and i < run.orders.size():
			var o := run.orders[i]
			words = tr("No. %d\n%s") % [int(o.number), tr(String(o.what))] if int(o.state) != PizzaRun.State.DONE else tr("No. %d\nDELIVERED") % int(o.number)
		elif run == null and open:
			words = tr("NEW ORDER")
		_slips[i].text = words


static func _refusal() -> String:
	return Game.sim.gigs.refusal(GigBoard.PIZZA, Game.sim.clock.day, Game.sim.clock.hours) if Game.sim else ""


func interaction_prompt(blob: Node) -> String:
	if Game.sim == null:
		return ""
	var run := Game.sim.gigs.run
	var job := _job()
	if run and run.stack_uid() != 0:
		return tr("E: Bake them again") if _gigs.stack_is_gone() else tr("Off you go, they get cold!")
	if run == null and _refusal() != "":
		return tr("%s: %s") % [job.boss, tr(_refusal())]
	if blob.carried:
		return tr("You need both hands for the pizzas")
	if run:
		return tr("E: Take the pizzas")
	return tr("E: Deliver %d pizzas (%s each, plus tips)") % [job.pieces, Fmt.money(job.pay)]


func interact(_blob: Node) -> void:
	_gigs.take()
