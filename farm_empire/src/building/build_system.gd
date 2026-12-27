class_name BuildSystem
extends GameModule
## Construcción: edificios que se levantan con dinero, madera y horas, y cercas sueltas con puertas.
## Lo que hace cada edificio sale de su "kind" en data/buildings.json: store, feed, water, shelter, sprinkler, scare, glass, workshop o factory (ver Factory).

## Lo guardado en los graneros: es uno solo para todos.
class Store extends Inventory:
	func new_game() -> void: stacks.clear()
	func capacity() -> int:
		var n := 0
		for i in Game.builds.of_kind("store"): n += int(Game.builds.stats(i)["slots"])
		return n

## Cada edificio: {"type", "at": Vector2i, "level" (0 = en obra), "left": horas de obra, "feed": float}. null si se quitó.
var list: Array = []
var tile_at: Dictionary[Vector2i, int] = {}
## Suelo cubierto por invernaderos: se camina y se cultiva, por eso no está en tile_at.
var glass_at: Dictionary[Vector2i, int] = {}
## Casilla -> true si es puerta.
var fences: Dictionary[Vector2i, bool] = {}
var store := Store.new()
## Corral y especie -> mejora que le dan los refugios cercanos.
var _help: Dictionary[String, Dictionary] = {}

func _init() -> void: Events.corral_changed.connect(func(_r: Rect2i) -> void: _help.clear())

func new_game() -> void:
	list.clear()
	fences.clear()
	store.new_game()
	_index()
	_first_builds()

## Lo que ya estaba en el rancho.
func _first_builds() -> void:
	for b: Array in Data.config["start_builds"]:
		var t := Vector2i(int(b[1]), int(b[2]))
		if has(t) or Game.farm.tiles.has(t) or Game.herd.tile_at.has(t): continue
		Game.world.removed[t] = Game.clock.absolute_hour()
		list.append({"type": b[0], "at": t, "level": 1, "left": 0, "feed": 0.0})
	_index()

# --- consultas ---

func info(i: int) -> Dictionary: return Data.buildings[list[i]["type"]]
func size(type: String) -> int: return int(Data.buildings[type]["size"])
func rect(i: int) -> Rect2i: return Rect2i(list[i]["at"], Vector2i.ONE * size(list[i]["type"]))
func footprint(type: String, center: Vector2i) -> Rect2i: return Rect2i(center - Vector2i.ONE * (size(type) / 2), Vector2i.ONE * size(type))
func works(i: int) -> bool: return list[i] != null and list[i]["level"] > 0
## Datos del nivel actual (durante la primera obra, los del nivel 1).
func stats(i: int) -> Dictionary: return info(i)["levels"][maxi(0, list[i]["level"] - 1)]
func under_glass(t: Vector2i) -> bool: return glass_at.has(t) and list[glass_at[t]]["level"] > 0

## Las paredes de vidrio no se atraviesan: solo se pasa por la puerta de dos casillas del frente.
func glass_wall(a: Vector2i, b: Vector2i) -> bool:
	if a == b or glass_at.is_empty() or under_glass(a) == under_glass(b) and glass_at.get(a, -1) == glass_at.get(b, -1): return false
	return (under_glass(a) and not _by_door(a, b)) or (under_glass(b) and not _by_door(b, a))

func _by_door(inside: Vector2i, outside: Vector2i) -> bool:
	var door := glass_door(glass_at[inside])
	return outside == inside + Vector2i(0, 1) and inside.y == door.y and inside.x in [door.x, door.x + 1]

func glass_door(i: int) -> Vector2i: return rect(i).end - Vector2i(size(list[i]["type"]) / 2 + 1, 1)
func has(t: Vector2i) -> bool: return tile_at.has(t) or fences.has(t)
func is_solid(t: Vector2i) -> bool: return tile_at.has(t) or not fences.get(t, true)
func is_water(t: Vector2i) -> bool: return tile_at.has(t) and works(tile_at[t]) and info(tile_at[t])["kind"] == "water"

func of_kind(kind: String) -> Array[int]:
	var out: Array[int] = []
	for i in list.size():
		if works(i) and info(i)["kind"] == kind: out.append(i)
	return out

func has_build_on(parcel: String) -> bool:
	for t: Vector2i in tile_at.keys() + glass_at.keys():
		if Game.land.parcel_at(t) == parcel: return true
	return false

## Casillas libres entre dos huellas.
static func gap(a: Rect2i, b: Rect2i) -> int:
	return maxi(maxi(a.position.x - b.end.x, b.position.x - a.end.x), maxi(maxi(a.position.y - b.end.y, b.position.y - a.end.y), 0))

## Corrales a los que ayuda un edificio de ese tipo puesto ahí.
func reach(type: String, level: int, r: Rect2i) -> Array[int]:
	var out: Array[int] = []
	var b: Dictionary = Data.buildings[type]
	var far := int(b["levels"][maxi(0, level - 1)].get("range", -1))
	for c in Game.herd.corrals.size():
		if Game.herd.corrals[c] == null or gap(r, Game.herd.rect(c)) > far: continue
		var kinds := Game.herd.kinds(c)
		if b["kind"] != "shelter" or kinds.is_empty() or kinds[0] in b["species"]: out.append(c)
	return out
func served(i: int) -> Array[int]: return reach(list[i]["type"], list[i]["level"], rect(i)) if works(i) else [] as Array[int]

## Lo que ganan los animales de esa especie en ese corral: {"room", "boost"}. No se suman: cuenta el mejor refugio.
func help(corral: int, species: String) -> Dictionary:
	var key := "%d %s" % [corral, species]
	if not _help.has(key):
		var best := {"room": 0, "boost": 0.0}
		for i in of_kind("shelter"):
			if species in info(i)["species"] and gap(rect(i), Game.herd.rect(corral)) <= int(stats(i)["range"]) and int(stats(i)["room"]) > int(best["room"]): best = stats(i)
		_help[key] = best
	return _help[key]

# --- poner, mover y quitar ---

## Regla común de todo lo que se coloca (corral, edificio o cerca). Los skip son lo que se está moviendo.
func why_not_tile(t: Vector2i, skip_corral := -1, skip_build := -1) -> String:
	if not Game.land.is_owned(t): return "Se sale de tu terreno"
	if Game.farm.tiles.has(t): return "Ahí hay tierra arada: quítala con la pala"
	if Game.herd.tile_at.get(t, skip_corral) != skip_corral: return "Ahí ya hay un corral"
	if tile_at.get(t, skip_build) != skip_build: return "Ahí ya hay un edificio"
	if fences.has(t): return "Ahí hay una cerca: quítala primero"
	if glass_at.has(t) and glass_at[t] != skip_build: return "Ahí ya hay un invernadero"
	if not Game.world.is_arable(t) or t == Game.land.sign_tile(Game.land.parcel_at(t)): return "Ahí no cabe: estorba un edificio, camino o agua"
	var o := Game.world.object_at(t)
	if o != "" and not Data.objects[o].get("soft", false): return "Estorba: " + str(Data.objects[o]["name"]) + ". Quítalo primero"
	return ""

func blocks_gate(t: Vector2i) -> bool:
	for c: Variant in Game.herd.corrals:
		if c == null: continue
		for g: Vector2i in c["gate"]:
			if c["at"] + HerdSystem.outside(g) == t: return true
	return false

func why_not_place(type: String, center: Vector2i, skip := -1) -> String:
	if not Game.land.is_owned(center): return "Solo puedes ponerlo en tu terreno"
	var r := footprint(type, center)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var t := Vector2i(x, y)
			var no := _why_not_over(type, t, skip)
			if no != "": return no
			if blocks_gate(t): return "Taparía la puerta del corral"
			if t == Iso.cell(Game.player_tile) and type != "invernadero": return "Estás parado ahí"
	return ""

## El invernadero se pone sobre tierra ya sembrada; el aspersor y el espantapájaros, entre los cultivos y dentro del invernadero.
func _why_not_over(type: String, t: Vector2i, skip: int) -> String:
	var kind: String = Data.buildings[type]["kind"]
	var ft := Game.farm.get_tile(t)
	if kind == "glass" and ft != null and not Game.builds.has(t) and Game.land.is_owned(t): return "" if glass_at.get(t, skip) == skip else "Ahí ya hay un invernadero"
	if kind == "glass" and Game.land.is_path(t) and why_not_tile(t, -1, skip) == "": return ""
	if kind in ["sprinkler", "scare"]:
		if ft != null:
			if ft.is_ripe(): return "Esa planta ya está lista: coséchala primero"
			return "Ahí hay un árbol frutal: ponlo al lado" if ft.crop != "" and Data.crops[ft.crop].get("tree", false) and not ft.is_dead() else ""
		if glass_at.has(t) and not has(t): return ""
	return why_not_tile(t, -1, skip)

## Casillas que riega un aspersor.
func watered(r: Rect2i, far: int) -> Rect2i: return r.grow(far + int(Game.progress.bonus("riego")))

## Horas de obra y madera que pide, con las habilidades de Industria.
func work_hours(type: String) -> int: return maxi(1, ceili(float(Data.buildings[type]["hours"]) * (1.0 - Game.progress.bonus("obra"))))
func wood(cost: Dictionary) -> int: return ceili(float(cost["madera"]) * (1.0 - Game.progress.bonus("material")))

## Material disponible entre mochila y graneros.
func material(id: String) -> int: return Game.inventory.count(id) + store.count(id)

func spend(id: String, n: int) -> void:
	var mine := mini(n, Game.inventory.count(id))
	if mine > 0: Game.inventory.remove(id, mine)
	if n > mine: store.remove(id, n - mine)

## Lo que falta para pagar ese nivel, o "".
func why_not_pay(cost: Dictionary) -> String:
	var out: Array[String] = []
	if Game.money < int(cost["money"]): out.append(UiKit.money(int(cost["money"]) - Game.money))
	if material("madera") < wood(cost): out.append("%d de madera" % (wood(cost) - material("madera")))
	return "" if out.is_empty() else "Te falta " + " y ".join(out)

func _charge(cost: Dictionary) -> bool:
	if why_not_pay(cost) != "" or not Game.pay(int(cost["money"])): return false
	spend("madera", wood(cost))
	return true

func place(type: String, center: Vector2i) -> bool:
	if why_not_place(type, center) != "" or not _charge(Data.buildings[type]["levels"][0]): return false
	list.append({"type": type, "at": footprint(type, center).position, "level": 0, "left": work_hours(type), "feed": 0.0})
	_settle(list.size() - 1)
	Events.deed.emit("build", 1)
	return true

func move(i: int, center: Vector2i) -> bool:
	if why_not_place(list[i]["type"], center, i) != "": return false
	var before := rect(i)
	var soil: bool = list[i].get("soil", false)
	list[i].erase("soil")
	list[i]["at"] = footprint(list[i]["type"], center).position
	_settle(i)
	if rect(i) != before: _give_soil(soil, before.position)
	elif soil: list[i]["soil"] = true
	Events.builds_changed.emit(before)
	return true

func _settle(i: int) -> void:
	_index()
	var r := rect(i)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if info(i)["kind"] in ["sprinkler", "scare"] and Game.farm.tiles.has(Vector2i(x, y)): _take_soil(i, Vector2i(x, y))
			if Game.world.natural_object(Vector2i(x, y)) != "": Game.world.removed[Vector2i(x, y)] = Game.clock.absolute_hour()
	Events.builds_changed.emit(r)

## Se pone en medio de un cultivo: la semilla recién sembrada vuelve a la mochila y la casilla se recuerda arada.
func _take_soil(i: int, t: Vector2i) -> void:
	if Game.birds.is_seed(t): Game.inventory.add("semilla_" + Game.farm.get_tile(t).crop, 1)
	Game.farm.untill(t)
	list[i]["soil"] = true

## Al irse de una casilla que estaba arada, la deja arada otra vez.
func _give_soil(had: bool, t: Vector2i) -> void:
	if had: Game.farm.till(t)

func next_cost(i: int) -> Dictionary:
	var levels: Array = info(i)["levels"]
	return {} if list[i]["level"] >= levels.size() else levels[list[i]["level"]]

## La mejora también tarda; mientras tanto sigue funcionando como estaba.
func upgrade(i: int) -> bool:
	if list[i]["left"] > 0 or next_cost(i).is_empty() or not _charge(next_cost(i)): return false
	list[i]["left"] = work_hours(list[i]["type"])
	Events.builds_changed.emit(rect(i))
	return true

func why_not_remove(i: int) -> String:
	if works(i) and info(i)["kind"] == "store" and store.stacks.size() > store.capacity() - int(stats(i)["slots"]): return "Primero saca lo guardado: no cabría en lo que queda"
	if info(i)["kind"] == "factory" and (Factory.busy(list[i]) or Factory.ready_count(list[i]) > 0): return "Primero espera a que termine y recoge lo que hay dentro"
	return ""

## La mitad de la madera usada.
func refund(i: int) -> int:
	var paid: int = list[i]["level"] + int(list[i]["left"] > 0)
	var n := 0
	for k in paid: n += wood(info(i)["levels"][k])
	return n / 2

func remove(i: int) -> bool:
	if why_not_remove(i) != "": return false
	var r := rect(i)
	var back := refund(i)
	var soil: bool = list[i].get("soil", false)
	list[i] = null
	_index()
	_give_soil(soil, r.position)
	var left := Game.inventory.add("madera", back)
	if left > 0: store.add("madera", left)
	Events.builds_changed.emit(r)
	return true

func _index() -> void:
	tile_at.clear()
	glass_at.clear()
	_help.clear()
	for i in list.size():
		if list[i] == null: continue
		var r := rect(i)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if info(i)["kind"] == "glass": glass_at[Vector2i(x, y)] = i
				else: tile_at[Vector2i(x, y)] = i

# --- cercas ---

func why_not_fence(t: Vector2i) -> String:
	if not Game.land.is_owned(t): return Game.land.why_not_mine(t)
	var no := why_not_tile(t)
	if no != "": return no
	if t == Iso.cell(Game.player_tile): return "Estás parado ahí"
	if blocks_gate(t): return "Taparía la puerta del corral"
	return "" if material("madera") > 0 else "Necesitas madera: tala árboles en el Claro del Bosque"

func set_fence(t: Vector2i, on: bool) -> bool:
	if on:
		if why_not_fence(t) != "": return false
		if Game.world.object_at(t) != "": Game.world.remove_object(t)
		spend("madera", 1)
		fences[t] = false
	else:
		if not fences.has(t): return false
		fences.erase(t)
		Game.inventory.add("madera", 1)
	Events.fence_changed.emit(t)
	return true

func toggle_gate(t: Vector2i) -> void:
	# No se cierra encima del jugador.
	if not fences.has(t) or (fences[t] and t == Iso.cell(Game.player_tile)): return
	fences[t] = not fences[t]
	Events.fence_changed.emit(t)

# --- graneros y silos ---

## Pasa una pila de un lado a otro. false si no cupo entera.
static func transfer(from: Inventory, to: Inventory, i: int) -> bool:
	var s := from.stacks[i]
	var left := to.add(s["id"], s["n"], s["q"])
	if left == 0: from.stacks.remove_at(i)
	else: s["n"] = left
	Events.inventory_changed.emit()
	return left == 0

## Pasa todo lo que cabe. crops_only: deja en la mochila semillas, insumos y corrales.
static func transfer_all(from: Inventory, to: Inventory, crops_only: bool) -> void:
	for i in range(from.stacks.size() - 1, -1, -1):
		if not crops_only or Data.items[from.stacks[i]["id"]].get("traded", false): transfer(from, to, i)

## Echa al silo n unidades de una comida de la mochila. Devuelve cuántas entraron.
func add_feed(i: int, id: String, n := 999999) -> int: return Feed.add(list[i], "feed", float(stats(i)["feed"]), id, n)

func on_hour(_hour: int) -> void:
	for i in list.size():
		if list[i] == null or list[i]["left"] <= 0: continue
		list[i]["left"] -= 1
		if list[i]["left"] > 0: continue
		list[i]["level"] += 1
		_help.clear()
		Events.toast.emit("¡%s!" % (str(info(i)["name"]) + (" lista" if list[i]["type"] in ["pozo", "lecheria", "fabrica", "hilanderia"] else " listo") if list[i]["level"] == 1 else "%s: nivel %d" % [info(i)["name"], list[i]["level"]]), "construir")
		if list[i]["level"] > 1: Events.deed.emit("upgrade_build", 1)
		Events.builds_changed.emit(rect(i))
	for i in of_kind("feed"):
		if list[i]["feed"] <= 0.0: continue
		for c in served(i):
			var n := minf(HerdSystem.FOOD_MAX - float(Game.herd.corrals[c]["food"]), list[i]["feed"])
			Feed.pour(list[i], "feed", Game.herd.corrals[c], "food", n)
		if list[i]["feed"] <= 0.0: Events.toast.emit("Se acabó la comida del silo", "pienso")
	for i in of_kind("sprinkler"):
		var r := watered(rect(i), int(stats(i)["range"]))
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				var ft := Game.farm.get_tile(Vector2i(x, y))
				if ft != null and ft.water < 0.5: Game.farm.water(Vector2i(x, y))
	for i in of_kind("factory"): Factory.hour(i)
	for i in of_kind("water"):
		for c in served(i): Game.herd.corrals[c]["water"] = HerdSystem.WATER_MAX

func to_save() -> Dictionary: return {"list": list, "fences": fences, "store": store.to_save(), "first": true}
func from_save(d: Dictionary) -> void:
	list = d.get("list", []).duplicate(true)
	fences.assign(d.get("fences", {}))
	store.from_save(d.get("store", {}))
	_index()
	# Antes el espantapájaros era un adorno fijo.
	if not d.has("first"): _first_builds()
