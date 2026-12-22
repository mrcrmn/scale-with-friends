class_name CarData
extends Resource
## Ein Fahrzeugtyp (data/cars/*.tres): Modell, Maße, Fahrverhalten im Verkehr und erlaubte Lacke.
## Die Maße gehören zu tools/blender/build_cars.py.

@export var id: StringName
@export var display_name := ""
@export var order := 0                      ## feste Reihenfolge: Nummer des Typs im Netzpaket
@export var width := 1.8                    ## ohne Spiegel
@export var height := 1.6
@export var span := Vector2(-2.2, 2.2)      ## Bug und Heck auf der z-Achse

@export_group("Räder")
@export var wheel_radius := 0.33
@export var wheel_half := 0.11              ## halbe Reifenbreite
@export var wheel_x := 0.75
@export var front_z := -1.4
@export var rear_z := 1.4

@export_group("Verkehr")
@export var frequency := 1.0                ## Häufigkeit gegenüber den anderen Typen
@export var day: PackedVector2Array         ## Tagesplan: Stunde → Faktor für die Häufigkeit (leer = immer 1)
@export var most := 0                       ## höchstens so viele zugleich unterwegs (0 = beliebig)
@export var pace := 1.0                     ## Reisetempo gegenüber dem Tempolimit
@export var accel := 1.8                    ## m/s²
@export var brake := 2.6                    ## bequemes Bremsen (m/s²): kleiner = bremst früher und sanfter
@export var headway := 1.3                  ## s Abstand zum Vordermann
@export var min_road_width := 0.0           ## schmalere Straßen meidet dieser Typ
@export var can_turn_around := true         ## wendet am Straßenende (lange Autos nur im Notfall)
@export var engine_pitch := 1.0
@export var honk_pitch := 1.0
@export var driverless := false             ## niemand am Steuer; in seats[0] sitzt ein Fahrgast
@export var beacon := false                 ## Rundumleuchte läuft auch in Fahrt

@export_subgroup("Arbeitshalt")
@export var work_every := 0.0               ## s zwischen zwei Halten am Straßenrand (0 = hält nie)
@export var work_time := 7.0                ## s je Halt, mit Warnblinker

@export_group("Lack")
@export var zones := Vector4(1.5, 0.7, 0.75, 0.1)   ## Dachlinie, Trennlinie, Mitte und halbe Höhe des Bands
@export var paints: Array[StringName] = []          ## ids aus data/paints/
@export var rims: Array[StringName] = []            ## Felgenarten aus wheels.glb
## Zubehör: Bauteil → (Häufigkeit 0–1, Platz). Teile mit demselben Platz über 0 schließen sich aus.
## Reihenfolge wie die extra()-Aufrufe in tools/blender (höchstens acht).
@export var extras: Dictionary[StringName, Vector2] = {}
@export var dirt := 0.35                            ## übliche Menge Schmutz (0 sauber – 1 Feldweg)
@export var side_text := Vector4.ZERO               ## Schriftzug an der Seite: x (Wand), y, z, Breite
@export var side_text_part: StringName              ## nur mit diesem Zubehör (Werbung auf dem Busdach)
@export var front_text := Vector4.ZERO              ## Anzeige vorn: y, z, Breite, Neigung nach hinten (Grad)
@export var rear_text := Vector4.ZERO               ## Anzeige hinten: ebenso
@export var rear_note := ""                         ## fester Text hinten statt der Anzeige (nur mit rear_note_part)
@export var rear_note_part: StringName
@export var roof_text := Vector4.ZERO               ## Dachschild: y, z, Breite, halbe Tiefe
@export var sticker := Vector4.ZERO                 ## Aufkleber am Heck: x, y, z, Neigung nach vorn (Grad)

@export_group("Sitze und Laderaum")
@export var seats: Array[Vector3] = []              ## Füße der Insassen, [0] = Fahrer
@export var seat_scale := 1.0
@export var headroom := 1.6                         ## Dachhimmel; darüber passt weder Hut noch Antenne
@export var cargo := AABB()                         ## Ladefläche bzw. Laderaum (Fahrzeugkoordinaten)


func file(kind := "") -> String:
	return "cars/%s%s.glb" % [id, kind]


## Häufigkeit zu dieser Uhrzeit.
func frequency_at(hour: float) -> float:
	if day.is_empty():
		return frequency
	for i in day.size():
		if hour <= day[i].x:
			var before := day[maxi(i - 1, 0)]
			return frequency * (day[i].y if i == 0 else lerpf(before.y, day[i].y, inverse_lerp(before.x, day[i].x, hour)))
	return frequency * day[-1].y


func wheelbase() -> float:
	return rear_z - front_z


func length() -> float:
	return span.y - span.x


## Überhang vor der Vorderachse.
func nose() -> float:
	return front_z - span.x


## Von der Vorderachse bis zum Heck.
func tail() -> float:
	return span.y - front_z
