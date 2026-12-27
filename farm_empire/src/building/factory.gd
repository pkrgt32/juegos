class_name Factory
extends RefCounted
## Edificios que transforman productos. El estado vive en la entrada del edificio (BuildSystem.list):
## "jobs" [{r, n (tandas que faltan), t (horas de la tanda), q}], "out" {"id|calidad": n} y "auto" (receta que se repite).

static func recipes(type: String) -> Array[String]:
	var out: Array[String] = []
	for r: String in Data.recipes:
		if Data.recipes[r]["in"] == type: out.append(r)
	return out

static func jobs(b: Dictionary) -> Array: return b.get_or_add("jobs", [])
static func output(b: Dictionary) -> Dictionary: return b.get_or_add("out", {})
static func lines(i: int) -> int: return int(Game.builds.stats(i)["lines"])
static func queued(i: int) -> int:
	var n := 0
	for j: Dictionary in jobs(Game.builds.list[i]): n += j["n"]
	return n

static func options(use: Array) -> Array: return use[0] if use[0] is Array else [use[0]]

## Lo que hay de un ingrediente. Con only_store no se toca la mochila.
static func have(use: Array, only_store := false) -> int:
	var n := 0
	for id: String in options(use): n += Game.builds.store.count(id) if only_store else Game.builds.material(id)
	return n

static func why_not(i: int, r: String) -> String:
	var need := int(Data.recipes[r].get("level", 1))
	return "Necesita nivel %d" % need if Game.builds.list[i]["level"] < need else ""

## Tandas que se pueden encargar ahora.
static func possible(i: int, r: String, only_store := false) -> int:
	if why_not(i, r) != "": return 0
	var n := int(Game.builds.stats(i)["queue"]) - queued(i)
	for use: Array in Data.recipes[r]["use"]: n = mini(n, have(use, only_store) / int(use[1]))
	return maxi(0, n)

## Toma los ingredientes y encarga n tandas. La calidad del producto es la media de lo que entra.
static func order(i: int, r: String, n: int, only_store := false) -> int:
	n = mini(n, possible(i, r, only_store))
	if n <= 0: return 0
	var sum := 0
	var units := 0
	for use: Array in Data.recipes[r]["use"]:
		var k := int(use[1]) * n
		units += k
		sum += _take(options(use), k, only_store)
	jobs(Game.builds.list[i]).append({"r": r, "n": n, "t": 0, "q": roundi(float(sum) / units)})
	Events.inventory_changed.emit()
	Events.factory_changed.emit(i)
	return n

## Gasta primero lo de menor calidad. Devuelve la suma de calidades tomadas.
static func _take(ids: Array, k: int, only_store: bool) -> int:
	var sum := 0
	for q in 3:
		for id: String in ids:
			for box: Inventory in ([Game.builds.store] if only_store else [Game.inventory, Game.builds.store]):
				var n := mini(k, box.count(id, q))
				if n <= 0: continue
				box.remove(id, n, q)
				k -= n
				sum += n * q
	return sum

## Pasa una hora: cada ciclo salen tantas tandas como líneas tenga el edificio.
static func hour(i: int) -> void:
	var b: Dictionary = Game.builds.list[i]
	var list := jobs(b)
	if list.is_empty() and b.get("auto", "") != "": order(i, b["auto"], lines(i), true)
	if list.is_empty(): return
	var j: Dictionary = list[0]
	var r: Dictionary = Data.recipes[j["r"]]
	j["t"] += 1
	if j["t"] < int(r["hours"]): 
		Events.factory_changed.emit(i)
		return
	j["t"] = 0
	var n := mini(lines(i), j["n"])
	j["n"] -= n
	var made := n * int(r["out"][1])
	for k in n: made += int(Game.rng.randf() < Game.progress.bonus("rendimiento"))
	var q: int = j["q"]
	if q < 2 and Game.rng.randf() < Game.progress.bonus("maestria"): q += 1
	var id: String = r["out"][0]
	# Con granero, el producto se guarda solo; lo que no cabe espera aquí.
	var left := Game.builds.store.add(id, made, q) if Game.builds.store.capacity() > 0 else made
	if left > 0:
		var key := "%s|%d" % [id, q]
		output(b)[key] = int(output(b).get(key, 0)) + left
	Events.deed.emit("make", made)
	Events.deed.emit("make_" + id, made)
	if j["n"] <= 0:
		list.pop_front()
		if list.is_empty() and b.get("auto", "") == "": Events.toast.emit("%s: %s %s" % [Game.builds.info(i)["name"], Data.item_name(id).to_lower(), "en el granero" if left == 0 else "para recoger"], id)
	Events.factory_changed.emit(i)

static func ready_count(b: Dictionary) -> int:
	var n := 0
	for k: String in b.get("out", {}): n += int(b["out"][k])
	return n

static func collect(i: int) -> int:
	var o := output(Game.builds.list[i])
	var got := 0
	for k: String in o.keys():
		var p := k.split("|")
		var left := Game.inventory.add(p[0], o[k], int(p[1]))
		got += int(o[k]) - left
		if left > 0: o[k] = left
		else: o.erase(k)
	Events.factory_changed.emit(i)
	return got

static func busy(b: Dictionary) -> bool: return b["level"] > 0 and not (b.get("jobs", []) as Array).is_empty()

## El jugador tiene dónde fabricar ese producto.
static func can_make(id: String) -> bool:
	for i in Game.builds.of_kind("factory"):
		for r in recipes(Game.builds.list[i]["type"]):
			if Data.recipes[r]["out"][0] == id and why_not(i, r) == "": return true
	return false
