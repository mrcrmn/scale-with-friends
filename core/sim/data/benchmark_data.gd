class_name BenchmarkData
extends Resource
## Ein Benchmark, an dem sich alle Labs messen. Die Simulation (BenchSuite) liest nur das
## daraus gebaute Dictionary (SimConfig.benchmark_dict).

@export var id: StringName
## Parodie-Name, kein echter Benchmark
@export var display_name := ""
@export_multiline var description := ""
## Leistung (Modellqualität samt Stärken), die genau 50 Punkte bringt: je höher, desto schwerer
@export var half_score := 60.0
## Forschungsast, der hier hilft (architecture, data, efficiency, infrastructure, safety)
@export var branch: StringName = &"architecture"
