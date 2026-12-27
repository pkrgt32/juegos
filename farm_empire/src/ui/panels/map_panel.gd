class_name MapPanel
extends GamePanel
## Mapa del mundo con la misma orientación isométrica del juego. Lo no visitado queda en sombra.

const STEP := 2
const TERRAIN_COLORS := {WorldMap.T.ROAD: "c89a66", WorldMap.T.ASPHALT: "4a4e5b", WorldMap.T.WATER: "3f8fc0", WorldMap.T.BRIDGE: "7f4f3c", WorldMap.T.PAVE: "cdd2ca", WorldMap.T.SAND: "dfc27c", WorldMap.T.ROCK: "a1aaae", WorldMap.T.SNOW: "eaf3f5"}

static var _image: Image
static var _row := 0

var _texture: ImageTexture
var _canvas: Control

func _init() -> void: super("Mapa del valle")

## Se calcula por filas, repartido entre fotogramas, para no dar tirones en teléfonos lentos.
static func prepare(rows: int) -> bool:
	var n := Game.world.size / STEP
	if _image == null: _image = Image.create(n, n, false, Image.FORMAT_RGBA8)
	var end := mini(n, _row + rows)
	while _row < end:
		for x in n:
			var t := Vector2i(x, _row) * STEP
			var k := Game.world.terrain(t)
			_image.set_pixel(x, _row, Color(TERRAIN_COLORS[k] as String) if TERRAIN_COLORS.has(k) else Color(Data.regions[Game.world.region_at(t)]["color"] as String))
		_row += 1
	return _row >= n

func build() -> void:
	while not prepare(32): pass
	var n := _image.get_width()
	var img := _image.duplicate() as Image
	var per := Game.world.chunk_size / STEP
	for cy in n / per:
		for cx in n / per:
			if not Game.world.discovered.has(Vector2i(cx, cy)):
				for y in per:
					for x in per:
						var p := Vector2i(cx * per + x, cy * per + y)
						img.set_pixelv(p, img.get_pixelv(p).lerp(Color("35252f"), 0.72))
	_texture = ImageTexture.create_from_image(img)
	var row := UiKit.row(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(850, 500)
	_canvas.draw.connect(_draw_map)
	row.add_child(_canvas)
	var side := UiKit.column(8)
	side.add_theme_constant_override("separation", 2)
	side.add_child(UiKit.label("Regiones", 40))
	for id: String in Data.regions:
		var known := Game.world.visited_regions.has(id)
		side.add_child(UiKit.label(Data.regions[id]["name"] if known else "???", 27, UiKit.GREEN if known else UiKit.BROWN))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(gap)
	for d: Array in [["casa", "Tu terreno", UiKit.BROWN], ["moneda", "En venta", UiKit.BROWN], ["libro", "Fue de don\nFrancisco", Color("b0501f")]]:
		var r := UiKit.row(8)
		r.add_child(UiKit.icon(d[0], 28))
		r.add_child(UiKit.label(d[1], 27, d[2]))
		side.add_child(r)
	row.add_child(UiKit.grow(side))
	content.add_child(row)

func _draw_map() -> void:
	var k := minf(_canvas.size.x / 2.0, _canvas.size.y) / Game.world.size
	var m := Transform2D(Vector2(k, k * 0.5), Vector2(-k, k * 0.5), Vector2(_canvas.size.x * 0.5, 0))
	_canvas.draw_set_transform_matrix(m)
	_canvas.draw_texture_rect(_texture, Rect2(0, 0, Game.world.size, Game.world.size), false)
	for id: String in Data.parcels:
		var col := Color("6cab42") if Game.land.owned.has(id) else Color("f08a2c") if Data.parcels[id].has("francisco") else Color("f6d95a")
		_canvas.draw_rect(Rect2(Game.land.rect(id)), Color(col, 0.75))
		_canvas.draw_rect(Rect2(Game.land.rect(id)), UiKit.INK, false, 1.5)
	for id: String in Game.land.plots: _canvas.draw_rect(Rect2(Game.land.rect(id)), Color("6cab42"), false, 2.0)
	_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	for id: String in Data.parcels:
		var c := Game.land.rect(id).get_center()
		if Data.parcels[id].has("francisco") or Game.world.discovered.has(Game.world.chunk_of(c)): _mark(m * Vector2(c), "casa" if Game.land.owned.has(id) else "libro" if Data.parcels[id].has("francisco") else "moneda", 24)
	for i in Game.builds.list.size():
		if Game.builds.list[i] != null: _mark(m * Vector2(Game.builds.rect(i).get_center()), "construir", 18)
	for id: String in Data.npcs:
		var at := Vector2(Data.npcs[id]["at"][0], Data.npcs[id]["at"][1])
		if Data.npcs[id].has("buys") and Game.world.discovered.has(Game.world.chunk_of(Iso.cell(at))): _mark(m * at, "bolsa", 20)
	var p := m * Game.player_tile
	_canvas.draw_circle(p, 9, UiKit.INK)
	_canvas.draw_circle(p, 6, Color("e0694a"))

func _mark(p: Vector2, icon: String, s: float) -> void:
	_canvas.draw_texture_rect(Art.icon(icon), Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s)), false)
