class_name ShopCatalog
extends RefCounted
## Angebote des Shops mit Preis und Tagesbestand. GPUs sind die knappe Ware: Ereignisse ändern
## ihren Preis und Bestand, und große Releases der Konkurrenz kaufen sie auf.

## {"id", "name", "price", "kind", "hours", "stock" (−1 = unbegrenzt), "site", …} aus der Konfiguration,
## dazu "base_stock", "base_price" und "gpu"
var offers: Array = []


func _init(configs: Array = [], hardware := {}) -> void:
	for o: Dictionary in configs:
		var c := o.duplicate()
		c.base_stock = int(c.get("stock", -1))
		c.base_price = float(c.get("price", 0.0))
		c.gpu = StringName((hardware.get(c.id, {}) as Dictionary).get("kind", &"")) == &"gpu"
		offers.append(c)


## Gültiges Angebot für einen Gegenstand. Angebote gemieteter Standorte (Großhandel der Halle)
## gibt es erst nach dem Mieten; sie stehen hinter denen der Garage und ersetzen sie.
## Angebote mit „unlock“ brauchen dieses Merkmal in flags (Meilenstein oder Forschung).
func find(item_id: StringName, sites: SiteRoster, flags := {}) -> Dictionary:
	var found := {}
	for o: Dictionary in offers:
		if o.id == item_id and _open(o, sites, flags):
			found = o
	return found


## Angebot im Regal eines Ladens (StoreShelf), auch wenn der Großhandel der Halle es im Laptop schon
## ersetzt. Leer: gibt es in keinem Laden oder noch nicht.
func in_store(item_id: StringName, sites: SiteRoster, flags := {}) -> Dictionary:
	for o: Dictionary in offers:
		if o.id == item_id and StringName(o.get("store", &"")) != &"" and _open(o, sites, flags):
			return o
	return {}


func visible(sites: SiteRoster, flags := {}) -> Array:
	return offers.filter(func(o: Dictionary) -> bool: return _open(o, sites, flags) and is_same(find(o.id, sites, flags), o))


static func _open(o: Dictionary, sites: SiteRoster, flags: Dictionary) -> bool:
	var site := StringName(o.get("site", &""))
	var unlock := StringName(o.get("unlock", &""))
	return (site == &"" or sites.is_rented(site)) and (unlock == &"" or bool(flags.get(unlock, false)))


## Tagesbestand eines Angebots; gpu_factor halbiert ihn z. B. bei GPU-Knappheit.
static func _target(o: Dictionary, gpu_factor: float) -> int:
	return int(floor(int(o.base_stock) * (gpu_factor if o.gpu else 1.0)))


## Neuer Tag: Regale wieder auffüllen
func refill(gpu_factor: float) -> void:
	for o: Dictionary in offers:
		if int(o.base_stock) >= 0:
			o.stock = maxi(int(o.stock), _target(o, gpu_factor))


## GPU-Knappheit beginnt: Bestand sofort kürzen
func limit_gpus(gpu_factor: float) -> void:
	for o: Dictionary in offers:
		if int(o.base_stock) >= 0 and o.gpu:
			o.stock = mini(int(o.stock), _target(o, gpu_factor))


## Kauft den Anteil share aller begrenzten GPU-Bestände auf und gibt die Stückzahl zurück.
func buy_out_gpus(share: float) -> int:
	var taken := 0
	for o: Dictionary in offers:
		if int(o.base_stock) >= 0 and int(o.stock) > 0 and o.gpu:
			var n := clampi(ceili(int(o.stock) * share), 0, int(o.stock))
			o.stock = int(o.stock) - n
			taken += n
	return taken


func reprice(gpu_factor: float) -> void:
	for o: Dictionary in offers:
		o.price = float(o.base_price) * (gpu_factor if o.gpu else 1.0)


## Bestand für den Spielstand, je Angebot statt je Listenplatz: Neue Waren verschieben nichts.
func stock() -> Dictionary:
	var out := {}
	for o: Dictionary in offers:
		out[_key(o)] = int(o.get("stock", -1))
	return out


## Ältere Spielstände haben eine Liste in der Reihenfolge des damaligen Katalogs (neue Waren hängen hinten).
func load_stock(saved: Variant) -> void:
	for i in offers.size():
		if saved is Dictionary and saved.has(_key(offers[i])):
			offers[i].stock = int(saved[_key(offers[i])])
		elif saved is Array and i < saved.size():
			offers[i].stock = int(saved[i])


static func _key(o: Dictionary) -> String:
	return "%s@%s" % [o.id, o.get("site", "")]
