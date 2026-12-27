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
	v.add_child(UiKit.inset(UiKit.label("Para ampliar, camina a la orilla de tu terreno: se marca lo que puedes comprar junto a él.", 27)))
	for id: String in Data.parcels.keys() + Game.land.plots.keys():
		var r := UiKit.row(12)
		var mine := Game.land.owned.has(id)
		r.add_child(UiKit.icon("casa" if mine else "moneda", 40))
		var c := UiKit.column(0)
		c.add_child(UiKit.label(Game.land.info(id)["name"], 40))
		c.add_child(UiKit.label("%s · %d casillas · fertilidad %d%%" % [_region(id), _area(id), int(Game.land.info(id)["fertility"] * 100)], 27))
		r.add_child(UiKit.grow(c))
		r.add_child(UiKit.label("Tuyo" if mine else UiKit.money(Game.land.price(id)), 40, UiKit.GREEN if mine else UiKit.BROWN))
		r.add_child(UiKit.button("Ver", func() -> void:
			parcel = id
			rebuild()))
		v.add_child(UiKit.inset(r))

func _region(id: String) -> String:
	return Data.regions[Game.world.region_at(Game.land.rect(id).get_center())]["name"]

func _detail() -> void:
	var p := Game.land.info(parcel)
	var plot := LandSystem.is_plot(parcel)
	var r := Game.land.rect(parcel)
	var mine := Game.land.owned.has(parcel)
	content.add_child(UiKit.label(p["name"], 40))
	if p.has("memory"): content.add_child(UiKit.label("Fue de don Francisco. " + str(p["memory"]), 27, Color("b0501f")))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 12)
	var acc := float(p["access"])
	for d: Array in [["Región", _region(parcel)], ["Tamaño", "%d casillas" % _area(parcel) if plot else "%d x %d" % [r.size.x, r.size.y]], ["Fertilidad", "%d%%" % int(p["fertility"] * 100)], ["Suelo", Game.land.soil(parcel)["name"]],
			["Agua", "%d%%" % int(p["water"] * 100)], ["Acceso", "Muy bueno" if acc > 0.8 else "Regular" if acc > 0.5 else "Difícil"], ["Para cultivar", str(_buildable())], ["Valor de venta", UiKit.money(Game.land.sale_value(parcel) if mine or not plot else int(Game.land.price(parcel) * 0.8))]]:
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
	else:
		var price := Game.land.price(parcel)
		var b := UiKit.button("Comprar por " + UiKit.money(price), func() -> void:
			confirm("¿Comprar %s por %s?" % [p["name"], UiKit.money(price)], func() -> void:
				if Game.land.buy(parcel):
					Sfx.play("logro")
					if plot:
						Events.toast.emit("¡Ya es tuyo! Limpia, ara y siembra", "casa")
						close()
						return
				rebuild()), true)
		b.disabled = Game.money < price
		row.add_child(b)
		if plot and not b.disabled: row.add_child(UiKit.label("Cada ampliación cuesta más que la anterior.", 27))
		if b.disabled: row.add_child(UiKit.label("Te faltan " + UiKit.money(price - Game.money), 27, UiKit.RED))
	content.add_child(row)

func _area(id: String) -> int: return Game.land.plot_tiles(id).size() if LandSystem.is_plot(id) else Game.land.rect(id).get_area()

func _buildable() -> int:
	var n := 0
	var r := Game.land.rect(parcel)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if LandSystem.is_plot(parcel) and Data.parcels.has(Game.land.parcel_at(Vector2i(x, y))): continue
			if Game.world.is_arable(Vector2i(x, y)) and Game.world.object_at(Vector2i(x, y)) == "" and not (Game.land.is_path(Vector2i(x, y)) if Game.land.owned.has(parcel) else (x - r.position.x) % 6 == 0 or (y - r.position.y) % 5 == 0) and not Game.herd.tile_at.has(Vector2i(x, y)) and not Game.builds.has(Vector2i(x, y)): n += 1
	return n
