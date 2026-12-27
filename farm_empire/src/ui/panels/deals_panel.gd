class_name DealsPanel
extends GamePanel
## Libreta: pedidos que ofrecen los vecinos, los aceptados y la próxima subasta. Se abre desde cualquier lugar.

var tab := 0

func _init() -> void:
	super("Pedidos de los vecinos")
	if not Game.deals.active.is_empty(): tab = 1

func build() -> void:
	tabs(["Nuevos (%d)" % Game.deals.offers.size(), "Aceptados (%d)" % Game.deals.active.size(), "Subasta"], tab, func(i: int) -> void:
		tab = i
		rebuild())
	if tab == 2:
		_auction()
		return
	var v := UiKit.column(8)
	var list := Game.deals.offers if tab == 0 else Game.deals.active
	content.add_child(UiKit.label("Pagan más que el mercado. Acepta y entrega antes de la fecha." if tab == 0 else "Lleva los productos al vecino y entrégaselos.", 27))
	content.add_child(UiKit.scroll(v))
	for d in list: v.add_child(row(self, d, false))
	if list.is_empty(): v.add_child(UiKit.label("Hoy no hay pedidos nuevos. Vuelve mañana." if tab == 0 else "No has aceptado ningún pedido.", 40))

func _auction() -> void:
	content.add_child(UiKit.label(Game.auction.when(), 40, UiKit.GREEN if Game.auction.is_open() else UiKit.BROWN))
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	for l in Game.auction.lots:
		var r := UiKit.row(14)
		r.add_child(AuctionPanel.picture(l, 72))
		r.add_child(UiKit.grow(AuctionPanel.describe(l)))
		r.add_child(UiKit.label(l["result"] if l["result"] != "" else "Empieza en " + UiKit.money(l["start"]), 27))
		v.add_child(UiKit.inset(r))
	content.add_child(UiKit.button("Llévame con Gaspar, en la plaza", func() -> void: guide_to(self, "gaspar"), true))

static func guide_to(p: GamePanel, npc: String) -> void:
	Game.deals.guide = npc
	Events.toast.emit("Sigue la flecha hasta %s" % Data.npcs[npc]["name"], "mapa")
	p.close()

static func face(npc: String, h := 72) -> TextureRect:
	var f := TextureRect.new()
	f.texture = Art.tex(str(Data.npcs[npc]["look"]) + "_s_0")
	f.custom_minimum_size = Vector2(h * 0.72, h)
	f.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	f.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	return f

static func hearts(npc: String) -> HBoxContainer:
	var r := UiKit.row(2)
	r.add_child(UiKit.label("Confianza ", 27))
	for i in 5:
		var h := UiKit.icon("corazon", 26)
		h.modulate = Color.WHITE if Game.deals.trust_of(npc) >= i + 1 else Color(0.3, 0.25, 0.3, 0.35)
		r.add_child(h)
	return r

## Un pedido. here: el jugador está con ese vecino y puede entregar.
static func row(p: GamePanel, d: Dictionary, here: bool) -> Control:
	var taken: bool = d["due"] >= 0
	var r := UiKit.row(14)
	if not here: r.add_child(face(d["npc"]))
	r.add_child(UiKit.icon(d["item"], 48))
	var c := UiKit.column(0)
	var top := UiKit.row(8)
	top.add_child(UiKit.label("%d de %s%s" % [d["n"], Data.item_name(d["item"]).to_lower(), "" if here else " para " + str(Data.npcs[d["npc"]]["name"])], 27))
	if d["q"] > 0:
		top.add_child(UiKit.stars(d["q"]))
		top.add_child(UiKit.label("o mejor", 27))
	c.add_child(top)
	if not taken: c.add_child(UiKit.label("Plazo: %d días · llevas %d" % [d["days"], Game.deals.have(d)], 27))
	else:
		var left := Game.deals.days_left(d)
		var when := "vence hoy" if left <= 0 else "vence mañana" if left == 1 else "faltan %d días" % left
		c.add_child(UiKit.label("Entregado %d de %d · llevas %d · %s" % [d["done"], d["n"], Game.deals.have(d), when], 27, UiKit.RED if left <= 0 else UiKit.GREEN if Game.deals.can_finish(d) else UiKit.BROWN))
	if d["rounds"] > 1:
		var ct := "Contrato: %d entregas, una cada %d días" % [d["rounds"], d["every"]] if not taken else "Contrato: entrega %d de %d" % [d["round"], d["rounds"]]
		c.add_child(UiKit.label("%s · premio final %s · multa %s" % [ct, UiKit.money(d["bonus"]), UiKit.money(d["fine"])], 27, Color("8a5b40")))
	r.add_child(UiKit.grow(c))
	r.add_child(UiKit.label(UiKit.money(d["pay"]), 40, UiKit.GREEN))
	var b: Button
	if not taken:
		b = UiKit.button("Aceptar", func() -> void:
			if Game.deals.accept(d): Events.toast.emit("Pedido aceptado", "pedido")
			else: Events.toast.emit("Ya tienes %d pedidos. Entrega uno primero" % int(Data.deals["max_active"]), "pedido")
			p.rebuild(), true)
	elif here:
		b = UiKit.button("Entregar", func() -> void:
			var got := Game.deals.deliver(d)
			if got["pay"] > 0:
				Sfx.play("logro")
				Events.toast.emit("¡Entrega completa! +%s" % UiKit.money(got["pay"]), "moneda")
			else:
				Sfx.play("cosecha")
				Events.toast.emit("Entregaste %d. Faltan %d" % [got["given"], d["n"] - d["done"]], d["item"])
			p.rebuild(), true)
		b.disabled = Game.deals.have(d) == 0
	else: b = UiKit.button("Guíame", func() -> void: guide_to(p, d["npc"]), Game.deals.can_finish(d))
	b.custom_minimum_size.x = 130
	r.add_child(b)
	return UiKit.inset(r)
