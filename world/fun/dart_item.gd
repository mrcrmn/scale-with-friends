class_name DartItem
extends RefCounted
## Der Dartpfeil, solange ihn jemand in der Hand hält. Wie der Stecker (PlugItem) kein Gegenstand im
## Inventar: Er gehört zur Scheibe und verschwindet, wenn man die Bahn verlässt. Der Flug hat die Farbe
## des Spielers; fürs Netz steckt sie als Zahl im Stand der Hand (WorldSync.held_state).

const FILE := "bar.glb"
const ID := &"Dart"
const SIZE := Vector3(0.06, 0.06, 0.24)
const SCALE := 1.25                ## etwas größer als echt, sonst verschwindet er in der Knubbelhand

static var _items := {}            ## Farbe als Zahl → Exemplar


static func item(color: Color) -> ItemInstance:
	return of_code(color.to_rgba32() >> 8)


## Exemplar zu einer Zahl aus dem Netz; alles außer 24 Bit Farbe wird abgeschnitten.
static func of_code(code: int) -> ItemInstance:
	code &= 0xffffff
	if not _items.has(code):
		if _items.size() > 16:
			_items.clear()          # fremde Zahlen sollen den Speicher nicht füllen
		var grip := GripData.new()
		grip.style = GripData.Style.PINCH
		grip.at = Vector3.ZERO
		grip.thumb = Vector3(0.809, 0, 0.588)
		grip.palm = Vector3.DOWN
		grip.scale = SCALE
		var data := ItemData.new()
		data.id = ID
		data.display_name = "Dart"
		data.size = SIZE
		data.weight_kg = 0.02
		data.color = Color.hex((code << 8) | 0xff)
		data.grip = grip
		_items[code] = ItemInstance.new(data, -2 - code)   # eigene uid, damit die Hand den Farbwechsel sieht
	return _items[code]


static func code_of(it: ItemInstance) -> int:
	return it.data.color.to_rgba32() >> 8


## Pfeil für Scheibe, Flug und Blobs. Netze und Farben teilen sich alle Pfeile eines Spielers.
static func model(color: Color) -> Node3D:
	var node := ModelShelf.take(FILE, ID)
	ItemVisual.tint(node, color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node
