class_name MapUpdate
extends RefCounted
## Pasa una partida del mapa anterior al de dos mapas. Lo que sigue cayendo en tierra propia se queda donde
## estaba; lo demás se cambia de lugar y, si no cabe, se paga. Antes se guarda una copia del archivo.

const VERSION := 2
const COPY := ".mapa1"
## Lo que se devuelve por los terrenos que ya no existen.
const GONE := {"p_valle": 4000, "p_costa": 2500, "p_sanisidro": 2600, "p_llanos": 3200, "p_sur": 3300}
const WOOD_PRICE := 6

static func run(old: Dictionary) -> String:
	if FileAccess.file_exists(Game.save_path): DirAccess.copy_absolute(Game.save_path, Game.save_path + COPY)
	var paid := 0
	var land: Dictionary = old.get("land", {})
	for id: String in land.get("owned", {}): paid += int(GONE.get(id, 0))
	for id: String in land.get("plots", {}): paid += int(land["plots"][id])
	if Game.land.owned.is_empty(): Game.land.owned["p_hogar"] = true
	paid += _crops()
	_trees_and_paths()
	paid += _corrals()
	paid += _buildings()
	for t: Vector2i in Game.builds.fences.keys():
		if _fits(t): _clean(t)
		else:
			Game.builds.fences.erase(t)
			paid += WOOD_PRICE
	Game.builds._index()
	for t: Vector2i in Game.world.removed.keys():
		if not Game.land.is_owned(t): Game.world.removed.erase(t)
	for id: String in Game.world.visited_regions.keys():
		if not Data.regions.has(id): Game.world.visited_regions.erase(id)
	if Game.machines.level > 0 and Actor.blocked(Game.machines.at): Game.machines.at = Game.machines._parking()
	var start := Vector2(Data.config["player_start"][0], Data.config["player_start"][1])
	Game.player_tile = start if not Actor.blocked(start) else Game.machines._parking()
	Game.auction.new_game()
	Game._cash += paid
	return "¡Mapa nuevo! Tu rancho sigue contigo" + (". Te pagaron %s por lo que ya no cabía" % UiKit.money(paid) if paid > 0 else "")

static func _fits(t: Vector2i) -> bool: return Game.land.is_owned(t) and Game.world.is_arable(t) and t != Game.land.sign_tile(Game.land.parcel_at(t))
static func _clean(t: Vector2i) -> void: Game.world.removed[t] = Game.clock.absolute_hour()

static func _crops() -> int:
	var paid := 0
	for t: Vector2i in Game.farm.tiles.keys():
		if _fits(t):
			_clean(t)
			continue
		var ft := Game.farm.tiles[t]
		if ft.crop != "" and not ft.is_dead(): paid += int(Data.items[Data.crops[ft.crop]["item"]]["price"]) * int(Data.crops[ft.crop]["yield"][0])
		Game.farm.tiles.erase(t)
	for t: Vector2i in Game.farm.fallow.keys():
		if not _fits(t): Game.farm.fallow.erase(t)
	return paid

static func _trees_and_paths() -> void:
	for t: Vector2i in Game.world.planted.keys():
		if not _fits(t): Game.world.planted.erase(t)
	for d: Dictionary in [Game.land.path_edits, Game.land.floors]:
		for t: Vector2i in d.keys():
			if _fits(t): _clean(t)
			else: d.erase(t)

static func _corrals() -> int:
	var paid := 0
	var h := Game.herd
	for i in h.corrals.size():
		if h.corrals[i] == null: continue
		var r := h.rect(i)
		var gate: Array = h.corrals[i]["gate"]
		if _all_fit(r): continue
		var to := _spot(func(c: Vector2i) -> bool: return _all_fit(HerdSystem.footprint(c)) and h.why_not_place(c, gate, i) == "")
		if to.x >= 0:
			h._settle(i, to, gate)
			continue
		for a in h.members(i):
			paid += h.sale_value(a)
			h.animals.erase(a.id)
		h.corrals[i] = null
		if Game.inventory.add("kit_corral", 1) > 0: paid += int(Data.items["kit_corral"]["price"])
	h._index_tiles()
	return paid

static func _buildings() -> int:
	var paid := 0
	var b := Game.builds
	for i in b.list.size():
		if b.list[i] == null: continue
		var type: String = b.list[i]["type"]
		if _all_fit(b.rect(i)): continue
		var to := _spot(func(c: Vector2i) -> bool: return b.why_not_place(type, c, i) == "")
		if to.x >= 0:
			b.list[i]["at"] = b.footprint(type, to).position
			b._settle(i)
			continue
		for k in int(b.list[i]["level"]) + int(b.list[i]["left"] > 0):
			var cost: Dictionary = b.info(i)["levels"][k]
			paid += int(cost["money"]) + int(cost["madera"]) * WOOD_PRICE
		b.list[i] = null
		b._index()
	b._index()
	return paid

## Todo cae en tierra propia: se limpia lo silvestre que haya nacido debajo.
static func _all_fit(r: Rect2i) -> bool:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if not _fits(Vector2i(x, y)): return false
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x): _clean(Vector2i(x, y))
	return true

## La casilla libre más cercana a la casa, dentro de lo propio.
static func _spot(ok: Callable) -> Vector2i:
	var home := Game.land.rect("p_hogar").get_center()
	var tiles: Array[Vector2i] = []
	for id: String in Game.land.owned: tiles.append_array(Game.land.tiles_of(id))
	tiles.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.distance_squared_to(home) < b.distance_squared_to(home))
	for t in tiles:
		if ok.call(t): return t
	return Vector2i(-1, -1)
