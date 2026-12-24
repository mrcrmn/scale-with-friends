class_name FishMarket
extends Node3D
## Fischgenossenschaft an einer Anlegestelle: Preistafel mit Federwaage, daneben die Fischkiste. E verkauft, was
## man in der Hotbar hat, was bei der Kiste liegt und die Fische im Boot, das hier festgemacht ist.
## Vorderseite zeigt nach −Z.

const LOOK_S := 0.5              ## so oft wird neu gerechnet, was man gerade verkaufen könnte
const FULL_KG := 60.0            ## Zeiger ganz herum
const HOPS := 6                  ## so viele Fische hüpfen sichtbar in die Kiste

var sync: FishingSync
var index := 0
var _model: Node3D
var _needle: Node3D
var _rows: Array[Label3D] = []
var _foot: Label3D
var _wait := 0.0
var _chalk_wait := 0.0
var _said := ""
var _offer := {"n": 0, "sum": 0.0, "kg": 0.0}
var _load := 0.0


func _init(s: FishingSync, i: int) -> void:
	sync = s
	index = i
	name = "Fischmarkt%d" % i


func _ready() -> void:
	_model = ModelShelf.take("fishing.glb", &"price_board")
	add_child(_model)
	_needle = _model.find_child("Needle_Scale*", true, false)
	FindSpot.print_on(_model, "head", tr("VALLEY FISH CO-OP"), Color("35566b"))
	_write_chalk()
	for m in ModelLib.meshes(self):
		m.visibility_range_end = 160.0
	var body := FindSpot._body()
	FindSpot._box(body, Vector3(0.72, 1.92, 0.22), Transform3D(Basis(), Vector3(0.0, 0.96, 0.04)))
	FindSpot._box(body, Vector3(0.66, 0.50, 0.46), Transform3D(Basis(Vector3.UP, 0.1), Vector3(0.78, 0.25, 0.02)))
	add_child(body)


## Kreide: je Stufe eine Zeile mit ihren Preisen, darunter die Marktlage.
func _write_chalk() -> void:
	var place: Array = ((_model.get_meta("extras", {}) as Dictionary).get("texts", {}) as Dictionary).get("chalk", [])
	if place.size() < 5:
		return
	var mid := Vector3(place[0], place[1], place[2] - 0.002)
	var wide: float = place[3]
	var high: float = place[4]
	var step := high / 6.4
	for i in FishRarity.NAMES.size():
		var low := INF
		var top := 0.0
		for f in FishBook.fish():
			if f.rarity == i and not f.junk:
				low = minf(low, f.worth(f.kg.x))
				top = maxf(top, f.worth(f.kg.y))
		var y := mid.y + high * 0.5 - step * (i + 0.75)
		var tint := FishRarity.color(i).lerp(Color.WHITE, 0.25)
		_line(Vector3(mid.x + wide * 0.5, y, mid.z), tr(FishRarity.title(i)), tint, HORIZONTAL_ALIGNMENT_LEFT, step * 0.62)
		_rows.append(_line(Vector3(mid.x - wide * 0.5, y, mid.z), "€%d–%d" % [roundi(low), roundi(top)], tint, HORIZONTAL_ALIGNMENT_RIGHT, step * 0.62))
	_foot = _line(Vector3(mid.x, mid.y - high * 0.5 + step * 0.62, mid.z), "", Color("fff3d0"), HORIZONTAL_ALIGNMENT_CENTER, step * 0.50)


## Von vorn gesehen liegt links bei +x (die Tafel schaut nach −Z).
func _line(at: Vector3, text: String, color: Color, align: HorizontalAlignment, height: float) -> Label3D:
	var l := Shapes.label(text, 48, color)
	l.font = UiKit.font(&"title")
	l.outline_size = 0
	l.shaded = true
	l.double_sided = false
	l.horizontal_alignment = align
	l.pixel_size = height / 48.0
	l.visibility_range_end = 26.0
	l.transform = Transform3D(Basis(Vector3.UP, PI), at)
	add_child(l)
	return l


func _process(dt: float) -> void:
	var blob: Blob = sync.world.local_blob
	_wait -= dt
	if _wait <= 0.0 and blob:
		_wait = LOOK_S
		_look(blob)
	if _needle:
		_load = lerpf(_load, clampf(_offer.kg / FULL_KG, 0.0, 1.0), 1.0 - exp(-5.0 * dt))
		_needle.rotation.z = -_load * TAU * 0.8 + sin(Time.get_ticks_msec() * 0.018) * 0.05 * minf(_load * 4.0, 1.0)


func _look(blob: Blob) -> void:
	if Game.sim == null:
		return
	var clock := Game.sim.clock
	var text := FishText.market(sync.book(), clock.day, clock.hours)
	if text != _said and _foot:
		_said = text
		_foot.text = text
	if blob.global_position.distance_to(global_position) > FishingSync.TRUST + 1.0:
		_offer = {"n": 0, "sum": 0.0, "kg": 0.0}
		return
	var o := sync.on_offer(blob, index)
	var list: Array = o.pocket.duplicate()
	for p: Prop in o.props:
		list.append({"id": p.data.id, "kg": FishingSync.weight_of(p.item)})
	var kg := 0.0
	for e: Dictionary in list:
		kg += float(e.kg)
	_offer = {"n": list.size(), "sum": sync.book().quote(list, clock.day, clock.hours).sum, "kg": kg}


func interaction_prompt(_blob: Node) -> String:
	if int(_offer.n) == 0:
		return tr("Bring fish here, or moor your boat close by.")
	if int(_offer.n) == 1:
		return Fmt.t("E: Sell the fish for %s") % Fmt.money(_offer.sum)
	return Fmt.t("E: Sell %d fish for %s") % [_offer.n, Fmt.money(_offer.sum)]


func interact(blob: Node) -> void:
	if blob is Blob and (blob as Blob).local:
		_look(blob)
		sync.ask_sell(index)
		_wait = LOOK_S


## Verkauft: Die Fische hüpfen in die Kiste, die Kasse klingelt.
func celebrate(rows: Array, sum: float) -> void:
	var box := Vector3(0.78, 0.42, 0.02)
	var at := to_global(box)
	Sfx.play("ui_cash", at, 2.0)
	_wait = 0.0
	if Fx._on():
		Fx.stage.word("+" + Fmt.money(sum), at + Vector3.UP * 1.0, UiKit.BUTTER, 0.30, 2.2)
		Fx.stage.burst(FxParticles.Form.COIN, clampi(roundi(sum / 12.0), 6, 40), at + Vector3.UP * 0.2, {"colors": Fx.GOLD, "speed": Vector2(2.0, 4.2),
			"life": Vector2(0.8, 1.5), "size": Vector2(0.05, 0.08), "spread": 0.4, "gravity": 7.0, "ground": global_position.y})
	for i in mini(rows.size(), HOPS):
		var f := FishBook.find(rows[i][0])
		if f:
			_hop(f, box, i * 0.13)


func _hop(f: FishData, box: Vector3, delay: float) -> void:
	var v := ItemVisual.build(f)
	var small := minf(1.0, 0.55 / f.size.z)
	add_child(v)
	v.visible = false
	var turn := randf_range(-0.5, 0.5)
	var from := box + Vector3(randf_range(-0.1, 0.1), 1.15, -0.55)
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void: v.visible = true)
	tw.tween_method(func(t: float) -> void:
		v.position = from.lerp(box - Vector3.UP * 0.15, t) + Vector3.UP * sin(t * PI) * 0.35
		v.basis = Basis.from_euler(Vector3(t * 3.0, PI * 0.5 + turn, t * 2.0)).scaled(Vector3.ONE * small * (1.0 - 0.35 * t)), 0.0, 1.0, 0.42)
	tw.tween_callback(func() -> void:
		Sfx.play("fish_flap", to_global(box), -10.0, randf_range(0.9, 1.25))
		v.queue_free())
