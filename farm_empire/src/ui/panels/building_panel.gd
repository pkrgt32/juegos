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
	if i["kind"] in ["sprinkler", "glass", "workshop"]:
		_text({"sprinkler": "Llega a %d casillas a cada lado." % int(s.get("range", 0)), "glass": "Entra caminando y trabaja la tierra como afuera.", "workshop": "Repara el tractor si está a %d casillas o menos." % int(s.get("range", 0))}[i["kind"]])
		return
	var names: Array = near.map(func(c: int) -> String: return Game.herd.corral_name(c))
	content.add_child(UiKit.inset(UiKit.label("Ayuda a: " + ", ".join(names) if not near.is_empty() else "Ningún corral está cerca. Muévelo a %d casillas o menos de uno." % int(s["range"]), 27, UiKit.GREEN if not near.is_empty() else UiKit.RED)))
	if i["kind"] == "feed":
		var kinds: Array[String] = []
		for c in near:
			for x in Game.herd.kinds(c):
				if not x in kinds: kinds.append(x)
		FoodList.fill(content, b, "feed", float(s["feed"]), kinds, rebuild)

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
	if b["level"] == 0 or not Game.builds.info(index)["kind"] in ["store", "feed"]:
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
		"water", "sprinkler": return "llega a %d casillas" % int(c["range"])
	if c.has("repair"): return "repara más rápido y llega a %d casillas" % int(c["range"])
	return "+%d de espacio y +%d%% de producción" % [int(c["room"]), int(float(c["boost"]) * 100)]
