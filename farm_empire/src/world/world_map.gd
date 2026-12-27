class_name WorldMap
extends GameModule
## Consulta del mundo: qué hay en cada casilla. El terreno sale de los datos y la semilla,
## así que no se guarda ni se carga entero; solo se guardan los cambios del jugador.

enum T { GRASS, MEADOW, FOREST, HIGHLAND, FERTILE, ROAD, SAND, ROCK, SNOW, PAVE, BRIDGE, WATER, ASPHALT, GRAVEL, STONE, BRICK, WOOD, CEMENT }
enum F { NONE, ROAD, WATER, BRIDGE, PAVE, ASPHALT }
const GROUND_IDS := {"grass": T.GRASS, "meadow": T.MEADOW, "forest": T.FOREST, "highland": T.HIGHLAND, "fertile": T.FERTILE}
const NATURAL: Array[int] = [T.GRASS, T.MEADOW, T.FOREST, T.HIGHLAND, T.FERTILE]

var size := 320
var chunk_size := 16
var seed_value := 1
## Casilla -> hora absoluta en la que se quitó el objeto natural.
var removed: Dictionary[Vector2i, int] = {}
## Árbol sembrado por el jugador: casilla -> {"id": árbol adulto, "age": horas}.
var planted: Dictionary[Vector2i, Dictionary] = {}
var visited_regions: Dictionary[String, bool] = {}
## Rancho recién comprado: el terreno de la casa está lleno de maleza y tablas. Solo en partidas nuevas.
var ruined := false
## Casilla -> índice en Data.structures.
var structure_at: Dictionary[Vector2i, int] = {}

var _features := PackedByteArray()
## Puentes entre dos tierras: {"links": [tierra, tierra], "tiles": casillas sobre el agua}. Las del centro (_gap) están caídas.
var bridges: Array[Dictionary] = []
## Puentes ya arreglados. Un puente arreglado no se vuelve a caer.
var fixed: Dictionary[int, bool] = {}
var _gap: Dictionary[Vector2i, int] = {}
var _town := Rect2i()
var _warp := FastNoiseLite.new()
var _detail := FastNoiseLite.new()
var _regrow := 0

func _init() -> void:
	size = int(Data.config["world_size"])
	chunk_size = int(Data.config["chunk_size"])
	seed_value = int(Data.config["seed"])
	_regrow = int(Data.config["tree_regrow_days"]) * 24
	_warp.seed = seed_value
	_warp.frequency = 0.03
	_detail.seed = seed_value + 9
	_detail.frequency = 0.09
	var r: Array = Data.terrain["town"]
	_town = Rect2i(r[0], r[1], r[2], r[3])
	_features.resize(size * size)
	_stamp_features()
	for i in Data.structures.size():
		var s: Array = Data.structures[i]
		var n := int(Data.structure_types[s[0]]["size"])
		for y in n:
			for x in n: structure_at[Vector2i(int(s[1]) + x, int(s[2]) + y)] = i

func new_game() -> void:
	removed.clear()
	planted.clear()
	visited_regions.clear()
	ruined = true
	fixed.clear()

# --- consultas ---

func in_bounds(t: Vector2i) -> bool:
	return t.x >= 0 and t.y >= 0 and t.x < size and t.y < size

func chunk_of(t: Vector2i) -> Vector2i:
	return Vector2i(floori(float(t.x) / chunk_size), floori(float(t.y) / chunk_size))

func feature(t: Vector2i) -> int:
	if not in_bounds(t): return F.NONE
	var f := _features[t.y * size + t.x]
	return F.WATER if f == F.BRIDGE and _gap.has(t) and not fixed.has(_gap[t]) else f

## Arregla los puentes que ya unen dos tierras propias. Devuelve si arregló alguno.
func fix_bridges() -> bool:
	var any := false
	for i in bridges.size():
		if fixed.has(i) or not bridges[i]["links"].all(func(id: String) -> bool: return Game.land.owned.has(id)): continue
		fixed[i] = true
		any = true
	return any

## Tierra que se gana al arreglar ese puente, o "" si ya está bien o todavía no se puede.
func bridge_offer(i: int) -> String:
	if fixed.has(i): return ""
	var other: Array = bridges[i]["links"].filter(func(id: String) -> bool: return not Game.land.owned.has(id))
	return other[0] if other.size() == 1 and Game.land.is_open(other[0]) else ""

## Entrada del puente por el lado que ya es tuyo.
func bridge_head(i: int) -> Vector2i:
	var ends: Array = [bridges[i]["tiles"][0], bridges[i]["tiles"][-1]]
	return ends[0] if Game.land.owned.has(Game.land.parcel_at(ends[0])) else ends[1]

func bridge_area(i: int) -> Rect2i:
	var r := Rect2i(bridges[i]["tiles"][0], Vector2i.ONE)
	for t: Vector2i in bridges[i]["tiles"]: r = r.merge(Rect2i(t, Vector2i.ONE))
	return r

## El mundo son dos mapas separados por monte cerrado: se pasa de uno a otro por la carretera.
enum Area { NONE, RANCH, TOWN }
const VERGE := Rect2i(97, 198, 112, 11)

func area(t: Vector2i) -> int:
	if Game.land.parcel_at(t) != "" or VERGE.has_point(t): return Area.RANCH
	if t.x > _town.position.x - 6 and t.x < _town.end.x + 6:
		var n := _warp.get_noise_2d(t.x * 1.5, t.y * 1.5) * 5.0
		if _town.has_point(Vector2i(t.x + int(n), t.y + int(n * 0.6))) or _town.grow(-4).has_point(t): return Area.TOWN
	return Area.NONE

## Punto de llegada de cada mapa, junto a su letrero.
func gateway(a: int) -> Vector2:
	var p: Array = Data.terrain["travel"]["pueblo" if a == Area.TOWN else "rancho"]
	return Vector2(p[0], p[1])

func region_at(t: Vector2i) -> String:
	var id: String = Game.land.parcel_at(t)
	if id != "": return Data.parcels[id]["region"]
	return "pueblo" if area(t) == Area.TOWN else "monte"

func terrain(t: Vector2i) -> int:
	match feature(t):
		F.ROAD: return T.ROAD
		F.WATER: return T.WATER
		F.BRIDGE: return T.BRIDGE
		F.PAVE: return T.PAVE
		F.ASPHALT: return T.ASPHALT
	var n := _detail.get_noise_2d(t.x, t.y)
	if n > -0.15:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if feature(t + d) == F.WATER: return T.SAND
	var id := region_at(t)
	if id == "montana":
		if n > 0.28: return T.ROCK
	return GROUND_IDS[Data.regions[id]["ground"]]

func is_wet(t: Vector2i) -> bool: return feature(t) in [F.WATER, F.BRIDGE]

## Suelo firme: se camina más rápido.
func is_firm(t: Vector2i) -> bool:
	return feature(t) in [F.ASPHALT, F.PAVE] or Game.land.floors.has(t) and Game.land.is_path(t)

## Tipo de objeto natural en la casilla, o "" si está libre.
func object_at(t: Vector2i) -> String:
	if planted.has(t): return _stage(planted[t]["id"], planted[t]["age"])
	if removed.has(t) or not in_bounds(t): return ""
	var id := natural_object(t)
	return "" if id != "" and Data.objects[id].get("soft", false) and Game.land.is_path(t) else id

## Brote, joven o ya adulto, según su edad en horas.
static func _stage(id: String, age: int) -> String:
	var k := float(age) / (float(Data.objects[id]["grow_days"]) * 24.0)
	return id if k >= 1.0 else "young_%s_%d" % [id, int(k >= 0.4)]

func is_growing(t: Vector2i) -> bool: return planted.has(t) and object_at(t) != planted[t]["id"]
func grow_left(t: Vector2i) -> int: return int(Data.objects[planted[t]["id"]]["grow_days"]) * 24 - int(planted[t]["age"])

## Entre árbol y árbol queda una casilla libre por cada lado.
func tree_near(t: Vector2i) -> bool:
	for y in range(-1, 2):
		for x in range(-1, 2):
			var q := t + Vector2i(x, y)
			if q == t: continue
			if planted.has(q): return true
			var o := object_at(q)
			if o != "" and Data.objects[o].get("tool", "") == "hacha" and Data.objects[o].get("solid", false): return true
			var ft := Game.farm.get_tile(q)
			if ft != null and ft.crop != "" and Data.crops[ft.crop].get("tree", false): return true
	return false

func why_not_plant(t: Vector2i) -> String:
	if not Game.land.is_owned(t): return Game.land.why_not_mine(t)
	if planted.has(t): return "Aquí ya hay un árbol"
	if Game.land.is_path(t): return "Esto es camino: siembra el árbol en el pasto"
	var no := Game.builds.why_not_tile(t)
	if no != "": return no
	if Game.builds.blocks_gate(t): return "Taparía la puerta del corral"
	return "Deja una casilla libre entre un árbol y otro" if tree_near(t) else ""

func plant_tree(t: Vector2i, id: String) -> bool:
	if why_not_plant(t) != "": return false
	removed[t] = Game.clock.absolute_hour()
	planted[t] = {"id": id, "age": 0}
	Events.deed.emit("plant_tree", 1)
	Events.object_changed.emit(t)
	return true

func grow(t: Vector2i, hours: int) -> void:
	var p := planted[t]
	var before := object_at(t)
	var after := _stage(p["id"], int(p["age"]) + hours)
	# No se vuelve macizo con el jugador encima.
	if after != before and Data.objects[after].get("solid", false) and Vector2(t).distance_to(Game.player_tile - Vector2(0.5, 0.5)) < 1.0: return
	p["age"] = mini(int(p["age"]) + hours, int(Data.objects[p["id"]]["grow_days"]) * 24)
	if after != before: Events.object_changed.emit(t)

func on_hour(_hour: int) -> void:
	for t: Vector2i in planted: grow(t, 1)

func natural_object(t: Vector2i) -> String:
	if structure_at.has(t): return ""
	var f := feature(t)
	var r := roll(t, 1)
	if f == F.WATER: return "lily" if r < 0.015 else ""
	if f != F.NONE: return ""
	if VERGE.has_point(t) and Game.land.parcel_at(t) == "": return "tallgrass" if r < 0.1 else ""
	var density := 1.0
	var parcel: String = Game.land.parcel_at(t)
	# El centro de cada tierra viene más despejado; la orilla es silvestre.
	if Data.parcels.has(parcel):
		density = 0.25 if Data.parcels[parcel].get("clear", false) else 0.6 if Game.land.rect(parcel).has_point(t) else 1.0
		if t == Game.land.sign_tile(parcel): return ""
	elif near_structure(t): return ""
	if ruined and parcel == "p_hogar": return _ruin_object(t, r)
	# Los bosques crecen en manchas: hay claros por los que caminar.
	var clump := 0.55 + _detail.get_noise_2d(t.x * 1.7, t.y * 1.7) * 1.6
	var region := region_at(t)
	# El monte de alrededor es cerrado: se ve que por ahí no se pasa.
	if region == "monte": clump = 1.0
	var table: Dictionary = Data.regions[region]["objects"]
	for id: String in table:
		var solid: bool = Data.objects[id].get("solid", false)
		r -= float(table[id]) * density * (clampf(clump, 0.05, 1.5) if solid else 1.0)
		# Las piedras son paisaje de la orilla de la Sierra: nunca estorban en los bancales.
		if r < 0.0: return "" if Data.objects[id].get("scenery", false) and (not Data.regions[region_at(t)].get("wild", false) or parcel != "" and Game.land.rect(parcel).has_point(t)) else id
	return ""

const RUIN := {"debris": 0.05, "stump": 0.035, "bush": 0.035, "tallgrass": 0.2}
func _ruin_object(t: Vector2i, r: float) -> String:
	if near_structure(t) or Vector2(t).distance_to(Vector2(Data.config["player_start"][0], Data.config["player_start"][1])) < 3.0: return ""
	for id: String in RUIN:
		r -= RUIN[id]
		if r < 0.0: return id
	return ""

func near_structure(t: Vector2i) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		if structure_at.has(t + d): return true
	return false

func is_solid(t: Vector2i) -> bool:
	if not in_bounds(t) or area(t) == Area.NONE: return true
	# Por una tierra cerrada solo se pasa por el camino.
	if Game.land.is_closed(t) and not feature(t) in [F.ROAD, F.ASPHALT]: return true
	if feature(t) == F.WATER or structure_at.has(t) or Game.herd.is_solid(t) or Game.builds.is_solid(t) or Game.machines.is_solid(t): return true
	var id := object_at(t)
	return id != "" and Data.objects[id].get("solid", false)

func is_arable(t: Vector2i) -> bool:
	return in_bounds(t) and not structure_at.has(t) and terrain(t) in NATURAL

func remove_object(t: Vector2i) -> void:
	planted.erase(t)
	removed[t] = Game.clock.absolute_hour()
	Events.object_changed.emit(t)

func discover(t: Vector2i) -> void:
	var id := region_at(t)
	if id != "monte" and not visited_regions.has(id):
		visited_regions[id] = true
		Events.deed.emit("region", 1)

## Los árboles y hierbas vuelven con el tiempo, menos en tus tierras. En el Claro del Bosque, siempre.
func on_day(_day: int) -> void:
	var now := Game.clock.absolute_hour()
	for t: Vector2i in removed.keys():
		if now - removed[t] < _regrow or Game.land.is_owned(t) and not _wild_spot(t): continue
		var id := natural_object(t)
		if id != "" and Data.objects[id].get("regrow", false) and Vector2(t).distance_to(Game.player_tile) > 3.0:
			removed.erase(t)
			Events.object_changed.emit(t)

## Casilla propia donde el bosque puede volver: sin nada encima y lejos de lo construido.
func _wild_spot(t: Vector2i) -> bool:
	var id: String = Game.land.parcel_at(t)
	if not Data.parcels[id].get("gift", {}).has("regrow") or Game.land.rect(id).has_point(t): return false
	for y in range(-1, 2):
		for x in range(-1, 2):
			var q := t + Vector2i(x, y)
			if Game.farm.tiles.has(q) or Game.herd.tile_at.has(q) or Game.builds.has(q) or Game.builds.under_glass(q) or Game.land.is_path(q) or planted.has(q) or Iso.cell(Game.machines.at) == q: return false
	return true

## Azar fijo por casilla (0..1), independiente de la versión del motor.
func roll(t: Vector2i, salt: int) -> float:
	var h := (t.x * 374761393 + t.y * 668265263 + (seed_value + salt * 7919) * 2147483647) & 0xffffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
	h = ((h ^ (h >> 16)) * 2246822519) & 0xffffffff
	return float((h ^ (h >> 13)) & 0xffffff) / 16777216.0

# --- construcción de ríos, lagos, caminos y plazas ---

func _stamp_features() -> void:
	var d: Dictionary = Data.terrain
	for r: Dictionary in d["rivers"]: _stamp_line(r["points"], r["width"], F.WATER, r.get("wobble", 5.0))
	for l: Dictionary in d["lakes"]:
		var c := Vector2(l["at"][0], l["at"][1])
		var rad := Vector2(l["r"][0], l["r"][1])
		for y in range(int(c.y - rad.y * 1.4), int(c.y + rad.y * 1.4) + 1):
			for x in range(int(c.x - rad.x * 1.4), int(c.x + rad.x * 1.4) + 1):
				if ((Vector2(x, y) - c) / rad).length() < 1.0 + _detail.get_noise_2d(x, y) * 0.5: _put(Vector2i(x, y), F.WATER)
	for r: Dictionary in d["roads"]: _stamp_line(r["points"], r["width"], F.ROAD, 1.0)
	for b: Dictionary in d["bridges"]: _stamp_bridge(b)
	# Las carreteras son rectas y de tres casillas: así la raya del centro queda limpia.
	for h: Array in d["highways"]:
		var a := Vector2i(int(h[0][0]), int(h[0][1]))
		var b := Vector2i(int(h[1][0]), int(h[1][1]))
		for y in range(a.y - 1, b.y + 2):
			for x in range(a.x - 1, b.x + 2): _put(Vector2i(x, y), F.ASPHALT)
	for p: Dictionary in d["plazas"]:
		var c := Vector2(p["at"][0], p["at"][1])
		for y in range(c.y - p["r"], c.y + p["r"] + 1):
			for x in range(c.x - p["r"], c.x + p["r"] + 1):
				if Vector2(x, y).distance_to(c) <= p["r"]: _put(Vector2i(x, y), F.PAVE)

## Un camino recto de dos casillas que cruza el agua.
func _stamp_bridge(b: Dictionary) -> void:
	var p0 := Vector2(b["points"][0][0], b["points"][0][1])
	var p1 := Vector2(b["points"][1][0], b["points"][1][1])
	var along := (p1 - p0).normalized()
	var tiles: Array[Vector2i] = []
	for k in int(p0.distance_to(p1)) + 1:
		for s: float in [-0.5, 0.5]:
			var t := Vector2i((p0 + along * k + along.orthogonal() * s).round())
			if feature(t) == F.WATER: tiles.append(t)
			_put(t, F.ROAD)
	var mid := Vector2.ZERO
	for t in tiles: mid += Vector2(t) / tiles.size()
	for t in tiles:
		if absf((Vector2(t) - mid).dot(along)) < 1.3: _gap[t] = bridges.size()
	bridges.append({"links": b["links"], "tiles": tiles})

func _stamp_line(points: Array, width: float, kind: int, wobble: float) -> void:
	for i in points.size() - 1:
		var a := Vector2(points[i][0], points[i][1])
		var b := Vector2(points[i + 1][0], points[i + 1][1])
		var steps := int(a.distance_to(b) * 2.0)
		var side := (b - a).normalized().orthogonal()
		for s in steps + 1:
			var p := a.lerp(b, float(s) / steps)
			p += side * _warp.get_noise_2d(p.x * 1.6, p.y * 1.6) * wobble
			var w := width + _detail.get_noise_2d(p.x, p.y) * 0.5
			for y in range(floori(p.y - w), ceili(p.y + w) + 1):
				for x in range(floori(p.x - w), ceili(p.x + w) + 1):
					if Vector2(x, y).distance_to(p) <= w: _put(Vector2i(x, y), kind)

func _put(t: Vector2i, kind: int) -> void:
	if not in_bounds(t): return
	var i := t.y * size + t.x
	if kind in [F.ROAD, F.ASPHALT] and _features[i] in [F.WATER, F.BRIDGE]: kind = F.BRIDGE
	_features[i] = kind

func to_save() -> Dictionary:
	return {"removed": removed, "planted": planted, "visited": visited_regions, "ruined": ruined, "bridges": fixed}

func from_save(d: Dictionary) -> void:
	removed.assign(d.get("removed", {}))
	planted.assign(d.get("planted", {}))
	visited_regions.assign(d.get("visited", {}))
	ruined = d.get("ruined", false)
	fixed.assign(d.get("bridges", {}))
