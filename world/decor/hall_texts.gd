class_name HallTexts
extends RefCounted
## Beschriftung der Hallenmöbel. Lage je Modell aus Sicht dessen, der davorsteht: x nach rechts,
## y nach oben, z zum Betrachter. em = Schriftgrad in Metern.

const PAPER := Color("f3ead6")
const GOLD := Color("f0c25a")

static var _all := {}


static func of(model: StringName) -> Array:
	if _all.is_empty():
		_fill()
	return _all.get(model, [])


static func models() -> Array:
	if _all.is_empty():
		_fill()
	return _all.keys()


static func _put(model: StringName, text: String, at: Vector3, em: float, color := Palette.INK, more := {}) -> void:
	if not _all.has(model):
		_all[model] = []
	var tilt := Basis(Vector3.UP, float(more.get("yaw", 0.0))) * Basis(Vector3.RIGHT, float(more.get("pitch", 0.0))) * Basis(Vector3.BACK, float(more.get("roll", 0.0)))
	_all[model].append({"text": text, "at": Transform3D(Basis(Vector3.UP, float(more.get("turn", 0.0))), Vector3.ZERO) * Transform3D(tilt, at), "em": em, "color": color,
		"align": more.get("align", HORIZONTAL_ALIGNMENT_CENTER), "shaded": not more.get("lit", false)})


static func _fill() -> void:
	_put(&"KitFounder", "CHIEF EVERYTHING OFFICER", Vector3(-0.5, 0.035, -0.1185), 0.0185, Palette.INK, {"pitch": -0.39})
	_put(&"Vending", "TOKEN STORE", Vector3(0, 1.75, 0.3885), 0.1, Color("7c2f28"), {"lit": true})
	_put(&"Vending", "SOLD OUT", Vector3(0.345, 1.395, 0.398), 0.024, Color("ff9a5c"), {"lit": true})
	_put(&"CoffeeMachine", "BEAN COUNTER 3000", Vector3(0, 0.024, 0.2015), 0.022, PAPER)
	_put(&"FruitBowl", "UNLIMITED PTO*\n*pears, tangerines,\noranges", Vector3(-0.0412, 0.0374, 0.2062), 0.0165, Palette.INK, {"yaw": 0.12, "pitch": -0.28})
	_put(&"WaterCooler", "LOCALLY\nSOURCED*", Vector3(0, 0.42, 0.1735), 0.045, Color("34466e"))
	_put(&"WaterCooler", "*Sorry, town.", Vector3(0, 0.17, 0.1735), 0.026, Color("34466e"))
	_put(&"PhoneBooth", "STEALTH MODE", Vector3(-0.03, 2.155, 0.4892), 0.044, PAPER)
	_put(&"TrophyCase", "HALL OF RAISE", Vector3(0, 1.71, 0.2115), 0.05, Palette.INK)
	_put(&"Gong", "RING FOR\nREVENUE", Vector3(0, 0.33, 0.0205), 0.056, GOLD)
	_put(&"BigCheque", "BANK OF BELIEF", Vector3(-0.74, 0.262, 0.0375), 0.095, PAPER, {"align": HORIZONTAL_ALIGNMENT_LEFT})
	_put(&"BigCheque", "Pay to:  Burn Rate", Vector3(-0.7, 0.03, 0.0375), 0.085, Palette.INK, {"align": HORIZONTAL_ALIGNMENT_LEFT})
	_put(&"BigCheque", "in exchange for vibes", Vector3(-0.7, -0.2, 0.0375), 0.05, Palette.INK, {"align": HORIZONTAL_ALIGNMENT_LEFT})
	_put(&"BigCheque", Fmt.money(Funding.A_AMOUNT), Vector3(0.6, 0.06, 0.0385), 0.066, Palette.INK)
	_put(&"SignVolt", "HIGH VOLTAGE\nLOW MARGINS", Vector3(0, -0.16, 0.0115), 0.05)
	_put(&"SignIncident", "DAYS WITHOUT\nAN OUTAGE", Vector3(0, 0.195, 0.032), 0.07, PAPER)
	_put(&"SignIncident", "0", Vector3(0, -0.045, 0.0502), 0.25)
	_put(&"SignIncident", "Our record: 2", Vector3(0, -0.235, 0.032), 0.05, PAPER)
	_put(&"Suppression", "ARGON\nBreathe elsewhere.", Vector3(0, 0.75, 0.3412), 0.033)
	for turn: float in [0.0, PI]:
		_put(&"VipSign", "VIP", Vector3(0, 1.255, 0.0118), 0.11, GOLD, {"turn": turn})
		_put(&"VipSign", "GPUs only", Vector3(0, 1.15, 0.0118), 0.07, GOLD, {"turn": turn})
	_put(&"CoatRail", "LOST & FUNDED", Vector3(0.22, 0.26, 0.2262), 0.042)
	_put(&"Calendar", "FORKLIFT OF THE MONTH", Vector3(0, 0.272, 0.0092), 0.026)
	_put(&"Calendar", "MARCH", Vector3(0, -0.055, 0.0072), 0.044, Color("a53a33"))
	for p: Array in [
			[&"PosterGrowth", "GROWTH", "Past performance is\nour entire strategy."],
			[&"PosterPivot", "PIVOT", "Same slides,\nnew buzzword."],
			[&"PosterFocus", "FOCUS", "Forty priorities.\nOne team."],
			[&"PosterScale", "SCALE", "If it breaks,\norder two."],
			[&"PosterTeam", "TEAMWORK", "The GPUs do the work.\nWe do the team."]]:
		_put(p[0], p[1], Vector3(0, -0.18, 0.0135), 0.075, PAPER)
		_put(p[0], p[2], Vector3(0, -0.285, 0.0135), 0.036, PAPER)
