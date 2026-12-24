class_name CaptchaData
extends Resource
## Eine Aufgabe „Select all squares with …“ (data/captchas/*.tres). Kacheln stehen als „icon|Text“ da,
## Icons kommen aus assets/ui/icons.

@export var id: StringName
## Was gesucht ist, hinter „Select all squares with“
@export var task := ""
@export var right: PackedStringArray
@export var wrong: PackedStringArray
## Diese Kachel ist nur richtig, wenn die eigene Firma gerade Gewinn macht („“ = gibt es hier nicht)
@export var if_profit := ""
## Antwort des Fensters, wenn es stimmt bzw. nicht stimmt
@export var yes := ""
@export var no := ""
