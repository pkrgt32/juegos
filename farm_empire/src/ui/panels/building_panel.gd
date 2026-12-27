class_name BuildingPanel
extends GamePanel
## Un edificio del jugador: qué hace ahora, su mejora, y mover o quitar. El granero muestra lo guardado.

var index := -1

func _init(index_: int) -> void:
	index = index_
	super(Game.builds.info(index)["name"])

func build() -> void:
	var b: Dictionary = Game.builds.list[index]
	var i := Game.builds.info(index)
	if b["level"] > 0: (header.get_child(0) as Label).text = "%s · nivel %d" % [i["name"], b["level"]]
	if b["left"] > 0: content.add_child(UiKit.label(("En obra: faltan %d h" if b["level"] == 0 else "Mejorando: faltan %d h. Mientras, sigue funcionando.") % b["left"], 40, Color("8a5b40")))
	if b["level"] == 0: _text(i["desc"])
	elif i["kind"] == "store": _store()
	elif i["kind"] == "factory": _factory(b)
	else: _status(b, i)
	_actions(b)

func _text(t: String) -> void:
	var l := UiKit.label(t, 27)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(l)

func _status(b: Dictionary, i: Dictionary) -> void:
	_text(i["desc"])
	var s := Game.builds.stats(index)
	var near := Game.builds.served(index)
	match i["kind"]:
		"feed":
			var r := UiKit.row(14)
			r.add_child(UiKit.icon("pienso", 48))
			r.add_child(UiKit.grow(UiKit.bar(float(b["feed"]) / float(s["feed"]), Color("e6973c"))))
			r.add_child(UiKit.label("%d de %d" % [int(b["feed"]), int(s["feed"])], 27))
			content.add_child(r)
		"water":
			content.add_child(UiKit.button("Llenar regadera (%d de %d)" % [Game.tools.can_water, Game.tools.can_capacity()], func() -> void:
				if not Game.tools.refill(): Events.toast.emit("La regadera está llena", "")
				rebuild(), true, "gota"))
		"shelter":
			content.add_child(UiKit.label("+%d de espacio · +%d%% de producción · la mitad de enfermedades" % [int(s["room"]), int(float(s["boost"]) * 100)], 27, UiKit.GREEN))
	if i["kind"] in ["sprinkler", "scare", "glass", "workshop"]:
		_text({"sprinkler": "Llega a %d casillas a cada lado." % int(s.get("range", 0)), "scare": "Cuida %d casillas a cada lado." % int(s.get("range", 0)), "glass": "Entra caminando y trabaja la tierra como afuera.", "workshop": "Repara el tractor si está a %d casillas o menos." % int(s.get("range", 0))}[i["kind"]])
		return
	var names: Array = near.map(func(c: int) -> String: return Game.herd.corral_name(c))
	content.add_child(UiKit.inset(UiKit.label("Ayuda a: " + ", ".join(names) if not near.is_empty() else "Ningún corral está cerca. Muévelo a %d casillas o menos de uno." % int(s["range"]), 27, UiKit.GREEN if not near.is_empty() else UiKit.RED)))
	if i["kind"] == "feed":
		var kinds: Array[String] = []
		for c in near:
			for x in Game.herd.kinds(c):
				if not x in kinds: kinds.append(x)
		FoodList.fill(content, b, "feed", float(s["feed"]), kinds, rebuild)

func _factory(b: Dictionary) -> void:
	if not Events.factory_changed.is_connected(_on_factory): Events.factory_changed.connect(_on_factory)
	var list := Factory.jobs(b)
	var top := UiKit.row(14)
	if list.is_empty(): top.add_child(UiKit.grow(UiKit.label("Parado: elige qué hacer." if b.get("auto", "") == "" else "Esperando ingredientes en el granero.", 40)))
	else:
		var j: Dictionary = list[0]
		var r: Dictionary = Data.recipes[j["r"]]
		top.add_child(UiKit.icon(r["out"][0], 48))
		var left := ceili(float(j["n"]) / Factory.lines(index)) * int(r["hours"]) - int(j["t"])
		var c := UiKit.column(4)
		c.add_child(UiKit.label("%s · tandas por hacer: %d · %d h%s" % [r["name"], j["n"], left, "" if list.size() == 1 else " · después hay %d más" % (list.size() - 1)], 27))
		c.add_child(UiKit.bar(float(j["t"]) / float(r["hours"]), Color("e6973c")))
		top.add_child(UiKit.grow(c))
	var got := Factory.ready_count(b)
	if got > 0: top.add_child(UiKit.button("Recoger (%d)" % got, func() -> void:
		if Factory.collect(index) > 0: Sfx.play("cosecha")
		else: Events.toast.emit("Mochila llena", "bolsa")
		rebuild(), true))
	content.add_child(top)
	content.add_child(UiKit.label("Usa lo de tu mochila y tus graneros. Lo hecho se guarda en el granero." if Game.builds.store.capacity() > 0 else "Usa lo de tu mochila. Con un granero, lo hecho se guarda solo.", 27, Color("8a5b40")))
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	for r in Factory.recipes(b["type"]): v.add_child(_recipe(b, r))

func _on_factory(i: int) -> void:
	if i == index and is_inside_tree(): rebuild.call_deferred()

func _recipe(b: Dictionary, id: String) -> Control:
	var d: Dictionary = Data.recipes[id]
	var r := UiKit.row(8)
	var first := true
	for use: Array in d["use"]:
		if not first: r.add_child(UiKit.label("+", 40))
		first = false
		var c := UiKit.column(0)
		c.add_child(UiKit.icon(_best(Factory.options(use)), 48))
		var h := Factory.have(use)
		c.add_child(UiKit.label("%d/%d" % [h, int(use[1])], 27, UiKit.GREEN if h >= int(use[1]) else UiKit.RED))
		r.add_child(c)
	r.add_child(UiKit.label("=", 40))
	var o := UiKit.column(0)
	o.add_child(UiKit.icon(d["out"][0], 48))
	o.add_child(UiKit.label("x%d" % int(d["out"][1]), 27))
	r.add_child(o)
	var t := UiKit.column(0)
	t.add_child(UiKit.label(d["name"], 27))
	var no := Factory.why_not(index, id)
	t.add_child(UiKit.label(no if no != "" else "%d h por tanda" % int(d["hours"]), 27, UiKit.RED if no != "" else Color("8a5b40")))
	r.add_child(UiKit.grow(t))
	if no != "": return UiKit.inset(r)
	var n := Factory.possible(index, id)
	for k: int in [1, n]:
		if k == 1 and n > 1 or k == n:
			var go := UiKit.button("Hacer %d" % maxi(1, k), func() -> void:
				if Factory.order(index, id, k) > 0: Sfx.play("golpe")
				rebuild(), true)
			go.disabled = n == 0
			r.add_child(go)
			if n <= 1: break
	var on: bool = b.get("auto", "") == id
	r.add_child(UiKit.button("Repetir: sí" if on else "Repetir: no", func() -> void:
		b["auto"] = "" if on else id
		if not on and Game.builds.store.capacity() == 0: Events.toast.emit("Para repetir solo, guarda los ingredientes en un granero", "construir")
		rebuild(), on))
	return UiKit.inset(r)

## El ingrediente del que más hay, para el dibujo.
func _best(ids: Array) -> String:
	var best: String = ids[0]
	for id: String in ids:
		if Game.builds.material(id) > Game.builds.material(best): best = id
	return best

func _store() -> void:
	var body := UiKit.row(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	_side(body, "Mochila", Game.inventory, Game.builds.store, "Guardar cosechas", true, "El granero está lleno")
	_side(body, "Granero", Game.builds.store, Game.inventory, "Sacar todo", false, "Mochila llena")

func _side(body: Control, name_: String, from: Inventory, to: Inventory, all: String, crops_only: bool, full: String) -> void:
	var v := UiKit.column(8)
	var top := UiKit.row(10)
	top.add_child(UiKit.grow(UiKit.label("%s: %d de %d" % [name_, from.stacks.size(), from.capacity()], 27)))
	var b := UiKit.button(all, func() -> void:
		BuildSystem.transfer_all(from, to, crops_only)
		Sfx.play("cosecha")
		rebuild(), true)
	b.disabled = from.stacks.is_empty()
	top.add_child(b)
	v.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for k in from.stacks.size():
		var s := InventoryPanel.stack_button(from.stacks[k], false)
		s.pressed.connect(func() -> void:
			Sfx.play("clic")
			if not BuildSystem.transfer(from, to, k): Events.toast.emit(full, "bolsa")
			rebuild.call_deferred())
		grid.add_child(s)
	if from.stacks.is_empty(): v.add_child(UiKit.label("Vacío. Toca algo de la mochila para guardarlo." if not crops_only else "No llevas nada.", 27))
	v.add_child(UiKit.scroll(grid))
	body.add_child(UiKit.grow(v))

func _actions(b: Dictionary) -> void:
	var gap := Control.new()
	if b["level"] == 0 or not Game.builds.info(index)["kind"] in ["store", "feed", "factory"]:
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		content.add_child(gap)
	var cost := Game.builds.next_cost(index)
	var no := ""
	if b["level"] > 0 and b["left"] == 0 and not cost.is_empty():
		no = Game.builds.why_not_pay(cost)
		content.add_child(UiKit.label("Nivel %d: %s · %s%s" % [b["level"] + 1, _gain(cost), BuildPanel.cost_text(cost), "" if no == "" else ". " + no], 27, UiKit.RED if no != "" else Color("8a5b40")))
	var r := UiKit.row(12)
	if b["level"] > 0 and b["left"] == 0 and not cost.is_empty():
		var up := UiKit.button("Mejorar", func() -> void:
			if Game.builds.upgrade(index): Sfx.play("logro")
			rebuild(), true, "sube")
		up.disabled = no != ""
		r.add_child(up)
	r.add_child(UiKit.button("Mover", func() -> void:
		close()
		Events.edit_building.emit(index)))
	r.add_child(UiKit.button("Quitar", func() -> void:
		var stop := Game.builds.why_not_remove(index)
		if stop != "":
			Events.toast.emit(stop, "bolsa")
			return
		var back := Game.builds.refund(index)
		confirm("¿Quitar este edificio? Recuperas %d de madera, pero no el dinero%s." % [back, ", y se pierde la comida del silo" if b["feed"] > 0.0 else ""], func() -> void:
			Game.builds.remove(index)
			Sfx.play("caida")
			close())))
	content.add_child(r)

func _gain(c: Dictionary) -> String:
	match Game.builds.info(index)["kind"]:
		"store": return "%d espacios" % int(c["slots"])
		"feed": return "guarda %d y llega a %d casillas" % [int(c["feed"]), int(c["range"])]
		"scare": return "cuida %d casillas a cada lado" % int(c["range"])
		"water", "sprinkler": return "llega a %d casillas" % int(c["range"])
	if c.has("lines"): return "hace %d a la vez y admite %d tandas" % [int(c["lines"]), int(c["queue"])]
	if c.has("repair"): return "repara más rápido y llega a %d casillas" % int(c["range"])
	return "+%d de espacio y +%d%% de producción" % [int(c["room"]), int(float(c["boost"]) * 100)]
