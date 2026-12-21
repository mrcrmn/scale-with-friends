class_name CatalogData
extends Resource
## Zusätzliche Angebote im Bestell-Laptop, je Warengruppe eine Datei in data/catalog/.
## Ab wann es ein Angebot gibt, steht am Eintrag selbst (CatalogEntry.site und .unlock).

@export var entries: Array[CatalogEntry] = []
