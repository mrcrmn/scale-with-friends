class_name ModelData
extends Resource
## Eine Modellgeneration (Major-Version): Rechenbudget bis 100 % und erreichbare Qualität.
## Minor-Versionen (v1.1, v1.2 …) leitet die GameSim daraus ab.

@export var id: StringName
## Familienname ohne Version, z. B. „Mini“. Die Anzeige wird „v0 Mini“, „v0.1 Mini“ …
@export var display_name := ""
@export_multiline var description := ""
## Generation: 0 für v0, 1 für v1 …
@export var major := 0
## Benötigte Rechenleistung bis zum fertigen Training (CE·Stunden)
@export var budget_ce_h := 300.0
## Qualität am Ende des Trainings der Major-Version (Skala offen, Referenz 50)
@export var max_quality := 50.0
## Tech-Tree-Knoten, die vor dem Training erforscht sein müssen
@export var requires: Array[StringName] = []
## Mindest-Standortstufe (1 Garage, 2 Gewerbehalle, 3 Rechenzentrum)
@export var min_site_tier := 1
