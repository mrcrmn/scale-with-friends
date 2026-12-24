class_name Prop
extends RigidBody3D
## Gegenstand in der Welt (Kiste, Server, Karton, Werkzeug). Hält eine ItemInstance.
## Getragen wird er von einer kraftbegrenzten Feder zum Mittel aller Haltepunkte:
## Schwere Dinge hängen durch, schwingen nach und lassen sich zu zweit leichter tragen.

signal carriers_changed

const LAYER := 4                 ## Physik-Layer 3 „gegenstaende“
const MASK := 1 | 2 | 4 | 8 | 16 ## Welt, Spieler, Gegenstände, Fahrzeuge, Ragdolls
const ROT_STIFFNESS := 70.0
const ROT_DAMPING := 0.8
const IMPACT_SOUND_SPEED := 2.2

var item: ItemInstance
var data: ItemData
## Träger-ID → {pos: Vector3, vel: Vector3, yaw: float, power: float}
var holds := {}
var visual: Node3D
var _tag: Node3D                 ## Etikett „nicht bezahlt“
var _inertia := 1.0
var cut_progress := 0.0          ## Kisten: 0..1 aufgeschnitten
var _sound_cooldown := 0.0
var _lap := 0                    ## Physik-Takt, in dem er zuletzt auf einem Schoß lag, 0 = gar nicht
var _speed_before := 0.0         ## Tempo vor dem Physikschritt: beim Aufprall ist es schon weg


static func create(it: ItemInstance) -> Prop:
	var p := Prop.new()
	p.item = it
	p.data = it.data
	p.name = "Prop_%d" % it.uid
	return p


func _ready() -> void:
	collision_layer = LAYER
	collision_mask = MASK
	mass = maxf(data.weight_kg, 0.05)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = data.size.max(Vector3.ONE * 0.03)
	col.shape = shape
	add_child(col)
	visual = ItemVisual.build(data)
	ItemVisual.show_fill(visual, item)
	add_child(visual)
	show_unpaid()
	if data.id == PizzaStack.ID:
		add_child(PizzaStack.new(self))
	if data is FishData and not (data as FishData).junk:
		add_child(FishWiggle.new(self))
	var pm := PhysicsMaterial.new()
	pm.friction = 0.85
	pm.bounce = 0.12
	physics_material_override = pm
	continuous_cd = data.is_small()
	angular_damp = 1.0
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_on_body_entered)
	var s := shape.size
	_inertia = mass * (s.x * s.x + s.y * s.y + s.z * s.z) / 12.0
	add_to_group("props")


func uid() -> int:
	return item.uid if item else 0


func is_large() -> bool:
	return not data.is_small()


func is_carried() -> bool:
	return not holds.is_empty()


func carrier_count() -> int:
	return holds.size()


func grab(carrier_id: int, pos: Vector3, yaw: float) -> void:
	holds[carrier_id] = {"pos": pos, "vel": Vector3.ZERO, "yaw": yaw, "power": 1.0}
	can_sleep = false
	sleeping = false
	Fx.lift(self)
	carriers_changed.emit()


func release(carrier_id: int) -> void:
	if holds.erase(carrier_id):
		if holds.is_empty():
			can_sleep = true
		carriers_changed.emit()


func set_hold(carrier_id: int, pos: Vector3, vel: Vector3, yaw: float, power := 1.0) -> void:
	if holds.has(carrier_id):
		holds[carrier_id] = {"pos": pos, "vel": vel, "yaw": yaw, "power": power}


# --- Auf dem Schoß eines Mitfahrers ---------------------------------------------------------------
# Jeder Rechner setzt ihn selbst an den Sitz (Blob._physics_seated), übertragen wird dabei nichts.

func ride_lap(xf: Transform3D) -> void:
	if _lap == 0:
		freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		freeze = true
		collision_layer = 0
		collision_mask = 0
	_lap = Engine.get_physics_frames()
	global_transform = xf


func on_lap() -> bool:
	return _lap > 0 and Engine.get_physics_frames() - _lap <= 3


func leave_lap(xf: Transform3D, vel := Vector3.ZERO) -> void:
	_lap = 0
	collision_layer = LAYER
	collision_mask = MASK
	freeze = false
	var w := get_tree().get_first_node_in_group(&"world")
	if w:
		w.sync.apply_authority(self)
	global_transform = xf
	linear_velocity = vel
	angular_velocity = Vector3.ZERO
	reset_physics_interpolation()


## Mittelpunkt aller Haltepunkte (für Koop-Tragen).
func hold_target() -> Vector3:
	var sum := Vector3.ZERO
	for h: Dictionary in holds.values():
		sum += h.pos
	return sum / maxf(holds.size(), 1)


## Aus dem Regal genommen, aber noch nicht bezahlt: nicht aufmachen, nicht speichern.
func is_unpaid() -> bool:
	return item != null and item.unpaid() != &""


## Rotes Etikett der Warensicherung am Karton, bis er bezahlt ist.
func show_unpaid() -> void:
	if _tag:
		_tag.queue_free()
		_tag = null
	if not is_unpaid() or not ModelShelf.has(Store.KIT, &"Unpaid"):
		return
	_tag = ModelShelf.take(Store.KIT, &"Unpaid")
	_tag.position = Vector3(data.size.x * 0.28, data.size.y * 0.5, data.size.z * 0.5)
	add_child(_tag)


## Paket mit Kleinteilen: E macht es auf, ohne Messer und ohne es erst hochzunehmen.
func opens_by_hand() -> bool:
	return data is CrateData and (data as CrateData).by_hand


func interaction_prompt(blob: Node) -> String:
	if is_large():
		if blob.carried == self:
			return ""
		if opens_by_hand():
			return "" if blob.carried else tr("E: Open (%s)") % tr(data.display_name)
		var text := tr("E: Carry (%s, %d kg)") % [tr(data.display_name), roundi(data.weight_kg)]
		if is_carried():
			text = tr("E: Help carry (%s)") % tr(data.display_name)
		if is_unpaid():
			return text + " · " + tr("not paid yet")
		if data is CrateData and not blob.carried:
			if blob.inventory.best_tool(&"cutter", true):
				if cut_progress > 0.0:
					return tr("Hold LMB: Cut open (%d %%)") % roundi(cut_progress * 100.0)
				text += " · " + tr("Hold LMB: Cut open")
			else:
				text += " · " + tr("Select the box cutter to open")
		return text
	if blob.inventory.can_add(data):
		return tr("E: Pick up (%s)") % tr(data.display_name)
	return tr("Hotbar full")


func _physics_process(delta: float) -> void:
	_sound_cooldown = maxf(_sound_cooldown - delta, 0.0)
	if _lap > 0:
		if on_lap():
			return
		leave_lap(global_transform)
	_speed_before = linear_velocity.length()
	if holds.is_empty():
		return
	var target := hold_target()
	var target_vel := Vector3.ZERO
	var power := 0.0
	var dir := Vector2.ZERO
	for h: Dictionary in holds.values():
		target_vel += h.vel
		power += h.power
		dir += Vector2(sin(h.yaw), cos(h.yaw))
	target_vel /= holds.size()
	var f := CarryModel.hold_force(target - global_position, linear_velocity - target_vel, mass, CarryModel.max_hold_force(power))
	apply_central_force(f)
	# Ausrichten: Vorderseite zeigt vom Träger weg, Oberseite nach oben
	# Stehen sich zwei Träger gegenüber, heben sich die Richtungen auf: dann bleibt die Drehung
	var yaw := atan2(dir.x, dir.y) if dir.length() > 0.3 * holds.size() else global_basis.get_euler().y
	var want := Basis(Vector3.UP, yaw)
	var err := (want * global_basis.orthonormalized().inverse()).get_rotation_quaternion()
	var angle := err.get_angle()
	if angle > PI:
		angle -= TAU
	var axis := err.get_axis() if absf(angle) > 0.0001 else Vector3.ZERO
	var k := _inertia * ROT_STIFFNESS
	var c := 2.0 * sqrt(k * _inertia) * ROT_DAMPING
	var torque := axis * angle * k - angular_velocity * c
	apply_torque(torque.limit_length(CarryModel.max_hold_force(power) * 0.35))


func _on_body_entered(_body: Node) -> void:
	if _sound_cooldown > 0.0:
		return
	var v := maxf(linear_velocity.length(), _speed_before)
	if v < IMPACT_SOUND_SPEED:
		return
	_sound_cooldown = 0.15
	Fx.impact(self, v)
