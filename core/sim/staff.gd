class_name Staff
extends RefCounted
## Team der Firma. KI-Forscher erzeugen Forschungspunkte, beschleunigen das Training
## und heben die Modellqualität. Skill 1–5, Gehalt pro Monat, Motivation 0–1.

const HOURS_PER_MONTH := 720.0
## Trainingsbeschleunigung je Skillpunkt eines voll motivierten Forschers
const TRAIN_BOOST_PER_SKILL := 0.06
## Qualitätsbonus je Skillpunkt (Datenpflege, Feintuning), gedeckelt
const QUALITY_PER_SKILL := 1.5
const MAX_QUALITY_BONUS := 15.0
## Forschungspunkte pro Stunde je Skillpunkt und je zugeteilter CE
const RP_PER_SKILL := 0.5
const RP_PER_CE := 0.1
## Forscher im eigenen Fachgebiet zählen so viel mehr
const SPECIALTY_FACTOR := 2.0
## Motivation strebt bei bezahltem Gehalt hierher, sonst fällt sie
const CONTENT_MOTIVATION := 0.85
const MOTIVATION_RATE := 0.05
const UNPAID_DROP := 0.08

## Angestellte: {"id", "name", "role", "skill", "salary", "motivation", "traits", "specialty"}
var members: Array = []
## Angesparte Forschungspunkte ohne Forschungsziel (die GameSim verteilt sie)
var research_points := 0.0


static func make(spec: Dictionary) -> Dictionary:
	return {
		"id": StringName(spec.get("id", &"")), "name": String(spec.get("name", "")),
		"role": StringName(spec.get("role", &"researcher")), "skill": clampi(int(spec.get("skill", 1)), 1, 5),
		"salary": float(spec.get("salary", 4000.0)), "motivation": clampf(float(spec.get("motivation", 0.8)), 0.0, 1.0),
		"traits": PackedStringArray(spec.get("traits", [])),
		"specialty": StringName(spec.get("specialty", &"")),
	}


func has(id: StringName) -> bool:
	return find(id) >= 0


func find(id: StringName) -> int:
	for i in members.size():
		if members[i].id == id:
			return i
	return -1


func hire(spec: Dictionary) -> bool:
	var m := Staff.make(spec)
	if m.id == &"" or has(m.id):
		return false
	members.append(m)
	return true


func fire(id: StringName) -> bool:
	var i := find(id)
	if i < 0:
		return false
	members.remove_at(i)
	return true


func size() -> int:
	return members.size()


func salary_per_hour() -> float:
	var sum := 0.0
	for m: Dictionary in members:
		sum += float(m.salary)
	return sum / HOURS_PER_MONTH


## Summe aus Skill mal Motivation in einer Rolle; Spezialisten für branch zählen mehr.
func _skill(role: StringName, branch := &"") -> float:
	var sum := 0.0
	for m: Dictionary in members:
		if m.role == role:
			sum += float(m.skill) * float(m.motivation) * (SPECIALTY_FACTOR if branch != &"" and m.specialty == branch else 1.0)
	return sum


## Können des Forschungsteams, das an einem Trainingslauf mitarbeitet.
func research_skill() -> float:
	return _skill(&"researcher")


## Können der Spezialisten je Forschungsast (stärkt die passenden Benchmarks).
func specialists() -> Dictionary:
	var out := {}
	for m: Dictionary in members:
		if m.role == &"researcher" and m.specialty != &"":
			out[m.specialty] = float(out.get(m.specialty, 0.0)) + float(m.skill) * float(m.motivation)
	return out


## Können im Vertrieb (mehr und größere Firmenanfragen).
func sales_skill() -> float:
	return _skill(&"sales")


## Faktor auf die Trainingsleistung.
func training_multiplier() -> float:
	return 1.0 + TRAIN_BOOST_PER_SKILL * _skill(&"researcher")


## Qualitätspunkte, die das Team bei Veröffentlichung draufpackt.
func quality_bonus() -> float:
	return minf(MAX_QUALITY_BONUS, QUALITY_PER_SKILL * _skill(&"researcher"))


## Forschungspunkte pro Stunde, wenn am Ast branch geforscht wird (leer = ohne Ziel).
func research_rate(branch: StringName, research_ce: float) -> float:
	return RP_PER_SKILL * _skill(&"researcher", branch) + RP_PER_CE * maxf(research_ce, 0.0)


## Motivation je nach Gehalt. Forschungspunkte verteilt die GameSim (research_rate).
func step(dt_h: float, paid: bool) -> void:
	for m: Dictionary in members:
		if paid:
			m.motivation = move_toward(float(m.motivation), CONTENT_MOTIVATION, MOTIVATION_RATE * dt_h)
		else:
			m.motivation = maxf(0.0, float(m.motivation) - UNPAID_DROP * dt_h)


func to_dict() -> Dictionary:
	return {"members": members.duplicate(true), "rp": research_points}


func load_dict(d: Dictionary) -> void:
	members.clear()
	for m: Dictionary in d.get("members", []):
		members.append(Staff.make(m))
	research_points = float(d.get("rp", 0.0))
