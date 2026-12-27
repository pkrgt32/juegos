class_name BuildSystem
extends GameModule
## Construcción: edificios que se levantan con dinero, materiales y horas, y cercas sueltas con puertas.
## Lo que hace cada edificio sale de su "kind" en data/buildings.json: store, feed, water o shelter.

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

# --- consultas ---

func info(i: int) -> Dictionary: return Data.buildings[list[i]["type"]]
func size(type: String) -> int: return int(Data.buildings[type]["size"])
func rect(i: int) -> Rect2i: return Rect2i(list[i]["at"], Vector2i.ONE * size(list[i]["type"]))
func footprint(type: String, center: Vector2i) -> Rect2i: return Rect2i(center - Vector2i.ONE * (size(type) / 2), Vector2i.ONE * size(type))
func works(i: int) -> bool: return list[i] != null and list[i]["level"] > 0
## Datos del nivel actual (durante la primera obra, los del nivel 1).
func stats(i: int) -> Dictionary: return info(i)["levels"][maxi(0, list[i]["level"] - 1)]
func has(t: Vector2i) -> bool: return tile_at.has(t) or fences.has(t)
func is_solid(t: Vector2i) -> bool: return tile_at.has(t) or not fences.get(t, true)
func is_water(t: Vector2i) -> bool: return tile_at.has(t) and works(tile_at[t]) and info(tile_at[t])["kind"] == "water"

func of_kind(kind: String) -> Array[int]:
	var out: Array[int] = []
	for i in list.size():
		if works(i) and info(i)["kind"] == kind: out.append(i)
	return out

func has_build_on(parcel: String) -> bool:
	for t: Vector2i in tile_at:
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
	if not Game.world.is_arable(t) or t == Game.land.sign_tile(Game.land.parcel_at(t)): return "Ahí no cabe: estorba un edificio, camino o agua"
	var o := Game.world.object_at(t)
	if o != "" and not Data.objects[o].get("soft", false): return "Estorba: " + str(Data.objects[o]["name"]) + ". Quítalo primero"
	return ""

func _blocks_gate(t: Vector2i) -> bool:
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
			var no := why_not_tile(t, -1, skip)
			if no != "": return no
			if _blocks_gate(t): return "Taparía la puerta del corral"
			if t == Iso.cell(Game.player_tile): return "Estás parado ahí"
	return ""

## Material disponible entre mochila y graneros.
func material(id: String) -> int: return Game.inventory.count(id) + store.count(id)

func _spend(id: String, n: int) -> void:
	var mine := mini(n, Game.inventory.count(id))
	if mine > 0: Game.inventory.remove(id, mine)
	if n > mine: store.remove(id, n - mine)

## Lo que falta para pagar ese nivel, o "".
func why_not_pay(cost: Dictionary) -> String:
	var out: Array[String] = []
	if Game.money < int(cost["money"]): out.append(UiKit.money(int(cost["money"]) - Game.money))
	for id: String in ["madera", "piedra"]:
		if material(id) < int(cost[id]): out.append("%d de %s" % [int(cost[id]) - material(id), Data.item_name(id).to_lower()])
	return "" if out.is_empty() else "Te falta " + " y ".join(out)

func _charge(cost: Dictionary) -> bool:
	if why_not_pay(cost) != "" or not Game.pay(int(cost["money"])): return false
	for id: String in ["madera", "piedra"]: _spend(id, int(cost[id]))
	return true

func place(type: String, center: Vector2i) -> bool:
	if why_not_place(type, center) != "" or not _charge(Data.buildings[type]["levels"][0]): return false
	list.append({"type": type, "at": footprint(type, center).position, "level": 0, "left": int(Data.buildings[type]["hours"]), "feed": 0.0})
	_settle(list.size() - 1)
	Events.deed.emit("build", 1)
	return true

func move(i: int, center: Vector2i) -> bool:
	if why_not_place(list[i]["type"], center, i) != "": return false
	var before := rect(i)
	list[i]["at"] = footprint(list[i]["type"], center).position
	_settle(i)
	Events.builds_changed.emit(before)
	return true

func _settle(i: int) -> void:
	_index()
	var r := rect(i)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if Game.world.natural_object(Vector2i(x, y)) != "": Game.world.removed[Vector2i(x, y)] = Game.clock.absolute_hour()
	Events.builds_changed.emit(r)

func next_cost(i: int) -> Dictionary:
	var levels: Array = info(i)["levels"]
	return {} if list[i]["level"] >= levels.size() else levels[list[i]["level"]]

## La mejora también tarda; mientras tanto sigue funcionando como estaba.
func upgrade(i: int) -> bool:
	if list[i]["left"] > 0 or next_cost(i).is_empty() or not _charge(next_cost(i)): return false
	list[i]["left"] = int(info(i)["hours"])
	Events.builds_changed.emit(rect(i))
	return true

func why_not_remove(i: int) -> String:
	if works(i) and info(i)["kind"] == "store" and store.stacks.size() > store.capacity() - int(stats(i)["slots"]): return "Primero saca lo guardado: no cabría en lo que queda"
	return ""

## La mitad de los materiales usados.
func refund(i: int) -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	var paid: int = list[i]["level"] + int(list[i]["left"] > 0)
	for id: String in ["madera", "piedra"]:
		var n := 0
		for k in paid: n += int(info(i)["levels"][k][id])
		out[id] = n / 2
	return out

func remove(i: int) -> bool:
	if why_not_remove(i) != "": return false
	var r := rect(i)
	var back := refund(i)
	list[i] = null
	_index()
	for id in back:
		var left := Game.inventory.add(id, back[id])
		if left > 0: store.add(id, left)
	Events.builds_changed.emit(r)
	return true

func _index() -> void:
	tile_at.clear()
	_help.clear()
	for i in list.size():
		if list[i] == null: continue
		var r := rect(i)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): tile_at[Vector2i(x, y)] = i

# --- cercas ---

func why_not_fence(t: Vector2i) -> String:
	if not Game.land.is_owned(t): return Game.land.why_not_mine(t)
	var no := why_not_tile(t)
	if no != "": return no
	if t == Iso.cell(Game.player_tile): return "Estás parado ahí"
	if _blocks_gate(t): return "Taparía la puerta del corral"
	return "" if material("madera") > 0 else "Necesitas madera: tala árboles en el Bosque"

func set_fence(t: Vector2i, on: bool) -> bool:
	if on:
		if why_not_fence(t) != "": return false
		if Game.world.object_at(t) != "": Game.world.remove_object(t)
		_spend("madera", 1)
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

## Echa al silo la comida para animales de la mochila; la cosecha solo si no hay hierba ni pienso.
func add_feed(i: int) -> int:
	var used := 0
	for id: String in ["hierba", "pienso", "maiz", "trigo", "zanahoria", "papa"]:
		var each := float(Data.items[id]["feed"])
		var n := mini(Game.inventory.count(id), floori((float(stats(i)["feed"]) - float(list[i]["feed"])) / each))
		if n > 0 and Game.inventory.remove(id, n):
			list[i]["feed"] += n * each
			used += n
		if id == "pienso" and used > 0: break
	return used

func on_hour(_hour: int) -> void:
	for i in list.size():
		if list[i] == null or list[i]["left"] <= 0: continue
		list[i]["left"] -= 1
		if list[i]["left"] > 0: continue
		list[i]["level"] += 1
		_help.clear()
		Events.toast.emit("¡%s!" % (str(info(i)["name"]) + (" listo" if list[i]["type"] != "pozo" else " lista") if list[i]["level"] == 1 else "%s: nivel %d" % [info(i)["name"], list[i]["level"]]), "construir")
		if list[i]["level"] > 1: Events.deed.emit("upgrade_build", 1)
		Events.builds_changed.emit(rect(i))
	for i in of_kind("feed"):
		if list[i]["feed"] <= 0.0: continue
		for c in served(i):
			var n := minf(HerdSystem.FOOD_MAX - float(Game.herd.corrals[c]["food"]), list[i]["feed"])
			Game.herd.corrals[c]["food"] += n
			list[i]["feed"] -= n
		if list[i]["feed"] <= 0.0: Events.toast.emit("Se acabó la comida del silo", "pienso")
	for i in of_kind("water"):
		for c in served(i): Game.herd.corrals[c]["water"] = HerdSystem.WATER_MAX

func to_save() -> Dictionary: return {"list": list, "fences": fences, "store": store.to_save()}
func from_save(d: Dictionary) -> void:
	list = d.get("list", []).duplicate(true)
	fences.assign(d.get("fences", {}))
	store.from_save(d.get("store", {}))
	_index()
