extends SceneTree
## Balancing-Prüfer: spielt mit dem Kampagnen-Bot mehrere Seeds und Spielweisen in mehreren Prozessen zugleich
## durch und gibt nach etwa einer halben Minute je Spielweise eine Tabelle aus: wann welcher Meilenstein kommt,
## tiefster Kassenstand, Leerlauf beim ersten Training.
##
##   $GODOT --headless --path . -s tools/balance_check.gd
##   … -- --seeds 1-8 --styles slow,normal,skilled --hours 240 --jobs 8
##   … -- --save vorher.json                     Ergebnis merken …
##   … -- --against vorher.json                  … und später den Unterschied zeigen
##   … -- --pickup                               am Anfang alles mit dem Van abholen
##   … -- --against ../anderer-worktree          oder gleich gegen einen anderen Arbeitsstand spielen
##
## Zeiten in Spielstunden (24 h = 20 Minuten). Zeigt Kurven und Einzelheiten: tools/measure_balance.gd.
## Jeder Prozess rechnet für sich, weil die Simulation den gemeinsamen Zufallsgenerator benutzt.

const Report := preload("balance_report.gd")
const LIMIT_S := 600.0

var _dir := ""


func _initialize() -> void:
	var a := _args()
	var hours := float(a.get("hours", "240"))
	if a.has("worker"):
		_work(String(a.worker), hours, String(a.out))
		quit()
		return
	quit(_run(a, hours))


## Ein Prozess: die ihm zugeteilten Läufe nacheinander, je Lauf eine Zeile JSON.
func _work(list: String, hours: float, path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	for job in list.split(","):
		var style := job.get_slice(":", 0)
		var s := int(job.get_slice(":", 1))
		seed(s)
		var bot := Report.IdleBot.new(SimConfig.from_site(SimConfig.load_site(), s), StringName(style), s)
		bot.pickup = OS.get_cmdline_user_args().has("--pickup")
		bot.run(hours)
		f.store_line(JSON.stringify(Report.row_of(style, s, bot)))
	f.store_line("fertig")
	f.close()


func _run(a: Dictionary, hours: float) -> int:
	var t0 := Time.get_ticks_msec()
	var styles := String(a.get("styles", "slow,normal,skilled")).split(",", false)
	var span := String(a.get("seeds", "1-6")).split("-")
	var jobs := PackedStringArray()
	for style in styles:
		if not Report.Bot.PROFILES.has(StringName(style)):
			printerr("Spielweise „%s“ gibt es nicht: %s" % [style, ", ".join(Report.Bot.PROFILES.keys())])
			return 2
		for s in range(int(span[0]), int(span[span.size() - 1]) + 1):
			jobs.append("%s:%d" % [style, s])
	var procs := clampi(int(a.get("jobs", str(clampi(OS.get_processor_count() / 2, 2, 8)))), 1, 32)
	_dir = ProjectSettings.globalize_path("user://balance_%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(_dir)
	var against := String(a.get("against", ""))
	var twin := against != "" and FileAccess.file_exists(against.path_join("project.godot"))
	var mine := _start(ProjectSettings.globalize_path("res://"), jobs, maxi(1, procs / 2) if twin else procs, hours, "a")
	var theirs := _start(against, jobs, maxi(1, procs / 2), hours, "b") if twin else []
	var rows := _collect(mine, t0)
	var other: Array = _collect(theirs, t0) if twin else (_load(against, hours) if against != "" else [])
	_tidy()
	var bad := rows.size() < jobs.size() or (against != "" and other.is_empty())
	for style in styles:
		var got := _of(rows, style, null)
		if got.is_empty():
			continue
		# Nur dieselben Seeds vergleichen
		var seeds := got.map(func(r: Dictionary) -> int: return int(r.seed))
		print("\n" + "\n".join(Report.table(style, got, _of(other, style, seeds))))
	print("\n%d von %d Läufen über %.0f Spielstunden in %.0f s, %d Prozesse%s" % [rows.size(), jobs.size(), hours,
		(Time.get_ticks_msec() - t0) / 1000.0, procs, ", verglichen mit %s" % against if against != "" else ""])
	if a.has("save") and not bad:
		var f := FileAccess.open(String(a.save), FileAccess.WRITE)
		if f == null:
			printerr("Lässt sich nicht schreiben: %s" % a.save)
			return 1
		f.store_string(JSON.stringify({"hours": hours, "rows": rows}, "\t"))
	return 1 if bad else 0


## Verteilt die Läufe reihum auf n Prozesse: [{pid, out}]
func _start(project: String, jobs: PackedStringArray, n: int, hours: float, tag: String) -> Array:
	var out := []
	var here := ProjectSettings.globalize_path((get_script() as Script).resource_path)
	for i in mini(n, jobs.size()):
		var part := PackedStringArray()
		for k in range(i, jobs.size(), n):
			part.append(jobs[k])
		var file := _dir.path_join("%s%d.txt" % [tag, i])
		var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", project, "-s", here, "--",
			"--worker", ",".join(part), "--hours", str(hours), "--out", file] + _pass_on())
		out.append({"pid": pid, "out": file, "jobs": part})
	return out


## Schalter, die auch die Spiel-Prozesse kennen müssen
static func _pass_on() -> Array:
	return ["--pickup"] if OS.get_cmdline_user_args().has("--pickup") else []


func _collect(procs: Array, t0: int) -> Array:
	var rows := []
	for p: Dictionary in procs:
		while p.pid > 0 and OS.is_process_running(p.pid):
			if Time.get_ticks_msec() - t0 > LIMIT_S * 1000.0:
				OS.kill(p.pid)
				break
			OS.delay_msec(100)
		var lines := FileAccess.get_file_as_string(p.out).split("\n", false) if FileAccess.file_exists(p.out) else PackedStringArray()
		if lines.is_empty() or lines[-1] != "fertig":
			printerr("Abgebrochen: %s" % ", ".join(p.jobs))
		for l in lines:
			if l.begins_with("{"):
				rows.append(JSON.parse_string(l))
	return rows


func _load(path: String, hours: float) -> Array:
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if not (got is Dictionary and got.has("rows")):
		printerr("Kein gespeichertes Ergebnis und kein Projekt: %s" % path)
		return []
	if float(got.hours) != hours:
		print("Achtung: Vergleichsstand lief über %.0f statt %.0f Spielstunden." % [got.hours, hours])
	return got.rows


## Läufe einer Spielweise nach Seed; seeds = nur diese (null = alle)
func _of(rows: Array, style: String, seeds: Variant) -> Array:
	var out := rows.filter(func(r: Dictionary) -> bool: return r.style == style and (seeds == null or int(r.seed) in seeds))
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.seed < y.seed)
	return out


func _tidy() -> void:
	for f in DirAccess.get_files_at(_dir):
		DirAccess.remove_absolute(_dir.path_join(f))
	DirAccess.remove_absolute(_dir)


func _args() -> Dictionary:
	var out := {}
	var key := ""
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--"):
			key = x.trim_prefix("--")
			out[key] = ""
		elif key != "":
			out[key] = x
	return out
