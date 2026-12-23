class_name PoolRules
extends RefCounted
## Regeln am Billardtisch, getrennt von der Rechnung. Drei Spielarten (PoolTable.GAMES):
## Kneipenspiel: Jede Seite hat drei eigene Kugeln, danach die schwarze.
## 8-Ball: Der Tisch ist offen, bis jemand nach dem Anstoß eine Kugel sauber versenkt. Dann hat er deren
## Gruppe (Volle 1–7 oder Halbe 9–15) und die anderen die übrige; danach die schwarze 8.
## 9-Ball: Zuerst muss immer die kleinste Kugel getroffen werden, fallen darf jede. Wer die 9 sauber
## versenkt, gewinnt, auch über eine andere Kugel und schon beim Anstoß.
## Überall gleich: Wer trifft, bleibt dran. Nach einem Foul liegt die Weiße wieder auf dem Startpunkt und
## die anderen sind dran. Schwarz zu früh oder mit Foul versenkt heißt verloren.

const SIDES := 2

## Wie ein Stoß ausging (id für Text und Klang)
const MISS := &"miss"               ## nichts gefallen, die anderen sind dran
const GOOD := &"good"               ## eigene Kugel versenkt, noch einmal
const SCRATCH := &"scratch"         ## Foul: Weiße gefallen
const WRONG := &"wrong"             ## Foul: falsche Kugel zuerst
const AIR := &"air"                 ## Foul: nichts getroffen
const WON := &"won"                 ## Schwarz oder die 9 sauber versenkt
const EARLY := &"early"             ## Schwarz zu früh oder mit Foul
const FOULS: Array[StringName] = [SCRATCH, WRONG, AIR]


## Alle Kugeln einer Seite, auch gefallene. Leer, wenn keine Kugel einer Seite gehört: im 9-Ball und
## im 8-Ball, solange der Tisch offen ist.
static func group(table: PoolTable, side: int) -> Array[int]:
	var out: Array[int] = []
	match table.game:
		PoolTable.SHORT:
			out.assign(range(1 + side * 3, 4 + side * 3))
		PoolTable.EIGHT:
			if table.solids >= 0:
				out.assign(range(1, 8) if side == table.solids else range(9, 16))
	return out


## Seite, zu der die Kugel gehört: 0 oder 1, −1 = keiner allein.
static func side_of(table: PoolTable, ball: int) -> int:
	for side in SIDES:
		if ball in group(table, side):
			return side
	return -1


## Kugeln dieser Seite, die noch liegen.
static func left(table: PoolTable, side: int) -> Array[int]:
	return _lying(table, group(table, side))


static func _lying(table: PoolTable, balls: Array[int]) -> Array[int]:
	return balls.filter(func(i: int) -> bool: return table.down[i] == 0)


## 8-Ball, solange noch niemand Volle oder Halbe hat.
static func is_open(table: PoolTable) -> bool:
	return table.game == PoolTable.EIGHT and table.solids < 0


## Alle bunten Kugeln, die noch liegen: ohne Weiße und ohne die entscheidende.
static func colored(table: PoolTable) -> Array[int]:
	var out: Array[int] = []
	out.assign(range(1, table.count))
	out.erase(table.last())
	return _lying(table, out)


## Kugeln, die diese Seite jetzt anspielen darf.
static func targets(table: PoolTable, side: int) -> Array[int]:
	var out := left(table, side)
	if table.game == PoolTable.NINE:
		out = colored(table).slice(0, 1)      # der Reihe nach, die kleinste steht vorn
	elif is_open(table):
		out = colored(table)
	if out.is_empty():
		out.append(table.last())
	return out


## Fertigen Stoß werten. before: erlaubte Kugeln vor dem Stoß (targets), opening: der Anstoß.
## Ergebnis: {"kind": …, "foul": bool, "again": bool, "winner": Seite oder −1, "fallen": Kugeln,
## "solids": Seite, die jetzt die Vollen bekommt, oder −1, "back": Kugeln, die zurück auf den Tisch kommen}
static func judge(table: PoolTable, side: int, before: Array[int], opening := false) -> Dictionary:
	var fallen := table.fallen.duplicate()
	var last := table.last()
	var free := table.game == PoolTable.NINE or is_open(table)     # jede bunte Kugel zählt
	var good := fallen.filter(func(i: int) -> bool: return i != PoolTable.WHITE and i != last and (free or side_of(table, i) == side))
	var kind := MISS
	if PoolTable.WHITE in fallen:
		kind = SCRATCH
	elif table.first_hit < 0:
		kind = AIR
	elif table.first_hit not in before:
		kind = WRONG
	elif not good.is_empty():
		kind = GOOD
	var foul := kind in FOULS
	var out := {"kind": kind, "foul": foul, "again": kind == GOOD, "winner": -1, "fallen": fallen, "solids": -1, "back": []}
	if last in fallen:
		if table.game == PoolTable.NINE and foul or table.game == PoolTable.EIGHT and opening:
			# Die 9 nach einem Foul und die 8 vom Anstoß kommen zurück; ohne Foul geht es weiter
			out.back = [last]
			if not foul:
				out.kind = GOOD
				out.again = true
		else:
			var clean := not foul and (table.game == PoolTable.NINE or before == ([last] as Array[int]))
			out.kind = WON if clean else EARLY
			out.again = false
			out.winner = side if clean else 1 - side
	elif is_open(table) and kind == GOOD and not opening:
		# Die zuerst gefallene Kugel entscheidet
		out.solids = side if int(good[0]) < last else 1 - side
	return out
