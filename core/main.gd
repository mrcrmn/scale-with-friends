extends Node
## Einstieg: Menü oder Direktstart über Startargumente. Baut nach Sitzungsbeginn die Welt.

const WorldScript := preload("res://world/world.gd")
const SHOT_GAP := 0.5            ## s zwischen zwei Bildern einer Serie (--shots)
const MenuScript := preload("res://ui/main_menu.gd")

var menu: Control
var _menu_layer: CanvasLayer
var world: Node3D
var _shot_timer := -1.0
var _shots := 0


func _ready() -> void:
	Controls.ensure()
	Van.ensure_input_actions()   # KeyText und Hinweise kennen auch die Tasten des Vans
	KeyBinds.read()              # was der Spieler umgelegt hat
	if Args.window_size.x <= 0 and Args.window_pos == Vector2i(-1, -1):
		FxSettings.shared().apply_window()
	RenderQuality.apply(get_tree().root)
	get_tree().root.size_changed.connect(RenderQuality.apply.bind(get_tree().root))
	if not Args.trigger_lab:   # die Demo bekommt die Knöpfe des Pads roh
		PadRig.start(get_tree())
	Net.session_started.connect(_on_session_started)
	Net.session_failed.connect(_on_session_failed)
	Net.steam.join_requested.connect(_on_steam_join)
	if Args.pitch_test:
		PitchCheck.guard(get_tree())
	if Args.screenshot_path != "":
		_shot_timer = Args.shot_at if Args.shot_at > 0.0 else (6.0 if Args.autotest == false else 14.0)
	if Args.trigger_lab:
		var lab := TriggerLab.new()
		lab.closed.connect(get_tree().quit)
		add_child(lab)
	elif Args.wants_direct_start():
		var who := Args.player_name
		if who == "":
			who = "Hosti" if Args.host or Args.offline else "Gasti"
		if Args.offline:
			Net.start_offline(who)
		elif Args.host and Args.steam:
			Net.host_steam(who)
		elif Args.host:
			Net.host_game(Args.port, who)
		else:
			Net.join_game(Args.join_ip, Args.port, who)
	else:
		_show_menu()


func _show_menu(message := "") -> void:
	if menu == null:
		menu = MenuScript.new()
		menu.name = "MainMenu"
		# Eigene Ebene über dem HUD, damit der Ladebildschirm beim Weltaufbau oben bleibt
		_menu_layer = CanvasLayer.new()
		_menu_layer.layer = 50
		add_child(_menu_layer)
		_menu_layer.add_child(menu)
		menu.host_pressed.connect(func(n: String, p: int) -> void: Net.host_game(p, n))
		menu.join_pressed.connect(func(n: String, ip: String, p: int) -> void: Net.join_game(ip, p, n))
		menu.offline_pressed.connect(func(n: String) -> void: Net.start_offline(n))
		menu.host_steam_pressed.connect(func(n: String) -> void: Net.host_steam(n))
		menu.join_steam_pressed.connect(func(n: String, lobby: int) -> void: Net.join_steam(lobby, n))
	menu.visible = true
	menu.set_status(message)
	InputDevice.grab(false)


func _on_session_started() -> void:
	if world:
		return
	if menu:
		menu.world_building()
	world = WorldScript.new()
	world.name = "World"
	world.leave_requested.connect(_on_leave)
	add_child(world)
	if menu:
		menu.session_ready()
	if Net.via_steam:
		_invite_hint.call_deferred()


## Kurzer Hinweis nach dem Start einer Steam-Sitzung, wie man Freunde dazuholt.
func _invite_hint() -> void:
	await get_tree().create_timer(2.5).timeout
	if world and Net.via_steam and world.hud:
		world.hud.toast(tr("Press I to invite Steam friends"), UiKit.MINT)


## Einladung angenommen oder „Beitreten“ in der Steam-Freundesliste: laufende Sitzung
## sauber beenden (als Host vorher speichern) und der Lobby beitreten.
func _on_steam_join(lobby_id: int) -> void:
	if Net.via_steam and Net.steam.lobby_id == lobby_id:
		return
	_end_session()
	_show_menu()
	menu.join_lobby(lobby_id)


## Laufende Sitzung sauber beenden: als Host vorher speichern. Das Menü entsteht danach neu, damit
## „Continue“ den frischen Spielstand zeigt.
func _end_session() -> void:
	if world:
		var saver := world.get_node_or_null("Saver")
		if saver and Net.is_host():
			saver.save()
		world.queue_free()
		world = null
		RenderQuality.on_screen(get_tree().root, false)      # wer am Laptop saß, sitzt da nicht mehr
	if Net.active:
		Net.leave()
	Game.stop()
	if _menu_layer:
		_menu_layer.queue_free()
		_menu_layer = null
		menu = null


## Aus dem Pausenmenü: zurück ins Hauptmenü oder ganz beenden.
func _on_leave(quit: bool) -> void:
	_end_session()
	if quit:
		get_tree().quit()
	else:
		_show_menu()


func _on_session_failed(reason: String) -> void:
	push_warning("Sitzung: " + reason)
	print("NET Fehler: ", reason)
	# Prüfläufe enden mit der Welt: Ihre eigene Zeitsperre ginge mit ihr verloren
	if Args.smoke or Args.autotest or Args.board_test or Args.pitch_test or Args.archery_test or Args.curling_test or Args.stack_test or Args.boat_test or Args.pizza_test or Args.fishing_test or Args.taxi_test:
		get_tree().quit(1)
		return
	if world:
		world.queue_free()
		world = null
		RenderQuality.on_screen(get_tree().root, false)      # wer am Laptop saß, sitzt da nicht mehr
	Net.leave()
	_show_menu(reason)


func _process(delta: float) -> void:
	if _shot_timer > 0.0:
		_shot_timer -= delta
		if _shot_timer <= 0.0:
			_take_screenshot()


func _take_screenshot() -> void:
	var img := get_viewport().get_texture().get_image()
	var path := Args.screenshot_path
	_shots += 1
	if Args.shots > 1:
		path = "%s_%d.%s" % [path.get_basename(), _shots, path.get_extension()]
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	img.save_png(path)
	print("SCREENSHOT ", path)
	if _shots < Args.shots:
		_shot_timer = SHOT_GAP
	else:
		get_tree().quit(0)
