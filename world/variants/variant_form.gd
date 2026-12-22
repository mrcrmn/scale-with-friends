class_name VariantForm
extends Resource
## Eine Ausführung eines Gegenstands, der oft in der Welt steht: anderer Wuchs, anderer Zustand oder
## anderes Modell. Gehört in eine VariantFamily; was wo steht, entscheidet Variants.

@export var piece: StringName              ## Modell im Bausatz (Kit) oder in „file“
@export var file := ""                     ## .glb in assets/models; leer = Bausatz bzw. Datei des Vorbilds
@export var weight := 1.0                  ## Häufigkeit neben den anderen Formen
## Umgebung → Faktor auf die Häufigkeit, z. B. {&"altstadt": 3.0}; 0 = kommt dort nie vor
@export var places: Dictionary[StringName, float] = {}
@export var elsewhere := 1.0               ## Faktor für alle Umgebungen, die in places fehlen
@export var common := false                ## Grundform, die auch neben sich selbst stehen darf (Zaun, Leitplanke)
@export var colors: PackedColorArray       ## eigene Farbreihe; leer = die der Familie
@export var size := Vector2.ONE            ## Größe von–bis, mal die Größe, die der Planer würfelt
@export var girth := 1.0                   ## Dicke des Stamms für die Kollision, verglichen mit dem Vorbild
@export var far: StringName                ## Form ab mittlerer Entfernung (spart Zeichenaufrufe); leer = dieselbe
@export var tail: StringName               ## Abschluss einer Reihe, z. B. der letzte Zaunpfosten
@export var light := Vector3.ZERO          ## Leuchtpunkt einer Laterne bzw. Platz der Warnleuchten
@export var level := false                 ## in einer Reihe gleich hoch (geschnittene Hecke)
@export var open_top := false              ## oben offen: Darauf stapelt niemand etwas
