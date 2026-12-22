# TODO

Ideen und Aufgaben, die bewusst noch nicht begonnen sind.

## Raytracing für spiegelnde Oberflächen

Wunsch: Spiegel in der Garage und Planschbecken spiegeln wirklich, bei Regen auch nasse Straßen und Pfützen. In den Optionen abschaltbar.

Stand 22.12.2026, abgefragt in Godot 4.8 auf dem Mac (M4 Pro, Metal):

- Die Engine bringt die Bausteine mit (`RenderingDevice.raytracing_pipeline_create`, `blas_create`, `tlas_create`), aber keine fertigen Raytracing-Spiegelungen zum Einschalten. `Environment` kennt nur Screen-Space-Reflexionen (`ssr_enabled`).
- Auf dem Mac geht es nicht: `SUPPORTS_RAYTRACING_PIPELINE` und `SUPPORTS_RAY_QUERY` sind dort beide `false`.

Zuerst auf dem Windows-Rechner mit der RTX 3080 prüfen, einmal mit `--rendering-driver d3d12` (so startet das Spiel unter Windows) und einmal mit `--rendering-driver vulkan`:

```gdscript
var rd := RenderingServer.get_rendering_device()
print(rd.has_feature(RenderingDevice.SUPPORTS_RAYTRACING_PIPELINE))
print(rd.has_feature(RenderingDevice.SUPPORTS_RAY_QUERY))
```

Danach entscheiden:

- Meldet ein Treiber `true`: kleiner Versuch nur mit dem Garagenspiegel, Bildzeit messen, dann erst Becken und Pfützen.
- Für den Mac und Karten ohne Raytracing braucht es einen Ersatz: zweite Kamera für Spiegel und Becken, Screen-Space-Reflexionen für nasse Böden.
- Die Nässe liefert das Wettersystem als globalen Shader-Wert `weather_ground` (Nässe, Pfützen, Regen), sobald es übernommen ist.
