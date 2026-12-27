class_name BirdSystem
extends GameModule
## Parvadas que llegan de repente a comerse las semillas recién sembradas.
## Se van si el jugador se acerca, y no bajan donde cuida un espantapájaros ni dentro de un invernadero.

## Hasta aquí todavía es semilla o brote tierno.
const TENDER := 0.25
const MIN_SEEDS := 4
const MAX_BIRDS := 6
const CHANCE := 0.12
const REST := 20
## Horas que se quedan: cada pájaro come una semilla por hora.
const STAY := 3
const NEAR := 2.4
const HOP := 6.0

## Pájaros posados: número -> casilla.
var flock: Dictionary[int, Vector2i] = {}
var stay := 0
var rest := 0
var _next := 0
## Azar propio: no cambia el de las cosechas ni el del mercado.
var _rng := RandomNumberGenerator.new()

func _init() -> void: Events.builds_changed.connect(func(_r: Rect2i) -> void: _flee_guarded())

func new_game() -> void:
	flock.clear()
	stay = 0
	# El primer día es para aprender.
	rest = 24
	_rng.seed = Game.rng.seed + 7

func is_seed(t: Vector2i) -> bool:
	var ft := Game.farm.get_tile(t)
	return ft != null and ft.crop != "" and ft.growth < TENDER and not ft.is_dead() and not Data.crops[ft.crop].get("tree", false)

## Lo que cuida cada espantapájaros terminado, menos el que se está moviendo.
func guards(skip := -1) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	for i in Game.builds.of_kind("scare"):
		if i != skip: out.append(Game.builds.rect(i).grow(int(Game.builds.stats(i)["range"])))
	return out

func guarded(t: Vector2i, areas := guards()) -> bool:
	return Game.builds.under_glass(t) or areas.any(func(r: Rect2i) -> bool: return r.has_point(t))

func _seeds() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in Game.farm.tiles:
		if is_seed(t): out.append(t)
	return out

func _open(seeds: Array[Vector2i]) -> Array[Vector2i]:
	var g := guards()
	return seeds.filter(func(t: Vector2i) -> bool: return not guarded(t, g))

func can_fly() -> bool: return Game.clock.hour() >= 7 and Game.clock.hour() < 18 and not Game.weather.is_raining()

func on_hour(_hour: int) -> void:
	if not flock.is_empty(): _eat()
	elif rest > 0: rest -= 1
	elif can_fly() and _rng.randf() < CHANCE: come()

## Llega una parvada. Devuelve false si no hay qué comer.
func come() -> bool:
	var seeds := _seeds()
	if seeds.size() < MIN_SEEDS or not flock.is_empty(): return false
	rest = REST
	var open := _open(seeds)
	if open.is_empty():
		# Solo se luce el espantapájaros; lo del invernadero ni lo ven.
		var seen := seeds.filter(func(t: Vector2i) -> bool: return not Game.builds.under_glass(t))
		if not seen.is_empty():
			Events.birds_repelled.emit(seen[_rng.randi() % seen.size()])
			Events.toast.emit("El espantapájaros espantó a los pájaros", "pajaro")
		return true
	var c := open[_rng.randi() % open.size()]
	open.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(c) < b.distance_squared_to(c))
	for i in mini(open.size(), clampi(seeds.size() / 6, 2, MAX_BIRDS)):
		flock[_next] = open[i]
		_next += 1
	stay = STAY
	Events.birds_changed.emit()
	Events.toast.emit("¡Pájaros en tus semillas! Acércate para espantarlos", "pajaro")
	return true

func _eat() -> void:
	var eaten := 0
	var g := guards()
	for t: Vector2i in flock.values():
		if is_seed(t) and not guarded(t, g):
			Game.farm.remove_crop(t)
			eaten += 1
	stay -= 1
	if stay <= 0 or not can_fly(): flock.clear()
	else: _hop()
	if eaten > 0: Events.toast.emit("Los pájaros se comieron %d %s" % [eaten, "semilla" if eaten == 1 else "semillas"], "pajaro")
	Events.birds_changed.emit()

## Cada uno salta a la semilla más cercana que no tenga ya otro pájaro.
func _hop() -> void:
	var open := _open(_seeds())
	for id: int in flock.keys():
		var best := Vector2i(-1, -1)
		var d := HOP
		for t in open:
			var far := Vector2(t).distance_to(Vector2(flock[id]))
			if far < d:
				d = far
				best = t
		if best.x < 0: flock.erase(id)
		else:
			flock[id] = best
			open.erase(best)

## El jugador se acercó: vuelan los que estén cerca.
func scare(at: Vector2) -> void:
	if flock.is_empty(): return
	var before := flock.size()
	for id: int in flock.keys():
		if at.distance_to(Vector2(flock[id]) + Vector2(0.5, 0.5)) < NEAR: flock.erase(id)
	if flock.size() == before: return
	if flock.is_empty(): Events.toast.emit("¡Espantaste a los pájaros!", "pajaro")
	Events.birds_changed.emit()

func _flee_guarded() -> void:
	if flock.is_empty(): return
	var g := guards()
	for id: int in flock.keys():
		if guarded(flock[id], g): flock.erase(id)
	Events.birds_changed.emit()

func to_save() -> Dictionary: return {"flock": flock, "stay": stay, "rest": rest}
func from_save(d: Dictionary) -> void:
	flock.assign(d.get("flock", {}))
	stay = d.get("stay", 0)
	rest = d.get("rest", 0)
	for id: int in flock: _next = maxi(_next, id + 1)
