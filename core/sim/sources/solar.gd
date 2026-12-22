class_name SolarSource
extends PowerSource
## Solarfeld in der Wüste. Liefert nach Sonnenstand und Bewölkung, wächst Reihe für Reihe und verstaubt
## mit der Zeit: Geputzt wird Tisch für Tisch vor Ort (Renewables.wipe), starker Regen wäscht alles ab.
## Reihen zählen ab 0 in der Reihenfolge, in der sie gebaut werden; wo sie stehen, sagt RenewablesPlan.

const DUST_STEP_H := 0.2         ## so oft rechnet der Staub nach

var data := RenewablesData.current()
var rows := 0                    ## fertige Reihen
var queue := 0                   ## bezahlt, noch nicht fertig (gebaut wird immer eine nach der anderen)
var progress := 0.0              ## Baufortschritt der laufenden Reihe 0–1
var dust := PackedFloat32Array() ## je Tisch 0 (blank) bis 1 (ganz verstaubt), Reihe für Reihe
var rain := 0.0                  ## Wetter von außen (Renewables.weather)
var warned := false              ## „alles staubig“ ist schon gemeldet
var _dust_h := 0.0


func _init() -> void:
	id = &"solar"
	title = "Solar field"
	priority = FREE
	dust.resize(data.rows * data.tables)


func capacity_kw() -> float:
	return rows * data.row_kw


func _run(dt: float, env: Dictionary) -> void:
	output_kw = float(env.sun) * capacity_kw() * (1.0 - data.dust_loss * mean_dust())
	_settle_dust(dt, float(env.wind))
	state = &"building" if queue > 0 else (&"running" if output_kw > 0.5 else &"idle")


## Baut an der laufenden Reihe weiter; gibt zurück, wie viele Reihen dabei fertig wurden.
func build(dt: float) -> int:
	var done := 0
	var left := dt
	while queue > 0 and left > 0.0:
		var need := (1.0 - progress) * data.row_hours
		if left < need:
			progress += left / data.row_hours
			break
		left -= need
		progress = 0.0
		queue -= 1
		rows += 1
		done += 1
	return done


## Sand legt sich auf die Tische, bei Wind schneller. Regen spült ihn wieder ab.
func _settle_dust(dt: float, wind: float) -> void:
	_dust_h += dt
	if _dust_h < DUST_STEP_H:
		return
	var change := _dust_h * ((0.7 + wind) / data.dust_hours - rain / data.rain_wash_h)
	_dust_h = 0.0
	for i in rows * data.tables:
		dust[i] = clampf(dust[i] + change, 0.0, 1.0)


func wipe(row: int, table: int) -> bool:
	if row < 0 or row >= rows or table < 0 or table >= data.tables:
		return false
	dust[row * data.tables + table] = 0.0
	return true


func table_dust(row: int, table: int) -> float:
	return dust[row * data.tables + table]


## Staub einer Reihe (−1: aller fertigen Reihen) im Mittel
func mean_dust(row := -1) -> float:
	var from := 0 if row < 0 else row * data.tables
	var to := rows * data.tables if row < 0 else from + data.tables
	var sum := 0.0
	for i in range(from, to):
		sum += dust[i]
	return sum / (to - from) if to > from else 0.0


func public_extra() -> Dictionary:
	return {"rows": rows, "rows_max": data.rows, "queue": queue, "progress": progress, "dust": mean_dust()}


## Der Staub passt in ein Byte je Tisch: Der Stand geht jede Sekunde an alle Mitspieler.
func save_extra() -> Dictionary:
	var bytes := PackedByteArray()
	for d in dust:
		bytes.append(roundi(d * 255.0))
	return {"rows": rows, "queue": queue, "progress": progress, "out": output_kw, "warned": warned,
		"dust": Marshalls.raw_to_base64(bytes)}


func load_extra(d: Dictionary) -> void:
	rows = clampi(int(d.get("rows", 0)), 0, data.rows)
	queue = clampi(int(d.get("queue", 0)), 0, data.rows - rows)
	progress = clampf(float(d.get("progress", 0.0)), 0.0, 1.0)
	output_kw = float(d.get("out", 0.0))
	warned = bool(d.get("warned", false))
	var bytes := Marshalls.base64_to_raw(String(d.get("dust", "")))
	for i in mini(bytes.size(), dust.size()):
		dust[i] = bytes[i] / 255.0
