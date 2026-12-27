class_name Deals
extends GameModule
## Pedidos y contratos: un vecino quiere n unidades de algo antes de un día y paga más que el mercado.
## Un contrato es un pedido con varias entregas, premio al final y multa si se falla.

## {id, npc, item, q (calidad mínima), n, done, pay, days, due, rounds, round, every, bonus, fine, expires}
var offers: Array[Dictionary] = []
var active: Array[Dictionary] = []
## Confianza de cada vecino, de 0 a 5. Sube al cumplir: paga mejor y ofrece contratos.
var trust: Dictionary[String, float] = {}
var completed := 0
var next_id := 1
## Vecino hacia el que apunta la flecha, a petición del jugador. No se guarda.
var guide := ""

func new_game() -> void:
	offers.clear(); active.clear(); trust.clear()
	completed = 0
	next_id = 1
	guide = ""
	for i in 3: _offer()

func max_active() -> int: return int(Data.deals["max_active"]) + int(Game.progress.bonus("pedidos"))
func trust_of(npc: String) -> float: return trust.get(npc, 0.0)

# --- ofertas ---

## Lo que tiene sentido pedir hoy: de temporada, de los animales que tiene el jugador o lo que ya guarda.
func wanted(npc: String) -> Array[String]:
	var out: Array[String] = []
	for id in Game.market.goods():
		if Game.market.multiplier(npc, id) <= 0.0: continue
		if Data.items[id]["cat"] == "material" or Game.inventory.count(id) >= 5 or producers(id) > 0 or Factory.can_make(id) or _grows_in_time(id): out.append(id)
	return out

func producers(id: String) -> int:
	var n := 0
	for a: Animal in Game.herd.animals.values():
		if a.gives_product() and a.info()["product"] == id: n += 1
	return n

func _crop_of(id: String) -> Dictionary:
	for c: Dictionary in Data.crops.values():
		if c["item"] == id: return c
	return {}

## Da tiempo de sembrarlo hoy y cosecharlo antes de que cambie la temporada.
func _grows_in_time(id: String) -> bool:
	var c := _crop_of(id)
	var season := Game.clock.season()
	if c.is_empty() or float(c["days"]) > 5.0 or not float(season) in c["seasons"]: return false
	var left := Game.clock.days_per_season - Game.clock.day_of_season()
	return float((season + 1) % 4) in c["seasons"] or left >= ceili(float(c["days"]) * 1.3)

func _offer() -> bool:
	var k: Dictionary = Data.deals
	var busy := {}
	for d in offers + active: busy[d["npc"] + d["item"]] = true
	var options: Array[Array] = []
	for npc: String in Data.npcs:
		for id in wanted(npc):
			if not busy.has(npc + id): options.append([npc, id])
	if options.is_empty(): return false
	# Primero el vecino y luego el producto: así ninguno acapara por comprar de todo.
	var who: String = options[Game.rng.randi() % options.size()][0]
	var npcs := {}
	for o in options: npcs[o[0]] = true
	who = npcs.keys()[Game.rng.randi() % npcs.size()]
	options = options.filter(func(o: Array) -> bool: return o[0] == who)
	var item: String = options[Game.rng.randi() % options.size()][1]
	var t := trust_of(who)
	var crop := _crop_of(item)
	var days := Game.rng.randi_range(3, 5)
	if not crop.is_empty(): days = ceili(float(crop["days"]) * 1.3) + Game.rng.randi_range(1, 3)
	var ct: Dictionary = k["contract"]
	var long := t >= float(ct["trust"]) and Game.rng.randf() < float(ct["chance"]) and (crop.is_empty() or float(crop["days"]) <= 3.0)
	var price := 0.5 * (float(Data.items[item]["price"]) + Game.market.price(item))
	var value := (float(k["base_value"]) + float(k["value_per_land"]) * (Game.land.holdings() - 1.0) + float(k["value_per_trust"]) * t) * Game.rng.randf_range(0.7, 1.4)
	var top := float(k["max_units"])
	var makers := producers(item)
	if makers > 0:
		var info: Dictionary = _maker_of(item)
		top = makers * 24.0 / float(info["every"]) * float(info["yield"][0]) * (float(ct["every"]) if long else float(days)) * 0.7
		top = maxf(top, Game.inventory.count(item))
	var n := clampi(roundi(value / price), 1, maxi(1, int(top)))
	var q := 0
	if Data.items[item]["cat"] != "material" and Game.rng.randf() < 0.12 + 0.08 * t: q = 1 if t < 3.0 or Game.rng.randf() < 0.6 else 2
	var pay := price * n * (float(k["pay"]) + Game.rng.randf() * float(k["pay_random"]) + float(k["pay_per_trust"]) * t) * float(k["quality_pay"][q])
	offers.append({"id": next_id, "npc": who, "item": item, "q": q, "n": n, "done": 0, "pay": ceili(pay), "days": days, "due": -1,
		"rounds": int(ct["rounds"]) if long else 1, "round": 1, "every": int(ct["every"]),
		"bonus": ceili(pay * float(ct["bonus"])) if long else 0, "fine": ceili(pay * float(ct["fine"])) if long else 0,
		"expires": Game.clock.day() + int(k["offer_days"])})
	next_id += 1
	return true

func _maker_of(item: String) -> Dictionary:
	for i: Dictionary in Data.animals.values():
		if i.get("product", "") == item: return i
	return {}

func accept(d: Dictionary) -> bool:
	if not d in offers or active.size() >= max_active(): return false
	offers.erase(d)
	d["due"] = Game.clock.day() + int(d["days"])
	active.append(d)
	Events.deed.emit("accept_deal", 1)
	Events.deals_changed.emit()
	return true

# --- entregas ---

func days_left(d: Dictionary) -> int: return int(d["due"]) - Game.clock.day()

## Cuánto lleva el jugador que sirva para este pedido.
func have(d: Dictionary) -> int:
	var n := 0
	for q in range(int(d["q"]), 3): n += Game.inventory.count(d["item"], q)
	return n

func can_finish(d: Dictionary) -> bool: return have(d) >= int(d["n"]) - int(d["done"])

func ready_for(npc := "") -> int:
	return active.filter(func(d: Dictionary) -> bool: return (npc == "" or d["npc"] == npc) and can_finish(d)).size()

## Entrega lo que lleve, primero lo de menor calidad. Devuelve {given, pay} (pay 0 si aún falta).
func deliver(d: Dictionary) -> Dictionary:
	if not d in active: return {"given": 0, "pay": 0}
	var given := 0
	for q in range(int(d["q"]), 3):
		var k := mini(Game.inventory.count(d["item"], q), int(d["n"]) - int(d["done"]))
		if k > 0 and Game.inventory.remove(d["item"], k, q):
			d["done"] += k
			given += k
	var pay := 0
	if d["done"] >= d["n"]:
		pay = int(d["pay"])
		if d["round"] >= d["rounds"]:
			pay += int(d["bonus"])
			active.erase(d)
			completed += 1
			_trust(d["npc"], float(Data.deals["trust_done"]) * (2.0 if d["rounds"] > 1 else 1.0))
			Events.deed.emit("deal", 1)
		else:
			d["round"] += 1
			d["done"] = 0
			d["due"] += int(d["every"])
		_paid(pay)
	if given > 0: Events.deals_changed.emit()
	return {"given": given, "pay": pay}

func _paid(n: int) -> void:
	Game.market.earned_total += n
	Game.earn(n)

func _trust(npc: String, by: float) -> void:
	trust[npc] = clampf(trust_of(npc) + by, 0.0, float(Data.deals["trust_max"]))

func on_day(day: int) -> void:
	for d in active.duplicate():
		if day > int(d["due"]): _fail(d)
		elif day == int(d["due"]): Events.toast.emit("Hoy vence el pedido de %s: %s" % [Data.npcs[d["npc"]]["name"], Data.item_name(d["item"]).to_lower()], "pedido")
	offers.assign(offers.filter(func(d: Dictionary) -> bool: return day < int(d["expires"])))
	for i in Game.rng.randi_range(1, 2):
		if offers.size() < int(Data.deals["max_offers"]): _offer()
	if offers.is_empty(): _offer()
	Events.deals_changed.emit()

## Lo ya entregado no se pierde: se paga, pero a menos.
func _fail(d: Dictionary) -> void:
	active.erase(d)
	_trust(d["npc"], -float(Data.deals["trust_failed"]))
	var part := int(float(d["pay"]) * d["done"] / d["n"] * float(Data.deals["partial_pay"]))
	if part > 0: _paid(part)
	var fine := mini(Game.money, int(d["fine"]))
	if fine > 0: Game.pay(fine)
	Events.toast.emit("Venció el pedido de %s%s" % [Data.npcs[d["npc"]]["name"], ": multa de $%d" % fine if fine > 0 else ""], "pedido")

func to_save() -> Dictionary: return {"offers": offers, "active": active, "trust": trust, "completed": completed, "next": next_id}
func from_save(d: Dictionary) -> void:
	if d.is_empty():
		# Partida de una versión sin pedidos: se crean con el día y la temporada ya cargados.
		new_game()
		return
	offers.assign(d["offers"].duplicate(true))
	active.assign(d["active"].duplicate(true))
	# Pedidos de productos que ya no existen.
	for l: Array in [offers, active]:
		for i in range(l.size() - 1, -1, -1):
			if not Data.items.has(l[i]["item"]): l.remove_at(i)
	trust.assign(d["trust"])
	completed = d["completed"]
	next_id = d["next"]
