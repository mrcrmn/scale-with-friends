extends GutTest
## Grafik-Looks: Daten, Reihenfolge, Shader-Fassungen und der Steckplatz in allen beleuchteten Shadern.

const SLOT := "res://world/look/shaders/look.gdshaderinc"
## Rechnen ihr Licht mit Absicht selbst: Staub streut es und bleibt in jedem Look weich.
const OWN_LIGHT: Array[String] = ["res://effects/shaders/puff.gdshader"]


func test_reihum_und_zurueck() -> void:
	var id := &"classic"
	for i in LookSwitch.IDS.size():
		assert_eq(id, LookSwitch.IDS[i])
		id = LookSwitch.next(id)
	assert_eq(id, &"classic")
	assert_eq(LookSwitch.next(&"gibt_es_nicht"), &"classic")


func test_jeder_look_ist_vollstaendig() -> void:
	var names := {}
	for id in LookSwitch.IDS:
		var d := LookSwitch.load_data(id)
		assert_eq(d.id, id)
		assert_ne(d.blurb, "")
		names[d.display_name] = true
		if id != &"classic":
			assert_true(FileAccess.file_exists(d.surface), d.surface)
			assert_true(load(d.screen) is Shader, d.screen)
	assert_eq(names.size(), LookSwitch.IDS.size(), "eigene Namen")


func test_classic_ist_neutral() -> void:
	var d := LookSwitch.load_data(&"classic")
	var plain := LookData.new()
	for p in d.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			assert_eq(d.get(p.name), plain.get(p.name), p.name)
	for f: String in ["sun", "moon", "ambient", "ambient_night", "exposure", "exposure_night", "contrast", "saturation"]:
		assert_eq(float(plain.get(f)), 1.0, f)
	assert_eq(plain.surface + plain.screen + plain.pattern, "")


## Jeder Shader mit Licht hat den Steckplatz, sonst bliebe er in jedem Look, wie er ist.
func test_alle_beleuchteten_shader_haben_den_steckplatz() -> void:
	var seen := 0
	for path in _shaders("res://"):
		var code := FileAccess.get_file_as_string(path)
		if not code.contains("shader_type spatial") or RegEx.create_from_string("render_mode[^;]*unshaded").search(code):
			continue
		if path.begins_with("res://world/look/"):
			continue
		if path in OWN_LIGHT:
			assert_string_contains(code, "void light()")
			continue
		seen += 1
		for part: String in [SLOT, "LOOK_VERTEX", "LOOK_FRAGMENT(", "LOOK_LIGHT"]:
			assert_true(code.contains(part), "%s: %s" % [path, part])
	assert_gt(seen, 20)


func test_fassung_eines_eigenen_shaders() -> void:
	var own := "shader_type spatial;\n#include \"%s\"\n#include \"flight.gdshaderinc\"\n#include \"res://a/b.gdshaderinc\"\n" % SLOT
	var text := LookSurface.with_look(own, "res://effects/shaders/solid.gdshader", "res://x/comic.gdshaderinc")
	assert_string_contains(text, "#include \"res://x/comic.gdshaderinc\"")
	assert_string_contains(text, "#include \"res://effects/shaders/flight.gdshaderinc\"")
	assert_string_contains(text, "#include \"res://a/b.gdshaderinc\"")
	assert_false(text.contains(SLOT))
	assert_eq(LookSurface.with_look("shader_type spatial;", "res://a.gdshader", "res://x.gdshaderinc"), "")


func test_schluessel_eines_materials() -> void:
	var m := StandardMaterial3D.new()
	assert_eq(LookSurface.key(m), "plain")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	assert_eq(LookSurface.key(m), "cull_disabled|EMISSION")
	var code := LookSurface.code(LookSurface.key(m), "res://x.gdshaderinc")
	assert_string_contains(code, "cull_disabled;")
	assert_string_contains(code, "#define WITH_EMISSION")
	assert_lt(code.find("res://x.gdshaderinc"), code.find(LookSurface.BODY), "erst der Look, dann die Fläche")


## Bildschirme, Schrift und Leuchten bleiben, wie sie sind: So bleibt alles lesbar.
func test_unbeleuchtetes_bleibt() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	assert_eq(LookSurface.key(m), "")
	m = StandardMaterial3D.new()
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	assert_eq(LookSurface.key(m), "")


func test_look_wird_gespeichert() -> void:
	var path := "user://test_look.cfg"
	var a := FxSettings.new()
	a.look = &"clay"
	a.write(path)
	var b := FxSettings.new()
	b.read(path)
	assert_eq(b.look, &"clay")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_auswahl_im_fenster() -> void:
	var before := FxSettings.shared().look
	var panel := FxPanel.new()
	add_child(panel)
	assert_eq(panel._looks.size(), LookSwitch.IDS.size())
	panel._pick_look(&"comic")
	assert_eq(FxSettings.shared().look, &"comic")
	assert_true((panel._looks[&"comic"] as Button).button_pressed)
	assert_false((panel._looks[&"classic"] as Button).button_pressed)
	panel.free()
	FxSettings.shared().look = before


func _shaders(dir: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gdshader"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if d not in ["addons", "build", ".godot"]:
			out.append_array(_shaders(dir.path_join(d)))
	return out
