class_name PathFinder
extends RefCounted
## Camino a pie entre dos puntos. Línea recta si está libre; si no, A* por casillas con límite
## de búsqueda, consultando el mapa solo donde hace falta.

const MAX_NODES := 1500
const STEPS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Puntos a seguir hasta quedar a `reach` de `to`; vacío si no hay camino.
static func find(from: Vector2, to: Vector2, reach: float) -> Array[Vector2]:
	var gap := from.distance_to(to)
	var end := to if gap <= reach else to.move_toward(from, reach * 0.9)
	if _clear(from, end): return [end]
	var start := Iso.cell(from)
	var came: Dictionary[Vector2i, Vector2i] = {start: start}
	var cost: Dictionary[Vector2i, int] = {start: 0}
	var buckets: Dictionary[int, Array] = {_guess(start, to): [start]}
	var f := _guess(start, to)
	var seen := 0
	var idle := 0
	while seen < MAX_NODES and idle < 8:
		if not buckets.has(f) or buckets[f].is_empty():
			f += 1
			idle += 1
			continue
		idle = 0
		var c: Vector2i = buckets[f].pop_back()
		seen += 1
		if _middle(c).distance_to(to) <= reach: return _trace(came, c)
		for d in STEPS:
			var q := c + d
			var g := cost[c] + 1
			if g >= cost.get(q, 1 << 30) or Game.world.is_solid(q) or Game.builds.glass_wall(c, q): continue
			cost[q] = g
			came[q] = c
			buckets.get_or_add(maxi(f, g + _guess(q, to)), []).append(q)
	return []

static func _middle(c: Vector2i) -> Vector2: return Vector2(c) + Vector2(0.5, 0.5)
static func _guess(c: Vector2i, to: Vector2) -> int: return int(absf(c.x + 0.5 - to.x) + absf(c.y + 0.5 - to.y))

static func _clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / 0.3)
	for i in range(1, n + 1):
		var from := a.lerp(b, float(i - 1) / n)
		var to := a.lerp(b, float(i) / n)
		if Actor.blocked(to): return false
		var side := Vector2i(Iso.cell(to).x, Iso.cell(from).y)
		if Game.builds.glass_wall(Iso.cell(from), side) or Game.builds.glass_wall(side, Iso.cell(to)): return false
	return true

static func _trace(came: Dictionary[Vector2i, Vector2i], c: Vector2i) -> Array[Vector2]:
	var out: Array[Vector2] = [_middle(c)]
	while came[c] != c:
		c = came[c]
		out.push_front(_middle(c))
	return out
