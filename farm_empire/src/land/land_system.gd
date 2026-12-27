class_name LandSystem
extends GameModule
## Propiedades: quién es dueño, cuánto valen y qué efecto tienen sobre el cultivo.

## Tamaño de una ampliación: dos bancales por dos, con sus pasillos.
const PLOT := Vector2i(12, 10)
## Cuánto sube el precio con cada ampliación comprada.
const PLOT_GROWTH := 1.08

const NOT_YOURS := "No es tuyo. Cómpralo con el botón amarillo"

var owned: Dictionary[String, bool] = {}
## Índice del mercado inmobiliario; sube y baja un poco cada día.
var price_index := 1.0
## Casillas donde el jugador puso (true) o quitó (false) camino.
var path_edits: Dictionary[Vector2i, bool] = {}
## Piso puesto sobre un camino: casilla -> clave de Data.floors. Sin entrada es camino de tierra.
var floors: Dictionary[Vector2i, String] = {}
## Ampliaciones compradas junto a lo propio: id -> lo que costó. El mundo se reparte en cuadros de PLOT
## casillas; una ampliación es lo que queda libre de su cuadro, así que rellena también las franjas entre terrenos.
var plots: Dictionary[String, int] = {}
var _cells: Dictionary[Vector2i, String] = {}
## Cuadro -> casillas que se comprarían (vacío = no está en venta). Se vacía al cambiar las propiedades.
var _free: Dictionary[Vector2i, Array] = {}
var _last := ""
var _rects: Dictionary[String, Rect2i] = {}
## Cuadro de 16 -> terrenos con nombre que lo tocan, para no revisar todos en cada consulta.
var _near: Dictionary[Vector2i, Array] = {}

func _init() -> void:
	for id: String in Data.parcels:
		var r: Array = Data.parcels[id]["rect"]
		_rects[id] = Rect2i(r[0], r[1], r[2], r[3])
		for y in range(int(r[1]) >> 4, (int(r[1]) + int(r[3]) - 1 >> 4) + 1):
			for x in range(int(r[0]) >> 4, (int(r[0]) + int(r[2]) - 1 >> 4) + 1): _near.get_or_add(Vector2i(x, y), []).append(id)

func new_game() -> void:
	owned.clear()
	path_edits.clear()
	floors.clear()
	plots.clear()
	_index()
	price_index = 1.0
	for id: String in Data.parcels:
		if Data.parcels[id].get("owned", false): owned[id] = true

func rect(id: String) -> Rect2i: return _rects[id] if _rects.has(id) else Rect2i(_cell_of(id) * PLOT, PLOT)

static func _cell_of(id: String) -> Vector2i:
	var p := id.split("_")
	return Vector2i(int(p[1]), int(p[2]))
static func plot_cell(t: Vector2i) -> Vector2i: return Vector2i(floori(float(t.x) / PLOT.x), floori(float(t.y) / PLOT.y))
static func plot_id(cell: Vector2i) -> String: return "x_%d_%d" % [cell.x, cell.y]
static func is_plot(id: String) -> bool: return id.begins_with("x_")

func _index() -> void:
	_cells.clear()
	_free.clear()
	for id: String in plots: _cells[_cell_of(id)] = id

## Datos del terreno: los de la lista o, en una ampliación, los de su región.
func info(id: String) -> Dictionary:
	if Data.parcels.has(id): return Data.parcels[id]
	var region: Dictionary = Data.regions[Game.world.region_at(rect(id).get_center())]
	var out: Dictionary = region["land"].duplicate()
	out["name"] = "Ampliación en " + str(region["name"])
	return out

## Casillas que forman una ampliación: su cuadro menos los terrenos con nombre.
func plot_tiles(id: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := rect(id)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if _named_at(Vector2i(x, y)) == "" and Game.world.in_bounds(Vector2i(x, y)): out.append(Vector2i(x, y))
	return out

func _for_sale(cell: Vector2i) -> Array:
	if _free.has(cell): return _free[cell]
	var tiles: Array = []
	if not _cells.has(cell):
		tiles = plot_tiles(plot_id(cell))
		var useful := 0
		var touches := false
		for t: Vector2i in tiles:
			# El pueblo, los edificios y los puestos no se venden.
			if Game.world.structure_at.has(t) or Game.world.feature(t) == WorldMap.F.PAVE:
				useful = -999
				break
			useful += int(Game.world.is_arable(t))
			for d: Vector2i in WorldView.NEIGHBORS: touches = touches or is_owned(t + d)
		for n: Dictionary in Data.npcs.values():
			if not n.has("story") and plot_cell(Vector2i(int(n["at"][0]), int(n["at"][1]))) == cell: useful = -999
		if useful < 8 or not touches: tiles = []
	_free[cell] = tiles
	return tiles

## Ampliación que se puede comprar en esa casilla, o "".
func plot_for_sale(t: Vector2i) -> String:
	if not Game.world.in_bounds(t) or parcel_at(t) != "": return ""
	var cell := plot_cell(t)
	return "" if _for_sale(cell).is_empty() else plot_id(cell)

## Terreno en esa casilla. Una ampliación solo cuenta cuando ya es del jugador.
func parcel_at(t: Vector2i) -> String:
	var id := _named_at(t)
	return id if id != "" or _cells.is_empty() else _cells.get(plot_cell(t), "")

func _named_at(t: Vector2i) -> String:
	# Las consultas vienen agrupadas: casi siempre es la misma parcela que la anterior.
	if _last != "" and _rects[_last].has_point(t): return _last
	for id: String in _near.get(Vector2i(t.x >> 4, t.y >> 4), []):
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
	if id == "" or not owned.has(id) or Game.farm.tiles.has(t) or Game.herd.tile_at.has(t) or Game.builds.has(t) or Game.builds.under_glass(t): return false
	var on := false
	if path_edits.has(t): on = path_edits[t]
	else:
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

## Talar, segar o picar: solo en lo propio o en zona silvestre (bosque y sierra) que nadie vende.
func can_clear(t: Vector2i) -> bool:
	var id := parcel_at(t)
	return owned.has(id) if id != "" else Data.regions[Game.world.region_at(t)].get("wild", false)

func why_not_mine(t: Vector2i) -> String: return NOT_YOURS if parcel_at(t) != "" or plot_for_sale(t) != "" else "Aquí no se vende terreno"

func why_not_clear(t: Vector2i) -> String:
	return NOT_YOURS if parcel_at(t) != "" or plot_for_sale(t) != "" else "Aquí no se puede. Ve al Bosque o a la Sierra"

## El letrero queda en el borde más cercano al pueblo.
func sign_tile(id: String) -> Vector2i:
	if is_plot(id): return Vector2i(-1, -1)
	var r := _rects[id]
	var c := Vector2i(128, 128) if r.position.x < 230 and r.position.y < 230 else Vector2i(300, 240)
	return Vector2i(clampi(c.x, r.position.x, r.end.x - 1), clampi(c.y, r.position.y, r.end.y - 1))

func soil(id: String) -> Dictionary: return Data.soils[info(id)["soil"]]

## Cuánto tarda en secarse la tierra: >1 retiene más.
func water_retention(t: Vector2i) -> float:
	var id := parcel_at(t)
	if id == "": return 1.0
	return float(soil(id)["retention"]) * (0.8 + 0.4 * float(info(id)["water"]))

func price(id: String) -> int:
	var p := info(id)
	var area := _rects[id].get_area() if _rects.has(id) else plot_tiles(id).size()
	var per_tile := 3.0 * (0.4 + 1.2 * float(p["fertility"])) * (0.7 + 0.5 * float(p["water"])) * (0.6 + 0.5 * float(p["access"])) * float(soil(id)["value"])
	if is_plot(id): return maxi(60, int(round(area * per_tile * 1.5 * price_index * pow(PLOT_GROWTH, plots.size()) / 10.0)) * 10)
	return int(round(area * per_tile * price_index / 10.0)) * 10

## Tamaño del negocio para los pedidos: una ampliación cuenta como un tercio de terreno.
func holdings() -> float: return owned.size() - plots.size() + plots.size() / 3.0

## Vender deja menos que comprar, pero la tierra trabajada vale más.
func sale_value(id: String) -> int:
	return int((plots[id] if plots.has(id) else price(id)) * 0.8) + Game.farm.tilled_in(id) * 2

## cost: precio acordado en una subasta; -1 usa el de lista.
func buy(id: String, cost := -1) -> bool:
	if cost < 0: cost = price(id)
	if owned.has(id) or (is_plot(id) and _for_sale(_cell_of(id)).is_empty()) or not Game.pay(cost): return false
	owned[id] = true
	if is_plot(id): plots[id] = cost
	_index()
	Events.land_changed.emit(id)
	Events.deed.emit("buy_land", 1)
	if Data.parcels.has(id) and Data.parcels[id].has("memory"): Events.toast.emit("Recuperaste %s. %s" % [Data.parcels[id]["name"], Data.parcels[id]["memory"]], "casa")
	return true

func sell(id: String) -> bool:
	if not owned.has(id) or owned.size() <= 1 or Game.herd.has_corral_on(id) or Game.builds.has_build_on(id): return false
	Game.earn(sale_value(id))
	var mine := Game.farm.tiles_of(id)
	for t: Vector2i in Game.builds.fences.keys():
		if parcel_at(t) == id: Game.builds.set_fence(t, false)
	owned.erase(id)
	plots.erase(id)
	_index()
	for t in mine: Game.farm.untill(t)
	Events.land_changed.emit(id)
	return true

func on_day(_day: int) -> void:
	price_index = clampf(price_index + Game.rng.randf_range(-0.03, 0.034), 0.75, 1.6)

func to_save() -> Dictionary: return {"owned": owned, "index": price_index, "paths": path_edits, "floors": floors, "plots": plots}
func from_save(d: Dictionary) -> void:
	owned.assign(d.get("owned", owned))
	price_index = d.get("index", 1.0)
	path_edits.assign(d.get("paths", {}))
	floors.assign(d.get("floors", {}))
	plots.assign(d.get("plots", {}))
	_index()
