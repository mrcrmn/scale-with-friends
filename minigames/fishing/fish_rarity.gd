class_name FishRarity
extends RefCounted
## Die fünf Stufen der Fische: Name, Farbe, Chance und wie laut gefeiert wird. Ohne Nodes.
##
## Glück verschiebt die Chancen: Jede Stufe wird mal (1 + Glück) hoch GREED genommen, die seltenen also am
## stärksten. Glück kommt von der Stelle (Möwen), der Tageszeit, dem Wetter und langem Pech (FishPlan.luck).

enum Tier { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }

const NAMES: Array[String] = ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
## Kräftige Farbe für Licht, Teilchen und Ränder, helle als Kartengrund
const COLORS: Array[Color] = [Color("c9c6e0"), Color("6fd6a8"), Color("4fb0ff"), Color("b07bff"), Color("ffc02e")]
const PALE: Array[Color] = [Color("efedf7"), Color("dcf5e9"), Color("dcefff"), Color("ebe0ff"), Color("fff0bf")]
const ODDS: Array[float] = [62.0, 24.0, 10.0, 3.2, 0.8]
const GREED: Array[float] = [0.0, 0.5, 1.0, 1.4, 1.8]
## So lange steht die Fangkarte (s)
const SHOW_S: Array[float] = [2.6, 3.0, 3.8, 5.0, 7.0]
## Vom Steg aus beißen kaum große
const PIER: Array[float] = [1.0, 0.8, 0.3, 0.0, 0.0]


static func color(tier: int) -> Color:
	return COLORS[clampi(tier, 0, COLORS.size() - 1)]


static func title(tier: int) -> String:
	return NAMES[clampi(tier, 0, NAMES.size() - 1)]


## Gewichte je Stufe bei diesem Glück (nicht auf 1 gebracht)
static func weights(luck: float, pier := false, legends := true) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in ODDS.size():
		var w := ODDS[i] * pow(1.0 + maxf(luck, 0.0), GREED[i])
		if pier:
			w *= PIER[i]
		if i == Tier.LEGENDARY and not legends:
			w = 0.0
		out.append(w)
	return out


## Chance einer Stufe, 0 bis 1
static func chance(tier: int, luck: float, pier := false, legends := true) -> float:
	var w := weights(luck, pier, legends)
	var sum := 0.0
	for v in w:
		sum += v
	return w[tier] / sum


## Eintrag aus einer Liste von Gewichten ziehen. roll: 0 bis 1
static func pick(list: PackedFloat32Array, roll: float) -> int:
	var sum := 0.0
	for v in list:
		sum += v
	var left := clampf(roll, 0.0, 0.999999) * sum
	for i in list.size():
		left -= list[i]
		if left < 0.0:
			return i
	return list.size() - 1
