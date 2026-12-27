class_name HerdSystem
extends GameModule
## Ganadería: corrales, alimentación, producción, enfermedad, cruza y herencia, hora a hora.

const SIZE := 6
## Espacio y capacidad de cada corral.
const ROOM := 12
const FOOD_MAX := 80.0
const WATER_MAX := 80.0
## El macho puede cruzar varias veces seguidas y recupera una cada tantas horas.
const MATINGS := 3
const MATING_REST := 8
const FOOD_SPOT := Vector2i(1, 1)
const WATER_SPOT := Vector2i(4, 1)
## Puerta de dos casillas; el jugador puede ponerla en cualquier parte de la cerca.
const GATE: Array[Vector2i] = [Vector2i(2, 5), Vector2i(3, 5)]
const NAMES: Array[String] = ["Luna", "Canela", "Nube", "Pinta", "Coco", "Trufa", "Miel", "Lola", "Bruno", "Chispa", "Pancho", "Rayo", "Perla", "Tina", "Max", "Flor", "Sol", "Mora", "Tito", "Estrella", "Duque", "Nieve", "Pepa", "Simón"]

## Cada corral: {"at": Vector2i, "gate": [casilla, casilla], "food": float, "water": float}. null si se quitó.
var corrals: Array = []
var animals: Dictionary[int, Animal] = {}
## Los que Fermín ofrece hoy.
var offers: Array[Animal] = []
## Especie -> cuánto paga hoy el mercado (1 = normal). Baja con cada venta y se recupera.
var interest: Dictionary[String, float] = {}
var next_id := 1
## Casilla -> índice de corral.
var tile_at: Dictionary[Vector2i, int] = {}

func new_game() -> void:
	riding = 0
	corrals.clear()
	animals.clear()
	tile_at.clear()
	next_id = 1
	interest.clear()
	_new_offers()

# --- corrales ---

func rect(i: int) -> Rect2i: return Rect2i(corrals[i]["at"], Vector2i.ONE * SIZE)

static func is_border(p: Vector2i) -> bool: return p.x == 0 or p.y == 0 or p.x == SIZE - 1 or p.y == SIZE - 1
static func is_fence(p: Vector2i, gate: Array) -> bool: return is_border(p) and not p in gate

## Puerta que empieza en esa casilla de la cerca; [] si es esquina o no es cerca.
static func gate_from(p: Vector2i) -> Array[Vector2i]:
	var last := SIZE - 1
	if not Rect2i(0, 0, SIZE, SIZE).has_point(p) or not is_border(p) or (p.x in [0, last] and p.y in [0, last]): return []
	var along := Vector2i(0, 1) if p.x in [0, last] else Vector2i(1, 0)
	var first := p if maxi(p.x * along.x, p.y * along.y) < last - 1 else p - along
	return [first, first + along]

static func outside(p: Vector2i) -> Vector2i:
	var last := SIZE - 1
	return p + (Vector2i(-1, 0) if p.x == 0 else Vector2i(1, 0) if p.x == last else Vector2i(0, -1) if p.y == 0 else Vector2i(0, 1))

func is_solid(t: Vector2i) -> bool:
	if not tile_at.has(t): return false
	var local: Vector2i = t - corrals[tile_at[t]]["at"]
	return is_fence(local, corrals[tile_at[t]]["gate"]) or local == FOOD_SPOT or local == WATER_SPOT

static func footprint(center: Vector2i) -> Rect2i: return Rect2i(center - Vector2i.ONE * 3, Vector2i.ONE * SIZE)

## Por qué no cabe un corral aquí, o "" si cabe.
## skip: corral que se está moviendo, que no se estorba a sí mismo.
func why_not_place(center: Vector2i, gate: Array = GATE, skip := -1) -> String:
	var r := footprint(center)
	if not Game.land.is_owned(center): return "Solo puedes ponerlo en tu terreno"
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var t := Vector2i(x, y)
			var no := Game.builds.why_not_tile(t, skip)
			if no != "": return no
	for g: Vector2i in gate:
		var t := r.position + outside(g)
		if Game.world.is_solid(t) and tile_at.get(t, -2) != skip: return "La puerta quedaría tapada"
	return ""

func place(center: Vector2i, gate: Array = GATE) -> bool:
	if why_not_place(center, gate) != "": return false
	corrals.append({"at": Vector2i.ZERO, "gate": [], "food": 0.0, "water": 0.0})
	_settle(corrals.size() - 1, center, gate)
	Events.deed.emit("corral", 1)
	return true

## Lo cambia de sitio o de puerta, con sus animales, comida y agua.
func move(i: int, center: Vector2i, gate: Array) -> bool:
	if why_not_place(center, gate, i) != "": return false
	var before := rect(i)
	_settle(i, center, gate)
	Events.corral_changed.emit(before)
	return true

func _settle(i: int, center: Vector2i, gate: Array) -> void:
	corrals[i]["at"] = footprint(center).position
	corrals[i]["gate"] = Array(gate)
	_index_tiles()
	var r := rect(i)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if Game.world.natural_object(Vector2i(x, y)) != "": Game.world.removed[Vector2i(x, y)] = Game.clock.absolute_hour()
	Events.corral_changed.emit(r)

## Solo se quita vacío; el corral vuelve a la mochila.
func remove_corral(i: int) -> bool:
	if not members(i).is_empty() or Game.inventory.room_for("kit_corral") < 1: return false
	var r := rect(i)
	corrals[i] = null
	_index_tiles()
	Game.inventory.add("kit_corral", 1)
	Events.corral_changed.emit(r)
	return true

func _index_tiles() -> void:
	tile_at.clear()
	for i in corrals.size():
		if corrals[i] == null: continue
		var r := rect(i)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): tile_at[Vector2i(x, y)] = i

## Un corral puede ocupar dos terrenos vecinos: cuenta para los dos.
func has_corral_on(parcel: String) -> bool:
	for t: Vector2i in tile_at:
		if Game.land.parcel_at(t) == parcel: return true
	return false

func members(i: int) -> Array[Animal]:
	var out: Array[Animal] = []
	for a: Animal in animals.values():
		if a.corral == i: out.append(a)
	return out

## Espacio total; un gallinero o establo cercano lo amplía. species: para un corral vacío, quién llegaría.
func capacity(i: int, species := "") -> int:
	var k := kinds(i)
	if not k.is_empty(): species = k[0]
	return ROOM + (int(Game.builds.help(i, species)["room"]) if species != "" else 0)

func room(i: int, species := "") -> int:
	var n := capacity(i, species)
	for a in members(i): n -= int(a.info()["space"])
	return n

## Especies que hay en el corral. Solo se admite una; las partidas viejas pueden traer mezcla.
func kinds(i: int) -> Array[String]:
	var out: Array[String] = []
	for a in members(i):
		if not a.species in out: out.append(a.species)
	return out

func corral_name(i: int) -> String:
	var k := kinds(i)
	return "Corral vacío" if k.is_empty() else "Corral de " + str(Data.animals[k[0]]["name"]).to_lower() if k.size() == 1 else "Corral mezclado"

## Nació en ese corral: los hijos se quedan con su familia y no cuentan para el límite de machos.
func is_son(a: Animal) -> bool: return a.born == a.corral

## Hay un macho traído de fuera.
func has_male(i: int) -> bool: return members(i).any(func(a: Animal) -> bool: return a.sex == "m" and not is_son(a))

## El macho traído de fuera que manda en el corral: el adulto de más edad. null si no hay.
func stud(i: int, species: String) -> Animal:
	var best: Animal = null
	for a: Animal in animals.values():
		if a.corral == i and a.species == species and a.sex == "m" and a.is_adult() and not is_son(a) and (best == null or a.age > best.age or (a.age == best.age and a.id < best.id)): best = a
	return best

## Partidas viejas con varios machos de fuera juntos: los que sobran ni cruzan ni producen hasta que salgan.
func is_spare(a: Animal) -> bool: return a.sex == "m" and a.is_adult() and not is_son(a) and stud(a.corral, a.species) != a

func detail(a: Animal) -> String: return "sobra: ya hay otro macho" if is_spare(a) else a.status()

## Por qué no cabe un animal más de ese tipo, o "".
func why_no_home(species: String, sex: String) -> String:
	if corral_for(species, sex) >= 0: return ""
	var name_ := str(Data.animals[species]["name"]).to_lower()
	if sex == "m" and corral_for(species, "h") >= 0: return "Ya hay un macho en tu corral: necesitas otro"
	return "Necesitas un corral vacío o de %s con espacio" % name_

## Un corral vacío admite cualquier especie; uno ocupado, solo la suya.
func admits(i: int, species: String, sex: String) -> bool:
	if sex == "m" and has_male(i): return false
	if corrals[i] == null or room(i, species) < int(Data.animals[species]["space"]): return false
	var k := kinds(i)
	return k.is_empty() or (k.size() == 1 and k[0] == species)

func transfer(a: Animal, i: int) -> bool:
	if i == a.corral or not admits(i, a.species, a.sex): return false
	a.corral = i
	Events.corral_changed.emit(rect(i))
	Events.herd_changed.emit()
	return true

## Corral donde cabe la especie: primero uno que ya sea suyo, luego uno vacío. -1 si no hay.
func corral_for(species: String, sex: String) -> int:
	var empty := -1
	for i in corrals.size():
		if not admits(i, species, sex): continue
		if not kinds(i).is_empty(): return i
		if empty < 0: empty = i
	return empty

# --- cuidado ---

## Echa al comedero n unidades de una comida de la mochila. Devuelve cuántas entraron.
func add_food(i: int, id: String, n := 999999) -> int:
	var used := Feed.add(corrals[i], "food", FOOD_MAX, id, n)
	if used > 0: Events.herd_changed.emit()
	return used

## Mejora de producción y peso por comer cosechas (0 a 0.5).
func diet(i: int, species: String) -> float: return Feed.bonus(corrals[i], "food", species)

func add_water(i: int) -> int:
	var c: Dictionary = corrals[i]
	var n := mini(Game.tools.can_water, ceili((WATER_MAX - float(c["water"])) / 8.0))
	if n <= 0: return 0
	Game.tools.can_water -= n
	c["water"] = minf(WATER_MAX, float(c["water"]) + n * 8.0)
	Events.inventory_changed.emit()
	Events.herd_changed.emit()
	return n

func cure(a: Animal) -> bool:
	if not a.sick or not Game.inventory.remove("medicina", 1): return false
	a.sick = false
	Events.herd_changed.emit()
	return true

## Devuelve {item, amount, quality} o {} si no hay nada listo o no cabe.
func collect(a: Animal) -> Dictionary:
	if not a.ready: return {}
	var item: String = a.info()["product"]
	var amount := maxi(1, roundi(lerpf(a.info()["yield"][0], a.info()["yield"][1], a.gene("produccion")) + Game.rng.randf_range(-0.4, 0.4)))
	var score := 0.4 * a.health + 0.5 * a.gene("produccion") + 0.1 * (0.4 + a.mood)
	var q := 2 if score > 0.82 else 1 if score > 0.68 else 0
	if Game.inventory.room_for(item, q) < amount: return {}
	Game.inventory.add(item, amount, q)
	a.ready = false
	a.timer = 0.0
	Events.deed.emit("collect_animal", 1)
	Events.herd_changed.emit()
	return {"item": item, "amount": amount, "quality": q}

# --- compra y venta ---

func buy(a: Animal) -> bool:
	var i := corral_for(a.species, a.sex)
	if i < 0 or not a in offers or not Game.pay(price(a)): return false
	offers.erase(a)
	_join(a, i)
	Events.deed.emit("buy_animal", 1)
	return true

## Recibe un animal ya pagado en otra parte (subasta).
func adopt(a: Animal) -> bool:
	var i := corral_for(a.species, a.sex)
	if i < 0: return false
	_join(a, i)
	Events.deed.emit("buy_animal", 1)
	return true

func price(a: Animal) -> int: return int(a.value() * 1.3)

func sale_value(a: Animal) -> int: return maxi(1, int(a.value() * float(interest.get(a.species, 1.0)) * (1.0 + Game.progress.bonus("peso"))))

func sell(a: Animal) -> int:
	if not animals.has(a.id): return 0
	var v := sale_value(a)
	interest[a.species] = maxf(0.4, float(interest.get(a.species, 1.0)) - 0.08)
	animals.erase(a.id)
	Game.earn(v)
	Events.herd_changed.emit()
	return v

func _join(a: Animal, i: int) -> void:
	a.id = next_id
	next_id += 1
	a.corral = i
	animals[a.id] = a
	Events.herd_changed.emit()

## Cada día hay al menos una hembra y un macho de algo, para poder empezar a criar.
func _new_offers() -> void:
	offers.clear()
	var kinds := Data.animals.keys()
	for k: String in kinds:
		for s: String in ["h", "m"]: offers.append(random_animal(k, s))
	offers.append(random_animal(kinds[Game.rng.randi() % kinds.size()], "h"))

func random_animal(species: String, sex: String) -> Animal:
	var a := Animal.new()
	a.species = species
	a.sex = sex
	a.name = NAMES[Game.rng.randi() % NAMES.size()]
	for k: String in Data.genes: a.genes[k] = [Game.rng.randf_range(0.15, 0.65), Game.rng.randf_range(0.15, 0.65)]
	a.color = [_wild_color(), _wild_color()]
	a.age = a.adult_hours() + Game.rng.randi_range(0, 48)
	a.weight = a.full_weight() * Game.rng.randf_range(0.8, 0.95)
	return a

func _wild_color() -> int:
	var r := Game.rng.randf()
	return 0 if r < 0.45 else 1 if r < 0.8 else 2

# --- cruza ---

## Por qué no se pueden cruzar, o "" si se puede.
func why_not_breed(f: Animal, m: Animal) -> String:
	if f.species != m.species or f.sex != "h" or m.sex != "m": return "Tienen que ser hembra y macho de la misma especie"
	if f.corral != m.corral: return "Están en corrales distintos"
	for a: Animal in [f, m]:
		if not a.is_adult(): return "%s todavía es cría" % a.name
		if a.sick: return "%s tiene una enfermedad" % a.name
		if a.health < 0.5 or a.fed < 0.3 or a.watered < 0.3: return "%s necesita comida y cuidados" % a.name
	if is_spare(m): return "%s no es el macho del corral" % m.name
	if f.preg > 0: return "%s ya espera cría" % f.name
	if f.rest > 0: return "%s descansa %d h más" % [f.name, f.rest]
	if matings(m) <= 0: return "%s descansa %d h más" % [m.name, m.rest]
	if room(f.corral) < int(f.info()["space"]): return "El corral está lleno"
	return ""

## Cruzas que le quedan ahora al macho.
static func matings(m: Animal) -> int: return MATINGS - m.used

static func are_kin(a: Animal, b: Animal) -> bool:
	return a.id in [b.sire, b.dam] or b.id in [a.sire, a.dam] or (a.sire > 0 and a.sire == b.sire) or (a.dam > 0 and a.dam == b.dam)

func chance(f: Animal, m: Animal) -> float: return clampf(0.5 + 0.5 * (f.gene("fertilidad") + m.gene("fertilidad")) * 0.5, 0.0, 0.98)

func breed(f: Animal, m: Animal) -> bool:
	if why_not_breed(f, m) != "": return false
	m.used += 1
	if m.used == 1: m.rest = MATING_REST
	if Game.rng.randf() > chance(f, m):
		f.rest = 8
		Events.herd_changed.emit()
		return false
	f.preg = int(float(f.info()["gestation_days"]) * 24 * (1.0 - Game.progress.bonus("cria")))
	f.mate = {"id": m.id, "genes": m.genes.duplicate(true), "color": m.color.duplicate(), "generation": m.generation, "kin": are_kin(f, m)}
	Events.herd_changed.emit()
	return true

## Cada cría recibe una copia al azar de cada progenitor, con pequeñas mutaciones.
func make_child(f: Animal, mate: Dictionary) -> Animal:
	var a := Animal.new()
	a.species = f.species
	a.sex = "h" if Game.rng.randf() < 0.5 else "m"
	a.name = NAMES[Game.rng.randi() % NAMES.size()]
	for k: String in Data.genes:
		var pair: Array = []
		for from: Array in [f.genes[k], mate["genes"][k]]:
			var g := float(from[Game.rng.randi() % 2]) + Game.rng.randfn(0.0, 0.2 if Game.rng.randf() < 0.08 else 0.04)
			# Cruzar parientes debilita.
			if mate["kin"] and k in ["resistencia", "fertilidad"]: g -= 0.15
			pair.append(clampf(g, 0.0, 1.0))
		a.genes[k] = pair
	a.color = [f.color[Game.rng.randi() % 2], mate["color"][Game.rng.randi() % 2]]
	if Game.rng.randf() < 0.03: a.color[0] = Game.rng.randi() % 3
	a.weight = float(a.info()["weight"][0])
	a.sire = mate["id"]
	a.dam = f.id
	a.generation = maxi(f.generation, int(mate["generation"])) + 1
	return a

func _birth(f: Animal) -> void:
	var l: Array = f.info()["litter"]
	var n := clampi(roundi(lerpf(l[0], l[1], f.gene("fertilidad")) + Game.rng.randf_range(-0.5, 0.5)), int(l[0]), int(l[1]))
	n = mini(n, maxi(1, room(f.corral) / int(f.info()["space"])))
	for i in n:
		var child := make_child(f, f.mate)
		child.born = f.corral
		_join(child, f.corral)
	f.mate = {}
	f.rest = 24
	Events.toast.emit("¡%s tuvo %s!" % [f.name, "una cría" if n == 1 else "%d crías" % n], "corazon")
	Events.deed.emit("birth", n)

# --- paso del tiempo ---

func on_day(_day: int) -> void:
	_new_offers()
	for k in interest: interest[k] = minf(1.0, interest[k] + 0.08)

func on_hour(_hour: int) -> void:
	var rain := Game.weather.is_raining()
	for c: Variant in corrals:
		if c != null and rain: c["water"] = WATER_MAX
	_heads.clear()
	for a: Animal in animals.values(): _heads[a.corral] = _heads.get(a.corral, 0) + 1
	for a: Animal in animals.values(): _tick(a)
	if not animals.is_empty(): Events.herd_changed.emit()

## Avance del producto por hora.
func output_rate(a: Animal) -> float:
	return (0.7 + 0.6 * a.gene("produccion")) * (0.76 + 0.4 * a.mood) * (1.0 + Game.progress.bonus("produccion")) * (1.0 if a.fed > 0.3 and a.watered > 0.3 else 0.25) * (0.4 if a.sick else 1.0) * (0.6 if a.is_old() else 1.0) * (1.0 + float(Game.builds.help(a.corral, a.species)["boost"]) + diet(a.corral, a.species))

## Horas para el próximo producto del corral, o -1 si nadie está produciendo.
func next_output(i: int) -> int:
	var best := -1
	for a in members(i):
		if not a.gives_product() or a.ready or is_spare(a): continue
		var h := maxi(1, ceili((float(a.info()["every"]) - a.timer) / output_rate(a)))
		if best < 0 or h < best: best = h
	return best

## Animales por corral en esta hora.
var _heads: Dictionary[int, int] = {}

func _mood_goal(a: Animal) -> float:
	if a.sick: return 0.1
	var g := 0.4 if a.fed > 0.4 and a.watered > 0.4 else 0.05
	if _heads.get(a.corral, 1) > 1: g += 0.15
	if diet(a.corral, a.species) > 0.05: g += 0.15
	if int(Game.builds.help(a.corral, a.species)["room"]) > 0: g += 0.1
	return g + (0.2 if a.petted > 0 else 0.0)

## Una caricia al día alegra al animal.
func pet(a: Animal) -> bool:
	if a.petted > 0: return false
	a.petted = 24
	a.mood = minf(1.0, a.mood + 0.15)
	Events.deed.emit("pet", 1)
	Events.herd_changed.emit()
	return true

# --- montar ---

## Animal que monta el jugador, o 0. No se guarda: al cargar está en su corral.
var riding := 0
func mount() -> Animal: return animals.get(riding)

func ride(a: Animal) -> bool:
	if not a.can_ride() or Game.machines.driving or mount() != null: return false
	riding = a.id
	Events.machine_changed.emit()
	Events.deed.emit("ride", 1)
	return true

## Al bajar, el caballo vuelve solo a su corral.
func dismount() -> void:
	riding = 0
	Events.machine_changed.emit()

func _tick(a: Animal) -> void:
	var c: Dictionary = corrals[a.corral]
	var before := a.needs()
	var portion := float(a.info()["feed"]) / 24.0 * (0.5 + 0.5 * a.growth())
	var grass := Game.land.feed_gift(c["at"] + Vector2i.ONE * 3)
	for k: Array in [["food", "fed"], ["water", "watered"]]:
		var level: float = a.get(k[1])
		if float(c[k[0]]) >= portion:
			if k[0] == "food": Feed.take(c, "food", portion * grass)
			else: c["water"] -= portion
			a.set(k[1], minf(1.0, level + 0.12))
		else: a.set(k[1], maxf(0.0, level - 1.0 / 36.0))
	a.age += 1
	a.petted = maxi(0, a.petted - 1)
	a.mood = clampf(move_toward(a.mood, _mood_goal(a), 0.02), 0.0, 1.0)
	a.rest = maxi(0, a.rest - 1)
	if a.used > 0 and a.rest == 0:
		a.used -= 1
		if a.used > 0: a.rest = MATING_REST
	var ok := a.fed > 0.3 and a.watered > 0.3
	if ok: a.weight = minf(maxf(a.weight, a.full_weight() * lerpf(0.05, 1.0, a.growth()) * (1.0 + 0.4 * diet(a.corral, a.species))), a.weight + a.full_weight() / a.adult_hours() * 1.05)
	else: a.weight = maxf(float(a.info()["weight"][0]), a.weight * 0.998)
	var tough := a.gene("resistencia")
	var harm := (0.008 if a.fed <= 0.0 else 0.0) + (0.008 if a.watered <= 0.0 else 0.0) + (0.006 * (1.3 - tough) if a.sick else 0.0)
	a.health = clampf(a.health - harm if harm > 0.0 else a.health + 0.012, 0.0, 1.0)
	if not a.sick and Game.rng.randf() < 0.0006 * (1.0 - Game.progress.bonus("salud")) * (1.7 - 1.4 * tough) * (1.0 if ok else 3.0) * (0.5 if int(Game.builds.help(a.corral, a.species)["room"]) > 0 else 1.0): a.sick = true
	if a.gives_product() and not a.ready and not is_spare(a):
		a.timer += output_rate(a)
		if a.timer >= float(a.info()["every"]): a.ready = true
	if a.preg > 0:
		a.preg -= 1
		if a.preg == 0: _birth(a)
	if a.health <= 0.0:
		if riding == a.id: dismount()
		animals.erase(a.id)
		Events.toast.emit("%s murió por falta de cuidados" % a.name, "corazon")
		return
	for n in a.needs():
		if n in before: continue
		if n == "hambre": Events.toast.emit("Tus animales tienen hambre", "pienso")
		elif n == "agua": Events.toast.emit("Tus animales tienen sed", "gota")
		elif n == "enfermo": Events.toast.emit("%s se enfermó: necesita medicina" % a.name, "medicina")

func summary() -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for a: Animal in animals.values():
		for n in a.needs(): out[n] = out.get(n, 0) + 1
	return out

func to_save() -> Dictionary:
	return {"corrals": corrals, "next": next_id, "interest": interest, "animals": animals.values().map(func(a: Animal) -> Dictionary: return a.to_dict()),
		"offers": offers.map(func(a: Animal) -> Dictionary: return a.to_dict())}

func from_save(d: Dictionary) -> void:
	corrals = d.get("corrals", []).duplicate(true)
	for c: Variant in corrals:
		if c != null and not c.has("gate"): c["gate"] = Array(GATE)
	next_id = d.get("next", 1)
	interest.assign(d.get("interest", {}))
	animals.clear()
	for s: Dictionary in d.get("animals", []):
		var a := Animal.from_dict(s)
		# Antes no se guardaba dónde nació: las crías de la granja cuentan como hijas de su corral.
		if not s.has("born") and a.sire > 0: a.born = a.corral
		animals[int(s["id"])] = a
	if d.has("offers"):
		offers.clear()
		for s: Dictionary in d["offers"]: offers.append(Animal.from_dict(s))
	_index_tiles()
