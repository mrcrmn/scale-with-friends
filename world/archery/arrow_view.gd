class_name ArrowView
extends Node3D
## Ein Saugnapfpfeil unterwegs oder klebend. Fliegt nach ArrowFlight in den Koordinaten des Schieß-
## stands, vom Bogen aus sichtbar, und bleibt dann hängen, wo der Host ihn sieht: an einem Ziel, einem
## Mitspieler, am Van, an einem Gegenstand oder irgendwo in der Welt. Im Wasser dümpelt er eine Weile.

signal arrived(view: ArrowView)

const BLEND := 0.16            ## s vom Bogen auf die gerechnete Bahn
const UNSURE := 0.6            ## s über den eigenen Treffer hinaus auf den Host warten
const FLOAT := 9.0             ## s im Wasser
const FALL := 1.1

enum Mode { FLY, STUCK, FLOAT, DROP }

var mode := Mode.FLY
var hit := {}                  ## wie ArcheryRound.shoot(); beim eigenen Schuss erst die Schätzung
var sure := true               ## der Host hat bestätigt
var number := 0                ## eigene Zählung, bis der Host antwortet
var tempo := 1.0
var _t := 0.0
var _from := Vector3.INF       ## Abstand vom Bogen zur Bahn beim Loslassen
var _wobble := 1.0
var _roll := 0.0
var _model: MeshInstance3D
var _speed := Vector3.ZERO


func _init(result: Dictionary, start := Vector3.INF) -> void:
	hit = result
	name = "Arrow"
	_model = ModelShelf.take(BowRig.FILE, &"Arrow")
	add_child(_model)
	if start != Vector3.INF and hit.has("shot"):
		_from = start - (hit.shot.from as Vector3)
	_roll = randf() * TAU


func _ready() -> void:
	if mode == Mode.FLY:
		_fly()


func adopt(result: Dictionary) -> void:
	hit = result
	sure = true


func age() -> float:
	return _t


func _process(dt: float) -> void:
	_t += dt
	match mode:
		Mode.FLY:
			var ends := float(hit.t)
			if _t >= ends and (sure or _t > ends + UNSURE):
				if sure and hit.on != &"none":
					arrived.emit(self)
				else:
					queue_free()
				return
			_fly()
		Mode.STUCK:
			if _wobble > 0.0:
				_wobble = maxf(_wobble - dt * 1.4, 0.0)
				var a := 0.34 * _wobble * _wobble
				_model.rotation = Vector3(sin(_t * 46.0) * a, cos(_t * 39.0) * a * 0.7, 0.0)
			elif _t < ArcheryRound.ON_BODY or hit.on != &"blob":
				set_process(hit.on == &"blob")     # an festen Dingen gibt es nichts mehr zu tun
			else:
				fall()
		Mode.FLOAT:
			var out := smoothstep(FLOAT - 2.0, FLOAT, _t)
			_model.position.y = 0.05 * sin(_t * 2.6) * (1.0 - out) + 0.5 * sin(minf(_t, 0.5) * TAU) * exp(-_t * 3.0) - out * 1.2
			_model.rotation = Vector3(PI * 0.5 + 0.16 * sin(_t * 1.9), 0.0, 0.14 * sin(_t * 2.3))
			if _t > FLOAT:
				queue_free()
		Mode.DROP:
			_speed.y -= 9.8 * dt
			global_position += _speed * dt
			rotate_object_local(Vector3.RIGHT, dt * 3.0)
			if _t > FALL:
				queue_free()


func _fly() -> void:
	var t := minf(_t, float(hit.t))
	var at := ArrowFlight.at(hit.shot, t)
	if _from.is_finite() and _t < BLEND:
		at += _from * (1.0 - smoothstep(0.0, 1.0, _t / BLEND))
	transform = Transform3D(Basis.looking_at(ArrowFlight.velocity(hit.shot, t), Vector3.UP) * Basis(Vector3.BACK, _roll + _t * 14.0), at)


## Kleben bleiben. parent: woran, at: Saugnapf in dessen Koordinaten, dir: Flugrichtung dort.
func stick(parent: Node3D, at: Vector3, dir: Vector3, fresh := true) -> void:
	mode = Mode.STUCK
	_t = 0.0
	_wobble = 1.0 if fresh else 0.0
	if get_parent() != parent:
		if get_parent():
			get_parent().remove_child(self)
		parent.add_child(self)
	var up := Vector3.UP if absf(dir.normalized().y) < 0.98 else Vector3.RIGHT
	var size := parent.global_basis.get_scale().x if parent.is_inside_tree() else 1.0
	transform = Transform3D(Basis.looking_at(dir, up).scaled(Vector3.ONE / size), at)
	set_process(true)


## Im Wasser: Der Saugnapf zieht nach unten, die Federn schauen heraus.
func float_at(at: Vector3) -> void:
	mode = Mode.FLOAT
	_t = 0.0
	transform = Transform3D(Basis(Vector3.UP, randf() * TAU), at + Vector3.DOWN * 0.3)
	_model.rotation = Vector3(PI * 0.5, 0, 0)


## Löst sich und fällt herunter.
func fall() -> void:
	if mode == Mode.DROP or not is_inside_tree():
		return
	mode = Mode.DROP
	_t = 0.0
	_speed = global_basis.z.normalized() * 0.6
	set_process(true)
