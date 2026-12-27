class_name DevTools
extends RefCounted
## Atajos del modo desarrollador. Usan los mismos sistemas del juego para probar lo que verá el jugador.

const COPY := ".antes"

## Copia la partida tal como está antes de empezar a hacer pruebas.
static func keep_copy() -> bool:
	return Game.save_game() and DirAccess.copy_absolute(Game.save_path, Game.save_path + COPY) == OK

static func has_copy() -> bool: return FileAccess.file_exists(Game.save_path + COPY)

## Deja la copia como partida actual; después hay que volver a cargar.
static func restore_copy() -> bool:
	return has_copy() and DirAccess.copy_absolute(Game.save_path + COPY, Game.save_path) == OK

static func skip(hours: int) -> void:
	for i in hours: Game.run_hours(Game.clock.skip_hour())

static func next_season() -> void:
	skip((Game.clock.days_per_season - Game.clock.day() % Game.clock.days_per_season) * 24 - Game.clock.hour() + 8)

static func to_auction() -> void:
	if Game.auction.is_open(): return
	skip(1)
	while not Game.auction.is_open(): skip(1)

static func weather(id: String) -> void:
	Game.weather.today = id
	Events.weather_changed.emit(id)

static func birds() -> void:
	if not Game.birds.come(): Events.toast.emit("Siembra al menos %d semillas primero" % BirdSystem.MIN_SEEDS, "pajaro")

static func ripen() -> int:
	for t: Vector2i in Game.world.planted: Game.world.grow(t, 999)
	var n := 0
	for t: Vector2i in Game.farm.tiles:
		var ft := Game.farm.tiles[t]
		if ft.crop == "" or ft.is_dead(): continue
		ft.growth = 1.0
		n += 1
		Events.tile_changed.emit(t)
	return n

static func tend() -> void:
	for t: Vector2i in Game.farm.tiles:
		var ft := Game.farm.tiles[t]
		ft.water = 1.0
		ft.weeds = 0.0
		ft.sick = false
		if ft.is_dead(): ft.plant(ft.crop)
		ft.health = 1.0
		Events.tile_changed.emit(t)

static func animals_ready() -> void:
	for c: Variant in Game.herd.corrals:
		if c != null:
			c["food"] = HerdSystem.FOOD_MAX
			c["water"] = HerdSystem.WATER_MAX
	for a: Animal in Game.herd.animals.values():
		a.age = maxi(a.age, a.adult_hours())
		a.weight = maxf(a.weight, a.full_weight() * 0.95)
		a.health = 1.0
		a.fed = 1.0
		a.watered = 1.0
		a.sick = false
		a.rest = 0
		a.used = 0
		a.ready = a.gives_product()
		if a.preg > 0: a.preg = 1
	Events.herd_changed.emit()

## Una hembra y un macho de la especie; false si no hay corral donde quepan.
static func couple(species: String) -> bool:
	if not Game.herd.adopt(Game.herd.random_animal(species, "h")): return false
	# Si su corral ya tiene macho, basta con la hembra.
	var home: int = Game.herd.animals.values()[-1].corral
	if Game.herd.admits(home, species, "m"): Game.herd.adopt(Game.herd.random_animal(species, "m"))
	return true

static func give(items: Dictionary) -> void:
	for id: String in items: Game.inventory.add(id, items[id])

static func seeds() -> void:
	for id: String in Data.items:
		if (Data.items[id].has("crop") or Data.items[id].has("tree")) and Game.inventory.count(id) < 10: Game.inventory.add(id, 10)

## Lo que falta para completar los pedidos aceptados.
static func fill_orders() -> void:
	for d in Game.deals.active: Game.inventory.add(d["item"], maxi(0, int(d["n"]) - int(d["done"]) - Game.deals.have(d)), d["q"])

static func full_practice() -> void:
	for id: String in Data.tools: Game.tools._practice(id, 99999)

static func level_up() -> void:
	for b: String in Data.skills: Game.progress.xp[b] += 400.0
	Events.deed.emit("sell", 1)

static func ingredients() -> void:
	for r: Dictionary in Data.recipes.values():
		for use: Array in r["use"]: Game.inventory.add(Factory.options(use)[0], 12)

static func finish_work() -> void:
	for i in Game.builds.of_kind("factory"):
		for k in 400:
			if not Factory.busy(Game.builds.list[i]): break
			Factory.hour(i)

static func machines() -> void:
	var m := Game.machines
	while m.level < 3:
		Game.earn(m.price("tractor"))
		m.buy("tractor")
	for id: String in Data.machines["implements"]:
		if not id in m.owned: m.owned.append(id)
	m.fuel = m.tank()
	m.wear = 0.0
	Events.machine_changed.emit()

static func max_tools() -> void:
	for id: String in Data.tools: Game.tools.levels[id] = int(Data.tools[id]["levels"])
	Game.tools.can_water = Game.tools.can_capacity()
	Events.inventory_changed.emit()

static func new_orders() -> void:
	Game.deals.offers.clear()
	for i in int(Data.deals["max_offers"]): Game.deals._offer()
	Events.deals_changed.emit()

static func full_trust() -> void:
	for id: String in Data.npcs: Game.deals.trust[id] = float(Data.deals["trust_max"])

static func all_land() -> void:
	for id: String in Data.parcels:
		if not Game.land.owned.has(id): Game.land.buy(id, 0)

static func finish_builds() -> void:
	for i in Game.builds.list.size():
		if Game.builds.list[i] != null and Game.builds.list[i]["left"] > 0: Game.builds.list[i]["left"] = 1
	Game.builds.on_hour(Game.clock.hour())

static func skip_quest() -> void:
	var q := Game.quests.current()
	if not q.is_empty(): Events.deed.emit(q["deed"], int(q["n"]))
