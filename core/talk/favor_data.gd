class_name FavorData
extends Resource
## Ein Gefallen, um den jemand bittet (data/favors/*.tres): wer, was, womit er sich bedankt.

enum Goal {
	BRING,   ## Gegenstand „item“ abgeben, er ist danach weg
	LEND,    ## Werkzeug der Art „item“ dabeihaben, man behält es
	TELL,    ## bei „target“ etwas ausrichten und mit der Antwort zurückkommen
	FIND,    ## etwas suchen (TalkSync stellt es hin), danach zurück
}

@export var id: StringName
## Überschrift im Telefon
@export var title := ""
## Ein Satz im Telefon: was zu tun ist
@export_multiline var task := ""
## Wer bittet: Dialog und Person des Haushalts
@export var giver: StringName
@export var person := 0
@export var goal := Goal.BRING
@export var item: StringName
## TELL: Dialog der Person, der man etwas ausrichtet
@export var target: StringName
## Ort, an dem es die Sache gibt (id aus Places, z. B. cafe); leer = keiner auf der Karte
@export var source: StringName

@export_group("Gespräch")
## So bringt er die Bitte vor
@export var ask: PackedStringArray
@export var yes := ""
@export var no := ""
@export var accepted := ""
@export var refused := ""
## Noch nicht erledigt
@export var waiting := ""
## Antwort, mit der man die Sache übergibt
@export var hand_over := ""
## TELL: was die Zielperson dazu sagt
@export var message: PackedStringArray
@export var thanks: PackedStringArray
## Begrüßung, wenn alles erledigt ist
@export var after := ""

@export_group("Dank")
@export var cash := 0
@export var gifts: Array[StringName] = []
## Bewerber, der danach am Laptop erscheint (data/candidates/, unlock = favor)
@export var candidate: StringName
