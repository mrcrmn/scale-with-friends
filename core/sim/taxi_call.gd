class_name TaxiCall
extends RefCounted
## Ein Robotaxi, das nicht weiterweiß (ohne Nodes): warum es steht, seit wann, wer geholfen hat und was vom
## Trinkgeld übrig ist. Der Host führt es, Gäste bekommen es mit dem Stand der Simulation.

## CONE: ein Pylon steht auf der Haube. RING: Pylone rundherum. CAPTCHA: Es soll beweisen, dass es kein Roboter ist.
enum Cause { CONE, RING, CAPTCHA }
## COMING: fährt noch heran, STUCK: steht und wartet auf einen Menschen, FREE: bedankt sich und fährt gleich
enum Stage { COMING, STUCK, FREE }

const NAMES: Array[StringName] = [&"cone", &"ring", &"captcha"]
const CONES := 6                 ## Pylone im Ring
const FULL_H := 2.5              ## bis dahin (Spielstunden) gibt es das ganze Trinkgeld …
const NONE_H := 5.0              ## … ab hier keins mehr
const GIVES_UP_H := 6.0          ## dann kommt jemand anderes
const WRONG := 0.2               ## so viel vom Trinkgeld kostet ein falsches CAPTCHA …
const KNOCKED := 0.2             ## … ein umgefahrener oder weggetretener Pylon …
const BUMPED := 0.3              ## … und ein Rempler mit dem Van
const ROUND := 5.0               ## gezahlt wird auf fünf Euro genau
## Abstand rund ums Auto, den die Pylone verlassen müssen: seitlich, vorn und hinten (m)
const ROOM := Vector2(1.5, 1.6)

var cause := Cause.CONE
var stage := Stage.COMING
var car := 0                     ## id des Autos im Verkehr
var pos := Vector3.INF           ## Mitte des Autos, sobald es steht
var road := ""
var since := 0.0                 ## steht seit (Spielstunden seit Beginn)
var left := 0                    ## Pylone, die noch im Weg stehen
var total := 0
var knocked := 0
var bumps := 0
var wrong := 0
var solved := 0                  ## gelöste CAPTCHAs
var helpers: Array[String] = []  ## Namen, jeder einmal


func _init(why := Cause.CONE) -> void:
	cause = why


static func cause_of(id: StringName) -> Cause:
	return maxi(NAMES.find(id), 0) as Cause


func id() -> StringName:
	return NAMES[cause]


func is_open() -> bool:
	return stage == Stage.STUCK


func stuck(at: Vector3, street: String, now: float) -> void:
	stage = Stage.STUCK
	pos = at
	road = street
	since = now


func help(who: String) -> void:
	if who != "" and not who in helpers:
		helpers.append(who)


## So viel vom Trinkgeld ist noch da (0–1)
func share(now: float) -> float:
	var mood := 1.0 - clampf(inverse_lerp(FULL_H, NONE_H, now - since), 0.0, 1.0)
	return maxf(0.0, mood - wrong * WRONG - knocked * KNOCKED - bumps * BUMPED)


func tip(most: float, now: float) -> float:
	return roundf(most * share(now) / ROUND) * ROUND


func expired(now: float) -> bool:
	return is_open() and now - since > GIVES_UP_H


## Steht ein Pylon hier noch im Weg? at in Fahrzeugkoordinaten (vorn ist −Z), span: Stoßstangen, width: Breite
static func blocks(at: Vector3, width: float, span: Vector2) -> bool:
	return absf(at.x) < width * 0.5 + ROOM.x and at.z > span.x - ROOM.y and at.z < span.y + ROOM.y and absf(at.y) < 2.5


## Plätze der Pylone rund ums Auto (Fahrzeugkoordinaten), der erste steht genau davor
static func ring(width: float, span: Vector2) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var mid := (span.x + span.y) * 0.5
	for i in CONES:
		var a := TAU * i / CONES
		# An den Seiten etwas eckiger als eine Ellipse, damit kein Pylon unter der Stoßstange steht
		out.append(Vector3(signf(sin(a)) * pow(absf(sin(a)), 0.6) * (width * 0.5 + 0.5), 0.0, mid - cos(a) * ((span.y - span.x) * 0.5 + 0.75)))
	return out


func to_dict() -> Dictionary:
	return {"cause": cause as int, "stage": stage as int, "car": car, "pos": [pos.x, pos.y, pos.z] if pos.is_finite() else [], "road": road, "since": since, "left": left, "total": total,
		"knocked": knocked, "bumps": bumps, "wrong": wrong, "solved": solved, "helpers": helpers.duplicate()}


static func from_dict(d: Dictionary) -> TaxiCall:
	var c := TaxiCall.new(clampi(int(d.get("cause", 0)), 0, Cause.size() - 1) as Cause)
	c.stage = clampi(int(d.get("stage", 0)), 0, Stage.size() - 1) as Stage
	c.car = int(d.get("car", 0))
	var at: Array = d.get("pos", [])
	c.pos = Vector3(at[0], at[1], at[2]) if at.size() == 3 else Vector3.INF
	c.road = String(d.get("road", ""))
	c.since = float(d.get("since", 0.0))
	for key: String in ["left", "total", "knocked", "bumps", "wrong", "solved"]:
		c.set(key, int(d.get(key, 0)))
	for who: Variant in d.get("helpers", []):
		c.helpers.append(String(who))
	return c
