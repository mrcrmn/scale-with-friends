class_name RackWork
extends Node
## Arbeit an den Racks: Server und GPUs einbauen (über die Minigames), Server ausbauen, Rack
## aus dem Bausatz aufbauen. Der lokale Blob löst es aus, der Host prüft und führt es aus.

var world: Node


func _init(w: Node) -> void:
	world = w
	name = "RackWork"
	for i: int in world.racks.size():
		var r: Rack = world.racks[i]
		r.install_requested.connect(request_install.bind(i))
		r.uninstall_requested.connect(_on_uninstall_requested.bind(i))
		r.build_requested.connect(_on_build_requested.bind(i))


func _playing() -> bool:
	var hud: Hud = world.hud
	return hud and hud.minigame and is_instance_valid(hud.minigame)


# --- Einbauen ------------------------------------------------------------------------------

## Einbauwunsch vom Rack (nur der lokale Blob): startet das passende Minigame.
## Das Ergebnis (Qualität, Schaden) geht danach an den Host, der einbaut.
func request_install(blob: Node, kind: StringName, target: int, rack_i := 0) -> void:
	var rack: Rack = world.rack_at(rack_i)
	if world.hud == null or _playing() or rack == null or not rack.available():
		return
	var b := blob as Blob
	var game: MinigameLogic
	var title := ""
	var valid: Callable
	var item_uid := 0
	var swap := 0   # Karte, die am vollen Server weicht
	var card: ItemData
	var chassis: HardwareData
	match kind:
		&"server":
			var p: Prop = b.carried
			if p == null or not (p.data is HardwareData):
				return
			item_uid = p.uid()
			chassis = p.data
			game = MinigameFactory.server(p.data, p.item.condition, b.inventory, p.carrier_count() - 1 + b.gas.extra_hands(), randi())
			title = tr("Install %s · U%d") % [p.data.display_name, target]
			valid = func() -> bool:
				return is_instance_valid(p) and b.carried == p and not b.is_ragdoll() \
					and rack.model.can_place(target, (p.data as HardwareData).height_units)
		&"gpu":
			var it: ItemInstance = b.inventory.selected_item()
			swap = rack.swap_candidate(target)
			if it == null or not (it.data is HardwareData) or (rack.model.free_gpu_slots(target) <= 0 and swap == 0):
				return
			item_uid = it.uid
			card = it.data
			game = MinigameFactory.gpu(it.condition, b.inventory, randi())
			title = tr("Insert %s") % it.data.display_name
			valid = func() -> bool:
				return b.inventory.find_uid(it.uid) != null and not b.is_ragdoll() \
					and (rack.model.has_gpu(target, swap) if swap != 0 else rack.model.free_gpu_slots(target) > 0)
		_:
			return
	var missing := MinigameFactory.missing_tools(kind, b.inventory)
	if not missing.is_empty():
		world.hud.toast(tr("Without %s this gets wobbly …") % ", ".join(missing), Palette.ZONE)
	var overlay := MinigameOverlay.new(game, kind, title)
	overlay.valid = valid
	overlay.card = card
	if chassis:
		overlay.show_server(chassis)
	if b.bot:
		overlay.bot_skill = 0.95
	_play(b, overlay, _finish_install.bind(b, kind, rack_i, target, item_uid, swap), tr("Install cancelled"))


## Probelauf ohne Einbau (--minigame); kind ist server, gpu oder die id einer Karte oder eines Servers, bot = Können des Bots.
func practice(kind: StringName, bot: float) -> void:
	var b: Blob = world.local_blob
	var hw := ItemDB.get_item(&"server_racklord_2u") as HardwareData
	var card := ItemDB.get_item(&"gpu_verdia" if kind == MinigameFactory.GPU else kind) as HardwareData
	if card and card.hardware_kind == MinigameFactory.SERVER:
		hw = card
		card = null
	var gpu := card != null
	var game: MinigameLogic = MinigameFactory.gpu(1.0, b.inventory, randi()) if gpu \
		else MinigameFactory.server(hw, 1.0, b.inventory, 0, randi())
	var overlay := MinigameOverlay.new(game, MinigameFactory.GPU if gpu else MinigameFactory.SERVER, tr("Practice: %s") % (tr("Insert %s") % card.display_name if gpu else tr("Install %s") % tr(hw.display_name)))
	overlay.bot_skill = bot
	overlay.card = card
	if not gpu:
		overlay.show_server(hw)
	_play(b, overlay, func(r: MinigameResult) -> void: world.hud.toast(r.describe()), tr("Practice cancelled"))


## Öffnet das Minigame über dem HUD. Solange es läuft, steht der Blob still.
func _play(b: Blob, overlay: MinigameOverlay, on_result: Callable, cancelled: String) -> void:
	var hud: Hud = world.hud
	var leave := func() -> void:
		hud.close_minigame()
		b.input_enabled = true
	overlay.finished.connect(func(result: MinigameResult) -> void:
		leave.call()
		on_result.call(result))
	overlay.aborted.connect(func() -> void:
		leave.call()
		hud.toast(cancelled))
	b.input_enabled = false
	hud.open_minigame(overlay)


func _finish_install(result: MinigameResult, b: Blob, kind: StringName, rack_i: int, target: int, item_uid: int, swap := 0) -> void:
	var item: ItemInstance = null
	match kind:
		&"server":
			if b.carried and b.carried.uid() == item_uid:
				item = b.carried.item
				b.let_go()
		&"gpu":
			item = b.inventory.find_uid(item_uid)
			b.inventory.remove_uid(item_uid)
	if item == null:
		return
	var quality := result.score / 100.0
	var sent := item.to_dict().merged({"swap": swap})
	var damaged: bool = result.damaged or item.extra.get("damaged", false)
	if Net.is_host():
		host_install(1, kind, rack_i, target, sent, quality, damaged)
	else:
		world.sync.request_install(kind, rack_i, target, sent, quality, damaged)
	world.hud.toast(result.describe(), Palette.LED_GREEN if result.score >= 60.0 else Palette.SHOP_SIGN)


## Host prüft und baut ein. Klappt es nicht, bekommt der Spieler das Teil zurück.
func host_install(peer: int, kind: StringName, rack_i: int, target: int, item: Dictionary, quality: float, damaged := false) -> void:
	var rack: Rack = world.rack_at(rack_i)
	if rack == null:
		return
	var at := rack.global_position + Vector3.UP * 1.0
	quality = clampf(quality, 0.0, 1.0)
	match kind:
		&"server":
			var p: Prop = world.prop(int(item.get("uid", 0)))
			if rack.available() and p and p.data is HardwareData and _place_server(rack.model, p, target, quality):
				world.sync.fx_all(&"sound", at, ["clack", -2.0, 1.0])
		&"gpu":
			var it := ItemInstance.from_dict(item)
			if it == null:
				return
			var old := rack.pull_gpu(target, int(item.get("swap", 0))) if rack.available() else null
			if old:
				world.sync.give_item(peer, old)
			if rack.available() and rack.model.install_gpu(target, it.uid, quality, damaged, it.data.id):
				world.sync.fx_all(&"sound", at, ["click", -2.0, 1.0])
			else:
				world.sync.give_item(peer, it)


func _place_server(model: RackModel, p: Prop, target: int, quality: float) -> bool:
	var hw := p.data as HardwareData
	var gpus := p.item.gpus().duplicate(true)
	if not model.place(p.uid(), hw.id, target, hw.height_units, quality, hw.gpu_slots):
		return false
	world.remove_prop(p)
	# Umzug: GPUs, die beim Ausbau im Server steckten, kommen gleich wieder mit
	for g: Variant in gpus:
		if g is Dictionary:
			model.install_gpu(p.uid(), int(g.get("uid", 0)), clampf(float(g.get("quality", 1.0)), 0.0, 1.0),
				bool(g.get("damaged", false)), StringName(g.get("hw", RackSimBridge.DEFAULT_GPU)))
	return true


# --- Ausbauen ------------------------------------------------------------------------------

## Ausbauwunsch vom Rack (lokaler Blob): der Host nimmt den Server samt GPUs heraus.
func _on_uninstall_requested(_blob: Node, server_uid: int, rack_i: int) -> void:
	if _playing():
		return
	if Net.is_host():
		host_uninstall(rack_i, server_uid)
	else:
		world.sync.request_uninstall(rack_i, server_uid)


## Host: Server aus dem Rack nehmen und als Kiste davor abstellen. Die GPUs bleiben
## im Server (ItemInstance.extra.gpus) und rasten beim nächsten Einbau wieder ein.
func host_uninstall(rack_i: int, server_uid: int) -> void:
	var rack: Rack = world.rack_at(rack_i)
	if rack == null or not rack.model.devices.has(server_uid) or world.props.has(server_uid):
		return
	var d: Dictionary = rack.model.devices[server_uid]
	var data := ItemDB.get_item(StringName(d.hw))
	if data == null:
		return
	var it := ItemInstance.new(data, server_uid)
	it.condition = clampf(float(d.quality), 0.3, 1.0)
	if not (d.gpus as Array).is_empty():
		it.extra = {"gpus": (d.gpus as Array).duplicate(true)}
	if not rack.model.remove(server_uid):
		return
	var pos := rack.to_global(Vector3(0.0, 0.35, Rack.DEPTH * 0.5 + 0.7))
	world.spawn_prop(it, Transform3D(rack.global_basis, pos))
	world.sync.fx_all(&"sound", pos, ["clack", -2.0, 0.8])


# --- Rack aufbauen ---------------------------------------------------------------------------

## E mit dem Rack-Bausatz am leeren Platz (lokaler Blob).
func _on_build_requested(blob: Node, rack_i: int) -> void:
	var b := blob as Blob
	if b == null or not b.local or b.carried == null:
		return
	var uid := b.carried.uid()
	b.let_go()
	world.sync.request_build_rack(rack_i, uid)


## Host: Bausatz verschwindet, das Rack steht. Schickt es allen.
func host_build_rack(rack_i: int, kit_uid: int) -> void:
	var rack: Rack = world.rack_at(rack_i)
	var p: Prop = world.prop(kit_uid)
	if rack == null or rack.built or p == null or not (p.data is RackKitData):
		return
	world.claim_delivery(p)
	world.remove_prop(p)
	rack.set_built(true, true)
	world.sync.host_rack_built(rack_i)
	world.cords.host_rack_built(rack_i)
	world.sync.fx_all(&"crate", rack.global_position + Vector3.UP * 0.4, [p.data.color, Vector3(0.7, 0.3, 1.2)])
	world.report_setup()
