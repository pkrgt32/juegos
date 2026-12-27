class_name MapPanel
extends GamePanel
## Los dos mapas, rancho y pueblo, con la misma orientación isométrica del juego.
## En el rancho se ve cada tierra: tuya, en venta o cerrada con candado. Tocarla abre sus datos.

signal travel
signal land(id: String)

const TERRAIN_COLORS := {WorldMap.T.ROAD: "c89a66", WorldMap.T.ASPHALT: "4a4e5b", WorldMap.T.WATER: "3f8fc0", WorldMap.T.BRIDGE: "7f4f3c", WorldMap.T.PAVE: "cdd2ca", WorldMap.T.SAND: "dfc27c", WorldMap.T.ROCK: "a1aaae", WorldMap.T.SNOW: "eaf3f5"}
const VIEWS := {WorldMap.Area.RANCH: Rect2i(94, 110, 116, 98), WorldMap.Area.TOWN: Rect2i(229, 101, 66, 48)}
const SHUT := Color("6d6078")

## Imagen del terreno de cada mapa; no cambia durante la partida.
static var _images: Dictionary[int, Image] = {}

var _show := 0
var _texture: ImageTexture
var _canvas: Control
var _m := Transform2D.IDENTITY
## Lugares ya escritos: el siguiente nombre se corre hacia abajo para no encimarse.
var _busy: Array[Rect2] = []

func _init() -> void: super("Mapa")

static func _image(a: int) -> Image:
	if _images.has(a): return _images[a]
	var r: Rect2i = VIEWS[a]
	var img := Image.create(r.size.x, r.size.y, false, Image.FORMAT_RGBA8)
	for y in r.size.y:
		for x in r.size.x:
			var t := r.position + Vector2i(x, y)
			var k := Game.world.terrain(t)
			img.set_pixel(x, y, Color(0, 0, 0, 0) if Game.world.area(t) != a else Color(TERRAIN_COLORS[k] as String) if TERRAIN_COLORS.has(k) else Color(Data.regions[Game.world.region_at(t)]["color"] as String))
	_images[a] = img
	return img

func _here() -> int:
	var a := Game.world.area(Iso.cell(Game.player_tile))
	return a if a != WorldMap.Area.NONE else WorldMap.Area.RANCH

func build() -> void:
	if _show == 0: _show = _here()
	var town := _show == WorldMap.Area.TOWN
	var img := _image(_show).duplicate() as Image
	var r: Rect2i = VIEWS[_show]
	if not town:
		for id: String in Data.parcels:
			if Game.land.is_open(id): continue
			for t: Vector2i in Game.land.tiles_of(id):
				if not Game.world.is_wet(t): img.set_pixelv(t - r.position, img.get_pixelv(t - r.position).lerp(Color("2a2140"), 0.6))
		for i in Game.world.bridges.size():
			for t: Vector2i in Game.world.bridges[i]["tiles"]: img.set_pixelv(t - r.position, Color(TERRAIN_COLORS[Game.world.terrain(t)] as String))
	_texture = ImageTexture.create_from_image(img)
	var row := UiKit.row(16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(800, 440)
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.draw.connect(_draw_map)
	_canvas.gui_input.connect(_tap)
	row.add_child(_canvas)
	var side := UiKit.column(8)
	side.custom_minimum_size.x = 250
	side.add_child(UiKit.button("Rancho", _switch.bind(WorldMap.Area.RANCH), not town))
	side.add_child(UiKit.button("Pueblo", _switch.bind(WorldMap.Area.TOWN), town))
	for d: Array in ([["bolsa", "Compran y venden"], ["casa", "Oficina de\ntierras"], ["martillo", "Subastas"]] if town else [["casa", "Tuya"], ["moneda", "En venta"], ["candado", "Cerrada"]]):
		var line := UiKit.row(8)
		line.add_child(UiKit.icon(d[0], 28))
		line.add_child(UiKit.label(d[1], 27))
		side.add_child(line)
	if not town: side.add_child(UiKit.label("Toca una tierra\npara verla", 27))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(gap)
	if _show != _here(): side.add_child(UiKit.button("Ir ahí", func() -> void: travel.emit(), true))
	row.add_child(side)
	content.add_child(row)

func _switch(a: int) -> void:
	_show = a
	rebuild()

func _draw_map() -> void:
	_busy.clear()
	var r: Rect2i = VIEWS[_show]
	var n := float(r.size.x + r.size.y)
	var k := minf(_canvas.size.x / n, _canvas.size.y / (n * 0.5))
	var o := Vector2(_canvas.size.x * 0.5 - (r.size.x - r.size.y) * k * 0.5, (_canvas.size.y - n * k * 0.5) * 0.5)
	_m = Transform2D(Vector2(k, k * 0.5), Vector2(-k, k * 0.5), o) * Transform2D(0, -Vector2(r.position))
	_canvas.draw_set_transform_matrix(_m)
	_canvas.draw_texture_rect(_texture, Rect2(r), false)
	if _show == WorldMap.Area.RANCH: _draw_borders()
	_canvas.draw_set_transform_matrix(Transform2D.IDENTITY)
	if _show == WorldMap.Area.RANCH: _draw_lands()
	else: _draw_town()
	if _show != _here(): return
	var p := _m * Game.player_tile
	_canvas.draw_circle(p, 9, UiKit.INK)
	_canvas.draw_circle(p, 6, Color("e0694a"))

func _draw_borders() -> void:
	var shut := PackedVector2Array()
	var sale := PackedVector2Array()
	var own := PackedVector2Array()
	for id: String in Data.parcels:
		var mine := Game.land.owned.has(id)
		for t: Vector2i in Game.land.tiles_of(id):
			for i in 4:
				var o: Vector2i = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)][i]
				if Game.land.parcel_at(t + o) == id or Game.world.is_wet(t): continue
				var c := Vector2(t)
				var corners: Array[Vector2] = [c, c + Vector2(1, 0), c + Vector2(1, 1), c + Vector2(0, 1)]
				var to := own if mine else sale if Game.land.is_open(id) else shut
				to.append(corners[i])
				to.append(corners[(i + 1) % 4])
	for d: Array in [[shut, SHUT], [own, Color("8fe05a")], [sale, Color("f6d95a")]]:
		if not d[0].is_empty(): _canvas.draw_multiline(d[0], d[1], 0.7)

func _draw_lands() -> void:
	for i in Game.builds.list.size():
		if Game.builds.list[i] != null: _mark(_m * Vector2(Game.builds.rect(i).get_center()), "construir", 18)
	for id: String in Data.parcels:
		var p := _m * _middle(id)
		var mine := Game.land.owned.has(id)
		var open := Game.land.is_open(id)
		_mark(p - Vector2(0, 14), "casa" if mine else "moneda" if open else "candado", 26)
		_text(p + Vector2(0, 18), Data.parcels[id]["name"])
		if not mine: _text(p + Vector2(0, 40), UiKit.money(Game.land.price(id)), Color("f6d95a") if open else Color("c9bfd2"))

func _draw_town() -> void:
	var names: Array = []
	# Los iconos también apartan a los nombres.
	for s: Array in Data.structures:
		if s.size() < 5 or int(s[1]) < 200 or str(s[4]).begins_with("Al "): continue
		var kind := "casa" if Data.npcs.get(s[3], {}).has("land") else "martillo" if Data.npcs.get(s[3], {}).has("auction") else "bolsa"
		var p := _m * (Vector2(s[1], s[2]) + Vector2.ONE * float(Data.structure_types[s[0]]["size"]) * 0.5)
		_mark(p - Vector2(0, 8), kind, 24)
		names.append([p + Vector2(0, 20), s[4]])
	for n: Array in names: _text(n[0], n[1])

func _middle(id: String) -> Vector2:
	var sum := Vector2.ZERO
	for t: Vector2i in Game.land.tiles_of(id): sum += Vector2(t)
	return sum / Game.land.area(id)

func _text(p: Vector2, text: String, color := Color.WHITE) -> void:
	var f := _canvas.get_theme_default_font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
	var box := Rect2(p.x - w * 0.5, p.y - 11, w, 19)
	for i in 6:
		for b in _busy:
			if b.intersects(box): box.position.y = b.end.y
	_busy.append(box)
	p.y = box.position.y + 11
	_canvas.draw_string_outline(f, (p - Vector2(w * 0.5, -6)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, 6, UiKit.INK)
	_canvas.draw_string(f, (p - Vector2(w * 0.5, -6)).round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, color)

func _tap(e: InputEvent) -> void:
	if _show != WorldMap.Area.RANCH or not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	var id := Game.land.parcel_at(Iso.cell(_m.affine_inverse() * e.position))
	if id != "": land.emit(id)

func _mark(p: Vector2, icon: String, s: float) -> void:
	var r := Rect2(p - Vector2(s, s) * 0.5, Vector2(s, s))
	if _show == WorldMap.Area.TOWN: _busy.append(r.grow(-4))
	_canvas.draw_texture_rect(Art.icon(icon), r, false)
