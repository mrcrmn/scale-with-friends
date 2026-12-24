class_name FishText
extends RefCounted
## Kurze Texte rund ums Angeln (ohne Nodes).


static func kg(weight: float) -> String:
	return Fmt.t("%s kg") % (("%.1f" if weight < 100.0 else "%.0f") % weight)


## Marktlage in Worten
static func market(book: FishBook, day: int, hours: float) -> String:
	var n := book.sold_today(day, hours)
	if n >= FishBook.FULL:
		return Fmt.t("Boxes are full. Scrap prices until morning.")
	var share := book.market(day, hours)
	return Fmt.t("Market at %d %%") % roundi(share * 100.0)


## Wie oft er vorkommt, für Tafel und Fangbuch
static func about(f: FishData) -> String:
	return "%s · %s" % [Fmt.t(FishRarity.title(f.rarity)), Fmt.money(f.value)]


## Wo und wann man ihn sucht, solange er noch ein Schatten im Fangbuch ist
static func hint(f: FishData) -> String:
	var parts: Array[String] = []
	if f.junk:
		parts.append(Fmt.t("Not a fish"))
	if f.river <= 0.0:
		parts.append(Fmt.t("Lake only"))
	elif f.river > 1.2:
		parts.append(Fmt.t("Likes the river"))
	if not f.pier:
		parts.append(Fmt.t("needs a boat"))
	if f.depth.x >= 4.0:
		parts.append(Fmt.t("%d m or deeper") % ceili(f.depth.x))
	if not is_equal_approx(f.hours.x, f.hours.y):
		parts.append(Fmt.t("%d:00 to %d:00") % [int(f.hours.x), int(f.hours.y)])
	if f.rain > 1.2:
		parts.append(Fmt.t("loves rain"))
	return ", ".join(parts) if not parts.is_empty() else Fmt.t("Bites anywhere, anytime")
