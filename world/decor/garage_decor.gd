class_name GarageDecor
extends DecorSet
## Einrichtung und Krimskrams in der Garage. Koordinaten wie im Raum, an dem die Gruppe hängt.
## Was wo steht und ab welchem Meilenstein, sagt GaragePlan. Alles Feste einer Stufe wird zu einem Netz
## verschmolzen (ein Zeichenaufruf je Material), und die Schatten wirft ein zweites, unsichtbares Netz
## ohne Materialien: Sonne und Deckenlampen zeichnen es viele Male je Bild. Eigene Knoten haben nur Uhr,
## Lampe, Katze und Leuchtschilder. Nichts wird übertragen: Host und Gast lesen denselben Spielstand.

const TEXT_SIGHT := 9.0                 ## Beschriftungen darüber hinaus weglassen (m)
const PET_SIGHT := 9.0                  ## bis hier atmet die Katze
const FADE_IN := 1.2
const SCREEN := preload("res://world/decor/garage_screen.gdshader")
const LEFT_CIRCUIT := 1                 ## Lampe und Neonschrift hängen an der linken Leiste
const RIGHT_CIRCUIT := 2                ## Fernseher an der rechten

var _stages: Array[Dictionary] = []     ## {"from", "until", "node", "body", "shown", "solid"}
var _powered: Array[Dictionary] = []    ## {"node", "lit", "circuit", "lights", "screen", "dusk", "on"}
var _hour: Node3D
var _minute: Node3D
var _cat: Node3D
var _ear: Node3D
var _ear_rest := Basis()
var _poll := 0.0
var _t := 0.0


func _ready() -> void:
	file = "garage_decor.glb"
	sight = 45.0
	name = "GaragenDeko"
	var by_stage := {}
	for piece in GaragePlan.PIECES:
		var key := [piece.get("from", GaragePlan.ALWAYS), piece.get("until", GaragePlan.ALWAYS)]
		if not by_stage.has(key):
			by_stage[key] = []
		by_stage[key].append(piece)
	for key: Array in by_stage:
		_stages.append(_build_stage(key[0], key[1], by_stage[key]))
	_refresh(false)


func _build_stage(from: StringName, until: StringName, pieces: Array) -> Dictionary:
	var node := Node3D.new()
	node.name = "Immer" if from == GaragePlan.ALWAYS and until == GaragePlan.ALWAYS else "Ab_%s_bis_%s" % [from, until]
	add_child(node)
	var body := StaticBody3D.new()
	node.add_child(body)
	var merged := {}                    ## Material → SurfaceTool
	var caster := SurfaceTool.new()
	caster.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece: Dictionary in pieces:
		var xf := GaragePlan.pose(piece)
		if piece.get("live", false):
			_add_live(node, piece, xf)
		else:
			_merge(merged, piece, xf)
		if not piece.get("flat", false):
			for part: Dictionary in _model_parts(file, piece.model):
				for i in (part.mesh as Mesh).get_surface_count():
					caster.append_from(MeshSource.of(part.mesh), i, xf * part.xf)
		if piece.has("box"):
			_add_box(body, xf, piece.box)
		if piece.model == &"tv":
			var picture := _screen(node, 0, Vector2(0.352, 0.278), xf * Transform3D(Basis(), Vector3(-0.058, 0.665, 0.1988)))
			_power(null, RIGHT_CIRCUIT, [], picture)
		_add_texts(node, piece.model, xf)
	var mesh := ArrayMesh.new()
	for mat: Material in merged:
		merged[mat].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	_add_mesh(node, mesh, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_add_mesh(node, _outline(caster), GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	return {"from": from, "until": until, "node": node, "body": body, "shown": true, "solid": true}


func _merge(into: Dictionary, piece: Dictionary, xf: Transform3D) -> void:
	for part: Dictionary in _model_parts(file, piece.model):
		var mesh: Mesh = part.mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i)
			if mat == Kit.material("tint"):
				mat = Palette.mat(piece.get("tint", Color.WHITE))
			if not into.has(mat):
				into[mat] = SurfaceTool.new()
				into[mat].begin(Mesh.PRIMITIVE_TRIANGLES)
			into[mat].append_from(MeshSource.of(mesh), i, xf * part.xf)


## Nur die Form, ohne Normalen und Materialien: So teilen sich die Dreiecke ihre Punkte.
static func _outline(from: SurfaceTool) -> ArrayMesh:
	var full := from.commit_to_arrays()
	var mesh := ArrayMesh.new()
	if full.is_empty() or full[Mesh.ARRAY_VERTEX] == null:
		return mesh                     # Stufe nur mit Wandschmuck
	var bare := []
	bare.resize(Mesh.ARRAY_MAX)
	bare[Mesh.ARRAY_VERTEX] = full[Mesh.ARRAY_VERTEX]
	bare[Mesh.ARRAY_INDEX] = full[Mesh.ARRAY_INDEX]
	var weld := SurfaceTool.new()
	weld.create_from_arrays(bare)
	weld.index()
	return weld.commit(mesh)


func _add_mesh(node: Node3D, mesh: ArrayMesh, shadow: GeometryInstance3D.ShadowCastingSetting) -> void:
	if mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = shadow
	mi.visibility_range_end = sight
	node.add_child(mi)


func _dress(mi: GeometryInstance3D) -> void:
	mi.visibility_range_end = sight
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_box(body: StaticBody3D, xf: Transform3D, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	col.transform = xf * Transform3D(Basis(), Vector3.UP * size.y * 0.5)
	body.add_child(col)


# --- Bewegliches und Leuchtendes ----------------------------------------------------------------

func _add_live(node: Node3D, piece: Dictionary, xf: Transform3D) -> void:
	var mi := ModelShelf.take(file, piece.model)
	mi.transform = xf
	node.add_child(mi)
	for part in ModelLib.meshes(mi):
		# Bewegtes wirft keinen Schatten, sonst zeichnen die Deckenlampen ihre Schatten jedes Bild neu
		_dress(part)
	match piece.model:
		&"clock":
			_hour = mi.find_child("Hour", true, false)
			_minute = mi.find_child("Minute", true, false)
		&"cat":
			_cat = mi
			_cat.add_to_group(FavorFind.PET)
			_ear = mi.find_child("Ear", true, false)
			_ear_rest = _ear.basis
		&"lamp":
			var shade := mi.find_child("Shade", true, false) as MeshInstance3D
			var light := _glow(mi, Vector3(0, 1.30, 0), Color("ffcf8f"), 1.1, 3.2)
			for i in shade.mesh.get_surface_count():
				if shade.get_active_material(i) == ModelLib.material("cream"):
					shade.set_surface_override_material(i, Palette.mat(Color("ffdca6"), 0.9))
			_power(shade, LEFT_CIRCUIT, [light], null, true)
		&"neon":
			_power(mi, LEFT_CIRCUIT, [_glow(mi, Vector3(-0.1, 0, 0.35), Color("ff6f98"), 0.55, 2.6)])
		&"arcade":
			var screen := _screen(mi, 1, Vector2(0.412, 0.322), Transform3D(Basis(Vector3.RIGHT, -0.281), Vector3(0, 1.1528, 0.1070)))
			_power(mi, LEFT_CIRCUIT, [], screen)


func _glow(parent: Node3D, at: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 18.0
	light.distance_fade_length = 6.0
	parent.add_child(light)
	return light


func _screen(parent: Node3D, game: int, size: Vector2, xf: Transform3D) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := ShaderMaterial.new()
	mat.shader = SCREEN
	mat.set_shader_parameter(&"game", game)
	quad.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.transform = xf
	_dress(mi)
	parent.add_child(mi)
	return mi


## node: leuchtende Flächen, die ohne Strom dunkel werden. dusk: leuchtet nur abends und nachts.
func _power(node: MeshInstance3D, circuit: int, lights: Array, screen: MeshInstance3D = null, dusk := false) -> void:
	var lit := {}                       ## Fläche → leuchtendes Material
	for i in node.mesh.get_surface_count() if node else 0:
		var mat := node.get_active_material(i) as StandardMaterial3D
		if mat and mat.emission_enabled:
			lit[i] = mat
	_powered.append({"node": node, "lit": lit, "circuit": circuit, "lights": lights, "screen": screen, "dusk": dusk, "on": true})


func _switch(entry: Dictionary, on: bool) -> void:
	if entry.on == on:
		return
	entry.on = on
	for light: OmniLight3D in entry.lights:
		light.visible = on
	if entry.screen:
		(entry.screen as MeshInstance3D).visible = on
	var mi: MeshInstance3D = entry.node
	if mi == null:
		return
	var lit: Dictionary = entry.lit
	for i: int in lit:
		mi.set_surface_override_material(i, lit[i] if on else _dark(lit[i]))


static func _dark(mat: StandardMaterial3D) -> StandardMaterial3D:
	var off := mat.duplicate() as StandardMaterial3D
	off.emission_enabled = false
	off.albedo_color = mat.albedo_color.darkened(0.25)
	return off


# --- Beschriftung -------------------------------------------------------------------------------

func _add_texts(node: Node3D, model: StringName, xf: Transform3D) -> void:
	for line in GaragePlan.TEXTS:
		if line.model != model:
			continue
		var l := Shapes.label(_fill(tr(line.text)), 48, Color(line.color))
		l.pixel_size = float(line.size) / 48.0
		l.outline_size = 0
		l.double_sided = false
		l.line_spacing = -8.0
		l.transform = xf * GaragePlan.pose(line)
		l.visibility_range_end = TEXT_SIGHT
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if "{" in line.text:
			l.set_meta(&"text", line.text)
		node.add_child(l)


static func _fill(text: String) -> String:
	var company := Game.sim.brand.company if Game.sim else Brand.DEFAULT_NAME
	return text.replace("{company}", company).replace("{seed}", "€%d,000" % roundi(Funding.SEED_AMOUNT / 1000.0))


# --- Ablauf -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	_poll -= delta
	if _poll <= 0.0:
		_poll = 1.0
		_refresh(true)
	_breathe()


## Einmal je Sekunde: Uhr, Meilensteine, Strom.
func _refresh(fade: bool) -> void:
	var sim := Game.sim
	var hours := sim.clock.hours if sim else 9.0
	_hour.rotation.z = -TAU * fposmod(hours, 12.0) / 12.0
	_minute.rotation.z = -TAU * fposmod(hours, 1.0)
	var reached := GaragePlan.flags(sim)
	for stage in _stages:
		_show_stage(stage, GaragePlan.is_stage_shown(stage.from, stage.until, reached), fade)
	var grid := sim.sites.grid_of(&"garage") if sim else null
	for entry in _powered:
		var on: bool = grid == null or grid.is_powered(entry.circuit)
		_switch(entry, on and (not entry.dusk or hours >= 17.5 or hours < 7.0))


func _show_stage(stage: Dictionary, shown: bool, fade: bool) -> void:
	var node: Node3D = stage.node
	if stage.shown != shown or not fade:
		stage.shown = shown
		node.visible = shown
		stage.solid = false
		for col: CollisionShape3D in stage.body.get_children():
			col.set_deferred(&"disabled", true)
		if shown:
			for l: Label3D in node.find_children("*", "Label3D", false, false):
				if l.has_meta(&"text"):
					l.text = _fill(tr(l.get_meta(&"text")))
			if fade:
				_fade_in(node)
	# Neue Stücke werden erst fest, wenn dort niemand mehr steht und keine Kiste liegt
	if shown and not stage.solid and (not fade or _is_clear(stage.body)):
		stage.solid = true
		for col: CollisionShape3D in stage.body.get_children():
			col.set_deferred(&"disabled", false)


func _fade_in(node: Node3D) -> void:
	for mi: GeometryInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		mi.transparency = 1.0
		create_tween().tween_property(mi, ^"transparency", 0.0, FADE_IN)


func _is_clear(body: StaticBody3D) -> bool:
	var space := get_world_3d().direct_space_state
	for col: CollisionShape3D in body.get_children():
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = col.shape
		q.transform = col.global_transform
		q.exclude = [body.get_rid()]
		for hit in space.intersect_shape(q, 8):
			if not (hit.collider is StaticBody3D):
				return false
	return true


## Die Katze atmet langsam und zuckt ab und zu mit dem Ohr.
func _breathe() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(_cat.global_position) > PET_SIGHT * PET_SIGHT:
		return
	var breath := sin(_t * 1.7)
	_cat.scale = Vector3(1.0 + 0.006 * breath, 1.0 + 0.022 * breath, 1.0 + 0.006 * breath)
	var twitch := fposmod(_t, 7.3)
	_ear.basis = _ear_rest * Basis(Vector3.FORWARD, 0.35 * sin(twitch * 26.0) * maxf(0.0, 1.0 - twitch * 2.2))
