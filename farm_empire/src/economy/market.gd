class_name Market
extends GameModule
## Oferta y demanda. Cada producto tiene un nivel de oferta y otro de demanda (1 = normal);
## vender sube la oferta y baja el precio, y la región consume y produce cada día.

const HISTORY := 28
const ELASTICITY := 0.8
const QUALITY := [1.0, 1.25, 1.6]

var supply: Dictionary[String, float] = {}
var demand: Dictionary[String, float] = {}
var history: Dictionary[String, Array] = {}
var sold_total: Dictionary[String, int] = {}
var earned_total := 0
var event := ""
var event_days := 0
## Dinero que le queda hoy a cada comprador.
var budgets: Dictionary[String, int] = {}

func new_game() -> void:
	supply.clear(); demand.clear(); history.clear(); sold_total.clear(); budgets.clear()
	earned_total = 0
	event = ""
	event_days = 0
	for id: String in goods():
		supply[id] = _season_supply(id, Game.clock.season()) * Game.rng.randf_range(0.9, 1.1)
		demand[id] = Game.rng.randf_range(0.9, 1.1)
		history[id] = [price(id)]
	_refill_budgets()

func goods() -> Array[String]:
	var out: Array[String] = []
	for id: String in Data.items:
		if Data.items[id].get("traded", false): out.append(id)
	return out

## Precio unitario de mercado. extra permite estimar el precio tras vender n unidades.
func price(id: String, extra := 0.0) -> float:
	var it: Dictionary = Data.items[id]
	if not it.get("traded", false): return seed_price(id)
	var s := (supply[id] + extra / float(it["volume"])) * _event_factor("supply", it["cat"])
	var d := demand[id] * _event_factor("demand", it["cat"])
	return float(it["price"]) * clampf(pow(d / maxf(0.05, s), ELASTICITY), 0.3, 3.0)

## Las semillas siguen de lejos el precio de su cosecha.
func seed_price(id: String) -> float:
	var it: Dictionary = Data.items[id]
	if not it.has("crop"): return float(it["price"])
	var crop: String = Data.crops[it["crop"]]["item"]
	return float(it["price"]) * (0.75 + 0.25 * price(crop) / float(Data.items[crop]["price"]))

func buy_price(id: String) -> int: return maxi(1, ceili(price(id) * (1.0 - Game.progress.bonus("compra"))))

func trend(id: String) -> int:
	var h: Array = history.get(id, [])
	if h.is_empty(): return 0
	var r: float = price(id) / float(h[-1])
	return 1 if r > 1.03 else -1 if r < 0.97 else 0

func multiplier(npc: String, id: String) -> float:
	return float(Data.npcs[npc].get("buys", {}).get(Data.items[id]["cat"], 0.0))

## Lo que pagaría el comprador por n unidades: cada una abarata la siguiente.
func quote(npc: String, id: String, n: int, q := 0) -> int:
	var total := 0.0
	for i in n: total += price(id, i)
	return int(total * multiplier(npc, id) * QUALITY[q] * (1.0 + Game.progress.bonus("venta")))

func sell(npc: String, id: String, n: int, q := 0) -> int:
	var total := quote(npc, id, n, q)
	if total <= 0 or total > budgets.get(npc, 0) or not Game.inventory.remove(id, n, q): return 0
	supply[id] += float(n) / float(Data.items[id]["volume"])
	budgets[npc] -= total
	sold_total[id] = sold_total.get(id, 0) + n
	earned_total += total
	Game.earn(total)
	Events.deed.emit("sell", n)
	Events.market_changed.emit()
	return total

## Cuántas unidades alcanza a pagar hoy el comprador.
func affordable(npc: String, id: String, n: int, q := 0) -> int:
	while n > 0 and quote(npc, id, n, q) > budgets.get(npc, 0): n -= 1
	return n

func buy(id: String, n: int) -> bool:
	if n <= 0 or Game.inventory.room_for(id) < n or not Game.pay(buy_price(id) * n): return false
	Game.inventory.add(id, n)
	return true

func on_day(_day: int) -> void:
	var season := Game.clock.season()
	for id: String in supply:
		history[id].append(price(id))
		if history[id].size() > HISTORY: history[id].pop_front()
		supply[id] = maxf(0.2, lerpf(supply[id], _season_supply(id, season), 0.28) + Game.rng.randf_range(-0.05, 0.05))
		demand[id] = clampf(lerpf(demand[id], 1.0, 0.12) + Game.rng.randf_range(-0.08, 0.08), 0.6, 1.6)
	_refill_budgets()
	_roll_event()
	Events.market_changed.emit()

func _roll_event() -> void:
	if event != "":
		event_days -= 1
		if event_days <= 0: event = ""
	elif Game.rng.randf() < 0.16:
		var ids := Data.market_events.keys()
		event = ids[Game.rng.randi() % ids.size()]
		event_days = int(Data.market_events[event]["days"])
		Events.toast.emit("Mercado: " + Data.market_events[event]["name"], "grafica")

func _event_factor(side: String, cat: String) -> float:
	return 1.0 if event == "" else float(Data.market_events[event].get(side, {}).get(cat, 1.0))

## Los demás granjeros producen en temporada: fuera de ella hay escasez.
func _season_supply(id: String, season: int) -> float:
	for c: Dictionary in Data.crops.values():
		if c["item"] == id: return 1.1 if float(season) in c["seasons"] else 0.7
	return 1.0

func _refill_budgets() -> void:
	for npc: String in Data.npcs:
		if Data.npcs[npc].has("budget"): budgets[npc] = int(float(Data.npcs[npc]["budget"]) * (1.0 + Game.progress.bonus("clientela")))

func to_save() -> Dictionary:
	return {"supply": supply, "demand": demand, "history": history, "sold": sold_total, "earned": earned_total, "event": event, "event_days": event_days, "budgets": budgets}

func from_save(d: Dictionary) -> void:
	# merge: un producto añadido en una versión nueva conserva sus valores iniciales.
	supply.merge(d.get("supply", {}), true)
	demand.merge(d.get("demand", {}), true)
	history.merge(d.get("history", {}), true)
	sold_total.assign(d.get("sold", {}))
	budgets.merge(d.get("budgets", {}), true)
	earned_total = d.get("earned", 0)
	event = d.get("event", "")
	event_days = d.get("event_days", 0)
