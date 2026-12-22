class_name DentSkin
extends RefCounted
## Die Haut eines verbeulten Autos: hat zu jedem Material eine Fassung, die Dellen, Kratzer und Risse
## zeigen kann, und schickt ihnen die Trefferliste. Heile Autos behalten ihre gemeinsamen Materialien;
## erst der erste Treffer macht ein eigenes daraus.

const PANEL := preload("res://vehicles/damage/dented_panel.gdshader")
const GLASS := preload("res://vehicles/damage/dented_glass.gdshader")
## Lackiertes Blech; alles andere bekommt nur Schrammen
const PAINTED: Array[String] = ["paint", "trim", "steel", "plate", "frame"]

var _mats := {}                ## Vorlage → ShaderMaterial
var _twins := []               ## Kopien davon, die jemand anders benutzt (Regentropfen auf dem Glas)


## Fassung eines Materials mit Dellen.
func of(plain: Material) -> Material:
	if _mats.has(plain):
		return _mats[plain]
	var m := ShaderMaterial.new()
	if plain is ShaderMaterial:
		m = plain.duplicate() as ShaderMaterial
	elif plain is StandardMaterial3D:
		_copy(plain as StandardMaterial3D, m)
	else:
		return plain
	m.resource_name = plain.resource_name
	_mats[plain] = m
	return m


## Kopie eines Materials am Auto, z. B. mit Regentropfen darüber. Gehört das Vorbild zur verbeulten Haut,
## bekommt auch die Kopie jeden neuen Treffer zu sehen, bis release() sie wieder abmeldet.
func twin(m: Material) -> Material:
	var copy := m.duplicate() as Material
	if _mats.values().has(m):
		_twins.append(copy)
	return copy


func release(copy: Material) -> void:
	_twins.erase(copy)


static func _copy(p: StandardMaterial3D, m: ShaderMaterial) -> void:
	var clear := p.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	m.shader = GLASS if clear else PANEL
	m.set_shader_parameter(&"albedo", p.albedo_color)
	m.set_shader_parameter(&"roughness", p.roughness)
	m.set_shader_parameter(&"specular", p.metallic_specular)
	m.set_shader_parameter(&"rim", p.rim if p.rim_enabled else 0.0)
	m.set_shader_parameter(&"rim_tint", p.rim_tint)
	if clear:
		return
	m.set_shader_parameter(&"metallic", p.metallic)
	if p.emission_enabled:
		m.set_shader_parameter(&"emission", p.emission)
		m.set_shader_parameter(&"glow", p.emission_energy_multiplier)
	if p.albedo_texture and p.uv1_triplanar:
		m.set_shader_parameter(&"grained", true)
		m.set_shader_parameter(&"grain", p.albedo_texture)
		m.set_shader_parameter(&"grain_scale", p.uv1_scale)


## Kein Lack auf Gummi, Kunststoff und Stoff: slot ist der Materialname aus Blender.
func of_slot(plain: Material, slot: String) -> Material:
	var m := of(plain)
	if m is ShaderMaterial and (m as ShaderMaterial).shader == PANEL:
		(m as ShaderMaterial).set_shader_parameter(&"painted", 1.0 if PAINTED.has(slot.trim_prefix("swf_")) else 0.0)
	return m


## Trefferliste an alle Materialien.
func show(d: CarDamage) -> void:
	var at := PackedVector4Array()
	var dir := PackedVector4Array()
	for i in CarDamage.MAX:
		if i < d.power.size():
			at.append(Vector4(d.at[i].x, d.at[i].y, d.at[i].z, d.power[i]))
			# Die Falten hängen an der Stelle, nicht an der Reihenfolge der Treffer
			dir.append(Vector4(d.dir[i].x, d.dir[i].y, d.dir[i].z, fposmod(d.at[i].x * 3.7 + d.at[i].y * 5.3 + d.at[i].z * 1.9, 1.0)))
		else:
			at.append(Vector4.ZERO)
			dir.append(Vector4(1, 0, 0, 0))
	for m: Material in _mats.values() + _twins:
		var s := m as ShaderMaterial
		s.set_shader_parameter(&"hit_at", at)
		s.set_shader_parameter(&"hit_dir", dir)
		s.set_shader_parameter(&"hit_count", d.power.size())


## Kugeln um die Dellen für MeshShaping.refine(), Mitte im Netz des Teils (at = dessen Ursprung am Auto).
static func reach(d: CarDamage, at := Vector3.ZERO) -> PackedVector4Array:
	var out := PackedVector4Array()
	for i in d.power.size():
		var c := d.at[i] - at
		out.append(Vector4(c.x, c.y, c.z, lerpf(CarDamage.RADIUS.x, CarDamage.RADIUS.y, d.power[i]) / 0.78))
	return out
