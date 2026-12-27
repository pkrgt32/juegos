class_name ToolSystem
extends GameModule
## Herramientas: qué hace cada una sobre el terreno, su nivel y su alcance.

const TOOLS: Array[String] = ["azadon", "regadera", "hoz", "hacha", "pico", "pala", "camino", "cerca", "mano"]

const BAR_SIZE := 6

var equipped := "azadon"
## Los 6 cuadros visibles. "" es un cuadro libre; lo demás se elige desde el inventario.
var bar: Array[String] = []
## De lo usado hace más tiempo a lo más reciente: decide qué cuadro se reemplaza.
var _recent: Array[String] = []
var levels: Dictionary[String, int] = {}
var can_water := 0
## Lo que se usó en el último golpe (puede no ser lo equipado): se dibuja en la mano.
var last_used := "azadon"
## Camino y azadón ponen o quitan según la primera casilla del trazo.
var adding := true
var _hits: Dictionary[Vector2i, int] = {}

func _init() -> void: Events.inventory_changed.connect(sync_bar)

func new_game() -> void:
	bar.assign(["azadon", "regadera", "hoz", "hacha", "pico", ""])
	_recent.clear()
	equipped = "azadon"
	levels.clear()
	_hits.clear()
	for id: String in Data.tools: levels[id] = 1
	can_water = can_capacity()
	sync_bar()

func level(id: String) -> int: return levels.get(id, 1)
func can_capacity() -> int: return int(Data.tools["regadera"]["capacity"][level("regadera") - 1])
func upgrade_cost(id: String) -> Dictionary:
	return {} if level(id) >= int(Data.tools[id]["levels"]) else Data.upgrades[level(id) - 1]

func upgrade(id: String) -> bool:
	var c := upgrade_cost(id)
	if c.is_empty(): return false
	for mat: String in ["madera", "piedra"]:
		if Game.inventory.count(mat) < int(c[mat]): return false
	if not Game.pay(int(c["money"])): return false
	for mat: String in ["madera", "piedra"]: Game.inventory.remove(mat, int(c[mat]))
	levels[id] = level(id) + 1
	if id == "regadera": can_water = can_capacity()
	Events.deed.emit("upgrade", 1)
	Events.inventory_changed.emit()
	return true

## put: colocarlo en la barra si no está.
func equip(id: String, put := true) -> void:
	equipped = id
	_recent.erase(id)
	_recent.append(id)
	if put and not id in bar: bar[_slot_to_replace()] = id
	Events.tool_changed.emit(id)

func _slot_to_replace() -> int:
	var best := bar.find("")
	if best >= 0: return best
	# Primero cede una semilla o insumo, luego una herramienta; siempre lo menos usado.
	var best_score := 1 << 30
	for i in bar.size():
		# Azadón y regadera son lo de todos los días: ceden al final.
		var score := _recent.find(bar[i]) + (0 if Data.items.has(bar[i]) else 200 if bar[i] in ["azadon", "regadera"] else 100)
		if score <= best_score:
			best_score = score
			best = i
	return best

## Libera los cuadros de lo que se acabó y ofrece lo recién conseguido en los libres.
func sync_bar() -> void:
	if bar.size() != BAR_SIZE: return
	for i in BAR_SIZE:
		if Data.items.has(bar[i]) and Game.inventory.count(bar[i]) == 0: bar[i] = ""
	for id in Game.inventory.usables():
		var i := bar.find("")
		if i < 0: return
		if not id in bar: bar[i] = id

func begin_stroke(t: Vector2i) -> void:
	var ft := Game.farm.get_tile(t)
	adding = not Game.builds.fences.has(t) if equipped == "cerca" else not Game.land.is_path(t) if equipped == "camino" else ft == null or ft.crop != ""

func refill() -> bool:
	if can_water >= can_capacity(): return false
	can_water = can_capacity()
	Events.inventory_changed.emit()
	Sfx.play("agua")
	return true

## Casillas alcanzadas: 1, una fila de 3 o un cuadro de 3x3 hacia donde mira el jugador.
func area(t: Vector2i, dir: Vector2i, id: String) -> Array[Vector2i]:
	var lv := level(id) if id in ["azadon", "regadera", "hoz"] else 1
	if lv == 1: return [t]
	var side := Vector2i(-dir.y, dir.x) if dir.x == 0 or dir.y == 0 else Vector2i(dir.x, 0)
	var ahead := dir if dir.x == 0 or dir.y == 0 else Vector2i(0, dir.y)
	var out: Array[Vector2i] = []
	for a in (1 if lv == 2 else 3):
		for s in range(-1, 2): out.append(t + ahead * a + side * s)
	return out

## Árboles, rocas y arbustos se trabajan solos con la herramienta que les toca, sin tener que
## elegirla. El azadón ara directamente sobre lo blando.
func tool_for(t: Vector2i) -> String:
	var obj := Game.world.object_at(t)
	if obj == "" or equipped == "kit_corral": return equipped
	var o: Dictionary = Data.objects[obj]
	if not o.has("tool") or (equipped == "azadon" and o.get("soft", false)): return equipped
	return o["tool"]

## Usa lo equipado en la casilla. Devuelve {ok, msg}: msg explica por qué no se pudo.
func use(t: Vector2i, dir: Vector2i) -> Dictionary:
	var id := tool_for(t)
	last_used = id
	if Data.items.has(id): return _use_item(id, t)
	var ok := false
	var why := ""
	for q: Vector2i in (area(t, dir, id) if id == equipped else [t] as Array[Vector2i]):
		var r := _use_tool(id, q)
		if r["ok"]: ok = true
		elif q == t: why = r["msg"]
	return _res(ok, "" if ok else why)

static func is_water_source(t: Vector2i) -> bool:
	if Game.world.feature(t) == WorldMap.F.WATER or Game.builds.is_water(t): return true
	return Game.world.structure_at.has(t) and Data.structure_types[Data.structures[Game.world.structure_at[t]][0]].get("action", "") == "refill"

func _use_tool(id: String, t: Vector2i) -> Dictionary:
	var farm := Game.farm
	var ft := farm.get_tile(t)
	var obj := Game.world.object_at(t)
	# Lo maduro se cosecha con cualquier herramienta menos la pala: evita cambiar a cada paso en el móvil.
	if ft != null and ft.is_ripe() and id != "pala" and (id != "regadera" or ft.water > 0.9): return _harvest(t)
	if ft != null and ft.is_dead() and id != "regadera" and id != "hacha":
		farm.remove_crop(t)
		return _done("clear", "azada")
	if obj != "" and Data.objects[obj].get("tool", "") == id:
		return _hit(t, obj, id) if Game.land.can_clear(t) else _res(false, Game.land.why_not_clear(t))
	match id:
		"azadon":
			if not adding and ft != null and ft.crop == "":
				farm.untill(t)
				return _done("untill", "azada")
			if adding and farm.till(t):
				if obj != "": _drop(t, obj)
				return _done("till", "azada")
			if ft != null: return _res(false, "Aquí hay un cultivo. Si lo quieres quitar, usa la pala" if ft.crop != "" else "")
			if not Game.land.is_owned(t): return _res(false, Game.land.why_not_mine(t))
			if Game.herd.tile_at.has(t): return _res(false, "Aquí está el corral")
			if Game.builds.has(t): return _res(false, "Aquí hay una cerca" if Game.builds.fences.has(t) else "Aquí hay un edificio")
			if Game.land.is_path(t): return _res(false, "Esto es camino. Para cultivar aquí, quítalo con la herramienta Camino")
			return _res(false, _blocked(obj))
		"regadera":
			if is_water_source(t): return _res(refill(), "La regadera está llena")
			if ft == null: return _res(false, "Solo se riega tierra arada")
			if ft.water > 0.9: return _res(false, "Ya está húmeda")
			if can_water <= 0: return _res(false, "Regadera vacía: llénala en un pozo o en el río")
			can_water -= 1
			farm.water(t)
			Events.inventory_changed.emit()
			return _done("water", "agua")
		"hoz":
			if farm.weed(t):
				_give("hierba", 1, 0, t)
				return _done("weed", "cosecha")
			return _res(false, "Aquí no hay nada que cortar")
		"camino":
			if Game.land.set_path(t, adding): return _done("path", "azada")
			if not Game.land.is_owned(t): return _res(false, Game.land.why_not_mine(t))
			return _res(false, "Ahí hay tierra arada: quítala con la pala" if ft != null else "" if Game.land.can_edit_path(t) else "Ahí no se puede poner camino")
		"cerca":
			if Game.builds.set_fence(t, adding): return _done("fence", "golpe")
			return _res(false, "Ahí ya hay cerca" if adding and Game.builds.fences.has(t) else Game.builds.why_not_fence(t) if adding else "")
		"pala":
			if ft != null:
				if ft.crop == "":
					farm.untill(t)
					return _done("untill", "azada")
				if not Data.crops[ft.crop].has("regrow"): return _res(false, "Este cultivo sigue vivo")
				if _count_hit(t) >= 3:
					farm.remove_crop(t)
					return _done("clear", "azada")
				return _done("dig", "azada")
			return _res(false, "Aquí no hay nada que excavar")
		"hacha": return _res(false, "Aquí no hay nada que talar")
		"pico": return _res(false, "Aquí no hay rocas: búscalas en la Sierra")
	return _res(false, "No hay nada que recoger")

func _use_item(id: String, t: Vector2i) -> Dictionary:
	if Game.inventory.count(id) <= 0:
		equip("mano", false)
		return _res(false, "Ya no te queda")
	if id == "kit_corral":
		return _res(false, "Toca el corral en la barra para colocarlo")
	var farm := Game.farm
	var ft := farm.get_tile(t)
	if ft != null and ft.is_ripe(): return _harvest(t)
	if ft == null: return _res(false, "Primero ara la tierra")
	var it: Dictionary = Data.items[id]
	var ok := false
	var why := ""
	if it.has("crop"):
		ok = farm.plant(t, it["crop"])
		why = "Aquí ya hay un cultivo"
	elif it["use"] == "fertilize":
		ok = farm.fertilize(t)
		why = "Esta tierra ya es muy fértil"
	else:
		ok = farm.cure(t)
		why = "Este cultivo no está enfermo"
	if not ok: return _res(false, why)
	if it.has("crop") and not (float(Game.clock.season()) in Data.crops[it["crop"]]["seasons"]):
		Events.toast.emit("Fuera de temporada: crecerá lento y débil", "")
	Game.inventory.remove(id, 1)
	if Game.inventory.count(id) == 0: equip("mano", false)
	return _done("plant" if it.has("crop") else "care", "siembra")

func _harvest(t: Vector2i) -> Dictionary:
	var crop: Dictionary = Data.crops[Game.farm.get_tile(t).crop]
	if Game.inventory.room_for(crop["item"]) <= 0 and Game.inventory.stacks.size() >= Game.inventory.capacity():
		return _res(false, "Mochila llena")
	var h := Game.farm.harvest(t)
	_give(h["item"], h["amount"], h["quality"], t)
	return _done("harvest", "cosecha")

func _hit(t: Vector2i, obj: String, id: String) -> Dictionary:
	var o: Dictionary = Data.objects[obj]
	if _count_hit(t) * level(id) < int(o.get("hits", 1)):
		return _done("hit", "golpe")
	_hits.erase(t)
	Game.world.remove_object(t)
	_drop(t, obj)
	return _done("clear_object", "caida" if o.get("tall", false) else "golpe")

func _drop(t: Vector2i, obj: String) -> void:
	var drops: Dictionary = Data.objects[obj].get("drops", {})
	for item: String in drops: _give(item, Game.rng.randi_range(int(drops[item][0]), int(drops[item][1])), 0, t)

func _count_hit(t: Vector2i) -> int:
	_hits[t] = _hits.get(t, 0) + 1
	return _hits[t]

func _give(item: String, n: int, q: int, t: Vector2i) -> void:
	var left := Game.inventory.add(item, n, q)
	if n > left:
		Events.item_popup.emit(t, item, "+%d" % (n - left))
		Events.deed.emit("get_" + item, n - left)
	if left > 0: Events.toast.emit("Mochila llena: se perdieron %d de %s" % [left, Data.item_name(item)], "bolsa")

func _blocked(obj: String) -> String:
	if obj == "": return "Aquí no se puede arar"
	var tool: String = Data.objects[obj].get("tool", "")
	return "Estorba: %s%s" % [Data.objects[obj]["name"], "" if tool == "" else " (usa %s)" % Data.tools[tool]["name"].to_lower()]

func _done(kind: String, sound: String) -> Dictionary:
	Events.deed.emit(kind, 1)
	Sfx.play(sound)
	return _res(true, "")

func _res(ok: bool, msg: String) -> Dictionary: return {"ok": ok, "msg": msg}

func to_save() -> Dictionary: return {"equipped": equipped, "levels": levels, "bar": bar, "can_water": can_water}
func from_save(d: Dictionary) -> void:
	var known: Dictionary = d.get("levels", {})
	levels.merge(known, true)
	# Partidas de antes del pico: hereda el nivel de la pala, que era la que picaba.
	if not known.has("pico"): levels["pico"] = level("pala")
	equipped = d.get("equipped", "azadon")
	can_water = d.get("can_water", can_capacity())
	var saved: Array = d.get("bar", [])
	if saved.size() == BAR_SIZE:
		for i in BAR_SIZE: bar[i] = saved[i] if saved[i] == "" or Data.tools.has(saved[i]) or Data.items.has(saved[i]) else ""
		if not known.has("pico"):
			var at := bar.find("pala") if "pala" in bar else bar.find("")
			for i in BAR_SIZE:
				if at < 0 and Data.items.has(bar[BAR_SIZE - 1 - i]): at = BAR_SIZE - 1 - i
			if at >= 0: bar[at] = "pico"
	sync_bar()
