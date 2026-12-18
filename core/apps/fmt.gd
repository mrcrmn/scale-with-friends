class_name Fmt
extends RefCounted
## Zahlen und Zeiten für die Laptop- und Telefon-Apps, englisch und übersetzbar.
## Alle sichtbaren Texte laufen über t(): Der englische Text ist zugleich der Übersetzungsschlüssel.

## Eine Spielstunde in Spielminuten (für „vor x min“)
const MIN_PER_H := 60.0


## Übersetzt einen Text (englischer Schlüssel). Ohne Übersetzung bleibt er, wie er ist.
static func t(key: String) -> String:
	return TranslationServer.translate(key)


## 12345.6 → "12,346"
static func count(v: float) -> String:
	var n := absi(roundi(v))
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if v < -0.5 else "") + s + out


## Große Zahlen kurz: 950 → "950", 12345 → "12.3k", 2500000 → "2.5M"
static func compact(v: float) -> String:
	var a := absf(v)
	var sign := "-" if v < 0.0 else ""
	if a >= 1_000_000.0:
		return sign + _trim(a / 1_000_000.0) + "M"
	if a >= 10_000.0:
		return sign + _trim(a / 1000.0) + "k"
	return count(v)


static func _trim(v: float) -> String:
	var s := "%.1f" % v
	return s.trim_suffix(".0")


## 12345 → "€12,345", -80 → "-€80"
static func money(v: float) -> String:
	return ("-€" if v < -0.5 else "€") + count(absf(v))


## Wie money, aber große Beträge kurz: "€250k"
static func money_short(v: float) -> String:
	return ("-€" if v < -0.5 else "€") + compact(absf(v))


## Mit Vorzeichen für Buchungen: "+€120" / "-€45"
static func money_signed(v: float) -> String:
	return ("+€" if v >= 0.0 else "-€") + count(absf(v))


## Preise mit Cent, z. B. Abo und API: "€9.99"
static func price(v: float) -> String:
	return "€%.2f" % v


## 0.634 → "63%"
static func percent(f: float) -> String:
	return "%d%%" % roundi(f * 100.0)


## Dauer in Spielstunden: "45 min", "3 h", "2 h 30 min", "1 d 4 h"; INF → "—"
static func duration(h: float) -> String:
	if is_inf(h) or is_nan(h) or h < 0.0:
		return "—"
	var mins := roundi(h * MIN_PER_H)
	if mins < 60:
		return "%d min" % maxi(mins, 1)
	var hours := mins / 60
	var rest := mins % 60
	if hours >= 24:
		return "%d d %d h" % [hours / 24, hours % 24] if hours % 24 != 0 else "%d d" % (hours / 24)
	if rest == 0 or hours >= 10:
		return "%d h" % hours
	return "%d h %d min" % [hours, rest]


## Runway in Tagen (ein Spieltag = ein Geschäftsmonat): "∞", "12 days", "0.5 days"
static func days(d: float) -> String:
	if is_inf(d) or d > 999.0:
		return "∞"
	if d < 10.0:
		return t("%s days") % _trim(maxf(d, 0.0))
	return t("%d days") % roundi(d)


## Uhrzeit "14:05"
static func clock(hour: float) -> String:
	var m := int(floor(fposmod(hour, 24.0) * 60.0))
	return "%02d:%02d" % [m / 60, m % 60]


## Uhrzeit und Tag eines Zeitpunkts t (Spielstunden seit Start) anhand der aktuellen Kennzahlen.
static func moment(t_h: float, stats: Dictionary) -> Dictionary:
	var abs_now := (int(stats.get("day", 1)) - 1) * 24.0 + float(stats.get("hour", 0.0))
	var abs_t := abs_now - float(stats.get("time_h", 0.0)) + t_h
	return {"day": int(floor(abs_t / 24.0)) + 1, "hour": fposmod(abs_t, 24.0)}


## Zeitstempel für Listen: "14:05" am selben Tag, sonst "Day 2 · 14:05"
static func stamp(t_h: float, stats: Dictionary) -> String:
	var m := moment(t_h, stats)
	if int(m.day) == int(stats.get("day", 1)):
		return clock(float(m.hour))
	return t("Day %d") % int(m.day) + " · " + clock(float(m.hour))


## Kopfzeile: "Day 3 · 14:05"
static func day_time(stats: Dictionary) -> String:
	return t("Day %d") % int(stats.get("day", 1)) + " · " + clock(float(stats.get("hour", 0.0)))


static func temp(c: float) -> String:
	return "%d °C" % roundi(c)


static func kw(v: float) -> String:
	return "%.1f kW" % v


## Leistung einzelner Geräte: 0.45 → "450 W", 1.0 → "1.0 kW"
static func watts(kw_v: float) -> String:
	return "%d W" % roundi(kw_v * 1000.0) if kw_v < 1.0 else kw(kw_v)
