class_name MinigameFactory
extends RefCounted
## Baut ein Minigame aus dem, was der Spieler gerade hat: Hardware-Daten,
## Zustand des Teils und Werkzeuge im Inventar. Ohne Szene testbar.

const SERVER := &"server"
const GPU := &"gpu"


## Server einschieben. helpers = weitere Blobs, die den Server mittragen.
static func server(hw: HardwareData, item_condition: float, inv: Inventory, helpers := 0, seed_value := 0) -> ServerSlideLogic:
	var g := ServerSlideLogic.new()
	g.weight_kg = hw.weight_kg if hw else 20.0
	g.screw_count = hw.screw_count if hw else 2
	g.helpers = maxi(helpers, 0)
	var tool: ToolData = inv.best_tool(&"screwdriver") if inv else null
	g.setup(seed_value, tool, item_condition)
	return g


## GPU einsetzen. Das Antistatik-Armband wirkt schon, wenn es irgendwo im Inventar steckt; ein besseres
## macht das Einsetzen schneller und verzeihender.
static func gpu(item_condition: float, inv: Inventory, seed_value := 0) -> GpuInsertLogic:
	var g := GpuInsertLogic.new()
	g.esd_protected = inv != null and inv.has_tool(&"esd_strap")
	g.setup(seed_value, inv.best_tool(&"esd_strap") if inv else null, item_condition)
	return g


## Fehlende Werkzeuge vorab nennen, damit der Spieler nicht erst im Minigame merkt, was fehlt.
static func missing_tools(kind: StringName, inv: Inventory) -> PackedStringArray:
	var out: PackedStringArray = []
	match kind:
		SERVER:
			if inv == null or not inv.has_tool(&"screwdriver"):
				out.append(_tool_name(&"akkuschrauber"))
		GPU:
			if inv == null or not inv.has_tool(&"esd_strap"):
				out.append(_tool_name(&"antistatik_armband"))
	return out


static func _tool_name(id: StringName) -> String:
	var d := ItemDB.get_item(id)
	return Fmt.t(d.display_name) if d else String(id)
