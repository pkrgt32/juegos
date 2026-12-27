class_name MachinePanel
extends GamePanel
## El tractor: diésel, desgaste e implemento enganchado.

func _init() -> void: super("Tractor")

func build() -> void:
	var m := Game.machines
	(header.get_child(0) as Label).text = "Tractor · nivel %d" % m.level
	var cans := Game.inventory.count("diesel")
	var fill := _gauge("diesel", "Diésel", m.fuel / m.tank(), Color("e6973c"), "Echar bidón (%d)" % cans, func() -> void:
		if m.add_fuel(): Sfx.play("agua")
		rebuild())
	fill.disabled = cans == 0 or m.fuel > m.tank() - 1.0
	var cost := m.repair_cost()
	var fix := _gauge("llave", "Estado", 1.0 - m.wear, Color("6cab42") if m.wear < 0.75 else Color("c0403a"), "Reparar " + UiKit.money(cost), func() -> void:
		if m.repair(): Sfx.play("golpe")
		rebuild())
	fix.disabled = cost <= 0 or Game.money < cost
	if cans == 0 and m.fuel < 40.0: content.add_child(UiKit.label("El diésel lo venden Rosa, en la Tienda, y Ulises, en la Herrería.", 27))
	if m.hitched == "pipa": content.add_child(UiKit.label("Agua en la pipa: %d de %d. Se llena sola cerca del agua o de una bomba." % [m.water, m.water_max()], 27))
	content.add_child(UiKit.label("¿Qué lleva enganchado?", 40))
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	if m.owned.is_empty(): v.add_child(UiKit.label("Aún no tienes implementos. Ulises los vende en la Herrería.", 27))
	for id in m.owned:
		var r := UiKit.row(12)
		r.add_child(UiKit.icon(id, 48))
		var c := UiKit.column(0)
		c.add_child(UiKit.label(m.info(id)["name"], 27))
		c.add_child(UiKit.label(m.info(id)["desc"], 27, Color("8a5b40")))
		r.add_child(UiKit.grow(c))
		var on := m.hitched == id
		var b := UiKit.button("Quitar" if on else "Enganchar", func() -> void:
			if m.hitch("" if on else id): Sfx.play("golpe")
			rebuild(), not on)
		b.custom_minimum_size.x = 170
		r.add_child(b)
		v.add_child(UiKit.inset(r))

func _gauge(icon: String, name_: String, v: float, color: Color, text: String, action: Callable) -> Button:
	var r := UiKit.row(14)
	r.add_child(UiKit.icon(icon, 48))
	var l := UiKit.label(name_, 40)
	l.custom_minimum_size.x = 130
	r.add_child(l)
	r.add_child(UiKit.grow(UiKit.bar(v, color)))
	var b := UiKit.button(text, action, true)
	b.custom_minimum_size.x = 250
	r.add_child(b)
	content.add_child(r)
	return b
