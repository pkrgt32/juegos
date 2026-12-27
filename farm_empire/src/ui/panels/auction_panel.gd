class_name AuctionPanel
extends GamePanel
## Casa de subastas: lotes del día, animales propios y la puja en vivo.

var tab := 0
var _price: Label
var _lead: Label
var _call: Label
var _bid: Button
var _cards: Dictionary[String, Label] = {}
var _last_call := 0

func _init() -> void: super("Subasta · Gaspar")

func _exit_tree() -> void:
	Game.auction.leave()
	super()

static func picture(l: Dictionary, s: int) -> Control:
	return UiKit.icon("mapa", s) if l["kind"] == "land" else HerdPanel.portrait(Animal.from_dict(l["animal"]), s)

static func describe(l: Dictionary) -> VBoxContainer:
	var c := UiKit.column(0)
	if l["kind"] == "land":
		var p: Dictionary = Data.parcels[l["parcel"]]
		c.add_child(UiKit.label("Terreno: " + str(p["name"]), 27))
		c.add_child(UiKit.label("%d casillas · fertilidad %d%% · con Elena cuesta %s" % [Game.land.rect(l["parcel"]).get_area(), int(p["fertility"] * 100), UiKit.money(Game.land.price(l["parcel"]))], 27, Color("8a5b40")))
	else:
		var a := Animal.from_dict(l["animal"])
		c.add_child(UiKit.label(a.title(), 27))
		c.add_child(UiKit.label(HerdPanel.gene_text(a), 27, Color("8a5b40")))
	return c

func build() -> void:
	if not Game.auction.live.is_empty():
		_live()
		return
	content.add_child(UiKit.label("%s     Tienes %s" % [Game.auction.when(), UiKit.money(Game.money)], 27, UiKit.GREEN if Game.auction.is_open() else UiKit.BROWN))
	tabs(["Comprar", "Vender animales"], tab, func(i: int) -> void:
		tab = i
		rebuild())
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	if tab == 0:
		for i in Game.auction.lots.size(): _lot(v, i)
		return
	v.add_child(UiKit.label("Los vecinos pujan por tu animal. Al final decides si lo vendes o te lo quedas.", 27))
	for a: Animal in Game.herd.animals.values():
		var no := Game.auction.why_not_show(a)
		_line(v, {"kind": "own", "animal": a.to_dict()}, no if no != "" else "Vale cerca de " + UiKit.money(AuctionHouse.worth(a)), "Presentar", no == "", func() -> void: Game.auction.show_own(a))
	if Game.herd.animals.is_empty(): v.add_child(UiKit.label("Todavía no tienes animales.", 40))

func _lot(v: Control, i: int) -> void:
	var l := Game.auction.lots[i]
	var no := Game.auction.why_not(i)
	_line(v, l, no if no != "" else "Empieza en " + UiKit.money(l["start"]), "Pujar", no == "", func() -> void: Game.auction.start(i))

func _line(v: Control, l: Dictionary, detail: String, text: String, on: bool, action: Callable) -> void:
	var r := UiKit.row(14)
	r.add_child(picture(l, 80))
	var c := describe(l)
	c.add_child(UiKit.label(detail, 27, UiKit.GREEN if on else UiKit.BROWN))
	r.add_child(UiKit.grow(c))
	var b := UiKit.button(text, func() -> void:
		action.call()
		rebuild(), true)
	b.disabled = not on
	b.custom_minimum_size.x = 130
	r.add_child(b)
	v.add_child(UiKit.inset(r))

func _live() -> void:
	var a := Game.auction.live
	var own: bool = a["lot"]["kind"] == "own"
	_last_call = 0
	var top := UiKit.row(20)
	top.add_child(picture(a["lot"], 76))
	top.add_child(UiKit.grow(describe(a["lot"])))
	content.add_child(UiKit.inset(top))
	_price = UiKit.label("", 54, UiKit.GREEN)
	_lead = UiKit.label("", 40)
	_call = UiKit.label("", 40, UiKit.RED)
	for l: Label in [_price, _lead, _call]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		content.add_child(l)
	var row := UiKit.row(16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.clear()
	for r: Dictionary in a["rivals"]:
		var c := UiKit.column(0)
		var f := DealsPanel.face(r["npc"], 72)
		f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		c.add_child(f)
		var t := UiKit.label("", 27)
		t.custom_minimum_size.x = 170
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.add_child(t)
		_cards[r["npc"]] = t
		row.add_child(UiKit.inset(c))
	content.add_child(row)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(gap)
	var foot := UiKit.row(16)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	_bid = null
	if not a["over"]:
		if own: foot.add_child(UiKit.label("Espera a que terminen de pujar…", 27))
		else:
			_bid = UiKit.button("", _on_bid, true)
			_bid.custom_minimum_size = Vector2(360, 72)
			foot.add_child(_bid)
	elif own:
		foot.add_child(UiKit.button("Quedármelo", func() -> void:
			Game.auction.finish_own(false)
			rebuild()))
		if a["price"] > 0: foot.add_child(UiKit.button("Vender por " + UiKit.money(a["price"]), func() -> void:
			var got := Game.auction.finish_own(true)
			Sfx.play("moneda")
			Events.toast.emit("Vendido por " + UiKit.money(got), "moneda")
			rebuild(), true))
	else: foot.add_child(UiKit.button("Seguir", func() -> void:
		Game.auction.leave()
		rebuild(), true))
	content.add_child(foot)
	_refresh()

func _on_bid() -> void:
	if Game.auction.bid(): Sfx.play("moneda")
	_refresh()

func _refresh() -> void:
	var a := Game.auction.live
	if a.is_empty() or not is_instance_valid(_price): return
	_price.text = UiKit.money(a["price"]) if a["price"] > 0 else "Sale en " + UiKit.money(a["first"])
	_lead.text = "¿Quién da más?" if a["leader"] == "" else "¡Vas ganando tú!" if a["leader"] == "tu" else "Va ganando %s" % Data.npcs[a["leader"]]["name"]
	_call.text = ["", "¡A la una…!", "¡A las dos…!"][Game.auction.call_count()]
	if a["over"]: _call.text = "¡Se cierra en %s!" % UiKit.money(a["price"]) if a["lot"]["kind"] == "own" else a["lot"]["result"]
	_call.add_theme_color_override("font_color", UiKit.GREEN if a["over"] and a["leader"] == "tu" else UiKit.RED)
	for r: Dictionary in a["rivals"]:
		_cards[r["npc"]].text = "%s\n%s" % [Data.npcs[r["npc"]]["name"], UiKit.money(r["bid"]) if r["bid"] > 0 else "-"]
		_cards[r["npc"]].add_theme_color_override("font_color", UiKit.GREEN if a["leader"] == r["npc"] else UiKit.BROWN)
	if _bid != null:
		_bid.disabled = not Game.auction.can_bid()
		_bid.text = "Vas ganando" if a["leader"] == "tu" else "No te alcanza" if _bid.disabled else "Pujar " + UiKit.money(Game.auction.next_bid())

func _process(delta: float) -> void:
	if Game.auction.live.is_empty() or Game.auction.live["over"]: return
	var got := Game.auction.tick(minf(delta, 0.1))
	if got == "fin":
		Sfx.play("golpe")
		if Game.auction.live["leader"] == "tu": Sfx.play("logro")
		rebuild()
		return
	if got != "": Sfx.play("clic")
	if Game.auction.call_count() > _last_call: Sfx.play("golpe")
	_last_call = Game.auction.call_count()
	_refresh()
