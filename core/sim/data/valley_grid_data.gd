class_name ValleyGridData
extends Resource
## Das Stromnetz des Tals: was es liefern kann und wie viel die Stadt selbst braucht (Regeln: ValleyGrid).

## Feste Leistung des Umspannwerks (kW) für Stadt und Spieler zusammen
@export var capacity_kw := 4000.0
## Bedarf der Stadt nachts, tagsüber und in der Abendspitze (kW)
@export var town_night_kw := 1400.0
@export var town_day_kw := 2100.0
@export var town_evening_kw := 3300.0
## Uhrzeit der Abendspitze und ihre halbe Breite in Stunden
@export var evening_hour := 19.5
@export var evening_width_h := 2.0
## Anteil des Stadtbedarfs, der wegfällt, wenn ein Viertel abgeschaltet wird
@export var cut_share := 0.2
## Viertel in der Reihenfolge, in der sie dunkel werden (ids wie in GridGlow.AREAS), und ihre Namen
@export var districts: Array[StringName] = []
@export var district_names: PackedStringArray = []
## Wie stark der Tagespreis für Großkunden schwankt (0,15 = ±15 %)
@export var day_swing := 0.15
