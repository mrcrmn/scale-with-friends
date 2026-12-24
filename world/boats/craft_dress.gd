class_name CraftDress
## Namen, Spuren und bewegte Teile der Boote, die kein Spieler fährt. Alles nur fürs Auge.

## Name am Rumpf je Bauart: Ort rechts (links gespiegelt), Normale, Schrifthöhe, Farbe
const NAMES := {
	&"tour": [Vector3(1.575, 0.672, 1.15), Vector3(1, 0.02, 0), 0.25, "f7f1e3"],
	&"sail": [Vector3(0.995, 0.40, 1.55), Vector3(0.96, -0.28, 0.08), 0.15, "f7f1e3"],
	&"skiff": [Vector3(0.79, 0.30, 0.9), Vector3(0.95, -0.25, 0), 0.13, "f7f1e3"],
	&"runabout": [Vector3(1.0, 0.44, 1.0), Vector3(0.98, -0.12, 0), 0.19, "f7f1e3"],
	&"tug": [Vector3(1.66, 0.62, 1.52), Vector3(1, 0, 0), 0.24, "f7f1e3"],
	&"barge": [Vector3(2.03, 0.36, 3.6), Vector3(1, 0, 0), 0.34, "f7f1e3"],
	&"shell": [Vector3(0.36, 0.14, -3.6), Vector3(0.95, -0.2, 0), 0.10, "f7f1e3"],
	&"houseboat": [Vector3(1.98, 0.32, 1.6), Vector3(1, 0, 0), 0.24, "f7f1e3"],
	&"pedalo": [Vector3(0.853, 0.085, 0.0), Vector3(1, 0.32, 0), 0.085, "f7f1e3"],
}
const TRACES := {
	&"tour": [[&"boat_algae", Vector3(1.56, 0.06, 0), Vector3.RIGHT, Vector2(8.0, 0.24), 0.0, 0.6], [&"boat_scrape", Vector3(1.575, 0.34, -1.2), Vector3.RIGHT, Vector2(1.4, 0.24), 0.03, 0.7]],
	&"tug": [[&"boat_algae", Vector3(1.60, 0.08, 0.4), Vector3.RIGHT, Vector2(5.4, 0.26), 0.0, 0.8], [&"boat_rust", Vector3(1.66, 0.40, 2.6), Vector3.RIGHT, Vector2(0.4, 0.7), 0.0, 0.9],
		[&"boat_rust", Vector3(1.66, 0.42, -0.6), Vector3.RIGHT, Vector2(0.3, 0.6), 0.0, 0.8]],
	&"barge": [[&"boat_algae", Vector3(2.02, 0.05, 0), Vector3.RIGHT, Vector2(11.0, 0.28), 0.0, 0.9], [&"boat_rust", Vector3(2.03, 0.30, -2.4), Vector3.RIGHT, Vector2(0.5, 0.8), 0.0, 1.0],
		[&"boat_rust", Vector3(2.03, 0.30, 0.8), Vector3.RIGHT, Vector2(0.4, 0.7), 0.0, 0.9], [&"boat_scrape", Vector3(2.035, 0.42, -4.4), Vector3.RIGHT, Vector2(1.8, 0.3), 0.02, 0.9]],
	&"houseboat": [[&"boat_algae", Vector3(1.98, 0.05, 0), Vector3.RIGHT, Vector2(8.0, 0.26), 0.0, 0.9]],
}


static func on(c: CraftView) -> void:
	var m := c.model
	var title: String = c.data.get("title", "")
	if title != "" and NAMES.has(c.data.kind):
		var n: Array = NAMES[c.data.kind]
		for s: float in [-1.0, 1.0]:
			var flip := Vector3(s, 1, 1)
			m.letter(TranslationServer.translate(title), (n[0] as Vector3) * flip, ((n[1] as Vector3) * flip).normalized(), n[2], Color(n[3]), &"", clampf(float(n[2]) * 380.0, 30.0, 110.0))
	for t: Array in TRACES.get(c.data.kind, []):
		for s: float in [-1.0, 1.0]:
			var e := t.duplicate()
			e[1] = (t[1] as Vector3) * Vector3(s, 1, 1)
			e[2] = (t[2] as Vector3) * Vector3(s, 1, 1)
			Wear.add_all(m, [e])
	if c.data.kind == &"sail":
		for cloth: StringName in [&"Pennant"]:
			var mi := m.part(cloth)
			if mi:
				var mat := ShaderMaterial.new()
				mat.shader = Harbor.CLOTH
				mat.set_shader_parameter(&"color", Palette.natural(Color("ef6b4c")))
				mat.set_shader_parameter(&"root", 0.02)
				mat.set_shader_parameter(&"strength", 0.4)
				mi.material_override = mat
		if not c.data.has("route"):                 # im Hafen sind die Segel geborgen
			for id: StringName in [&"Jib"]:
				if m.part(id):
					m.part(id).visible = false


static func animate(c: CraftView, spun: float) -> void:
	var m := c.model
	match c.data.kind:
		&"sail":
			var way := Vector2(-c.global_basis.z.x, -c.global_basis.z.z).normalized()
			var wind := Waves.WIND_TO.normalized()
			var boom := FleetPlan.boom_angle(way, wind) if c.data.has("route") else 0.0
			m.turn(&"Boom", Basis(Vector3.UP, boom + 0.02 * sin(Waves.time * 1.7)))
			m.turn(&"Jib", Basis(Vector3.UP, boom * 0.6))
			m.turn(&"Pennant", Basis(Vector3.UP, atan2(wind.x, wind.y) - c.global_rotation.y))
		&"skiff":
			m.turn(&"Motor", Basis(Vector3.UP, -c.helm * 0.4))
			m.turn(&"Prop", Basis(Vector3.BACK, spun))
		&"shell":
			var sweep := 0.55 * cos(c.beat)
			var lift := 0.17 * maxf(0.0, -sin(c.beat)) - 0.03
			m.turn(&"OarL", Basis(Vector3.UP, sweep) * Basis(Vector3.BACK, -lift))
			m.turn(&"OarR", Basis(Vector3.UP, -sweep) * Basis(Vector3.BACK, lift))
		&"board":
			# Neben dem Brett, durch beide Hände (Sailor, Rolle stand)
			var stroke := sin(c.beat)
			m.part(&"Paddle").transform = Transform3D(Basis(Vector3.RIGHT, -0.22 * stroke) * Basis(Vector3.BACK, 0.65), Vector3(0.50 - 0.05 * stroke, 0.34, -0.36 + 0.08 * stroke))
		&"pedalo":
			m.turn(&"Crank0", Basis(Vector3.RIGHT, -c.beat))
			m.turn(&"Crank1", Basis(Vector3.RIGHT, -c.beat - PI * 0.5))
			m.turn(&"Paddle", Basis(Vector3.RIGHT, -c.beat * 1.6))
			m.turn(&"Tiller", Basis(Vector3.UP, -c.helm * 0.5))
			m.turn(&"Rudder", Basis(Vector3.UP, -c.helm * 0.5))
