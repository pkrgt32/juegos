class_name LandSystem
extends GameModule
## Propiedades: quién es dueño, cuánto valen y qué efecto tienen sobre el cultivo.

var owned: Dictionary[String, bool] = {}
## Índice del mercado inmobiliario; sube y baja un poco cada día.
var price_index := 1.0
## Casillas donde el jugador puso (true) o quitó (false) camino.
var path_edits: Dictionary[Vector2i, bool] = {}
var _last := ""
var _rects: Dictionary[String, Rect2i] = {}

func _init() -> void:
	for id: String in Data.parcels:
		var r: Array = Data.parcels[id]["rect"]
		_rects[id] = Rect2i(r[0], r[1], r[2], r[3])

func new_game() -> void:
	owned.clear()
	path_edits.clear()
	price_index = 1.0
	for id: String in Data.parcels:
		if Data.parcels[id].get("owned", false): owned[id] = true

func rect(id: String) -> Rect2i: return _rects[id]

func parcel_at(t: Vector2i) -> String:
	# Las consultas vienen agrupadas: casi siempre es la misma parcela que la anterior.
	if _last != "" and _rects[_last].has_point(t): return _last
	for id: String in _rects:
		if _rects[id].has_point(t):
			_last = id
			return id
	return ""

func is_owned(t: Vector2i) -> bool:
	return owned.has(parcel_at(t))

## Cada terreno propio viene repartido en bancales de 5 x 4 con pasillos de camino entre ellos.
## El jugador puede cambiar cualquier casilla. En el camino no se cultiva.
func is_path(t: Vector2i) -> bool:
	var id := parcel_at(t)
	if id == "" or not owned.has(id) or Game.farm.tiles.has(t) or Game.herd.tile_at.has(t): return false
	var on := false
	if path_edits.has(t): on = path_edits[t]
	else:
		var p := t - _rects[id].position
		on = p.x % 6 == 0 or p.y % 5 == 0
	return on and Game.world.is_arable(t)

## Donde se puede poner o quitar camino.
func can_edit_path(t: Vector2i) -> bool:
	return is_owned(t) and Game.world.is_arable(t) and not Game.farm.tiles.has(t) and not Game.herd.tile_at.has(t) and t != sign_tile(parcel_at(t)) and not Game.world.is_solid(t)

func set_path(t: Vector2i, on: bool) -> bool:
	if not can_edit_path(t) or is_path(t) == on: return false
	path_edits[t] = on
	Events.path_changed.emit(t)
	return true

## Talar, segar o picar: solo en lo propio o en zona silvestre (bosque y sierra) que nadie vende.
func can_clear(t: Vector2i) -> bool:
	var id := parcel_at(t)
	return owned.has(id) if id != "" else Data.regions[Game.world.region_at(t)].get("wild", false)

func why_not_clear(t: Vector2i) -> String:
	return "Este terreno no es tuyo: cómpralo para limpiarlo" if parcel_at(t) != "" else "Aquí no se puede. Ve al Bosque o a la Sierra"

## El letrero queda en el borde más cercano al pueblo.
func sign_tile(id: String) -> Vector2i:
	var r := _rects[id]
	var c := Vector2i(Data.config["world_size"] / 2, Data.config["world_size"] / 2)
	return Vector2i(clampi(c.x, r.position.x, r.end.x - 1), clampi(c.y, r.position.y, r.end.y - 1))

func soil(id: String) -> Dictionary: return Data.soils[Data.parcels[id]["soil"]]

## Cuánto tarda en secarse la tierra: >1 retiene más.
func water_retention(t: Vector2i) -> float:
	var id := parcel_at(t)
	if id == "": return 1.0
	return float(soil(id)["retention"]) * (0.8 + 0.4 * float(Data.parcels[id]["water"]))

func price(id: String) -> int:
	var p: Dictionary = Data.parcels[id]
	var area := _rects[id].get_area()
	var per_tile := 3.0 * (0.4 + 1.2 * float(p["fertility"])) * (0.7 + 0.5 * float(p["water"])) * (0.6 + 0.5 * float(p["access"])) * float(soil(id)["value"])
	return int(round(area * per_tile * price_index / 10.0)) * 10

## Vender deja menos que comprar, pero la tierra trabajada vale más.
func sale_value(id: String) -> int:
	return int(price(id) * 0.8) + Game.farm.tilled_in(_rects[id]) * 2

## cost: precio acordado en una subasta; -1 usa el de lista.
func buy(id: String, cost := -1) -> bool:
	if owned.has(id) or not Game.pay(price(id) if cost < 0 else cost): return false
	owned[id] = true
	Events.land_changed.emit(id)
	Events.deed.emit("buy_land", 1)
	return true

func sell(id: String) -> bool:
	if not owned.has(id) or owned.size() <= 1 or Game.herd.has_corral_in(_rects[id]): return false
	Game.earn(sale_value(id))
	owned.erase(id)
	Game.farm.clear_rect(_rects[id])
	Events.land_changed.emit(id)
	return true

func on_day(_day: int) -> void:
	price_index = clampf(price_index + Game.rng.randf_range(-0.03, 0.034), 0.75, 1.6)

func to_save() -> Dictionary: return {"owned": owned, "index": price_index, "paths": path_edits}
func from_save(d: Dictionary) -> void:
	owned.assign(d.get("owned", owned))
	price_index = d.get("index", 1.0)
	path_edits.assign(d.get("paths", {}))
