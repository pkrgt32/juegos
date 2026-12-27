class_name HerdSystem
extends GameModule
## Ganadería: corrales, alimentación, producción, enfermedad, cruza y herencia, hora a hora.

const SIZE := 6
## Espacio y capacidad de cada corral.
const ROOM := 12
const FOOD_MAX := 80.0
const WATER_MAX := 80.0
const FOOD_SPOT := Vector2i(1, 1)
const WATER_SPOT := Vector2i(4, 1)
## Abertura en el lado que mira al frente.
const GATE: Array[Vector2i] = [Vector2i(2, 5), Vector2i(3, 5)]
const NAMES: Array[String] = ["Luna", "Canela", "Nube", "Pinta", "Coco", "Trufa", "Miel", "Lola", "Bruno", "Chispa", "Pancho", "Rayo", "Perla", "Tina", "Max", "Flor", "Sol", "Mora", "Tito", "Estrella", "Duque", "Nieve", "Pepa", "Simón"]

## Cada corral: {"at": Vector2i, "food": float, "water": float}. null si se quitó.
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
	corrals.clear()
	animals.clear()
	tile_at.clear()
	next_id = 1
	interest.clear()
	_new_offers()

# --- corrales ---

func rect(i: int) -> Rect2i: return Rect2i(corrals[i]["at"], Vector2i.ONE * SIZE)

static func is_fence(local: Vector2i) -> bool:
	return (local.x == 0 or local.y == 0 or local.x == SIZE - 1 or local.y == SIZE - 1) and not local in GATE

func is_solid(t: Vector2i) -> bool:
	if not tile_at.has(t): return false
	var local: Vector2i = t - corrals[tile_at[t]]["at"]
	return is_fence(local) or local == FOOD_SPOT or local == WATER_SPOT

static func footprint(center: Vector2i) -> Rect2i: return Rect2i(center - Vector2i.ONE * 3, Vector2i.ONE * SIZE)

## Por qué no cabe un corral aquí, o "" si cabe.
func why_not_place(center: Vector2i) -> String:
	var r := footprint(center)
	var parcel := Game.land.parcel_at(center)
	if not Game.land.owned.has(parcel): return "Solo puedes ponerlo en tu terreno"
	if not Game.land.rect(parcel).encloses(r): return "Muy cerca de la orilla del terreno"
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var t := Vector2i(x, y)
			if Game.farm.tiles.has(t): return "Ahí hay tierra arada: quítala con la pala"
			if tile_at.has(t): return "Ahí ya hay un corral"
			if not Game.world.is_arable(t) or t == Game.land.sign_tile(parcel): return "Ahí no cabe: estorba un edificio, camino o agua"
			var o := Game.world.object_at(t)
			if o != "" and not Data.objects[o].get("soft", false): return "Estorba: " + str(Data.objects[o]["name"]) + ". Quítalo primero"
	for g in GATE:
		if Game.world.is_solid(r.position + g + Vector2i(0, 1)): return "La entrada quedaría tapada"
	return ""

func place(center: Vector2i) -> bool:
	if why_not_place(center) != "": return false
	var r := footprint(center)
	corrals.append({"at": r.position, "food": 0.0, "water": 0.0})
	_index_tiles()
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if Game.world.natural_object(Vector2i(x, y)) != "": Game.world.removed[Vector2i(x, y)] = Game.clock.absolute_hour()
	Events.corral_changed.emit(r)
	Events.deed.emit("corral", 1)
	return true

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

func has_corral_in(r: Rect2i) -> bool:
	for c: Variant in corrals:
		if c != null and r.has_point(c["at"]): return true
	return false

func members(i: int) -> Array[Animal]:
	var out: Array[Animal] = []
	for a: Animal in animals.values():
		if a.corral == i: out.append(a)
	return out

func room(i: int) -> int:
	var n := ROOM
	for a in members(i): n -= int(a.info()["space"])
	return n

## Primer corral donde cabe la especie, o -1.
func corral_for(species: String) -> int:
	for i in corrals.size():
		if corrals[i] != null and room(i) >= int(Data.animals[species]["space"]): return i
	return -1

# --- cuidado ---

## Echa del morral lo que coman, primero lo más barato. Devuelve cuánto cabía y se echó.
func add_food(i: int) -> int:
	var c: Dictionary = corrals[i]
	var used := 0
	for id: String in ["hierba", "pienso", "maiz", "trigo", "zanahoria", "papa"]:
		var each := float(Data.items[id]["feed"])
		var n := mini(Game.inventory.count(id), floori((FOOD_MAX - float(c["food"])) / each))
		if n <= 0 or not Game.inventory.remove(id, n): continue
		c["food"] += n * each
		used += n
		# Con hierba y pienso basta: la cosecha solo se usa si no hay otra cosa.
		if id == "pienso" and used > 0: break
	if used > 0: Events.herd_changed.emit()
	return used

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
	var score := 0.5 * a.health + 0.5 * a.gene("produccion")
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
	var i := corral_for(a.species)
	if i < 0 or not a in offers or not Game.pay(price(a)): return false
	offers.erase(a)
	_join(a, i)
	Events.deed.emit("buy_animal", 1)
	return true

func price(a: Animal) -> int: return int(a.value() * 1.3)

func sale_value(a: Animal) -> int: return maxi(1, int(a.value() * float(interest.get(a.species, 1.0))))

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
	if f.preg > 0: return "%s ya espera cría" % f.name
	for a: Animal in [f, m]:
		if a.rest > 0: return "%s descansa %d h más" % [a.name, a.rest]
	if room(f.corral) < int(f.info()["space"]): return "El corral está lleno"
	return ""

static func are_kin(a: Animal, b: Animal) -> bool:
	return a.id in [b.sire, b.dam] or b.id in [a.sire, a.dam] or (a.sire > 0 and a.sire == b.sire) or (a.dam > 0 and a.dam == b.dam)

func chance(f: Animal, m: Animal) -> float: return clampf(0.5 + 0.5 * (f.gene("fertilidad") + m.gene("fertilidad")) * 0.5, 0.0, 0.98)

func breed(f: Animal, m: Animal) -> bool:
	if why_not_breed(f, m) != "": return false
	m.rest = 8
	if Game.rng.randf() > chance(f, m):
		f.rest = 8
		Events.herd_changed.emit()
		return false
	f.preg = int(float(f.info()["gestation_days"]) * 24)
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
	for i in n: _join(make_child(f, f.mate), f.corral)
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
	for a: Animal in animals.values(): _tick(a)
	if not animals.is_empty(): Events.herd_changed.emit()

func _tick(a: Animal) -> void:
	var c: Dictionary = corrals[a.corral]
	var before := a.needs()
	var portion := float(a.info()["feed"]) / 24.0 * (0.5 + 0.5 * a.growth())
	for k: Array in [["food", "fed"], ["water", "watered"]]:
		var level: float = a.get(k[1])
		if float(c[k[0]]) >= portion:
			c[k[0]] -= portion
			a.set(k[1], minf(1.0, level + 0.12))
		else: a.set(k[1], maxf(0.0, level - 1.0 / 36.0))
	a.age += 1
	a.rest = maxi(0, a.rest - 1)
	var ok := a.fed > 0.3 and a.watered > 0.3
	if ok: a.weight = minf(maxf(a.weight, a.full_weight() * lerpf(0.05, 1.0, a.growth())), a.weight + a.full_weight() / a.adult_hours() * 1.05)
	else: a.weight = maxf(float(a.info()["weight"][0]), a.weight * 0.998)
	var tough := a.gene("resistencia")
	var harm := (0.008 if a.fed <= 0.0 else 0.0) + (0.008 if a.watered <= 0.0 else 0.0) + (0.006 * (1.3 - tough) if a.sick else 0.0)
	a.health = clampf(a.health - harm if harm > 0.0 else a.health + 0.012, 0.0, 1.0)
	if not a.sick and Game.rng.randf() < 0.0006 * (1.7 - 1.4 * tough) * (1.0 if ok else 3.0): a.sick = true
	if a.gives_product() and not a.ready:
		a.timer += (0.7 + 0.6 * a.gene("produccion")) * (1.0 if ok else 0.25) * (0.4 if a.sick else 1.0) * (0.6 if a.is_old() else 1.0)
		if a.timer >= float(a.info()["every"]): a.ready = true
	if a.preg > 0:
		a.preg -= 1
		if a.preg == 0: _birth(a)
	if a.health <= 0.0:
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
	next_id = d.get("next", 1)
	interest.assign(d.get("interest", {}))
	animals.clear()
	for s: Dictionary in d.get("animals", []): animals[int(s["id"])] = Animal.from_dict(s)
	if d.has("offers"):
		offers.clear()
		for s: Dictionary in d["offers"]: offers.append(Animal.from_dict(s))
	_index_tiles()
