class_name MachineSystem
extends GameModule
## Tractor e implementos. El tractor se maneja; el implemento trabaja la franja por la que pasa con las
## mismas reglas que las herramientas de mano.

## Nivel del tractor; 0 = no hay.
var level := 0
var owned: Array[String] = []
## Implemento enganchado, o "".
var hitched := ""
var at := Vector2.ZERO
var facing := 0
var fuel := 0.0
## 0 = nuevo, 1 = descompuesto.
var wear := 0.0
var water := 0
## Casillas que aún cubre el saco de fertilizante abierto.
var bag_left := 0
var driving := false
var working := false: set = _set_working
var _last := Vector2i(-9999, -9999)
## Se acabó algo a mitad de la franja.
var _halt := false

func new_game() -> void:
	level = 0
	owned.clear()
	hitched = ""
	at = Vector2.ZERO
	facing = 0
	fuel = 0.0
	wear = 0.0
	water = 0
	bag_left = 0
	driving = false
	working = false

func stats() -> Dictionary: return Data.machines["tractor"]["levels"][maxi(0, level - 1)]
func info(id: String) -> Dictionary: return Data.machines["tractor"] if id == "tractor" else Data.machines["implements"][id]
func tank() -> float: return float(Data.machines["tank"])
func water_max() -> int: return int(Data.machines["implements"]["pipa"]["water"])
func tile() -> Vector2i: return Iso.cell(at)
func is_solid(t: Vector2i) -> bool: return level > 0 and not driving and t == tile()
func extra_slots() -> int: return int(info("remolque")["slots"]) if level > 0 and hitched == "remolque" else 0

func speed() -> float:
	if fuel <= 0.0: return 2.0
	return float(stats()["speed"]) * (1.0 + Game.progress.bonus("motor")) * (0.65 if wear > 0.75 else 1.0)

# --- compra, mejora y cuidado ---

func price(id: String) -> int:
	if id != "tractor": return int(info(id)["money"])
	return 0 if level >= Data.machines["tractor"]["levels"].size() else int(Data.machines["tractor"]["levels"][level]["money"])

func why_not_buy(id: String) -> String:
	if id != "tractor" and level == 0: return "Primero compra el tractor"
	if id != "tractor" and id in owned: return "Ya lo tienes"
	if id == "tractor" and price(id) == 0: return "Ya está al máximo"
	return "" if Game.money >= price(id) else "Te falta " + UiKit.money(price(id) - Game.money)

func buy(id: String) -> bool:
	if why_not_buy(id) != "" or not Game.pay(price(id)): return false
	if id == "tractor":
		level += 1
		if level == 1:
			fuel = tank()
			at = _parking()
	else:
		owned.append(id)
		if hitched == "": hitched = id
	Events.deed.emit("buy_machine", 1)
	Events.machine_changed.emit()
	return true

## Un lugar libre cerca de la casa donde lo dejan al comprarlo.
func _parking() -> Vector2:
	var home := Vector2i(int(Data.config["player_start"][0]), int(Data.config["player_start"][1]))
	for r in range(1, 20):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var t := home + Vector2i(x, y)
				if maxi(absi(x), absi(y)) == r and _free_spot(t): return Vector2(t) + Vector2(0.5, 0.5)
	return Vector2(home) + Vector2(0.5, 0.5)

func _free_spot(t: Vector2i) -> bool:
	if Game.farm.tiles.has(t) or Game.herd.tile_at.has(t) or Game.builds.has(t) or Game.builds.blocks_gate(t): return false
	for y in range(-1, 2):
		for x in range(-1, 2):
			if Game.world.is_solid(t + Vector2i(x, y)): return false
	return true

func hitch(id: String) -> bool:
	if id == hitched: return true
	if hitched == "remolque" and Game.inventory.stacks.size() > Game.inventory.capacity() - extra_slots():
		Events.toast.emit("Primero vacía el remolque", "bolsa")
		return false
	hitched = id
	working = false
	Events.machine_changed.emit()
	Events.inventory_changed.emit()
	return true

func add_fuel() -> bool:
	if fuel > tank() - 1.0 or not Game.inventory.remove("diesel", 1): return false
	fuel = minf(tank(), fuel + float(Data.machines["can"]))
	Events.machine_changed.emit()
	return true

func repair_cost() -> int: return ceili(wear * float(Data.machines["repair_full"]) * level)

func repair() -> bool:
	if wear <= 0.0 or not Game.pay(repair_cost()): return false
	wear = 0.0
	Events.deed.emit("repair", 1)
	Events.machine_changed.emit()
	return true

# --- manejo ---

func enter() -> void:
	if level == 0 or driving: return
	driving = true
	working = false
	_last = Vector2i(-9999, -9999)
	Events.machine_changed.emit()

## Se baja a la casilla libre más cercana. Devuelve dónde queda el jugador.
func leave() -> Vector2:
	at = Game.player_tile
	facing = Game.player_facing
	driving = false
	working = false
	var here := tile()
	var out := at
	var best := INF
	for y in range(-2, 3):
		for x in range(-2, 3):
			var c := Vector2(here + Vector2i(x, y)) + Vector2(0.5, 0.5)
			if c.distance_to(at) < best and not Actor.blocked(c):
				best = c.distance_to(at)
				out = c
	Events.machine_changed.emit()
	return out

func _set_working(v: bool) -> void:
	working = v and driving
	_last = Vector2i(-9999, -9999)

## Lo llama el jugador en cada paso mientras maneja.
func moved(from: Vector2, to: Vector2) -> void:
	at = to
	facing = Game.player_facing
	_use_fuel(from.distance_to(to) * float(Data.machines["burn_tile"]))
	var t := tile()
	if t == _last: return
	if hitched == "pipa" and water < water_max() and near_water(t):
		water = water_max()
		Events.toast.emit("Pipa llena", "gota")
	if working: work(t, Actor.DIR_TILE[facing])
	_last = t

func _use_fuel(n: float) -> void:
	var had := fuel
	fuel = maxf(0.0, fuel - n * float(stats()["burn"]) * (1.0 - Game.progress.bonus("diesel")))
	if had > 0.0 and fuel <= 0.0: Events.toast.emit("Sin diésel: el tractor apenas avanza", "diesel")
	elif had > 20.0 and fuel <= 20.0: Events.toast.emit("Queda poco diésel", "diesel")

static func near_water(t: Vector2i) -> bool:
	for y in range(-2, 3):
		for x in range(-2, 3):
			if ToolSystem.is_water_source(t + Vector2i(x, y)): return true
	return false

## Franja que cubre: perpendicular a la marcha. En diagonal se rellenan las esquinas para no dejar huecos.
func strip(t: Vector2i, dir: Vector2i) -> Array[Vector2i]:
	var half := int(stats()["width"]) / 2
	var side := Vector2i(-dir.y, dir.x)
	var out: Array[Vector2i] = []
	for s in range(-half, half + 1):
		out.append(t + side * s)
		if dir.x != 0 and dir.y != 0 and s < half: out.append(t + side * s + Vector2i(0, side.y))
	return out

## Trabaja la franja y devuelve cuántas casillas cambió.
func work(t: Vector2i, dir: Vector2i) -> int:
	if hitched in ["", "remolque"]: return 0
	if fuel <= 0.0: return _stop("Sin diésel. Compra en la Tienda o con Ulises", "diesel")
	if wear >= 1.0: return _stop("El tractor se descompuso: repáralo", "llave")
	var n := 0
	_halt = false
	for q in strip(t, dir):
		if _work_tile(q): n += 1
		elif _halt: break
	if n > 0:
		var d: Dictionary = info(hitched)
		Events.deed.emit(d["deed"], n)
		Events.deed.emit("machine", n)
		Sfx.play(d["sound"], -5.0)
		_use_fuel(float(Data.machines["burn_work"]))
		wear = minf(1.0, wear + float(Data.machines["wear_work"]) * (1.0 - Game.progress.bonus("desgaste")))
		Events.machine_worked.emit(t)
	return n

func _stop(text: String, icon: String) -> int:
	if working: Events.toast.emit(text, icon)
	working = false
	_halt = true
	return 0

func _work_tile(t: Vector2i) -> bool:
	var farm := Game.farm
	var ft := farm.get_tile(t)
	match hitched:
		"arado":
			if ft != null and ft.is_dead():
				farm.remove_crop(t)
				return true
			return farm.till(t)
		"sembradora":
			if ft == null or (ft.crop != "" and not ft.is_dead()): return false
			var s := seed_id()
			if s == "": return _stop("No llevas semillas", "bolsa") > 0
			if not farm.plant(t, Data.items[s]["crop"]): return false
			Game.inventory.remove(s, 1)
			return true
		"pipa":
			if ft == null or ft.water > 0.9: return false
			if water <= 0: return _stop("Pipa vacía: acércate al agua", "gota") > 0
			water -= 1
			return farm.water(t)
		"cultivadora": return farm.weed(t)
		"fertilizadora":
			if ft == null or ft.fertility > 0.9: return false
			if bag_left <= 0:
				if not Game.inventory.remove("fertilizante", 1): return _stop("No llevas fertilizante", "fertilizante") > 0
				bag_left = int(info("fertilizadora")["per_bag"])
			bag_left -= 1
			return farm.fertilize(t)
		"cosechadora":
			if ft == null or not ft.is_ripe(): return false
			if not Game.tools.reap(t): return _stop("Mochila llena", "bolsa") > 0
			return true
	return false

## La semilla que se lleva en la mano o, si no, la primera de la mochila. Los árboles se siembran a mano.
func seed_id() -> String:
	if _is_seed(Game.tools.equipped) and Game.inventory.count(Game.tools.equipped) > 0: return Game.tools.equipped
	for s in Game.inventory.stacks:
		if _is_seed(s["id"]): return s["id"]
	return ""

static func _is_seed(id: String) -> bool:
	return Data.items.has(id) and Data.items[id].has("crop") and not Data.crops[Data.items[id]["crop"]].get("tree", false)

## El taller cercano lo va reparando solo.
func on_hour(_hour: int) -> void:
	if level == 0 or wear <= 0.0 or driving: return
	for i in Game.builds.of_kind("workshop"):
		var s := Game.builds.stats(i)
		if BuildSystem.gap(Game.builds.rect(i), Rect2i(tile(), Vector2i.ONE)) <= int(s["range"]): wear = maxf(0.0, wear - float(s["repair"]))

func to_save() -> Dictionary:
	return {"level": level, "owned": owned.duplicate(), "hitched": hitched, "at": Game.player_tile if driving else at, "facing": facing, "fuel": fuel, "wear": wear, "water": water, "bag": bag_left}

## Al cargar siempre se empieza a pie, junto al tractor.
func from_save(d: Dictionary) -> void:
	new_game()
	level = d.get("level", 0)
	owned.assign(d.get("owned", []))
	hitched = d.get("hitched", "")
	at = d.get("at", Vector2.ZERO)
	facing = d.get("facing", 0)
	fuel = d.get("fuel", 0.0)
	wear = d.get("wear", 0.0)
	water = d.get("water", 0)
	bag_left = d.get("bag", 0)
