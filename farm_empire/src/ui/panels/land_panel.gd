class_name LandPanel
extends GamePanel
## Terrenos: lista general (oficina) o detalle de uno (letrero).

var parcel := ""
var from_list := false

func _init(id := "") -> void:
	parcel = id
	from_list = id == ""
	super("Terrenos")

func build() -> void:
	if parcel == "": _list()
	else: _detail()

func _list() -> void:
	content.add_child(UiKit.label("Los precios cambian cada día. Índice de hoy: %d%%" % int(Game.land.price_index * 100), 27))
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	v.add_child(UiKit.inset(UiKit.label("Al comprar una tierra se abren las que la tocan.", 27)))
	var ids: Array = Data.parcels.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return _rank(a) < _rank(b))
	for id: String in ids:
		var r := UiKit.row(12)
		var mine := Game.land.owned.has(id)
		var open := Game.land.is_open(id)
		r.add_child(UiKit.icon("casa" if mine else "moneda" if open else "candado", 40))
		var c := UiKit.column(0)
		c.add_child(UiKit.label(Data.parcels[id]["name"], 40))
		c.add_child(UiKit.label("%d casillas · fertilidad %d%%" % [Game.land.area(id), int(Data.parcels[id]["fertility"] * 100)] if open else "Cerrada. Primero: " + Game.land.keys_for(id), 27))
		r.add_child(UiKit.grow(c))
		r.add_child(UiKit.label("Tuyo" if mine else UiKit.money(Game.land.price(id)), 40, UiKit.GREEN if mine else UiKit.BROWN))
		r.add_child(UiKit.button("Ver", func() -> void:
			parcel = id
			rebuild()))
		v.add_child(UiKit.inset(r))

## Primero lo que se puede comprar, luego lo propio y al final lo cerrado; siempre de barato a caro.
func _rank(id: String) -> float: return float(Data.parcels[id]["price"]) + (100000.0 if Game.land.owned.has(id) else 0.0 if Game.land.is_open(id) else 200000.0)

func _detail() -> void:
	var p := Game.land.info(parcel)
	var mine := Game.land.owned.has(parcel)
	content.add_child(UiKit.label(p["name"], 40))
	if p.has("memory"): content.add_child(UiKit.label("Fue de don Francisco. " + str(p["memory"]), 27, Color("b0501f")))
	if p.has("gift"):
		var g := UiKit.row(12)
		g.add_child(UiKit.icon("estrella", 34))
		g.add_child(UiKit.grow(UiKit.label(p["gift"]["text"], 27, UiKit.GREEN)))
		content.add_child(UiKit.inset(g))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 8)
	for d: Array in [["Tamaño", "%d casillas" % Game.land.area(parcel)], ["Fertilidad", "%d%%" % int(p["fertility"] * 100)], ["Suelo", Game.land.soil(parcel)["name"]],
			["Agua", "%d%%" % int(p["water"] * 100)], ["Para cultivar", str(_buildable())], ["Valor de venta", UiKit.money(Game.land.sale_value(parcel))]]:
		grid.add_child(UiKit.label(d[0], 27, Color("8a5b40")))
		grid.add_child(UiKit.label(d[1], 40))
	content.add_child(UiKit.inset(grid))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(gap)
	content.add_child(UiKit.label("Tienes " + UiKit.money(Game.money), 40, UiKit.GREEN))
	var row := UiKit.row(16)
	if from_list: row.add_child(UiKit.button("Volver", func() -> void:
		parcel = ""
		rebuild()))
	if mine:
		var b := UiKit.button("Vender por " + UiKit.money(Game.land.sale_value(parcel)), func() -> void:
			confirm("¿Vender %s? Perderás lo que tengas sembrado ahí." % p["name"], func() -> void:
				Game.land.sell(parcel)
				Sfx.play("moneda")
				rebuild()))
		var pens := Game.herd.has_corral_on(parcel) or Game.builds.has_build_on(parcel)
		b.disabled = Game.land.owned.size() <= 1 or pens
		row.add_child(b)
		if pens: row.add_child(UiKit.label("Quita primero los corrales y edificios.", 27))
		elif b.disabled: row.add_child(UiKit.label("Es tu único terreno: no puedes venderlo.", 27))
	elif not Game.land.is_open(parcel):
		row.add_child(UiKit.icon("candado", 40))
		row.add_child(UiKit.label("Cerrada. Primero compra: " + Game.land.keys_for(parcel), 27, UiKit.RED))
	else:
		var price := Game.land.price(parcel)
		var b := UiKit.button("Comprar por " + UiKit.money(price), func() -> void:
			confirm("¿Comprar %s por %s?" % [p["name"], UiKit.money(price)], func() -> void:
				if Game.land.buy(parcel): Sfx.play("logro")
				rebuild()), true)
		b.disabled = Game.money < price
		row.add_child(b)
		if b.disabled: row.add_child(UiKit.label("Te faltan " + UiKit.money(price - Game.money), 27, UiKit.RED))
	content.add_child(row)

func _buildable() -> int:
	var n := 0
	for t: Vector2i in Game.land.tiles_of(parcel):
		if Game.world.is_arable(t) and not Game.herd.tile_at.has(t) and not Game.builds.has(t) and not (Game.land.is_path(t) if Game.land.owned.has(parcel) else false): n += 1
	return n
