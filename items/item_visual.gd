class_name ItemVisual
## Platzhaltergrafik für Gegenstände aus Primitiven. Die Vorderseite zeigt nach −Z,
## alles passt in die Box data.size um den Ursprung.


static func build(data: ItemData) -> Node3D:
	var root := Node3D.new()
	root.name = "Visual"
	if data is ToolData:
		match (data as ToolData).tool_kind:
			&"screwdriver":
				_drill(root, data)
			&"cutter":
				_cutter(root, data)
			&"esd_strap":
				_strap(root, data)
			_:
				root.add_child(Shapes.box(data.size, data.color))
	elif data is HardwareData:
		match (data as HardwareData).hardware_kind:
			&"server":
				_server(root, data)
			&"gpu":
				_gpu(root, data)
			_:
				root.add_child(Shapes.box(data.size, data.color))
	elif data is CrateData:
		_crate(root, data)
	elif data is DeviceData:
		match (data as DeviceData).device_kind:
			&"fan":
				_fan(root, data)
			&"ac":
				_ac(root, data)
			_:
				root.add_child(Shapes.box(data.size, data.color))
	else:
		root.add_child(Shapes.box(data.size, data.color))
	return root


static func _drill(root: Node3D, d: ItemData) -> void:
	var c := d.color
	root.add_child(Shapes.at(Shapes.box(Vector3(0.075, 0.075, 0.15), c, 0.03), Vector3(0, 0.065, 0.02)))
	root.add_child(Shapes.at(Shapes.box(Vector3(0.055, 0.12, 0.06), Palette.INK, 0.022), Vector3(0, -0.02, 0.05), Vector3(-0.25, 0, 0)))
	root.add_child(Shapes.at(Shapes.box(Vector3(0.08, 0.045, 0.1), c.darkened(0.15), 0.018), Vector3(0, -0.085, 0.06)))
	root.add_child(Shapes.at(Shapes.cylinder(0.022, 0.045, Palette.INK), Vector3(0, 0.065, -0.075), Vector3(PI / 2, 0, 0)))
	root.add_child(Shapes.at(Shapes.cylinder(0.006, 0.05, Palette.RACK_RAIL), Vector3(0, 0.065, -0.115), Vector3(PI / 2, 0, 0)))
	# Akku-LED
	root.add_child(Shapes.at(Shapes.sphere(0.008, Palette.LED_GREEN, 2.0), Vector3(0, -0.07, 0.012)))


static func _cutter(root: Node3D, d: ItemData) -> void:
	root.add_child(Shapes.at(Shapes.box(Vector3(0.036, 0.026, 0.11), d.color, 0.012), Vector3(0, 0, 0.025)))
	root.add_child(Shapes.at(Shapes.box(Vector3(0.038, 0.012, 0.03), Palette.INK, 0.005), Vector3(0, 0.012, 0.0)))
	root.add_child(Shapes.at(Shapes.box(Vector3(0.018, 0.005, 0.05), Palette.WHITE, 0.002), Vector3(0, 0, -0.055)))


static func _strap(root: Node3D, d: ItemData) -> void:
	root.add_child(Shapes.at(Shapes.torus(0.032, 0.046, d.color), Vector3(0, 0, 0.01)))
	root.add_child(Shapes.at(Shapes.box(Vector3(0.028, 0.02, 0.02), Palette.RACK_RAIL, 0.006), Vector3(0, 0, -0.04)))
	root.add_child(Shapes.at(Shapes.cylinder(0.005, 0.03, Palette.LED_YELLOW), Vector3(0, 0, -0.06), Vector3(PI / 2, 0, 0)))


static func _server(root: Node3D, d: ItemData) -> void:
	var s := d.size
	root.add_child(Shapes.box(s, d.color, 0.02))
	# Frontblende mit Lüftungsschlitzen und LEDs
	root.add_child(Shapes.at(Shapes.box(Vector3(s.x - 0.02, s.y - 0.012, 0.014), Palette.SERVER_FRONT, 0.006), Vector3(0, 0, -s.z * 0.5)))
	for i in 5:
		root.add_child(Shapes.at(Shapes.box(Vector3(0.05, 0.008, 0.004), Palette.RACK, 0.002), Vector3(-0.14 + i * 0.065, 0.012, -s.z * 0.5 - 0.009)))
	var leds := [Palette.LED_GREEN, Palette.LED_GREEN, Palette.LED_YELLOW]
	for i in leds.size():
		root.add_child(Shapes.at(Shapes.sphere(0.007, leds[i], 2.5), Vector3(0.15 + i * 0.022, -0.018, -s.z * 0.5 - 0.009)))
	# Rack-Ohren und Griffe
	for side: float in [-1.0, 1.0]:
		root.add_child(Shapes.at(Shapes.box(Vector3(0.022, s.y - 0.01, 0.03), Palette.RACK_RAIL, 0.006), Vector3(side * (s.x * 0.5 + 0.008), 0, -s.z * 0.5 + 0.01)))
		root.add_child(Shapes.at(Shapes.box(Vector3(0.016, 0.05, 0.016), Palette.WHITE, 0.006), Vector3(side * (s.x * 0.5 - 0.03), 0, -s.z * 0.5 - 0.022)))


static func _gpu(root: Node3D, d: ItemData) -> void:
	var s := d.size
	root.add_child(Shapes.at(Shapes.box(Vector3(s.x, 0.008, s.z), Palette.PCB, 0.003), Vector3(0, -s.y * 0.5 + 0.004, 0)))
	root.add_child(Shapes.at(Shapes.box(Vector3(s.x - 0.01, s.y - 0.01, s.z - 0.01), d.color, 0.012), Vector3(0, 0.004, 0)))
	for i in 2:
		var x := -s.x * 0.22 + i * s.x * 0.44
		root.add_child(Shapes.at(Shapes.cylinder(0.042, 0.006, Palette.INK), Vector3(x, s.y * 0.5, 0)))
		root.add_child(Shapes.at(Shapes.cylinder(0.012, 0.008, Palette.SERVER_FRONT), Vector3(x, s.y * 0.5 + 0.002, 0)))
	# Goldkontakte unten an der Längsseite
	root.add_child(Shapes.at(Shapes.box(Vector3(s.x * 0.5, 0.012, 0.006), Palette.TAPE, 0.002), Vector3(0.02, -s.y * 0.5 - 0.004, s.z * 0.5 - 0.004)))
	root.add_child(Shapes.at(Shapes.sphere(0.006, Palette.LED_GREEN, 2.0), Vector3(s.x * 0.5 - 0.015, 0.012, -s.z * 0.5)))


static func _crate(root: Node3D, d: ItemData) -> void:
	var s := d.size
	root.add_child(Shapes.box(s, d.color, minf(0.03, s.y * 0.2)))
	# Klebeband längs über den Deckel und um die Stirnseiten
	var w := minf(0.08, s.x * 0.25)
	root.add_child(Shapes.at(Shapes.box(Vector3(w, 0.006, s.z + 0.004), Palette.TAPE, 0.002), Vector3(0, s.y * 0.5, 0)))
	for side: float in [-1.0, 1.0]:
		root.add_child(Shapes.at(Shapes.box(Vector3(w, s.y * 0.45, 0.006), Palette.TAPE, 0.002), Vector3(0, s.y * 0.27, side * s.z * 0.5)))
	var label := Shapes.label(d.display_name, 48 if s.x > 0.4 else 28)
	label.position = Vector3(s.x * 0.5 + 0.004, 0, 0)
	label.rotation = Vector3(0, PI / 2, 0)
	label.double_sided = false
	root.add_child(label)
	# Pfeile „oben“ als kleine Dreiecke aus gedrehten Quadern
	var arrow := Shapes.box(Vector3(0.05, 0.05, 0.004), Palette.INK, 0.004)
	arrow.position = Vector3(-s.x * 0.5 - 0.003, s.y * 0.15, 0)
	arrow.rotation = Vector3(0, PI / 2, PI / 4)
	root.add_child(arrow)


## Standventilator: Fuß, Stange, Kopf mit Gitterring. Die Flügel heißen „Blades“
## und drehen sich nur, wenn das Gerät Strom hat (siehe Prop).
static func _fan(root: Node3D, d: ItemData) -> void:
	var s := d.size
	var bottom := -s.y * 0.5
	var c := d.color
	root.add_child(Shapes.at(Shapes.cylinder(s.x * 0.48, 0.04, Palette.WHITE), Vector3(0, bottom + 0.02, 0)))
	root.add_child(Shapes.at(Shapes.cylinder(0.022, s.y * 0.62, Palette.WHITE), Vector3(0, bottom + s.y * 0.31, 0)))
	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, s.y * 0.5 - s.x * 0.5, 0)
	root.add_child(head)
	head.add_child(Shapes.at(Shapes.torus(s.x * 0.42, s.x * 0.5, c), Vector3.ZERO, Vector3(PI * 0.5, 0, 0)))
	head.add_child(Shapes.at(Shapes.sphere(0.055, c.darkened(0.1)), Vector3(0, 0, 0.06)))
	# Gitterstreben vorn
	for i in 3:
		head.add_child(Shapes.at(Shapes.box(Vector3(s.x * 0.86, 0.008, 0.008), Palette.WHITE, 0.003), Vector3(0, 0, -0.04), Vector3(0, 0, i * PI / 3.0)))
	var blades := Node3D.new()
	blades.name = "Blades"
	head.add_child(blades)
	for i in 3:
		var blade := Shapes.box(Vector3(0.07, s.x * 0.34, 0.012), c.lightened(0.35), 0.025)
		blade.position = Vector3(0, s.x * 0.18, 0).rotated(Vector3.BACK, i * TAU / 3.0)
		blade.rotation.z = i * TAU / 3.0
		blades.add_child(blade)
	head.add_child(Shapes.at(Shapes.sphere(0.03, Palette.WHITE), Vector3(0, 0, -0.012)))


## Klimagerät: weiche weiße Box mit Lamellen vorn und einer Status-LED.
static func _ac(root: Node3D, d: ItemData) -> void:
	var s := d.size
	root.add_child(Shapes.box(s, d.color, 0.06))
	for i in 4:
		root.add_child(Shapes.at(Shapes.box(Vector3(s.x * 0.8, 0.012, 0.02), d.color.darkened(0.12), 0.004), Vector3(0, -s.y * 0.3 + i * 0.03, -s.z * 0.5 - 0.004)))
	root.add_child(Shapes.at(Shapes.box(Vector3(s.x * 0.92, 0.02, 0.02), Palette.ZONE, 0.006), Vector3(0, s.y * 0.32, -s.z * 0.5 - 0.002)))
	var led := Shapes.sphere(0.01, Palette.LED_GREEN, 2.5)
	led.name = "Led"
	led.position = Vector3(s.x * 0.4, s.y * 0.15, -s.z * 0.5 - 0.006)
	root.add_child(led)
