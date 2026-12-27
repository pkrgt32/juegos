class_name MarketPanel
extends GamePanel
## Precios del día, historial y noticias del mercado.

var chosen := "trigo"

func _init() -> void: super("Precios: oferta y demanda")

func build() -> void:
	var m := Game.market
	var news := "Sin novedades: mercado tranquilo."
	if m.event != "": news = "%s (quedan %d días)" % [Data.market_events[m.event]["name"], m.event_days]
	content.add_child(UiKit.label("Noticias: %s   Ventas totales: %s" % [news, UiKit.money(m.earned_total)], 27))
	var body := UiKit.row(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	var list := UiKit.column(6)
	for id in m.goods():
		var b := UiKit.button("%s  %s" % [Data.item_name(id), UiKit.money(roundi(m.price(id)))], func() -> void:
			chosen = id
			rebuild(), id == chosen, id)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var r := UiKit.row(6)
		r.add_child(UiKit.grow(b))
		var tr := m.trend(id)
		var ic := UiKit.icon("sube" if tr >= 0 else "baja", 28)
		ic.modulate.a = 1.0 if tr != 0 else 0.0
		r.add_child(ic)
		list.add_child(r)
	var sc := UiKit.scroll(list)
	sc.custom_minimum_size.x = 400
	sc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	body.add_child(sc)
	# Conserva el lugar de la lista al elegir otro producto.
	var old: int = get_meta("scroll", 0)
	sc.get_v_scroll_bar().value_changed.connect(func(v: float) -> void: set_meta("scroll", int(v)))
	(func() -> void: if is_instance_valid(sc): sc.scroll_vertical = old).call_deferred()
	var right := UiKit.column(10)
	right.add_child(UiKit.label(Data.item_name(chosen), 40))
	var g := Control.new()
	g.size_flags_vertical = Control.SIZE_EXPAND_FILL
	g.draw.connect(_draw_graph.bind(g))
	right.add_child(g)
	var s := m.supply[chosen]
	var d := m.demand[chosen]
	right.add_child(UiKit.label("Oferta: %s    Demanda: %s    Has vendido: %d" % [_level(s), _level(d), m.sold_total.get(chosen, 0)], 27))
	body.add_child(UiKit.grow(UiKit.inset(right)))

func _level(v: float) -> String: return "muy alta" if v > 1.5 else "alta" if v > 1.12 else "normal" if v > 0.85 else "baja" if v > 0.6 else "muy baja"

func _draw_graph(g: Control) -> void:
	var h: Array = Game.market.history[chosen].duplicate()
	h.append(Game.market.price(chosen))
	var top: float = maxf(1.0, h.max() * 1.15)
	var f := UiKit.theme().default_font
	var area := Rect2(70, 10, g.size.x - 90, g.size.y - 50)
	for i in 4:
		var y := area.end.y - area.size.y * i / 3.0
		g.draw_rect(Rect2(area.position.x, y, area.size.x, 3), Color("b59a7c"))
		g.draw_string(f, Vector2(0, y + 8), "$%d" % roundi(top * i / 3.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UiKit.BROWN)
	var pts := PackedVector2Array()
	for i in h.size(): pts.append(Vector2(area.position.x + area.size.x * i / maxf(1, h.size() - 1), area.end.y - area.size.y * h[i] / top).snappedf(3.0))
	g.draw_polyline(pts, UiKit.RED, 6.0)
	for p in pts: g.draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), UiKit.BROWN)
	g.draw_string(f, Vector2(area.position.x, g.size.y - 6), "Últimos %d días" % (h.size() - 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UiKit.BROWN)
