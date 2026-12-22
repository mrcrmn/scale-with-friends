class_name WeatherDayData
extends Resource
## Ein Tagesablauf des Wetters: welche Lage ab welcher Stunde. Weather lost je Spieltag einen
## aus und verschiebt ihn etwas, damit kein Tag dem anderen gleicht.

@export var id: StringName
## Relatives Gewicht bei der Auslosung
@export var weight := 1.0
## Freundlich genug für die ersten Tage eines neuen Spiels
@export var friendly := false
## Lagen in Reihenfolge und ihre Anfangsstunden (die erste beginnt um 0 Uhr)
@export var states: PackedStringArray = []
@export var hours: PackedFloat32Array = []
