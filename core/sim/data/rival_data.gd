class_name RivalData
extends Resource
## Ein KI-Konkurrent mit eigener Strategie. Die Simulation (RivalMarket) liest nur das
## daraus gebaute Dictionary (SimConfig.rival_dict).
##
## Strategien:
## - hype: kündigt regelmäßig etwas Revolutionäres an, liefert später und meist weniger.
##   Vorstandsdrama verzögert die Lieferung. Senkt nach einem Marktschock die Preise.
## - cheap: still, lange Pausen, dann ein Überraschungs-Release nahe an der Spitze
##   zu Kampfpreisen (Marktschock).
## - safety: veröffentlicht ohne Ankündigung im festen Takt, jedes Mal mit einer längeren
##   System Card. Zwischendurch Meldungen über verweigerte Anfragen (announce_every_h),
##   Sicherheitspausen verzögern den Release (drama_chance). Gewinnt Bekanntheit (brand_gain),
##   wenn ein anderes Lab einen Skandal hat.
## - edgy: der Besitzer kündigt per Kurznachricht an (announce_every_h, promise); geliefert wird
##   irgendwann zwischen 0,2- und 2-mal release_every_h. Skandale (drama_chance) kosten
##   Bekanntheit (brand_loss), Releases kaufen alle GPUs auf (gpu_buyout).

@export var id: StringName
## Parodie-Name, keine echte Firma
@export var display_name := ""
@export_multiline var description := ""
@export_enum("hype", "cheap", "safety", "edgy") var strategy := "hype"
## Modellfamilie ohne Nummer, z. B. „Omen“; die Anzeige wird „Omen 4“
@export var model_name := ""
@export var start_version := 1
## Qualität auf der Benchmark-Skala (Referenz 50) zu Spielbeginn
@export var start_quality := 70.0
## Preise zu Spielbeginn: Abo in € pro Monat, API in € pro 1 Mio. Tokens
@export var sub_price := 10.0
@export var api_price := 2.0
## Untergrenze im Preiskampf (Abo)
@export var min_sub_price := 1.0
## Anteil, um den die Preise im Preiskampf bzw. beim Überraschungs-Release fallen
@export_range(0.0, 0.9) var price_cut := 0.25
## Bekanntheit für den Marktanteil (0–1)
@export_range(0.0, 1.0) var brand := 0.5
## Zuwachs der Bekanntheit (cheap: je Marktschock, safety: je Skandal eines anderen Labs)
@export var brand_gain := 0.0
## Nur edgy: Anteil der Bekanntheit, den ein Skandal kostet (erholt sich mit jedem Release halb)
@export_range(0.0, 0.9) var brand_loss := 0.0
## Anteil der vorrätigen GPUs im Shop, den jeder Release aufkauft
@export_range(0.0, 1.0) var gpu_buyout := 0.5
## Erstes Release bzw. erste Ankündigung nach so vielen Spielstunden (± Streuung)
@export var first_h := 24.0
## Abstand zwischen Releases (hype: von Ankündigung bis Lieferung) und Streuung
@export var release_every_h := 72.0
@export var release_jitter_h := 12.0
## Qualitätssprung je Release
@export var gain_min := 2.0
@export var gain_max := 5.0
## Anteil des Rückstands auf das eigene Modell, den ein Release zusätzlich aufholt (RivalPace)
@export_range(0.0, 1.0) var chase := 0.0
## hype/edgy: Abstand der Ankündigungen und versprochener Sprung; safety: Abstand der
## Verweigerungs-Meldungen
@export var announce_every_h := 0.0
@export var promise := 0.0
## hype: Chance auf Vorstandsdrama je Ankündigung (verzögert um drama_delay_h);
## safety: Chance auf Sicherheitspause je Release; edgy: Chance auf Skandal je Kurznachricht
@export_range(0.0, 1.0) var drama_chance := 0.0
@export var drama_delay_h := 24.0
## Nur cheap: Abstand zur Spitze beim Überraschungs-Release (Bereich)
@export var catch_up_min := -3.0
@export var catch_up_max := 1.0
## Stärken und Schwächen je Benchmark: id → Abweichung (0.1 = tritt mit 10 % mehr Qualität an)
@export var bench_focus: Dictionary = {}
