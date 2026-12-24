class_name StorePlan
extends RefCounted
## Was in einem begehbaren Laden wo steht (ohne Nodes): Regalfächer, Kasse, Licht, Kollision, Texte und
## Abziehbilder. Die Maße stehen nur in Blender (tools/blender/store_*.py) und reisen als Extras in der .glb mit;
## hier steht, welche Ware in welches Fach gehört.
## Raumsystem: Ursprung am Boden in der Mitte der Fassade, innen ist −Z, die Straße liegt bei +Z.

const FILES := {
	StoreShelf.BLITZBYTE: "store_blitzbyte.glb",
	StoreShelf.RACKLORD: "store_racklord.glb",
	StoreShelf.BLISS: "store_bliss.glb",
	StoreShelf.FROSTBYTE: "store_frostbyte.glb",
}
## Ware je Fach, in der Reihenfolge der Fächer aus Blender (vom Günstigen zum Teuren)
const GOODS := {
	StoreShelf.BLITZBYTE: [&"gpu_blitzbyte", &"gpu_hodler", &"gpu_verdia_lite", &"gpu_verdia", &"gpu_verdia_tri"],
	StoreShelf.RACKLORD: [&"server_deskjockey_4u", &"server_margherita_1u", &"server_racklord_2u"],
	StoreShelf.BLISS: [&"cuttermesser", &"antistatik_armband", &"akkuschrauber", &"cuttermesser_profi", &"antistatik_profi",
		&"akkuschrauber_profi", &"cuttermesser_industrie", &"akkuschrauber_industrie", &"rack_kit"],
	StoreShelf.FROSTBYTE: [&"fan_frostbyte", &"fan_gale", &"ac_portable", &"ac_split"],
}
const FLOOR := 0.05               ## Fußboden über der Straße, wie in store_parts.py
const GAP := 0.05                ## m Luft zwischen zwei Stücken
const SHOWN := 12                ## mehr stehen nie im Fach, auch wenn der Vorrat unbegrenzt ist

static var _cache := {}

var store: StringName
var texts := {}                  ## id → [x, y, z, Drehung, Neigung, Breite, Höhe]
var decals: Array = []           ## wie Wear.add_all() sie nimmt
var bays: Array[Dictionary] = [] ## {"item", "at", "w", "y", "room", "z0", "z1", "top", "show" (Vector2 y, z; y < 0 = keins)}
var spots := {}                  ## Name → Array[float]: x, y, z, Drehung, dann was der Punkt sonst braucht
var solids: Array[Dictionary] = []   ## {"at" (Transform3D), "size"}
var rounds: Array[Dictionary] = []   ## {"at" (Vector3), "radius", "height"}
## Raum innen: halbe Breite, Fassade, Rückwand, Decke; das Haus darum: halbe Breite, Tiefe, Höhe
var half := 0.0
var front := 0.0
var back := 0.0
var ceiling := 0.0
var outer := Vector3.ZERO


## Plan eines Ladens; null, solange es sein Modell noch nicht gibt.
static func of(id: StringName) -> StorePlan:
	if not _cache.has(id):
		var model := ModelShelf.take(FILES[id], &"Inside") if FILES.has(id) else null
		_cache[id] = StorePlan.new(id, model.get_meta("extras", {})) if model else null
		if model:
			model.free()
	return _cache[id]


func _init(id: StringName, extras: Dictionary) -> void:
	store = id
	texts = extras.get("texts", {})
	var plan: Dictionary = extras.get("plan", {})
	spots = plan.get("spots", {})
	var h: Array = spots.get("hull", [0, 0, 0, 0, 0, 0, 0])
	half = h[0]
	front = h[1]
	back = h[2]
	ceiling = h[3]
	outer = Vector3(h[4], h[6], h[5])
	for e: Array in _sorted(plan.get("solids", {})):
		solids.append({"at": Transform3D(Basis(Vector3.UP, e[6]), Vector3(e[0], e[1], e[2])), "size": Vector3(e[3], e[4], e[5])})
	for e: Array in _sorted(plan.get("rounds", {})):
		rounds.append({"at": Vector3(e[0], e[1], e[2]), "radius": e[3], "height": e[4]})
	for e: Dictionary in _sorted(plan.get("decals", {})):
		var a: Array = e.at
		decals.append([StringName(e.id), Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector2(a[6], a[7]), a[8], a[9]])
	var goods: Array = GOODS.get(id, [])
	for e: Array in _sorted(plan.get("bays", {})):
		bays.append({"item": goods[bays.size()] if bays.size() < goods.size() else &"",
			"at": Transform3D(Basis(Vector3.UP, e[3]), Vector3(e[0], e[1], e[2])),
			"w": e[4], "y": e[5], "room": e[6], "z0": e[7], "z1": e[8], "top": e[9], "show": Vector2(e[10], e[11])})


static func _sorted(d: Dictionary) -> Array:
	var keys := d.keys()
	keys.sort()
	return keys.map(func(k: Variant) -> Variant: return d[k])


func bay_of(item: StringName) -> int:
	for i in bays.size():
		if bays[i].item == item:
			return i
	return -1


func spot(id: String) -> Transform3D:
	var s: Array = spots.get(id, [0.0, 0.0, 0.0, 0.0])
	return Transform3D(Basis(Vector3.UP, s[3]), Vector3(s[0], s[1], s[2]))


## Zusätzlicher Wert eines Punkts (hinter Lage und Drehung), z. B. Stärke und Reichweite einer Lampe
func extra(id: String, i: int, fallback := 0.0) -> float:
	var s: Array = spots.get(id, [])
	return s[4 + i] if s.size() > 4 + i else fallback


## Alle Punkte, deren Name so beginnt, z. B. "lamp_"
func spots_like(prefix: String) -> Array[String]:
	var out: Array[String] = []
	for k: String in spots:
		if k.begins_with(prefix):
			out.append(k)
	out.sort()
	return out


## Liegt dieser Punkt (Koordinaten des Ladens) im Verkaufsraum? Die Türschwelle gehört noch dazu.
func holds(p: Vector3) -> bool:
	return absf(p.x) < half + 0.25 and p.z < 0.15 and p.z > back - 0.25 and p.y > -1.0 and p.y < ceiling + 0.5


## Zwischen den Schranken der Warensicherung oder dahinter in der Tür?
func at_gate(p: Vector3) -> bool:
	var z: float = spots.get("gate_0", [0, 0, -1.5])[2]
	return absf(p.x) < 1.15 and p.z > z - 0.25 and p.z < 0.6


## Plätze für count Stücke dieser Größe im Fach, Mitte je Stück, bezogen auf das Fach (+Z zur Kundschaft).
## Von vorn nach hinten und von unten nach oben; Kleinkram (stacks = false) liegt nie übereinander.
static func pile(size: Vector3, bay: Dictionary, count: int, stacks := true) -> Array[Vector3]:
	var cols := maxi(1, floori((float(bay.w) + GAP) / (size.x + GAP)))
	var deep := maxi(1, floori((float(bay.z1) - float(bay.z0) + GAP) / (size.z + GAP)))
	var layers := maxi(1, floori(float(bay.room) / (size.y + 0.004))) if stacks else 1
	var most := mini(SHOWN, cols * deep * layers)
	var n := most if count < 0 else mini(count, most)
	var out: Array[Vector3] = []
	var step := minf(float(bay.w) / cols, size.x + 0.22)
	for i in n:
		var col := i % cols
		var row := (i / cols) % deep
		var layer := i / (cols * deep)
		out.append(Vector3((col - (cols - 1) * 0.5) * step, float(bay.y) + size.y * 0.5 + layer * (size.y + 0.003),
			float(bay.z1) - size.z * 0.5 - row * (size.z + GAP)))
	return out
