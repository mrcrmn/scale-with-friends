class_name Signposts
extends RefCounted
## Wegweiser: An jeder Kreuzung zeigt jede abgehende Straße die Ziele, die man über sie am
## schnellsten erreicht (kürzester Weg im Straßennetz, Entfernung in Metern).
##
## Das Straßennetz wird zum Graphen: Knoten sind Kreuzungen, Straßenenden und die Punkte, an
## denen ein Ziel an der Straße liegt; Kanten verbinden benachbarte Knoten auf derselben Straße.
## Ausfahrt einer Kreuzung: {road, s (an der Kreuzung), sign (+1 Richtung Straßenende, -1 zurück),
## dir (Vector2), targets: [{id, name, dist}] nach Entfernung sortiert}

const MAX_TARGETS := 3
const MIN_DIST := 60.0          ## so nahe Ziele sieht man schon, sie stehen nicht drauf

var net: RoadNetwork
var _nodes: Array[Vector2] = []           ## Position je Knoten
var _on_road: Array = []                  ## je Straße: [[s, Knoten], …] nach s sortiert
var _edges: Array = []                    ## je Knoten: [[Nachbar, Länge, Straße, Richtung], …]
var _junction_node: Array[int] = []       ## je Kreuzung ihr Knoten
var _targets := {}                        ## Knoten → Array von Orten
var _anchor := {}                         ## Ort-id → Knoten


func _init(network: RoadNetwork, places: Array[Dictionary]) -> void:
	net = network
	for ri in net.roads.size():
		_on_road.append([])
	for j: Dictionary in net.junctions:
		var n := _node(j.pos)
		_junction_node.append(n)
		for ri: int in j.roads:
			_on_road[ri].append([float(net.nearest_on(ri, j.pos).s), n])
	for ri in net.roads.size():
		for s: float in [0.0, float(net.roads[ri].length)]:
			if not _has_node_near(ri, s):
				_on_road[ri].append([s, _node(net.point_at(ri, s))])
	for p: Dictionary in places:
		var best := {"road": -1, "dist": INF, "s": 0.0}
		for ri in net.roads.size():
			var hit := net.nearest_on(ri, p.pos)
			if float(hit.dist) < float(best.dist):
				best = {"road": ri, "dist": hit.dist, "s": hit.s}
		var n := _node(net.point_at(best.road, best.s))
		_on_road[best.road].append([float(best.s), n])
		_anchor[p.id] = n
		if not _targets.has(n):
			_targets[n] = []
		_targets[n].append(p)
	_edges.resize(_nodes.size())
	for i in _nodes.size():
		_edges[i] = []
	for ri in net.roads.size():
		var stops: Array = _on_road[ri]
		stops.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		for k in stops.size() - 1:
			var a: int = stops[k][1]
			var b: int = stops[k + 1][1]
			var len: float = stops[k + 1][0] - stops[k][0]
			if a == b:
				continue
			_edges[a].append([b, len, ri, 1])
			_edges[b].append([a, len, ri, -1])


func _node(p: Vector2) -> int:
	_nodes.append(p)
	return _nodes.size() - 1


func _has_node_near(ri: int, s: float) -> bool:
	for stop: Array in _on_road[ri]:
		if absf(float(stop[0]) - s) < RoadNetwork.SNAP + 1.0:
			return true
	return false


## Ausfahrten der Kreuzung ji mit ihren Zielen.
func exits(ji: int) -> Array[Dictionary]:
	var start := _junction_node[ji]
	var j: Dictionary = net.junctions[ji]
	# Kürzeste Wege (Dijkstra, der Graph hat nur ein paar Dutzend Knoten)
	var dist := {start: 0.0}
	var first := {}                   # Knoten → [Straße, Richtung] der ersten Kante
	var open := [start]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if float(dist[open[i]]) < float(dist[open[best]]):
				best = i
		var n: int = open.pop_at(best)
		for e: Array in _edges[n]:
			var m: int = e[0]
			var d: float = float(dist[n]) + float(e[1])
			if d < float(dist.get(m, INF)):
				dist[m] = d
				first[m] = [e[2], e[3]] if n == start else first[n]
				if m not in open:
					open.append(m)
	var out: Array[Dictionary] = []
	for ri: int in j.roads:
		var s := float(net.nearest_on(ri, j.pos).s)
		for sgn: int in [1, -1]:
			# Gibt es auf dieser Straße in diese Richtung überhaupt einen Weg?
			var exists := false
			for e: Array in _edges[start]:
				if e[2] == ri and e[3] == sgn:
					exists = true
			if not exists:
				continue
			var dir := net.direction_at(ri, s) * sgn
			out.append({"road": ri, "s": s, "sign": sgn, "dir": dir, "targets": []})
	for n: int in _targets:
		if not first.has(n):
			continue
		var d := float(dist[n])
		if d < MIN_DIST:
			continue
		for ex in out:
			if ex.road == first[n][0] and ex.sign == first[n][1]:
				for p: Dictionary in _targets[n]:
					ex.targets.append({"id": p.id, "name": p.name, "dist": d})
	for ex in out:
		ex.targets.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.dist < b.dist)
		ex.targets = ex.targets.slice(0, MAX_TARGETS)
	return out


## Entfernung im Straßennetz zwischen zwei Orten (für Tests und die Karte), INF ohne Weg.
func road_distance(from_id: StringName, to_id: StringName) -> float:
	if not _anchor.has(from_id) or not _anchor.has(to_id):
		return INF
	var start: int = _anchor[from_id]
	var goal: int = _anchor[to_id]
	var dist := {start: 0.0}
	var open := [start]
	while not open.is_empty():
		var best := 0
		for i in open.size():
			if float(dist[open[i]]) < float(dist[open[best]]):
				best = i
		var n: int = open.pop_at(best)
		if n == goal:
			return float(dist[n])
		for e: Array in _edges[n]:
			var d: float = float(dist[n]) + float(e[1])
			if d < float(dist.get(e[0], INF)):
				dist[e[0]] = d
				if e[0] not in open:
					open.append(e[0])
	return INF
