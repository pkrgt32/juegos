class_name ShopPanel
extends GamePanel
## Trato con un vecino: vender, comprar o mejorar herramientas.

var npc := ""
var tab := -1

func _init(npc_id := "") -> void:
	npc = npc_id
	super("%s · %s" % [Data.npcs[npc]["name"], Data.npcs[npc]["role"]])

func build() -> void:
	var d: Dictionary = Data.npcs[npc]
	var talk := UiKit.row(16)
	var face := TextureRect.new()
	face.texture = Art.tex(str(d["look"]) + "_s_0")
	face.custom_minimum_size = Vector2(78, 108)
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	talk.add_child(face)
	var line := UiKit.label(d["line"], 27)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	talk.add_child(UiKit.grow(line))
	var purse := UiKit.column(2)
	purse.add_child(UiKit.label("Tienes " + UiKit.money(Game.money), 27, UiKit.GREEN))
	if d.has("budget"): purse.add_child(UiKit.label("Hoy le quedan " + UiKit.money(Game.market.budgets[npc]), 27))
	talk.add_child(purse)
	content.add_child(talk)
	var pages: Array[Array] = []
	if d.has("buys"): pages.append(["Vender", _sell_page])
	if d.has("sells"): pages.append(["Comprar", _buy_page])
	if d.get("shop", false): pages.reverse()
	if d.get("rancher", false):
		pages.append(["Animales", _animals_page])
		pages.append(["Tus animales", _my_animals_page])
	if d.get("smith", false):
		pages.append(["Mejorar", _smith_page])
		pages.append(["Máquinas", _machine_page])
	if d.has("buys"):
		pages.append(["Pedidos", _deals_page])
		# Si ya trae algo pedido, se abre directo en la entrega.
		if tab < 0 and Game.deals.ready_for(npc) > 0: tab = pages.size() - 1
	if pages.is_empty(): return
	tab = clampi(tab, 0, pages.size() - 1)
	tabs(pages.map(func(p: Array) -> String: return p[0]), tab, func(i: int) -> void:
		tab = i
		rebuild())
	pages[tab][1].call()

func _deals_page() -> void:
	content.add_child(DealsPanel.hearts(npc))
	var list := _list()
	for d in Game.deals.active + Game.deals.offers:
		if d["npc"] == npc: list.add_child(DealsPanel.row(self, d, true))
	if list.get_child_count() == 0: list.add_child(UiKit.label("Hoy no necesita nada. Pregunta otro día.", 40))

func _list() -> VBoxContainer:
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	return v

func _line(list: Control, icon: String, name_: String, detail: String, q := 0) -> HBoxContainer:
	var r := UiKit.row(12)
	r.add_child(UiKit.icon(icon, 48))
	var c := UiKit.column(0)
	var top := UiKit.row(8)
	top.add_child(UiKit.label(name_, 27))
	top.add_child(UiKit.stars(q))
	c.add_child(top)
	c.add_child(UiKit.label(detail, 27))
	r.add_child(UiKit.grow(c))
	list.add_child(UiKit.inset(r))
	return r

func _sell_page() -> void:
	var list := _list()
	for s in Game.inventory.stacks.duplicate():
		var id: String = s["id"]
		var q: int = s["q"]
		var mult := Game.market.multiplier(npc, id)
		if mult <= 0.0: continue
		var have: int = s["n"]
		var r := _line(list, id, "%s x%d" % [Data.item_name(id), have], "%s c/u · paga %d%% del mercado" % [UiKit.money(Game.market.quote(npc, id, 1, q)), int(mult * 100)], q)
		var tr := Game.market.trend(id)
		if tr != 0: r.add_child(UiKit.icon("sube" if tr > 0 else "baja", 32))
		for n: int in [1, 10, have]:
			if n == 10 and have <= 10: continue
			var k := mini(n, have)
			var b := UiKit.button("%s\n%s" % ["Todo" if n == have and n != 1 else str(n), UiKit.money(Game.market.quote(npc, id, k, q))], func() -> void: _sell(id, k, q), true)
			b.add_theme_font_size_override("font_size", 27)
			b.custom_minimum_size = Vector2(100, 72)
			r.add_child(b)
	if list.get_child_count() == 0: list.add_child(UiKit.label("No llevas nada que le interese.", 40))

func _sell(id: String, n: int, q: int) -> void:
	var k := Game.market.affordable(npc, id, n, q)
	if k == 0:
		Events.toast.emit("Hoy ya no tiene dinero. Vuelve mañana", "moneda")
		return
	var got := Game.market.sell(npc, id, k, q)
	Sfx.play("moneda")
	Events.toast.emit("Vendiste %d de %s por %s" % [k, Data.item_name(id), UiKit.money(got)], "moneda")
	rebuild()

func _buy_page() -> void:
	var list := _list()
	for id: String in Data.npcs[npc]["sells"]:
		var it: Dictionary = Data.items[id]
		var detail: String = it.get("desc", "")
		if it.has("crop"):
			var c: Dictionary = Data.crops[it["crop"]]
			var when: Array = c["seasons"].map(func(s: float) -> String: return Data.config["season_names"][int(s)])
			detail = "%s · %s %s%s" % [", ".join(when), ("%.1f" % c["days"]).trim_suffix(".0"), "día" if c["days"] == 1.0 else "días", " · vuelve a dar" if c.has("regrow") else ""]
		var r := _line(list, id, Data.item_name(id), detail)
		var p := Game.market.buy_price(id)
		for n: int in [1, 5, 10]:
			var b := UiKit.button("%d\n%s" % [n, UiKit.money(p * n)], func() -> void: _buy(id, n), true)
			b.add_theme_font_size_override("font_size", 27)
			b.custom_minimum_size = Vector2(100, 72)
			b.disabled = Game.money < p * n
			r.add_child(b)

func _buy(id: String, n: int) -> void:
	if Game.market.buy(id, n): Sfx.play("moneda")
	else: Events.toast.emit("Mochila llena" if Game.inventory.room_for(id) < n else "No te alcanza", "")
	rebuild()

func _smith_page() -> void:
	var list := _list()
	list.add_child(UiKit.label("Cada herramienta gana práctica al usarla. Con la práctica llena, la mejoro por dinero y madera.", 27))
	for id: String in Data.tools:
		if int(Data.tools[id]["levels"]) < 2: continue
		var c := Game.tools.upgrade_cost(id)
		var r := _line(list, id, "%s · nivel %d" % [Data.tools[id]["name"], Game.tools.level(id)], Data.tools[id]["how"])
		if c.is_empty():
			r.add_child(UiKit.label("Al máximo", 27, UiKit.GREEN))
			continue
		var need := Game.tools.practice_needed(id)
		var done: int = Game.tools.practice.get(id, 0)
		var p := UiKit.column(2)
		p.custom_minimum_size.x = 190
		p.add_child(UiKit.label("Práctica %d/%d" % [done, need], 27, UiKit.GREEN if done >= need else Color("8a5b40")))
		p.add_child(UiKit.bar(float(done) / need, Color("6cab42")))
		r.add_child(p)
		var have := Game.builds.material("madera")
		r.add_child(UiKit.icon("madera", 40))
		r.add_child(UiKit.label("%d/%d" % [have, int(c["madera"])], 27, UiKit.GREEN if have >= int(c["madera"]) else UiKit.RED))
		var b := UiKit.button(UiKit.money(int(c["money"])), func() -> void:
			if Game.tools.upgrade(id): Sfx.play("logro")
			rebuild(), true)
		b.disabled = done < need or Game.money < int(c["money"]) or have < int(c["madera"])
		r.add_child(b)

func _machine_page() -> void:
	var m := Game.machines
	var list := _list()
	for id: String in ["tractor"] + Data.machines["implements"].keys():
		var d: Dictionary = m.info(id)
		var name_: String = d["name"]
		var detail: String = d["desc"]
		if id == "tractor" and m.level > 0 and m.price(id) > 0:
			name_ += ": pasar al nivel %d" % (m.level + 1)
			detail = "Más rápido y gasta menos diésel" if m.level == 1 else "Trabaja franjas de 5 casillas, más rápido y con menos diésel"
		var r := _line(list, id, name_, detail)
		if id in m.owned or m.price(id) == 0:
			r.add_child(UiKit.label("Ya lo tienes" if id != "tractor" else "Al máximo", 27, UiKit.GREEN))
			continue
		var b := UiKit.button(UiKit.money(m.price(id)), func() -> void:
			var first := m.level == 0
			if m.buy(id):
				Sfx.play("logro")
				if first: Events.toast.emit("¡Tu tractor te espera junto a tu casa!", "tractor")
			rebuild(), true)
		b.custom_minimum_size.x = 130
		b.disabled = m.why_not_buy(id) != ""
		r.add_child(b)

func _animal_line(list: Control, a: Animal, detail: String, text: String, action: Callable) -> Button:
	var r := UiKit.row(12)
	r.add_child(HerdPanel.portrait(a, 80))
	var c := UiKit.column(0)
	c.add_child(UiKit.label(a.title(), 27))
	c.add_child(UiKit.label(HerdPanel.gene_text(a), 27, Color("8a5b40")))
	c.add_child(UiKit.label(detail, 27))
	r.add_child(UiKit.grow(c))
	var b := UiKit.button(text, action, true)
	b.custom_minimum_size.x = 130
	r.add_child(b)
	list.add_child(UiKit.inset(r))
	return b

func _animals_page() -> void:
	var list := _list()
	list.add_child(UiKit.label("Cambian cada día. Genes de 0 a 100: más alto es mejor. Un macho por corral, sin contar sus hijos.", 27))
	for a: Animal in Game.herd.offers:
		var no := Game.herd.why_no_home(a.species, a.sex)
		var info := a.info()
		var gives := "Se vende por peso" if not info.has("product") else "Da " + Data.item_name(info["product"]).to_lower() if a.gives_product() else "Para criar"
		var b := _animal_line(list, a, no if no != "" else "%s · ocupa %d de espacio" % [gives, int(info["space"])], UiKit.money(Game.herd.price(a)), func() -> void:
			if Game.herd.buy(a):
				Sfx.play(a.species)
				Events.toast.emit("%s ya está en tu corral" % a.name, "corazon")
			rebuild())
		b.disabled = no != "" or Game.money < Game.herd.price(a)

func _my_animals_page() -> void:
	var list := _list()
	list.add_child(UiKit.label("Si vendes varios de la misma especie seguidos, el precio baja unos días.", 27))
	for a: Animal in Game.herd.animals.values():
		_animal_line(list, a, "%.1f kg · %s" % [a.weight, Game.herd.detail(a)], UiKit.money(Game.herd.sale_value(a)), func() -> void:
			confirm("¿Vender a %s por %s?" % [a.name, UiKit.money(Game.herd.sale_value(a))], func() -> void:
				Game.herd.sell(a)
				Sfx.play("moneda")
				rebuild()))
	if Game.herd.animals.is_empty(): list.add_child(UiKit.label("Todavía no tienes animales.", 40))
