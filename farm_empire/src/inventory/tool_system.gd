class_name ToolSystem
extends GameModule
## Herramientas: qué hace cada una sobre el terreno, su nivel y su alcance.

const TOOLS: Array[String] = ["azadon", "regadera", "hoz", "hacha", "pala", "camino", "cerca", "mano"]

const BAR_SIZE := 6

var equipped := "azadon"
## Los 6 cuadros visibles. "" es un cuadro libre; lo demás se elige desde el inventario.
var bar: Array[String] = []
## De lo usado hace más tiempo a lo más reciente: decide qué cuadro se reemplaza.
var _recent: Array[String] = []
var levels: Dictionary[String, int] = {}
## Trabajo hecho con cada herramienta desde su última mejora.
var practice: Dictionary[String, int] = {}
var can_water := 0
## Lo que se usó en el último golpe (puede no ser lo equipado): se dibuja en la mano.
var last_used := "azadon"
## Camino y azadón ponen o quitan según la primera casilla del trazo.
var adding := true
## Piso elegido en la barra de pisos.
var floor_id := "tierra"
var _hits: Dictionary[Vector2i, int] = {}

func _init() -> void: Events.inventory_changed.connect(sync_bar)

func new_game() -> void:
	floor_id = "tierra"
	bar.assign(["azadon", "regadera", "hoz", "hacha", "", ""])
	_recent.clear()
	equipped = "azadon"
	levels.clear()
	practice.clear()
	_hits.clear()
	for id: String in Data.tools: levels[id] = 1
	can_water = can_capacity()
	sync_bar()

func level(id: String) -> int: return levels.get(id, 1)
func can_capacity() -> int: return int(Data.tools["regadera"]["capacity"][level("regadera") - 1])
func upgrade_cost(id: String) -> Dictionary:
	return {} if level(id) >= int(Data.tools[id]["levels"]) else Data.upgrades[level(id) - 1]

## Usos que pide el siguiente nivel; 0 si ya está al máximo.
func practice_needed(id: String) -> int:
	return 0 if upgrade_cost(id).is_empty() else int(Data.tools[id]["practice"][level(id) - 1])
func practiced(id: String) -> bool: return practice.get(id, 0) >= practice_needed(id)

func _practice(id: String, n := 1) -> void:
	if not Data.tools.has(id) or practice_needed(id) == 0 or practiced(id): return
	practice[id] = mini(practice_needed(id), practice.get(id, 0) + n)
	if practiced(id): Events.toast.emit("¡%s con práctica completa! Ulises, el herrero, puede mejorarla" % Data.tools[id]["name"], id)

func upgrade(id: String) -> bool:
	var c := upgrade_cost(id)
	if c.is_empty() or not practiced(id): return false
	if Game.builds.material("madera") < int(c["madera"]): return false
	if not Game.pay(int(c["money"])): return false
	Game.builds.spend("madera", int(c["madera"]))
	levels[id] = level(id) + 1
	practice.erase(id)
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
	adding = not Game.builds.fences.has(t) if equipped == "cerca" else Game.land.floor_at(t) != floor_id if equipped == "camino" else ft == null or ft.crop != ""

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
	if Game.world.is_growing(t):
		if id != "pala": return _res(false, _growing(t))
		Game.world.remove_object(t)
		return _done("dig", "azada")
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
				_practice("azadon")
				return _done("till", "azada")
			if ft != null: return _res(false, "Aquí hay un cultivo. Si lo quieres quitar, usa la pala" if ft.crop != "" else "")
			if not Game.land.is_owned(t): return _res(false, Game.land.why_not_mine(t))
			if Game.herd.tile_at.has(t): return _res(false, "Aquí está el corral")
			if Game.builds.has(t): return _res(false, "Aquí hay una cerca" if Game.builds.fences.has(t) else "Aquí hay un edificio")
			if Game.land.is_path(t): return _res(false, "Esto es camino. Para cultivar aquí, quítalo con la herramienta Pisos")
			return _res(false, _blocked(obj))
		"regadera":
			if is_water_source(t): return _res(refill(), "La regadera está llena")
			if ft == null: return _res(false, "Solo se riega tierra arada")
			if ft.water > 0.9: return _res(false, "Ya está húmeda")
			if can_water <= 0: return _res(false, "Regadera vacía: llénala en un pozo o en el río")
			can_water -= 1
			farm.water(t)
			_practice("regadera")
			Events.inventory_changed.emit()
			return _done("water", "agua")
		"hoz":
			if farm.weed(t):
				_practice("hoz")
				_give("hierba", 1, 0, t)
				return _done("weed", "cosecha")
			return _res(false, "Aquí no hay nada que cortar")
		"camino":
			if not Game.land.is_owned(t): return _res(false, Game.land.why_not_mine(t))
			if not adding and Game.land.set_path(t, false): return _done("path", "azada")
			if adding and Game.land.can_edit_path(t) and Game.land.floor_at(t) != floor_id:
				var no := Game.land.lay_floor(t, floor_id)
				return _done("path", "azada" if floor_id in ["tierra", "grava"] else "golpe") if no == "" else _res(false, no)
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
	return _res(false, "No hay nada que recoger")

func _growing(t: Vector2i) -> String:
	var h := Game.world.grow_left(t)
	return "%s: le falta%s para dar madera. La pala lo quita" % [Data.objects[Game.world.object_at(t)]["name"], "n %d días" % ceili(h / 24.0) if h > 24 else "n %d horas" % h if h > 1 else " 1 hora"]

func _use_item(id: String, t: Vector2i) -> Dictionary:
	if Game.inventory.count(id) <= 0:
		equip("mano", false)
		return _res(false, "Ya no te queda")
	if id == "kit_corral":
		return _res(false, "Toca el corral en la barra para colocarlo")
	var farm := Game.farm
	var ft := farm.get_tile(t)
	if ft != null and ft.is_ripe(): return _harvest(t)
	var it: Dictionary = Data.items[id]
	if it.get("use", "") == "tree":
		if Game.world.is_growing(t): return _res(false, _growing(t))
		if not Game.world.plant_tree(t, it["tree"]): return _res(false, Game.world.why_not_plant(t))
		_spend_item(id)
		return _done("plant", "siembra")
	if ft == null: return _res(false, "Primero ara la tierra")
	var ok := false
	var why := ""
	if it.has("crop"):
		if Data.crops[it["crop"]].get("tree", false) and Game.world.tree_near(t): return _res(false, "Deja una casilla libre entre un árbol y otro")
		ok = farm.plant(t, it["crop"])
		why = "Aquí ya hay un cultivo"
		if ok and Data.crops[it["crop"]].get("tree", false): Events.deed.emit("plant_tree", 1)
	elif it["use"] == "fertilize":
		ok = farm.fertilize(t)
		why = "Esta tierra ya es muy fértil"
	else:
		ok = farm.cure(t)
		why = "Este cultivo no está enfermo"
	if not ok: return _res(false, why)
	if it.has("crop") and not Game.farm.in_season(t, it["crop"]):
		Events.toast.emit("Fuera de temporada: crecerá lento y débil", "")
	_spend_item(id)
	return _done("plant" if it.has("crop") else "care", "siembra")

func _spend_item(id: String) -> void:
	Game.inventory.remove(id, 1)
	if Game.inventory.count(id) == 0: equip("mano", false)

func _harvest(t: Vector2i) -> Dictionary: return _done("harvest", "cosecha") if reap(t) else _res(false, "Mochila llena")

## Cosecha y guarda; false si no cabe. Lo comparten la mano y la cosechadora.
func reap(t: Vector2i) -> bool:
	var crop: Dictionary = Data.crops[Game.farm.get_tile(t).crop]
	if Game.inventory.room_for(crop["item"]) <= 0 and Game.inventory.stacks.size() >= Game.inventory.capacity(): return false
	var h := Game.farm.harvest(t)
	_give(h["item"], h["amount"], h["quality"], t)
	if h.has("seed") and Game.inventory.add(h["seed"], 1) == 0: Events.item_popup.emit(t, h["seed"], "+1")
	_practice("hoz")
	_practice("carretilla", int(h["amount"]))
	return true

func _hit(t: Vector2i, obj: String, id: String) -> Dictionary:
	var o: Dictionary = Data.objects[obj]
	_practice(id)
	if _count_hit(t) * level(id) < int(o.get("hits", 1)):
		return _done("hit", "golpe")
	_hits.erase(t)
	# El árbol que sembraste da el doble que el silvestre.
	if Game.world.planted.has(t): _drop(t, obj)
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

func to_save() -> Dictionary: return {"equipped": equipped, "levels": levels, "bar": bar, "can_water": can_water, "practice": practice}
func from_save(d: Dictionary) -> void:
	var known: Dictionary = d.get("levels", {})
	levels.merge(known, true)
	practice.assign(d.get("practice", {}))
	# El pico ya no existe: lo que se le mejoró pasa a la pala.
	levels["pala"] = maxi(level("pala"), level("pico"))
	levels.erase("pico")
	equipped = d.get("equipped", "azadon")
	if not Data.tools.has(equipped) and not Data.items.has(equipped): equipped = "azadon"
	can_water = d.get("can_water", can_capacity())
	var saved: Array = d.get("bar", [])
	if saved.size() == BAR_SIZE:
		for i in BAR_SIZE: bar[i] = saved[i] if saved[i] == "" or Data.tools.has(saved[i]) or Data.items.has(saved[i]) else ""
	sync_bar()
