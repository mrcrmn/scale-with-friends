class_name LogoPlate
extends Node3D
## Firmenlogo an einem eigenen Ort (Tor, Windrad, Riesenbatterie). Zeigt nach +Z und baut sich neu, sobald
## sich Name oder Farben der Firma ändern. wide: daneben noch der Firmenname. Mit size 0 zeigt es nichts und
## meldet nur neue Farben (changed).

signal changed(brand: Brand)

const CHECK_EVERY := 0.5

var size := 1.0
var wide := 0.0                  ## Breite für den Namen rechts daneben, 0 = nur das Logo
var _sig := 0
var _t := 0.0


func _init(s := 1.0, name_width := 0.0) -> void:
	size = s
	wide = name_width
	name = "Logo"


static func brand() -> Brand:
	return Game.sim.brand if Game.sim != null else Brand.new()


func _ready() -> void:
	refresh()


func _process(delta: float) -> void:
	_t += delta
	if _t >= CHECK_EVERY:
		_t = 0.0
		if size <= 0.0 or is_visible_in_tree():
			refresh()


func refresh() -> void:
	var b := brand()
	var d := b.to_dict()
	d.erase("rev")
	var sig := hash(d) + 1
	if sig == _sig:
		return
	_sig = sig
	for c in get_children():
		c.queue_free()
	if size > 0.0:
		add_child(BrandSign.logo(b, size))
	if wide > 0.0:
		var l := Shapes.label(b.company, 128)
		l.outline_size = 0
		l.double_sided = false
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.position = Vector3(size * 0.62, 0.0, 0.0)
		l.pixel_size = minf(size * 0.0056, wide / maxf(1.0, b.company.length() * 128 * 0.56))
		add_child(l)
	changed.emit(b)
