class_name ShopsLife
extends Node3D
## Leben an Läden und Ständen: Verkäufer und Gäste (nur in der Nähe gebaut und bewegt), Leuchtreklame und
## Lichterketten am Abend, wechselnde Kreidetafel und Schlagzeilen, Steppenläufer am Diner.
## Uhrzeit kommt aus der Welt, deshalb sehen Host und Gast dasselbe.

const SHOW := 34.0                 ## ab hier erscheinen die Blobs …
const HIDE := 40.0                 ## … und ab hier verschwinden sie wieder
const GREET := 7.0                 ## Verkäufer schauen und winken
const FACE := 16.0                 ## bis hier bewegen sich Augen und Mund
const SIZE := 1.18                 ## Blob-Größe; Spieler sind etwas größer
const CHECK_S := 0.25
const BLINK_S := 0.08              ## Takt des Lauflichts
const DAY_GLOW := 0.22             ## Leuchtstärke am Tag
const HOUR_S := 50.0               ## Sekunden je Spielstunde bei Tempo 1
const WEED_R := 0.38
## Leuchtende Materialien: Stärke im Dunkeln
const GLOW := {"shop_glow": 1.5, "shop_bulb": 2.0, "shop_bulb_b": 2.0, "shop_bulb_c": 2.0, "shop_neon": 2.4, "shop_neon_b": 2.0, "shop_screen": 1.0}

const JOKES := [
	"Our latte has better margins than your startup.",
	"Free Wi-Fi. Paid outlets.",
	"Espresso: the only product here with traction.",
	"Pivoted from tea to coffee. Raised $4M.",
	"Pre-revenue? Pre-pay.",
	"We take cash, card and 0.01% equity.",
	"Flat white. Like your growth curve.",
	"No pitching before the first sip.",
	"Today: humble pie. Founders eat free.",
	"Our croissants are made by Al. Al is a baker.",
	"Decaf is just technical debt.",
	"Hiring: 10x barista. Pay: 1x.",
	"Runway: two cups left.",
	"Stealth-mode cookies. Ask quietly.",
]
const JOKE_HOURS := 4.0
## Falls noch nichts in der Nachrichten-App steht
const HEADLINES := [
	"Local garage hums again, neighbors hum back",
	"Cloud found to be someone's basement",
	"Experts agree: experts can be automated",
	"Town's only GPU sold twice before lunch",
]

var plan: ShopsPlan
var night := -1.0                  ## 0 Tag bis 1 dunkel; -1 = noch nichts gesetzt
var _t := 0.0
var _blink := 0.0
var _check := 0.0
var _slow := 0.0
var _folk: Array[Dictionary] = []          ## {who, model, mood, near, wait}
var _lamps: Array[Dictionary] = []         ## {node, energy}
var _weeds: Array[Dictionary] = []         ## {node, path, length, speed, phase}
var _texts := {}                           ## id → Array[Label3D]
var _clock: DayClock


func _init(shops: ShopsPlan) -> void:
	plan = shops
	name = "Leben"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for who in plan.people:
		_folk.append({"who": who, "model": null, "mood": null, "near": false, "wait": 0.0})


func watch(id: StringName, label: Label3D) -> void:
	if id != &"":
		_texts.get_or_add(id, []).append(label)


func add_lamp(l: Dictionary) -> void:
	var o := OmniLight3D.new()
	o.position = l.pos
	o.light_color = l.color
	o.omni_range = l.reach
	o.light_energy = 0.0
	o.visible = false
	o.distance_fade_enabled = true
	o.distance_fade_begin = 55.0
	o.distance_fade_length = 20.0
	add_child(o)
	_lamps.append({"node": o, "energy": float(l.energy)})


func add_weed(w: Dictionary, node: MeshInstance3D) -> void:
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var length := 0.0
	for i in w.path.size() - 1:
		length += (w.path[i + 1] as Vector3).distance_to(w.path[i])
	_weeds.append({"node": node, "path": w.path, "length": length, "speed": w.speed, "phase": w.phase})


func _ready() -> void:
	var world := get_tree().get_first_node_in_group("world")
	if world and world.get("day_night"):
		_clock = world.day_night.clock
	_make_talkative()
	_refresh_texts()
	_apply_night()


func _process(delta: float) -> void:
	_t += delta
	_check -= delta
	_slow -= delta
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := cam.global_position
	if _check <= 0.0:
		_check = CHECK_S
		_apply_night()
		for f in _folk:
			_show(f, eye.distance_to((f.who.xf as Transform3D).origin))
	if _slow <= 0.0:
		_slow = 5.0
		_refresh_texts()
	_blink -= delta
	if night > 0.05 and _blink <= 0.0:
		_blink = BLINK_S
		_chase()
	# Wer weiter weg steht, bewegt sich seltener, wer hinter der Kamera steht gar nicht
	var ahead := -cam.global_basis.z
	for f in _folk:
		if not f.near:
			continue
		f.wait += delta
		var to: Vector3 = f.who.xf.origin - eye
		var pause := 1.0 / 60.0 if to.length_squared() < 81.0 else (1.0 / 20.0 if to.length_squared() < 324.0 else 1.0 / 10.0)
		if f.wait >= pause * 0.9 and to.dot(ahead) > -2.0:
			_animate(f, minf(f.wait, 0.25), eye)
			f.wait = 0.0
	for w in _weeds:
		_roll(w, eye)


# --- Licht ------------------------------------------------------------------------------------------

## 0 am Tag bis 1 im Dunkeln; geht vor Sonnenuntergang an und nach Sonnenaufgang aus.
static func darkness(hours: float) -> float:
	return maxf(smoothstep(19.3, 20.8, hours), 1.0 - smoothstep(5.4, 6.6, hours))


func _apply_night() -> void:
	var now := darkness(_clock.hours) if _clock else 0.0
	if is_equal_approx(now, night):
		return
	night = now
	for key: String in GLOW:
		ModelLib.material(key).emission_energy_multiplier = lerpf(DAY_GLOW, GLOW[key], night)
	for l in _lamps:
		var o: OmniLight3D = l.node
		o.light_energy = l.energy * night
		o.visible = night > 0.02


## Lauflicht: drei Gruppen Birnen nacheinander, die Neonröhren flackern selten.
func _chase() -> void:
	var step := fposmod(_t * 2.4, 3.0)
	for i in 3:
		var key: String = ["shop_bulb", "shop_bulb_b", "shop_bulb_c"][i]
		var away := absf(fposmod(step - i + 1.5, 3.0) - 1.5)
		ModelLib.material(key).emission_energy_multiplier = lerpf(DAY_GLOW, float(GLOW[key]) * (0.45 + 0.75 * maxf(0.0, 1.0 - away)), night)
	var flicker := 0.35 if fposmod(_t, 11.0) < 0.09 or absf(fposmod(_t, 11.0) - 0.22) < 0.04 else 1.0
	ModelLib.material("shop_neon").emission_energy_multiplier = lerpf(DAY_GLOW, float(GLOW["shop_neon"]) * flicker, night)


# --- Schrift ------------------------------------------------------------------------------------------

func _refresh_texts() -> void:
	var hours := _clock.total_hours() if _clock else 0.0
	for l: Label3D in _texts.get(&"joke", []):
		l.text = tr(JOKES[joke_index(hours)])
	var boxes: Array = _texts.get(&"headline", [])
	for i in boxes.size():
		(boxes[i] as Label3D).text = _headline(i, hours)


static func joke_index(total_hours: float) -> int:
	return posmod(int(total_hours / JOKE_HOURS) * 5, JOKES.size())


## Neueste Meldungen der Nachrichten-App, je Kasten eine andere; sonst zeitlose Schlagzeilen.
func _headline(i: int, hours: float) -> String:
	var skip := i
	for k in range(Game.feed.items.size() - 1, -1, -1):
		var it: Dictionary = Game.feed.items[k]
		if StringName(it.get("app", "")) == PhoneFeed.NEWS:
			if skip == 0:
				var title := String(it.get("title", ""))
				return title if title.length() <= 64 else title.left(62).strip_edges() + "…"
			skip -= 1
	return tr(HEADLINES[posmod(int(hours / 24.0) + i, HEADLINES.size())])


# --- Blobs --------------------------------------------------------------------------------------------

## Wer etwas zu sagen hat (data/dialogs/<Ort>_<Tätigkeit>.tres), lässt sich ansprechen.
func _make_talkative() -> void:
	for i in _folk.size():
		var who: Dictionary = _folk[i].who
		var id := StringName("%s_%s" % [who.site, String(ShopsPlan.Act.find_key(who.act)).to_lower()])
		if DialogData.of(id) == null:
			continue
		var spot := TalkSpot.new(id, "shop/%d" % i, 0, TalkSpot.SIZE * SIZE)
		spot.transform = who.xf
		add_child(spot)
		_folk[i].spot = spot


func _show(f: Dictionary, distance: float) -> void:
	var near: bool = distance < (HIDE if f.near else SHOW)
	if near == f.near:
		return
	f.near = near
	if near and f.model == null:
		var who: Dictionary = f.who
		var m := BlobModel.new(who.color, who.hat)
		m.transform = who.xf
		m.scale = Vector3.ONE * SIZE
		add_child(m)
		f.model = m
		for part: GeometryInstance3D in m.find_children("*", "GeometryInstance3D", true, false):
			if part.get_aabb().get_longest_axis_size() < 0.4:              # Augen, Hände, Füße: kein eigener Schatten
				part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.mood = BlobMood.new(17 + _folk.find(f))
		if who.act == ShopsPlan.Act.SIT:
			for foot in m.feet:                                            # Beine nach vorn ausgestreckt
				foot.position += Vector3(0, 0.02, -0.26)
				foot.rotation.x = 0.55
	(f.model as BlobModel).visible = near


func _animate(f: Dictionary, delta: float, eye: Vector3) -> void:
	var m: BlobModel = f.model
	var mood: BlobMood = f.mood
	var act: ShopsPlan.Act = f.who.act
	var k: float = f.who.xf.origin.x * 0.7 + f.who.xf.origin.z      # jeder in seinem eigenen Takt
	var t := _t + k
	var to := m.global_transform.affine_inverse() * eye
	var greet := to.length() * SIZE < GREET and to.z < 0.5
	var spot: TalkSpot = f.get("spot")
	if spot and act != ShopsPlan.Act.SIT:                              # dreht sich im Gespräch um
		var way := angle_difference(m.rotation.y, spot.facing(f.who.xf.basis.get_euler().y))
		if absf(way) > 0.002:
			m.rotation.y += way * (1.0 - exp(-6.0 * delta))
	var want := BlobMood.Mood.HAPPY
	var arms := Vector2(0.25, 0.25)                                    # links, rechts: 0 hängt, 2 zeigt nach oben
	var lean := Vector2.ZERO
	match act:
		ShopsPlan.Act.SERVE:
			if greet:
				want = BlobMood.Mood.JOY
				arms.y = 2.0 + sin(t * 9.0) * 0.35
			else:
				arms = Vector2(0.75 + 0.25 * sin(t * 4.0), 0.75 + 0.25 * cos(t * 4.0))
				lean.y = 0.05 * sin(t * 2.0)
		ShopsPlan.Act.CHAT:
			var talks := sin(t * 0.55) > 0.0
			if talks:
				want = BlobMood.Mood.JOY if sin(t * 7.0) > -0.2 else BlobMood.Mood.HAPPY
				arms = Vector2(0.6 + 0.5 * sin(t * 3.1), 0.7 + 0.5 * sin(t * 2.3 + 1.0))
			lean.x = 0.05 * sin(t * 1.4)
		ShopsPlan.Act.SIT:
			arms = Vector2(0.55 + 0.1 * sin(t * 11.0), 0.55 + 0.1 * cos(t * 13.0))
			lean.y = -0.05
		ShopsPlan.Act.WAIT:
			lean.x = 0.07 * sin(t * 0.9)
			if fposmod(t, 9.0) < 2.4:
				want = BlobMood.Mood.STRAIN
		_:
			lean.x = 0.04 * sin(t * 1.1)
	mood.step(delta, want)
	if to.length() < FACE:                                             # weiter weg sieht man das Gesicht nicht mehr
		m.set_face(mood)
		if greet:
			m.look(atan2(-to.x, -to.z), atan2(to.y - 1.0, Vector2(to.x, to.z).length()))
		else:
			m.look(0.35 * sin(t * 0.6) * signf(sin(t * 0.23)), -0.08)
	m.arms[0].swing(Vector3(0, 0, -arms.x))
	m.arms[1].swing(Vector3(0, 0, arms.y))
	var breath := 1.0 + 0.018 * sin(t * 2.2)
	var wide := 1.0 / sqrt(breath)
	# In einem Zug setzen: Jede Änderung wandert durch alle Teile des Blobs
	m.pivot.transform = Transform3D(Basis.from_euler(Vector3(lean.y, 0.0, lean.x)) * Basis.from_scale(Vector3(wide, breath, wide)), m.pivot.position)


# --- Steppenläufer ---------------------------------------------------------------------------------------

## Rollt nach der Spieluhr den Weg entlang, hüpft und ist an den Enden kurz klein statt plötzlich weg.
func _roll(w: Dictionary, eye: Vector3) -> void:
	var node: MeshInstance3D = w.node
	var path: PackedVector3Array = w.path
	if eye.distance_to(path[path.size() / 2]) > 160.0:
		node.visible = false
		return
	node.visible = true
	var time := _clock.total_hours() * HOUR_S if _clock else _t
	var gust := time * float(w.speed) + 2.0 * sin(time * 0.31 + w.phase)
	var s := fposmod(gust + w.phase, w.length)
	var u: float = s / w.length * (path.size() - 1)
	var i := mini(int(u), path.size() - 2)
	var p := path[i].lerp(path[i + 1], u - i)
	var dir := (path[i + 1] - path[i]).normalized()
	var hop := absf(sin(s * 1.15 + w.phase)) * 0.28 * (0.6 + 0.4 * sin(s * 0.37))
	var size := smoothstep(0.0, 3.0, minf(s, w.length - s))
	var spin := Basis(dir.cross(Vector3.UP).normalized(), -s / WEED_R)
	node.transform = Transform3D(spin.scaled(Vector3.ONE * maxf(size, 0.01)), p + Vector3.UP * (WEED_R * size + hop))
