class_name WorldView
extends Node2D
## Dibuja el mundo por sectores alrededor de la cámara. Los sectores se arman por filas, unas pocas por
## fotograma, y se liberan los que quedan lejos; en memoria nunca está el mundo completo.

const ATLAS_W := 32
const ATLAS_H := 20
const ROW_WATER := 11
const ROW_EDGE := {"grass": 12, "forest": 13, "snow": 14, "bank": 15}
const ROW_SOIL := 16
## Asfalto: una fila con la raya blanca según los lados que dan al campo y otra con la raya amarilla. Luego los pisos.
const ROW_ASPHALT := 18
const ROW_FLOOR := 20
const NEIGHBORS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const LOAD_MARGIN := 90.0
const UNLOAD_MARGIN := 420.0
const ROWS_PER_FRAME := 3

class Chunk:
	var node: Node2D
	## Filas ya construidas; un sector se arma en varios fotogramas para no dar tirones.
	var rows := 0
	var objects: Dictionary[Vector2i, Sprite2D] = {}
	var crops: Dictionary[Vector2i, Node2D] = {}
	var buildings: Dictionary[int, Sprite2D] = {}
	var builds: Dictionary[int, Sprite2D] = {}
	var fences: Dictionary[Vector2i, Sprite2D] = {}

var ground: TileMapLayer
var edges: TileMapLayer
var soil: TileMapLayer
var entities: Node2D
var cursor: Sprite2D
var camera: Camera2D
var chunks: Dictionary[Vector2i, Chunk] = {}
## Luces nocturnas activas (se encienden según la hora).
var lights: Array[Sprite2D] = []
## Comederos y bebederos a la vista.
var troughs: Dictionary[Vector2i, Sprite2D] = {}
var _ghost: Node2D
var _lines: Node2D
var _shade: Node2D
## Realce de la tierra en venta que se está mirando.
var _plot: Node2D
var _plot_id := ""
var _decor: Dictionary[Vector2i, String] = {}
var _building := Vector2i(-1, -1)
var _faded: Array[Vector2i] = []
var _light_material := CanvasItemMaterial.new()

func _ready() -> void:
	_light_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var set_ := _make_tileset()
	ground = _layer(set_)
	edges = _layer(set_)
	soil = _layer(set_)
	cursor = Sprite2D.new()
	cursor.texture = Art.GROUND
	cursor.region_enabled = true
	cursor.offset = Vector2(0, 2)
	add_child(cursor)
	entities = Node2D.new()
	entities.y_sort_enabled = true
	add_child(entities)
	_lines = Node2D.new()
	add_child(_lines)
	move_child(_lines, cursor.get_index())
	_lines.draw.connect(_draw_lines)
	_shade = Node2D.new()
	_shade.z_index = 3
	add_child(_shade)
	_shade.draw.connect(_draw_shade)
	_rebuild_decor()
	Events.tile_changed.connect(_on_tile_changed)
	Events.tool_changed.connect(func(_id: String) -> void: _refresh_marks())
	Events.object_changed.connect(_on_object_changed)
	Events.season_changed.connect(func(_s: int) -> void: reload_all())
	Events.land_changed.connect(_on_land_changed)
	Events.corral_changed.connect(func(r: Rect2i) -> void: _reload_area(r.grow(1)))
	Events.builds_changed.connect(func(r: Rect2i) -> void: _reload_area(r.grow(1)))
	Events.fence_changed.connect(_on_fence_changed)
	Events.herd_changed.connect(_refresh_troughs)
	Events.path_changed.connect(_on_path_changed)
	Events.story_changed.connect(_refresh_house)

func _layer(set_: TileSet) -> TileMapLayer:
	var l := TileMapLayer.new()
	l.tile_set = set_
	# La casilla (0,0) del TileMap se centra en (16, 8); Iso la centra en (0, 8).
	l.position = Vector2(-Iso.HALF_W, 0)
	l.collision_enabled = false
	l.navigation_enabled = false
	add_child(l)
	return l

func _make_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	ts.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	ts.tile_size = Vector2i(32, 16)
	var src := TileSetAtlasSource.new()
	src.texture = Art.GROUND
	src.texture_region_size = Vector2i(ATLAS_W, ATLAS_H)
	ts.add_source(src, 0)
	var add := func(c: Vector2i) -> void:
		src.create_tile(c)
		src.get_tile_data(c, 0).texture_origin = Vector2i(0, -2)
	for row in ROW_WATER:
		for v in 4: add.call(Vector2i(v, row))
	src.create_tile(Vector2i(0, ROW_WATER))
	src.set_tile_animation_columns(Vector2i(0, ROW_WATER), 4)
	src.set_tile_animation_frames_count(Vector2i(0, ROW_WATER), 4)
	src.set_tile_animation_speed(Vector2i(0, ROW_WATER), 2.5)
	src.get_tile_data(Vector2i(0, ROW_WATER), 0).texture_origin = Vector2i(0, -2)
	for kind: String in ROW_EDGE:
		for m in range(1, 16): add.call(Vector2i(m, ROW_EDGE[kind]))
	for v in 12: add.call(Vector2i(v, ROW_SOIL))
	for v in 16: add.call(Vector2i(v, ROW_ASPHALT))
	for v in 2: add.call(Vector2i(v, ROW_ASPHALT + 1))
	for row in 5:
		for v in 4: add.call(Vector2i(v, ROW_FLOOR + row))
	return ts

# --- sectores ---

func chunk_bounds(c: Vector2i) -> Rect2:
	var n := Game.world.chunk_size
	var o := Vector2(c * n)
	var top := Iso.to_world(o)
	return Rect2(top.x - n * Iso.HALF_W, top.y, n * 32.0, n * 16.0)

func view_rect() -> Rect2:
	var s := get_viewport_rect().size / camera.zoom
	return Rect2(camera.get_screen_center_position() - s * 0.5, s)

func wanted_chunks(view: Rect2) -> Array[Vector2i]:
	var n := Game.world.chunk_size
	var lo := Vector2(INF, INF)
	var hi := -lo
	for p: Vector2 in [view.position, view.end, Vector2(view.position.x, view.end.y), Vector2(view.end.x, view.position.y)]:
		var t := Iso.to_tile(p) / n
		lo = lo.min(t)
		hi = hi.max(t)
	var out: Array[Vector2i] = []
	var last := Game.world.size / n - 1
	for y in range(maxi(0, floori(lo.y)), mini(last, floori(hi.y)) + 1):
		for x in range(maxi(0, floori(lo.x)), mini(last, floori(hi.x)) + 1):
			if chunk_bounds(Vector2i(x, y)).intersects(view): out.append(Vector2i(x, y))
	return out

func load_visible_now() -> void:
	for c in wanted_chunks(view_rect().grow(LOAD_MARGIN)): _load_chunk(c)

func reload_all() -> void:
	for c: Vector2i in chunks.keys(): _unload_chunk(c)
	load_visible_now()

func _process(_delta: float) -> void:
	var view := view_rect()
	var center := view.get_center()
	var best := Vector2i(-1, -1)
	var best_d := INF
	# Las copas y tejados sobresalen hacia arriba: hace falta más margen por debajo.
	var need := view.grow(LOAD_MARGIN)
	for c in wanted_chunks(need):
		if chunks.has(c): continue
		var d := chunk_bounds(c).get_center().distance_squared_to(center)
		if d < best_d:
			best_d = d
			best = c
	if _building.x < 0 and best.x >= 0:
		_begin_chunk(best)
		_building = best
	if _building.x >= 0 and _build_rows(_building, ROWS_PER_FRAME): _building = Vector2i(-1, -1)
	var keep := view.grow(UNLOAD_MARGIN)
	for c: Vector2i in chunks.keys():
		if not chunk_bounds(c).intersects(keep):
			_unload_chunk(c)
			break
	_fade_occluders()

func _load_chunk(c: Vector2i) -> void:
	if not chunks.has(c): _begin_chunk(c)
	_build_rows(c, Game.world.chunk_size)
	if _building == c: _building = Vector2i(-1, -1)

func _begin_chunk(c: Vector2i) -> void:
	var ch := Chunk.new()
	ch.node = Node2D.new()
	ch.node.y_sort_enabled = true
	entities.add_child(ch.node)
	chunks[c] = ch

## Construye algunas filas; devuelve true cuando el sector está completo.
func _build_rows(c: Vector2i, count: int) -> bool:
	var ch := chunks[c]
	var n := Game.world.chunk_size
	var winter := Game.clock.season() == 3
	var last := mini(n, ch.rows + count)
	for y in range(ch.rows, last):
		for x in n:
			var t := c * n + Vector2i(x, y)
			_draw_ground(t, winter)
			_make_object(ch, t)
			_make_corral(ch, t)
			_make_structure(ch, t)
			_make_build(ch, t)
			_make_fence(ch, t)
			if _decor.has(t): _make_decor(ch, t)
			if Game.farm.tiles.has(t): _refresh_tile(ch, t)
	ch.rows = last
	return last >= n

func _unload_chunk(c: Vector2i) -> void:
	if _building == c: _building = Vector2i(-1, -1)
	var n := Game.world.chunk_size
	for y in n:
		for x in n:
			var t := c * n + Vector2i(x, y)
			ground.erase_cell(t)
			edges.erase_cell(t)
			soil.erase_cell(t)
	chunks[c].node.queue_free()
	chunks.erase(c)
	lights = lights.filter(func(l: Sprite2D) -> bool: return is_instance_valid(l) and not l.is_queued_for_deletion() and l.get_meta("chunk") != c)

func _draw_ground(t: Vector2i, winter: bool) -> void:
	var k := _shown_terrain(t, winter)
	ground.set_cell(t, 0, Vector2i(0, ROW_WATER) if k == WorldMap.T.WATER else Vector2i(int(Game.world.roll(t, 2) * 4), k))
	if k == WorldMap.T.ASPHALT: ground.set_cell(t, 0, _asphalt_tile(t))
	elif k > WorldMap.T.ASPHALT: ground.set_cell(t, 0, Vector2i(int(Game.world.roll(t, 2) * 4), ROW_FLOOR + k - WorldMap.T.GRAVEL))
	_set_edge(t, k, winter)

func _is_asphalt(t: Vector2i) -> bool: return Game.world.feature(t) == WorldMap.F.ASPHALT or Game.land.floors.get(t, "") == "asfalto" and Game.land.is_path(t)

func _asphalt_tile(t: Vector2i) -> Vector2i:
	var mask := 0
	for i in 4:
		var o := t + NEIGHBORS[i]
		if not _is_asphalt(o) and not Game.world.feature(o) in [WorldMap.F.PAVE, WorldMap.F.BRIDGE]: mask |= 1 << i
	if mask != 0: return Vector2i(mask, ROW_ASPHALT)
	# Raya del centro: solo en medio de una carretera de tres casillas, no en los cruces.
	for i in 2:
		var side := NEIGHBORS[i]
		if not _is_asphalt(t + side * 2) and not _is_asphalt(t - side * 2) and _is_asphalt(t + side) and _is_asphalt(t - side): return Vector2i(i, ROW_ASPHALT + 1)
	return Vector2i(0, ROW_ASPHALT)

func _shown_terrain(t: Vector2i, winter: bool) -> int:
	if Game.land.is_path(t): return WorldMap.T[Data.floors[Game.land.floor_at(t)]["terrain"]]
	if Game.herd.tile_at.has(t): return WorldMap.T.SAND
	var k := Game.world.terrain(t)
	return WorldMap.T.SNOW if winter and k in WorldMap.NATURAL else k

## La hierba (o la nieve) invade un poco los caminos y la orilla cae sobre el agua.
func _set_edge(t: Vector2i, k: int, winter: bool) -> void:
	if k in WorldMap.NATURAL or k == WorldMap.T.SNOW or k == WorldMap.T.BRIDGE or k >= WorldMap.T.ASPHALT:
		edges.erase_cell(t)
		return
	var mask := 0
	var kind := "bank"
	for i in 4:
		var o := _shown_terrain(t + NEIGHBORS[i], winter)
		if k == WorldMap.T.WATER:
			if o != WorldMap.T.WATER and o != WorldMap.T.BRIDGE and Game.world.in_bounds(t + NEIGHBORS[i]): mask |= 1 << i
		elif o in WorldMap.NATURAL or o == WorldMap.T.SNOW:
			mask |= 1 << i
			kind = "snow" if o == WorldMap.T.SNOW else "forest" if o in [WorldMap.T.FOREST, WorldMap.T.HIGHLAND] else "grass"
	if mask > 0: edges.set_cell(t, 0, Vector2i(mask, ROW_EDGE[kind]))
	else: edges.erase_cell(t)

# --- objetos, edificios y adornos ---

func _place(ch: Chunk, sprite: Node2D, at: Vector2) -> void:
	sprite.position = at
	ch.node.add_child(sprite)

func _make_object(ch: Chunk, t: Vector2i) -> void:
	var id := Game.world.object_at(t)
	if id == "": return
	var o: Dictionary = Data.objects[id]
	var list: Array = o["sprites"]
	match Game.clock.season():
		2: list = o.get("autumn", list)
		3: list = o.get("winter", list)
	if list.is_empty(): return
	var r := Game.world.roll(t, 3)
	var s := Art.sprite(list[int(r * list.size())])
	if o.get("sway", false): s.material = Art.sway_material
	var jitter := Vector2(roundf((Game.world.roll(t, 4) - 0.5) * 8), roundf((Game.world.roll(t, 5) - 0.5) * 4))
	_place(ch, s, Iso.center(t) + jitter)
	ch.objects[t] = s

func _make_structure(ch: Chunk, t: Vector2i) -> void:
	if not Game.world.structure_at.has(t): return
	var s: Array = Data.structures[Game.world.structure_at[t]]
	if Vector2i(int(s[1]), int(s[2])) != t: return
	var type: Dictionary = Data.structure_types[s[0]]
	var n := int(type["size"])
	# Huella cuadrada + orden por el centro = profundidad correcta por los cuatro lados.
	var at := Iso.to_world(Vector2(t) + Vector2(n, n) * 0.5)
	var sp := Art.sprite(Game.story.house_sprite() if s[0] == "farmhouse" else str(s[0]))
	_place(ch, sp, at)
	ch.buildings[Game.world.structure_at[t]] = sp
	if s.size() > 4: _name_tag(sp, s[4], n)
	if type.get("anim", "") == "blades":
		var b := Blades.new()
		b.position = Vector2(8, -68)
		sp.add_child(b)
	if type.get("light", false): _light(ch, t, at + Vector2(0, -32), 1.3)
	elif n >= 3: _light(ch, t, at + Vector2(-n * 8, n * 3.0), 1.0)

## Boca de la chimenea respecto al centro de la huella.
const CHIMNEY := {"lecheria": Vector2(-15, -57), "fabrica": Vector2(-20, -66), "hilanderia": Vector2(-15, -57)}

## Edificio del jugador, terminado o en obra. Se dibuja desde su primera casilla.
func _make_build(ch: Chunk, t: Vector2i) -> void:
	var i: int = Game.builds.tile_at.get(t, Game.builds.glass_at.get(t, -1))
	if i < 0: return
	var b: Dictionary = Game.builds.list[i]
	if b["at"] != t: return
	var n := Game.builds.size(b["type"])
	var at := Iso.to_world(Vector2(t) + Vector2(n, n) * 0.5)
	if b["type"] == "invernadero":
		_make_glass(ch, t, n, b["level"] == 0)
		return
	var s := Art.sprite("obra_%d" % n if b["level"] == 0 else "b_" + str(b["type"]))
	_place(ch, s, at)
	ch.builds[i] = s
	if b["level"] > 0 and Game.builds.info(i)["kind"] == "factory":
		var f := FactoryView.new()
		f.index = i
		f.height = s.texture.get_height() * 0.5 + 14.0
		f.chimney = CHIMNEY.get(b["type"], Vector2.ZERO)
		s.add_child(f)
	if b["left"] > 0 and b["level"] > 0: _name_tag(s, "Mejorando", n)
	if b["level"] > 0 and n >= 3: _light(ch, t, at + Vector2(-n * 8, n * 3.0), 1.0)

## Paredes por tramos y arcos: cada pieza se ordena por su casilla y tapa solo lo que está detrás.
func _make_glass(ch: Chunk, t: Vector2i, n: int, site: bool) -> void:
	var mark := "obra_vidrio_" if site else "vidrio_"
	for k in n:
		var a := k + 0.5
		_place(ch, Art.sprite(mark + "a0"), Iso.to_world(Vector2(t) + Vector2(a, 0)))
		_place(ch, Art.sprite(mark + "a1"), Iso.to_world(Vector2(t) + Vector2(0, a)))
		var front := "p1" if k == n / 2 - 1 else "p2" if k == n / 2 else "f0"
		_place(ch, Art.sprite(mark + front), Iso.to_world(Vector2(t) + Vector2(a, n)))
		_place(ch, Art.sprite(mark + "f1"), Iso.to_world(Vector2(t) + Vector2(n, a)))
	if site: return
	for k in range(0, n + 1, 2): _place(ch, Art.sprite("vidrio_arco"), Iso.to_world(Vector2(t) + Vector2(k, n)))

func _fence_sprite(t: Vector2i) -> String:
	var mask := 0
	for i in 4:
		var q := t + NEIGHBORS[i]
		if Game.builds.fences.has(q) or (Game.herd.is_solid(q) and HerdSystem.is_border(q - Game.herd.corrals[Game.herd.tile_at[q]]["at"])): mask |= 1 << i
	if Game.builds.fences[t]: return "puerta_y" if mask & 5 and not mask & 10 else "puerta_x"
	return "valla_%d" % mask

func _make_fence(ch: Chunk, t: Vector2i) -> void:
	if ch.fences.has(t):
		ch.fences[t].queue_free()
		ch.fences.erase(t)
	if not Game.builds.fences.has(t): return
	ch.fences[t] = Art.sprite(_fence_sprite(t))
	_place(ch, ch.fences[t], Iso.center(t))

## Un tramo cambia el dibujo de sus vecinos: solo se rehacen esos, sin recargar el sector.
func _on_fence_changed(t: Vector2i) -> void:
	for q: Vector2i in [t] + NEIGHBORS.map(func(d: Vector2i) -> Vector2i: return t + d):
		var ch: Chunk = chunks.get(Game.world.chunk_of(q))
		if ch != null and posmod(q.y, Game.world.chunk_size) < ch.rows: _make_fence(ch, q)

## Edificio del jugador dibujado en ese punto, o -1.
func build_under(at: Vector2) -> int:
	var best := -1
	var best_y := -INF
	for ch: Chunk in chunks.values():
		for i: int in ch.builds:
			var s := ch.builds[i]
			if s.position.y > best_y and s.is_pixel_opaque(at - s.position):
				best = i
				best_y = s.position.y
	return best

## Cerca, comedero y bebedero.
func _make_corral(ch: Chunk, t: Vector2i) -> void:
	if not Game.herd.tile_at.has(t): return
	var c: Dictionary = Game.herd.corrals[Game.herd.tile_at[t]]
	var p: Vector2i = t - c["at"]
	var id := _corral_sprite(p, c)
	if id == "": return
	var s := Art.sprite(id)
	_place(ch, s, Iso.center(t))
	if p == HerdSystem.FOOD_SPOT or p == HerdSystem.WATER_SPOT: troughs[t] = s

func _corral_sprite(p: Vector2i, c: Dictionary) -> String:
	if p == HerdSystem.FOOD_SPOT: return "comedero_%d" % int(c["food"] > 0.0)
	if p == HerdSystem.WATER_SPOT: return "bebedero_%d" % int(c["water"] > 0.0)
	if not HerdSystem.is_fence(p, c["gate"]): return ""
	var last := HerdSystem.SIZE - 1
	var corner := [Vector2i(0, 0), Vector2i(last, 0), Vector2i(last, last), Vector2i(0, last)].find(p)
	return "fence_c%d" % corner if corner >= 0 else "fence_x" if p.y == 0 or p.y == last else "fence_y"

func _refresh_troughs() -> void:
	for t: Vector2i in troughs.keys():
		if not is_instance_valid(troughs[t]) or not Game.herd.tile_at.has(t): troughs.erase(t)
		else:
			var c: Dictionary = Game.herd.corrals[Game.herd.tile_at[t]]
			var food: bool = t - c["at"] == HerdSystem.FOOD_SPOT
			Art.apply(troughs[t], "comedero_%d" % int(c["food"] > 0.0) if food else "bebedero_%d" % int(c["water"] > 0.0))

## El nombre va sobre la puerta: así se ve aunque el tejado quede fuera de la pantalla.
func _name_tag(over: Sprite2D, text: String, n: int) -> void:
	var l := UiKit.hud_label(text, 27)
	l.theme = UiKit.theme()
	l.scale = Vector2.ONE * 0.66
	l.z_index = 3
	over.add_child(l)
	l.position = Vector2(-n * 8.0 if n >= 4 else 0.0, -42.0 if n >= 4 else -62.0) - l.get_minimum_size() * Vector2(0.33, 0.33)

## Índice del edificio dibujado en ese punto (el de más adelante), o -1.
func structure_under(at: Vector2) -> int:
	var best := -1
	var best_y := -INF
	for ch: Chunk in chunks.values():
		for i: int in ch.buildings:
			var s := ch.buildings[i]
			if s.position.y > best_y and s.is_pixel_opaque(at - s.position):
				best = i
				best_y = s.position.y
	return best

## Casilla del árbol, roca o arbusto dibujado en ese punto, o (-1, -1).
func object_under(at: Vector2, only_low: bool) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_y := -INF
	for ch: Chunk in chunks.values():
		for t: Vector2i in ch.objects:
			var s := ch.objects[t]
			if s.position.y <= best_y or absf(s.position.x - at.x) > 40.0 or absf(s.position.y - at.y) > 100.0: continue
			var o: Dictionary = Data.objects[Game.world.object_at(t)]
			if not o.has("tool") or o.get("soft", false) or (only_low and s.texture.get_height() > 40): continue
			if s.is_pixel_opaque(at - s.position):
				best = t
				best_y = s.position.y
	return best

func _light(ch: Chunk, t: Vector2i, at: Vector2, scale_: float) -> void:
	var g := Sprite2D.new()
	g.texture = Art.tex("glow")
	g.material = _light_material
	g.scale = Vector2.ONE * scale_
	g.z_index = 1
	g.set_meta("chunk", Game.world.chunk_of(t))
	_place(ch, g, at)
	lights.append(g)

func _make_decor(ch: Chunk, t: Vector2i) -> void:
	_place(ch, Art.sprite(_decor[t]), Iso.center(t))

## Un letrero en cada tierra abierta. Los límites se pintan en el suelo.
func _rebuild_decor() -> void:
	_decor.clear()
	for id: String in Data.parcels:
		if Game.land.is_open(id): _decor[Game.land.sign_tile(id)] = "sign_owned" if Game.land.owned.has(id) else "sign_sale"
	for i in Game.world.bridges.size():
		if Game.world.bridge_offer(i) != "": _decor[_bridge_sign(i)] = "sign_sale"
	_shade.queue_redraw()
	_lines.queue_redraw()

## Junto a la entrada del puente, sin estorbar el paso.
func _bridge_sign(i: int) -> Vector2i:
	var head := Game.world.bridge_head(i)
	var mid := Game.world.bridge_area(i).get_center()
	var flat := Game.world.bridge_area(i).size.x > Game.world.bridge_area(i).size.y
	return head + (Vector2i(-2 * signi(mid.x - head.x), -2) if flat else Vector2i(-2, -2 * signi(mid.y - head.y)))

const SALE_LINE := Color("f6d95a")
const OWN_LINE := Color(0.62, 0.92, 0.42, 0.55)
const SHUT_LINE := Color(0.1, 0.07, 0.16, 0.8)

## Contorno de las tierras: amarillo lo que se puede comprar, verde lo propio, oscuro lo cerrado.
func _draw_lines() -> void:
	var lines := {SALE_LINE: PackedVector2Array(), OWN_LINE: PackedVector2Array(), SHUT_LINE: PackedVector2Array()}
	for id: String in Data.parcels:
		for t: Vector2i in Game.land.tiles_of(id):
			for i in 4:
				var o := Game.land.parcel_at(t + NEIGHBORS[i])
				# En el río no hacen falta rayas: el agua ya separa.
				if Game.world.is_wet(t): continue
				# Cada orilla entre dos tierras se dibuja una sola vez.
				if o == id or o != "" and o < id: continue
				var both: Array = [id, o].filter(func(p: String) -> bool: return p != "")
				var col := SHUT_LINE
				if both.any(func(p: String) -> bool: return Game.land.is_open(p) and not Game.land.owned.has(p)): col = SALE_LINE
				elif both.all(func(p: String) -> bool: return Game.land.owned.has(p)):
					if both.size() == 2: continue
					col = OWN_LINE
				var c := Vector2(t)
				var corners: Array[Vector2] = [c, c + Vector2(1, 0), c + Vector2(1, 1), c + Vector2(0, 1)]
				lines[col].append(Iso.to_world(corners[i]))
				lines[col].append(Iso.to_world(corners[(i + 1) % 4]))
	for col: Color in [SHUT_LINE, OWN_LINE, SALE_LINE]:
		if not lines[col].is_empty(): _lines.draw_multiline(lines[col], col, 1.5)

## Sombra sobre las tierras cerradas, por tiras para que sea barata.
func _draw_shade() -> void:
	for id: String in Data.parcels:
		if Game.land.is_open(id): continue
		var tiles := Game.land.tiles_of(id).filter(func(t: Vector2i) -> bool: return not Game.world.is_wet(t))
		var i := 0
		while i < tiles.size():
			var j := i
			while j + 1 < tiles.size() and tiles[j + 1] == tiles[j] + Vector2i(1, 0): j += 1
			var a := Vector2(tiles[i])
			var b := Vector2(tiles[j]) + Vector2.ONE
			_shade.draw_colored_polygon(PackedVector2Array([Iso.to_world(a), Iso.to_world(Vector2(b.x, a.y)), Iso.to_world(b), Iso.to_world(Vector2(a.x, b.y))]), Color(0.11, 0.09, 0.2, 0.5))
			i = j + 1

# --- cambios en vivo ---

func _on_land_changed(id: String) -> void:
	_rebuild_decor()
	_reload_area(Game.land.bounds(id).grow(1))
	for i in Game.world.bridges.size():
		_reload_area(Game.world.bridge_area(i).grow(3))
	# Las que se acaban de abrir estrenan letrero.
	for n: String in Data.parcels[id]["next"] + Data.parcels.keys().filter(func(p: String) -> bool: return id in Data.parcels[p]["next"]): _reload_area(Rect2i(Game.land.sign_tile(n), Vector2i.ONE))

## Cambia el dibujo de la casa cuando se repara.
func _refresh_house() -> void:
	for ch: Chunk in chunks.values():
		for i: int in ch.buildings:
			if Data.structures[i][0] == "farmhouse": Art.apply(ch.buildings[i], Game.story.house_sprite())

func _on_path_changed(t: Vector2i) -> void:
	var winter := Game.clock.season() == 3
	for q: Vector2i in [t] + NEIGHBORS.map(func(d: Vector2i) -> Vector2i: return t + d) + NEIGHBORS.map(func(d: Vector2i) -> Vector2i: return t + d * 2):
		var ch: Chunk = chunks.get(Game.world.chunk_of(q))
		if ch != null and posmod(q.y, Game.world.chunk_size) < ch.rows: _draw_ground(q, winter)
	_on_object_changed(t)

func _reload_area(r: Rect2i) -> void:
	for t: Vector2i in troughs.keys():
		if r.has_point(t): troughs.erase(t)
	for c: Vector2i in chunks.keys():
		if r.intersects(Rect2i(c * Game.world.chunk_size, Vector2i.ONE * Game.world.chunk_size)):
			_unload_chunk(c)
			_load_chunk(c)

func _on_object_changed(t: Vector2i) -> void:
	var ch: Chunk = chunks.get(Game.world.chunk_of(t))
	# Si su fila aún no se construye, ya saldrá con el estado nuevo.
	if ch == null or posmod(t.y, Game.world.chunk_size) >= ch.rows: return
	if ch.objects.has(t):
		var s := ch.objects[t]
		ch.objects.erase(t)
		var tw := s.create_tween()
		var tall := s.texture.get_height() > 45
		if tall: tw.tween_property(s, "rotation", 1.5, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(s, "modulate:a", 0.0, 0.2)
		tw.tween_callback(s.queue_free)
	_make_object(ch, t)

func shake_object(t: Vector2i) -> void:
	var ch: Chunk = chunks.get(Game.world.chunk_of(t))
	if ch == null or not ch.objects.has(t): return
	var s := ch.objects[t]
	var tw := s.create_tween()
	for r: float in [0.07, -0.05, 0.0]: tw.tween_property(s, "rotation", r, 0.05)

func _on_tile_changed(t: Vector2i) -> void:
	var ch: Chunk = chunks.get(Game.world.chunk_of(t))
	if ch != null: _refresh_tile(ch, t)

func _refresh_tile(ch: Chunk, t: Vector2i) -> void:
	if ch.crops.has(t):
		ch.crops[t].queue_free()
		ch.crops.erase(t)
	var ft := Game.farm.get_tile(t)
	if ft == null:
		soil.erase_cell(t)
		return
	var v := int(Game.world.roll(t, 6) * 4) + 4 * FarmSystem.water_level(ft)
	soil.set_cell(t, 0, Vector2i(v, ROW_SOIL))
	var weed := FarmSystem.weed_level(ft)
	if ft.crop == "" and weed == 0: return
	var holder := Node2D.new()
	if weed > 0: holder.add_child(Art.sprite("weeds%d" % weed))
	if ft.crop != "":
		var s := Art.sprite("crop_withered" if ft.is_dead() else "crop_%s_%d" % [ft.crop, ft.stage()])
		s.material = Art.sway_material
		if ft.sick and not ft.is_dead(): s.modulate = Color(1.0, 0.86, 0.45)
		holder.add_child(s)
	_set_mark(holder, ft)
	_place(ch, holder, Iso.center(t))
	ch.crops[t] = holder

## Pinta la casilla del color de lo que necesita y pone su ficha encima, siempre a la misma altura
## para que en un campo lleno cada ficha caiga sobre su planta sin tapar la de al lado.
func _set_mark(holder: Node2D, ft: FarmTile) -> void:
	var need := FarmSystem.shown_need(ft, Game.tools.equipped)
	if holder.get_meta("need", "") == need: return
	holder.set_meta("need", need)
	for n: String in ["Area", "Pin"]:
		if holder.has_node(n): holder.get_node(n).free()
	if need == "": return
	var area := Art.sprite("area_" + need)
	area.name = "Area"
	holder.add_child(area)
	area.z_index = 1
	var pin := Art.sprite("pin_" + need)
	pin.name = "Pin"
	pin.z_index = 2
	holder.add_child(pin)

func _refresh_marks() -> void:
	for ch: Chunk in chunks.values():
		for t: Vector2i in ch.crops:
			var ft := Game.farm.get_tile(t)
			if ft != null: _set_mark(ch.crops[t], ft)

func pop_crop(t: Vector2i) -> void:
	var ch: Chunk = chunks.get(Game.world.chunk_of(t))
	if ch == null or not ch.crops.has(t): return
	var h := ch.crops[t]
	h.scale = Vector2(1.25, 0.7)
	h.create_tween().tween_property(h, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Árboles, peñascos y edificios propios que tapan al jugador se vuelven translúcidos.
func _fade_occluders() -> void:
	var feet := Iso.to_world(Game.player_tile)
	for ch: Chunk in chunks.values():
		for s: Sprite2D in ch.builds.values():
			var hides := s.position.y > feet.y and Rect2(s.position + s.offset, s.texture.get_size()).grow(-6).has_point(feet + Vector2(0, -12))
			s.modulate.a = 0.45 if hides else 1.0
	var here := Iso.cell(Game.player_tile)
	var now: Array[Vector2i] = []
	for d in range(1, 5):
		for s: Vector2i in [Vector2i(d, d), Vector2i(d, d - 1), Vector2i(d - 1, d)]:
			now.append(here + s)
	for t in _faded:
		if not t in now: _set_fade(t, 1.0)
	for t in now: _set_fade(t, 0.45)
	_faded = now

func _set_fade(t: Vector2i, a: float) -> void:
	var ch: Chunk = chunks.get(Game.world.chunk_of(t))
	if ch == null or not ch.objects.has(t): return
	var s := ch.objects[t]
	if s.texture.get_height() > 40: s.self_modulate.a = a

func show_cursor(t: Vector2i, color: int) -> void:
	cursor.position = Iso.center(t)
	cursor.region_rect = Rect2(color * ATLAS_W, (ROW_SOIL + 1) * ATLAS_H, ATLAS_W, ATLAS_H)

## Corral transparente mientras se elige dónde va: suelo verde o rojo, cerca y puerta en amarillo.
func show_ghost(at: Vector2i, gate: Array, fits: bool) -> void:
	hide_ghost()
	_ghost = Node2D.new()
	_ghost.z_index = 4
	add_child(_ghost)
	_ghost_floor(Rect2i(at, Vector2i.ONE * HerdSystem.SIZE), Color(0.6, 0.95, 0.4, 0.5) if fits else Color(0.9, 0.25, 0.2, 0.5))
	for g: Vector2i in gate: _ghost_floor(Rect2i(at + g, Vector2i.ONE), Color(1.0, 0.85, 0.3, 0.9))
	for y in HerdSystem.SIZE:
		for x in HerdSystem.SIZE:
			var id := _corral_sprite(Vector2i(x, y), {"gate": gate, "food": 0.0, "water": 0.0})
			if id == "": continue
			var s := Art.sprite(id)
			s.position = Iso.center(at + Vector2i(x, y))
			s.modulate.a = 0.75
			_ghost.add_child(s)

## Edificio transparente mientras se elige dónde va.
func show_build_ghost(type: String, r: Rect2i, fits: bool, reach := 0) -> void:
	hide_ghost()
	_ghost = Node2D.new()
	_ghost.z_index = 4
	add_child(_ghost)
	_ghost_floor(r, Color(0.6, 0.95, 0.4, 0.6) if fits else Color(0.9, 0.25, 0.2, 0.6))
	var kind: String = Data.buildings[type]["kind"]
	if kind in ["sprinkler", "scare"]: _ghost_floor(r.grow(reach), Color(0.4, 0.7, 1.0, 0.35) if kind == "sprinkler" else Color(1.0, 0.5, 0.1, 0.4))
	var s := Art.sprite("b_" + type)
	s.position = Iso.to_world(Vector2(r.position) + Vector2(r.size) * 0.5)
	s.modulate.a = 0.7
	_ghost.add_child(s)

func hide_ghost() -> void:
	if _ghost != null: _ghost.queue_free()
	_ghost = null

func _ghost_floor(r: Rect2i, color: Color) -> void:
	var p := Polygon2D.new()
	var a := Vector2(r.position)
	var b := Vector2(r.end)
	p.polygon = PackedVector2Array([Iso.to_world(a), Iso.to_world(Vector2(b.x, a.y)), Iso.to_world(b), Iso.to_world(Vector2(a.x, b.y))])
	p.color = color
	_ghost.add_child(p)

var _guard: Node2D
var _guard_areas: Array[Rect2i] = []

## Marca en el suelo lo que cuidan los espantapájaros. Las zonas que se tocan forman una sola.
func show_guard(areas: Array[Rect2i]) -> void:
	if areas == _guard_areas: return
	_guard_areas = areas
	if _guard == null:
		_guard = Node2D.new()
		add_child(_guard)
		# Debajo de personajes y objetos, encima del suelo.
		move_child(_guard, cursor.get_index())
		_guard.draw.connect(_draw_guard)
	_guard.queue_redraw()

func _draw_guard() -> void:
	var inside := {}
	for r in _guard_areas:
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): inside[Vector2i(x, y)] = true
	var edge := PackedVector2Array()
	for t: Vector2i in inside:
		var c: Array[Vector2] = []
		for o: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)]: c.append(Iso.to_world(Vector2(t) + o))
		_guard.draw_colored_polygon(PackedVector2Array(c), Color(1.0, 0.5, 0.1, 0.2))
		for k in 4:
			if not inside.has(t + [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][k]): edge.append_array([c[k], c[(k + 1) % 4]])
	if edge.is_empty(): return
	_guard.draw_multiline(edge, Color(0.3, 0.12, 0.05, 0.6), 4.0)
	_guard.draw_multiline(edge, Color(1.0, 0.56, 0.16), 2.0)

## Marca en el suelo el terreno que se puede comprar. "" lo quita.
func show_plot(id: String) -> void:
	if id == _plot_id: return
	_plot_id = id
	if _plot != null: _plot.queue_free()
	_plot = null
	if id == "": return
	_plot = Node2D.new()
	add_child(_plot)
	# Debajo de personajes y objetos, encima del suelo.
	move_child(_plot, cursor.get_index())
	_plot.draw.connect(func() -> void:
		for t: Vector2i in Game.land.tiles_of(id):
			if Game.world.is_wet(t): continue
			var o := Vector2(t)
			_plot.draw_colored_polygon(PackedVector2Array([Iso.to_world(o), Iso.to_world(o + Vector2(1, 0)), Iso.to_world(o + Vector2(1, 1)), Iso.to_world(o + Vector2(0, 1))]), Color(1.0, 0.9, 0.4, 0.12)))
