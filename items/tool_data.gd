class_name ToolData
extends ItemData
## Werkzeug. Bessere Stufen machen Minigames schneller und verzeihender.

enum Tier { BAUMARKT, PROFI, INDUSTRIE }

const TIER_NAMES := ["Baumarkt", "Profi", "Industrie"]

## Art des Werkzeugs: screwdriver, cutter, esd_strap
@export var tool_kind: StringName
@export var tier: Tier = Tier.BAUMARKT
## > 1 = schneller (z. B. Schraube dreht schneller ein)
@export var speed_factor := 1.0
## > 1 = größere Trefferzonen und mehr Spielraum
@export var tolerance_factor := 1.0
## Wirkt schon, wenn es im Inventar liegt (Antistatik-Armband)
@export var passive := false


func tier_name() -> String:
	return TIER_NAMES[tier]
