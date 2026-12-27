class_name LandSystem
extends GameModule
## Propiedades: quién es dueño, cuánto valen y qué efecto tienen sobre el cultivo.

const NOT_YOURS := "No es tuyo. Cómpralo con el botón amarillo"

var owned: Dictionary[String, bool] = {}
## Índice del mercado inmobiliario; sube y baja un poco cada día.
var price_index := 1.0
## Casillas donde el jugador puso (true) o quitó (false) camino.
var path_edits: Dictionary[Vector2i, bool] = {}
## Piso puesto sobre un camino: casilla -> clave de Data.floors. Sin entrada es camino de tierra.
var floors: Dictionary[Vector2i, String] = {}
## Zona de cada casilla: 0 si no es del rancho; si no, el lugar de la tierra en Data.parcels más uno.
var _zones := PackedByteArray()
var _ids: Array[String] = []
var _tiles: Dictionary[String, Array] = {}
var _size := 0

func _init() -> void:
	_ids.assign(Data.parcels.keys())
	_size = int(Data.config["world_size"])
	_zones.resize(_size * _size)
	var wave := FastNoiseLite.new()
	wave.seed = int(Data.config["seed"]) + 31
	wave.frequency = 0.045
	for id in _ids: _tiles[id] = []
	for y in range(LIMITS.position.y, LIMITS.end.y):
		for x in range(LIMITS.position.x, LIMITS.end.x):
			var id := _shape(x, y, wave)
			if id == "": continue
			_zones[y * _size + x] = _ids.find(id) + 1
			_tiles[id].append(Vector2i(x, y))

const LIMITS := Rect2i(92, 108, 120, 98)
## El río baja por en medio y un brazo cruza el lado este. A la izquierda queda la casa con cuatro tierras;
## a la derecha, las otras cuatro. Las orillas son onduladas para que ninguna quede cuadrada.
func _shape(x: int, y: int, wave: FastNoiseLite) -> String:
	var a := wave.get_noise_1d(y)
	var b := wave.get_noise_1d(y + 700)
	var c := wave.get_noise_1d(x + 1400)
	var d := wave.get_noise_1d(x + 2100)
	if x < 99 + a * 7.0 or x >= 205 + b * 6.0 or y < 117 + c * 7.0 or y >= 201 + d * 3.0: return ""
	if x >= _course(Data.terrain["rivers"][0]["points"], y, 1):
		if y < _course(Data.terrain["rivers"][1]["points"], x, 0): return "p_vega"
		if x > 184.5 + b * 4.0 and y < 174.0 + d * 5.0: return "p_oasis"
		return "p_pradera" if y < 171.5 + d * 5.0 else "p_dorada"
	# Las esquinas se separan más del centro: así la casa no queda en un cuadro perfecto.
	var side := smoothstep(9.0, 19.0, absf(x - 141.0))
	var top := 146.0 + c * lerpf(4.0, 9.0, side) - side * 3.0
	if x < 127.5 + b * 5.0: return "p_sierra" if y < top else "p_oeste"
	return "p_bosque" if y < top else "p_hogar" if y < lerpf(168.0, 174.5, side) + d * lerpf(1.0, 6.0, side) else "p_vecina"

## Por dónde pasa el centro de un río: axis 1 da la x para una y; axis 0, la y para una x.
static func _course(points: Array, at: float, axis: int) -> float:
	for i in points.size() - 1:
		if at <= float(points[i + 1][axis]):
			return lerpf(points[i][1 - axis], points[i + 1][1 - axis], clampf(inverse_lerp(points[i][axis], points[i + 1][axis], at), 0.0, 1.0))
	return points[-1][1 - axis]

func new_game() -> void:
	owned.clear()
	path_edits.clear()
	floors.clear()
	price_index = 1.0
	for id: String in Data.parcels:
		if Data.parcels[id].get("owned", false): owned[id] = true

## El centro cultivable de la tierra: ahí están los bancales ya trazados. La tierra entera es tiles_of(id).
func rect(id: String) -> Rect2i:
	var r: Array = Data.parcels[id]["rect"]
	return Rect2i(r[0], r[1], r[2], r[3])

func info(id: String) -> Dictionary: return Data.parcels[id]
func tiles_of(id: String) -> Array: return _tiles[id]
func area(id: String) -> int: return _tiles[id].size()

func bounds(id: String) -> Rect2i:
	var r := rect(id)
	for t: Vector2i in _tiles[id]: r = r.expand(t).expand(t + Vector2i.ONE)
	return r

func parcel_at(t: Vector2i) -> String:
	if t.x < 0 or t.y < 0 or t.x >= _size or t.y >= _size: return ""
	var k := _zones[t.y * _size + t.x]
	return "" if k == 0 else _ids[k - 1]

## Una tierra se abre cuando ya es tuya alguna de las que la tocan. Mientras tanto nadie entra.
func is_open(id: String) -> bool: return owned.has(id) or Data.parcels[id]["next"].any(func(n: String) -> bool: return owned.has(n))
func is_closed(t: Vector2i) -> bool:
	var id := parcel_at(t)
	return id != "" and not is_open(id)

## Nombres de las tierras que abren esta.
func keys_for(id: String) -> String: return " o ".join(Data.parcels[id]["next"].map(func(n: String) -> String: return Data.parcels[n]["name"]))

## Tierra que se puede comprar en esa casilla, o "".
func for_sale(t: Vector2i) -> String:
	var id := parcel_at(t)
	return id if id != "" and not owned.has(id) and is_open(id) else ""

## Lo que esa tierra ayuda a un cultivo (0.25 = 25% más rápido).
func crop_gift(t: Vector2i, crop: String) -> float:
	var id := parcel_at(t)
	if id == "" or not owned.has(id): return 0.0
	var g: Dictionary = Data.parcels[id].get("gift", {})
	if not g.has("crops"): return 0.0
	return float(g["grow"]) if g["crops"] is String or crop in g["crops"] else 0.0

## Parte de la comida que gastan los animales de un corral ahí.
func feed_gift(t: Vector2i) -> float:
	var id := parcel_at(t)
	return float(Data.parcels[id].get("gift", {}).get("feed", 1.0)) if id != "" else 1.0

func is_owned(t: Vector2i) -> bool:
	return owned.has(parcel_at(t))

## Cada terreno propio viene repartido en bancales de 5 x 4 con pasillos de camino entre ellos.
## El jugador puede cambiar cualquier casilla. En el camino no se cultiva.
func is_path(t: Vector2i) -> bool:
	var id := parcel_at(t)
	if id == "" or not owned.has(id) or Game.farm.tiles.has(t) or Game.herd.tile_at.has(t) or Game.builds.has(t) or Game.builds.under_glass(t): return false
	var on := false
	if path_edits.has(t): on = path_edits[t]
	else:
		if not rect(id).has_point(t): return false
		var p := t - rect(id).position
		on = p.x % 6 == 0 or p.y % 5 == 0
	return on and Game.world.is_arable(t)

## Donde se puede poner o quitar camino.
func can_edit_path(t: Vector2i) -> bool:
	return is_owned(t) and Game.world.is_arable(t) and not Game.farm.tiles.has(t) and not Game.herd.tile_at.has(t) and t != sign_tile(parcel_at(t)) and not Game.world.is_solid(t)

func set_path(t: Vector2i, on: bool) -> bool:
	if not can_edit_path(t) or is_path(t) == on: return false
	path_edits[t] = on
	floors.erase(t)
	Events.path_changed.emit(t)
	return true

## Piso de un camino, o "" si ahí no hay camino.
func floor_at(t: Vector2i) -> String: return floors.get(t, "tierra") if is_path(t) else ""

## Pone un piso y lo cobra. Devuelve por qué no se pudo, o "".
func lay_floor(t: Vector2i, id: String) -> String:
	if not can_edit_path(t) or floor_at(t) == id: return "Ahí no se puede poner piso"
	var f: Dictionary = Data.floors[id]
	var wood := int(f.get("madera", 0))
	if Game.builds.material("madera") < wood: return "Te falta madera"
	if not Game.pay(int(f["money"])): return "No te alcanza: cuesta $%d por casilla" % int(f["money"])
	if wood > 0: Game.builds.spend("madera", wood)
	path_edits[t] = true
	if id == "tierra": floors.erase(t)
	else: floors[t] = id
	Events.path_changed.emit(t)
	return ""

## Tierras que fueron de don Francisco y ya son del jugador.
func recovered() -> int: return Data.parcels.keys().filter(func(id: String) -> bool: return Data.parcels[id].has("francisco") and owned.has(id)).size()

## Talar, segar o picar: solo en lo propio o en una tierra silvestre abierta (bosque y sierra).
func can_clear(t: Vector2i) -> bool:
	var id := parcel_at(t)
	return id != "" and (owned.has(id) or is_open(id) and Data.regions[Data.parcels[id]["region"]].get("wild", false))

func why_not_mine(t: Vector2i) -> String: return "Aquí no se vende terreno" if parcel_at(t) == "" else "Todavía está cerrada" if is_closed(t) else NOT_YOURS
func why_not_clear(t: Vector2i) -> String: return why_not_mine(t) if parcel_at(t) != "" else "Aquí no se puede. Ve al Claro del Bosque"

func sign_tile(id: String) -> Vector2i: return Vector2i(int(Data.parcels[id]["sign"][0]), int(Data.parcels[id]["sign"][1])) if id != "" else Vector2i(-1, -1)

func soil(id: String) -> Dictionary: return Data.soils[info(id)["soil"]]

## Cuánto tarda en secarse la tierra: >1 retiene más.
func water_retention(t: Vector2i) -> float:
	var id := parcel_at(t)
	if id == "": return 1.0
	return float(soil(id)["retention"]) * (0.8 + 0.4 * float(info(id)["water"]))

func price(id: String) -> int: return int(round(float(Data.parcels[id]["price"]) * price_index / 10.0)) * 10

## Tamaño del negocio para los pedidos.
func holdings() -> float: return owned.size()

## Vender deja menos que comprar, pero la tierra trabajada vale más.
func sale_value(id: String) -> int: return int(price(id) * 0.8) + Game.farm.tilled_in(id) * 2

## cost: precio acordado en una subasta; -1 usa el de lista.
func buy(id: String, cost := -1) -> bool:
	if owned.has(id) or cost < 0 and not is_open(id) or not Game.pay(price(id) if cost < 0 else cost): return false
	owned[id] = true
	var fixed := Game.world.fix_bridges()
	Events.land_changed.emit(id)
	Events.deed.emit("buy_land", 1)
	if fixed: Events.toast.emit("¡Puente arreglado! Ya puedes cruzar el río", "construir")
	Events.toast.emit("Recuperaste %s. %s" % [Data.parcels[id]["name"], Data.parcels[id].get("memory", "")], "casa")
	return true

func sell(id: String) -> bool:
	if not owned.has(id) or owned.size() <= 1 or Game.herd.has_corral_on(id) or Game.builds.has_build_on(id): return false
	Game.earn(sale_value(id))
	var mine := Game.farm.tiles_of(id)
	for t: Vector2i in Game.builds.fences.keys():
		if parcel_at(t) == id: Game.builds.set_fence(t, false)
	owned.erase(id)
	for t in mine: Game.farm.untill(t)
	Events.land_changed.emit(id)
	return true

func on_day(_day: int) -> void:
	price_index = clampf(price_index + Game.rng.randf_range(-0.03, 0.034), 0.75, 1.6)

func to_save() -> Dictionary: return {"owned": owned, "index": price_index, "paths": path_edits, "floors": floors}
func from_save(d: Dictionary) -> void:
	if d.has("owned"):
		owned.clear()
		for id: String in d["owned"]:
			if Data.parcels.has(id): owned[id] = true
	price_index = d.get("index", 1.0)
	path_edits.assign(d.get("paths", {}))
	floors.assign(d.get("floors", {}))
