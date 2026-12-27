class_name AuctionHouse
extends GameModule
## Subastas de la plaza cada pocos días: animales de buena raza y un terreno, contra vecinos que pujan.
## La puja en vivo usa segundos reales mientras el reloj del juego está en pausa.

## Segundos sin pujas para cada aviso: a la una, a las dos, vendido.
const CALL := 2.0

## {kind: "animal"|"land", animal | parcel, value, start, result ("" = pendiente)}
var lots: Array[Dictionary] = []
## Animales propios ya presentados en esta subasta.
var shown: Array[int] = []

## Puja en curso; vacío si no hay. No se guarda: salir a media puja pierde el lote.
var live := {}

func _cfg() -> Dictionary: return Data.deals["auction"]
func new_game() -> void:
	live = {}
	shown.clear()
	_new_lots()

func days_until(day := -1) -> int:
	var every := int(_cfg()["every"])
	return every - 1 - (Game.clock.day() if day < 0 else day) % every
func is_open() -> bool: return days_until() == 0 and Game.clock.hour() >= int(_cfg()["open"]) and Game.clock.hour() < int(_cfg()["close"])

func when() -> String:
	var n := days_until()
	if is_open(): return "¡Hoy hay subasta! Abierta hasta las %d:00" % int(_cfg()["close"])
	if n == 0 and Game.clock.hour() < int(_cfg()["open"]): return "La subasta abre hoy a las %d:00" % int(_cfg()["open"])
	if n == 0: n = int(_cfg()["every"])
	return "Próxima subasta: %s" % ("mañana" if n == 1 else "en %d días" % n)

func on_day(day: int) -> void:
	var n := days_until(day)
	if n == int(_cfg()["every"]) - 1:
		shown.clear()
		_new_lots()
	elif n == 0: Events.toast.emit("Hoy hay subasta en la plaza del pueblo", "martillo")

func _new_lots() -> void:
	lots.clear()
	var kinds := Data.animals.keys()
	for i in int(_cfg()["animals"]):
		var a := Game.herd.random_animal(kinds[Game.rng.randi() % kinds.size()], "h" if Game.rng.randf() < 0.6 else "m")
		for k: String in a.genes: a.genes[k] = [Game.rng.randf_range(0.4, 0.85), Game.rng.randf_range(0.4, 0.85)]
		a.weight = a.full_weight() * 0.95
		var v := worth(a)
		lots.append({"kind": "animal", "animal": a.to_dict(), "value": v, "start": _round(v * 0.5), "result": ""})
	var free := Data.parcels.keys().filter(func(id: String) -> bool: return not Game.land.owned.has(id))
	if not free.is_empty():
		var id: String = free[Game.rng.randi() % free.size()]
		lots.append({"kind": "land", "parcel": id, "value": Game.land.price(id), "start": _round(Game.land.price(id) * 0.5), "result": ""})

## En la subasta se paga más por los buenos genes que con el ganadero.
static func worth(a: Animal) -> int:
	var g := 0.0
	for k: String in a.genes: g += a.gene(k) / a.genes.size()
	return maxi(5, int(a.value() * (1.0 + maxf(0.0, g - 0.5) * 0.8)))

static func _round(v: float) -> int: return maxi(5, roundi(v / 5.0) * 5)

## Por qué no puede pujar por este lote, o "".
func why_not(i: int) -> String:
	var l := lots[i]
	if l["result"] != "": return l["result"]
	if l["kind"] == "land" and Game.land.owned.has(l["parcel"]): return "Ya es tuyo"
	if not is_open(): return "Todavía no empieza"
	if l["kind"] == "animal" and Game.herd.corral_for(l["animal"]["species"]) < 0: return "Necesitas un corral vacío o de %s" % str(Data.animals[l["animal"]["species"]]["name"]).to_lower()
	if Game.money < int(l["start"]): return "No te alcanza"
	return ""

func start(i: int) -> bool:
	if not live.is_empty() or why_not(i) != "": return false
	var l := lots[i]
	l["result"] = "Te fuiste a media puja"
	# El rival más fuerte ronda el valor real: ganar nunca es un regalo para revender.
	var top := Game.rng.randf_range(1.08, 1.4) if l["kind"] == "animal" else Game.rng.randf_range(0.84, 1.12)
	_open(l, float(l["value"]), int(l["start"]), [top, top * Game.rng.randf_range(0.75, 0.97), top * Game.rng.randf_range(0.6, 0.9)])
	return true

func why_not_show(a: Animal) -> String:
	if a.id in shown: return "Ya se presentó"
	if not is_open(): return "Todavía no empieza"
	if shown.size() >= int(_cfg()["own_per_day"]): return "Máximo %d por subasta" % int(_cfg()["own_per_day"])
	if a.sick or not a.is_adult(): return "Solo adultos sin enfermedad"
	return ""

## Presenta un animal propio: pujan solo los vecinos y al final el jugador decide.
func show_own(a: Animal) -> bool:
	if not live.is_empty() or why_not_show(a) != "": return false
	shown.append(a.id)
	var v := worth(a)
	var tops: Array = []
	for i in 3: tops.append(Game.rng.randf_range(0.8, 1.3))
	_open({"kind": "own", "id": a.id, "animal": a.to_dict(), "value": v, "result": ""}, v, _round(v * 0.5), tops)
	return true

func _open(l: Dictionary, value: float, first: int, tops: Array) -> void:
	var names: Array = _cfg()["rivals"].duplicate()
	var rivals: Array[Dictionary] = []
	for t: float in tops: rivals.append({"npc": names.pop_at(Game.rng.randi() % names.size()), "max": int(value * t), "bid": 0})
	live = {"lot": l, "price": 0, "first": first, "step": _round(first * 0.12), "leader": "", "rivals": rivals, "quiet": 0.0, "think": 1.2, "over": false}

func next_bid() -> int: return live["first"] if live["price"] == 0 else live["price"] + live["step"]
func can_bid() -> bool: return not live.is_empty() and not live["over"] and live["lot"]["kind"] != "own" and live["leader"] != "tu" and Game.money >= next_bid()

func bid() -> bool:
	if not can_bid(): return false
	_take("tu")
	Events.deed.emit("bid", 1)
	return true

func _take(who: String) -> void:
	live["price"] = next_bid()
	live["leader"] = who
	live["quiet"] = 0.0
	live["think"] = Game.rng.randf_range(0.8, 2.6)
	for r: Dictionary in live["rivals"]:
		if r["npc"] == who: r["bid"] = live["price"]

## 0 nada, 1 a la una, 2 a las dos.
func call_count() -> int: return clampi(int(live["quiet"] / CALL), 0, 2)

## Avanza la puja. Devuelve quién acaba de pujar, "fin" al cerrar o "".
func tick(delta: float) -> String:
	if live.is_empty() or live["over"]: return ""
	live["quiet"] += delta
	live["think"] -= delta
	if live["think"] <= 0.0:
		live["think"] = Game.rng.randf_range(0.8, 2.6)
		var ready: Array = live["rivals"].filter(func(r: Dictionary) -> bool: return r["npc"] != live["leader"] and r["max"] >= next_bid())
		if not ready.is_empty():
			var who: String = ready[Game.rng.randi() % ready.size()]["npc"]
			_take(who)
			return who
	if live["quiet"] >= CALL * 3.0:
		live["over"] = true
		if live["lot"]["kind"] != "own": _settle()
		return "fin"
	return ""

func _settle() -> void:
	var l: Dictionary = live["lot"]
	if live["leader"] != "tu":
		l["result"] = "Se lo llevó %s por $%d" % [Data.npcs[live["leader"]]["name"], live["price"]] if live["leader"] != "" else "Nadie pujó"
		return
	var ok := false
	if l["kind"] == "land": ok = Game.land.buy(l["parcel"], live["price"])
	elif Game.herd.corral_for(l["animal"]["species"]) >= 0 and Game.pay(live["price"]):
		Game.herd.adopt(Animal.from_dict(l["animal"].duplicate(true)))
		ok = true
	l["result"] = "¡Lo ganaste por $%d!" % live["price"] if ok else "No se pudo cerrar la compra"

## Cierra la puja de un animal propio: venderlo por lo ofrecido o quedárselo.
func finish_own(sell: bool) -> int:
	if live.is_empty() or live["lot"]["kind"] != "own" or not live["over"]: return 0
	var price: int = live["price"]
	var id: int = live["lot"]["id"]
	live = {}
	if not sell or price <= 0 or not Game.herd.animals.has(id): return 0
	Game.herd.animals.erase(id)
	Game.earn(price)
	Events.herd_changed.emit()
	return price

func leave() -> void: live = {}

func to_save() -> Dictionary: return {"lots": lots, "shown": shown}
func from_save(d: Dictionary) -> void:
	if d.is_empty():
		new_game()
		return
	live = {}
	lots.assign(d["lots"].duplicate(true))
	shown.assign(d["shown"])
