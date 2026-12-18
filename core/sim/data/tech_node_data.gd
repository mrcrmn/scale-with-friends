class_name TechNodeData
extends Resource
## Ein Knoten im Tech Tree. Jeder Ast hat drei Stufen; eine Stufe braucht die vorige
## desselben Asts. Wirkungen sind Modifikatoren, die die GameSim aufsummiert.

@export var id: StringName
@export var display_name := ""
@export_multiline var description := ""
## architecture, data, efficiency, safety oder infrastructure
@export var branch: StringName = &"architecture"
@export_range(1, 3) var tier := 1
## Kosten in Forschungspunkten
@export var cost_rp := 60.0
## Wirkungen, z. B. {"quality": 3.0} oder {"budget": -0.1}. Schlüssel siehe TechTree.EFFECTS.
@export var effects: Dictionary = {}
