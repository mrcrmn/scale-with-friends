class_name Brand
extends RefCounted
## Firmenauftritt: Firmenname, Name der Modellfamilie und zwei Logo-Farben.
## Liegt in der GameSim (Host entscheidet, Gäste spiegeln) und landet im Spielstand.
## Schild an der Garage, Kombi, Halle und Modellnamen lesen von hier.

const MAX_NAME := 24
const MAX_FAMILY := 14
const DEFAULT_NAME := "Garage Labs"
const DEFAULT_FAMILY := "Blob"

## Logo-Farben, kräftiger als die Pastelltöne der Welt, damit das Logo heraussticht.
const COLORS: Array[Color] = [Color("ff6b6b"), Color("ffa94d"), Color("ffd43b"), Color("69db7c"),
	Color("38d9a9"), Color("4dabf7"), Color("7950f2"), Color("f06595"), Color("3b3a4a"), Color("fbf8f2")]

var company := DEFAULT_NAME
var family := DEFAULT_FAMILY
var primary := 5
var secondary := 2
## Zählt jede Änderung hoch, damit Schilder in der Welt wissen, wann sie neu zeichnen müssen.
var revision := 0


## Text aus einem Eingabefeld (oder aus dem Netz) säubern: keine Steuerzeichen, keine Zeilenumbrüche,
## Leerzeichen zusammengezogen, höchstens max_len Zeichen.
static func clean(text: Variant, max_len: int) -> String:
	if not (text is String or text is StringName):
		return ""
	var out := ""
	var space := false
	for ch in String(text):
		var code := ch.unicode_at(0)
		if code < 32 or code == 127:
			ch = " "
		if ch == " ":
			space = true
			continue
		if space and out != "":
			out += " "
		space = false
		out += ch
	return out.substr(0, max_len).strip_edges()


## Neuen Auftritt setzen. Gibt {"ok": true} oder {"ok": false, "reason": …} zurück.
func set_identity(name: Variant, fam: Variant, p: Variant, s: Variant) -> Dictionary:
	var n := clean(name, MAX_NAME)
	if n.is_empty():
		return {"ok": false, "reason": "The company needs a name"}
	var f := clean(fam, MAX_FAMILY)
	if f.is_empty():
		return {"ok": false, "reason": "The model family needs a name"}
	if not _is_index(p) or not _is_index(s):
		return {"ok": false, "reason": "Unknown color"}
	if int(p) == int(s):
		return {"ok": false, "reason": "Pick two different colors"}
	if n == company and f == family and int(p) == primary and int(s) == secondary:
		return {"ok": true}
	company = n
	family = f
	primary = int(p)
	secondary = int(s)
	revision += 1
	return {"ok": true}


## Anzeigename eines Modells, etwa „Blob v0 Mini“.
func model_title(version_name: String) -> String:
	return "%s %s" % [family, version_name] if not version_name.is_empty() else family


## Ein oder zwei Großbuchstaben fürs Logo: Anfangsbuchstaben der ersten beiden Wörter.
func initials() -> String:
	var words := company.split(" ", false)
	if words.is_empty():
		return "?"
	if words.size() == 1:
		return words[0].substr(0, 2).to_upper()
	return (words[0].substr(0, 1) + words[1].substr(0, 1)).to_upper()


func primary_color() -> Color:
	return COLORS[primary]


func secondary_color() -> Color:
	return COLORS[secondary]


## Gut lesbare Schriftfarbe auf der Hauptfarbe.
func ink_on_primary() -> Color:
	return Color("3b3a4a") if primary_color().get_luminance() > 0.55 else Color("fbf8f2")


func to_dict() -> Dictionary:
	return {"company": company, "family": family, "primary": primary, "secondary": secondary, "rev": revision}


func load_dict(d: Dictionary) -> void:
	var n := clean(d.get("company", DEFAULT_NAME), MAX_NAME)
	var f := clean(d.get("family", DEFAULT_FAMILY), MAX_FAMILY)
	company = n if not n.is_empty() else DEFAULT_NAME
	family = f if not f.is_empty() else DEFAULT_FAMILY
	var p: Variant = d.get("primary", 5)
	var s: Variant = d.get("secondary", 2)
	primary = int(p) if _is_index(p) else 5
	secondary = int(s) if _is_index(s) else 2
	revision = int(d.get("rev", revision)) if typeof(d.get("rev")) in [TYPE_INT, TYPE_FLOAT] else revision


static func _is_index(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT] and int(v) >= 0 and int(v) < COLORS.size()
