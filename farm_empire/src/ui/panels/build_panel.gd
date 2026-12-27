class_name BuildPanel
extends GamePanel
## Catálogo de lo que se puede construir y lo que cuesta.

func _init() -> void: super("Construir")

func build() -> void:
	content.add_child(UiKit.label("Tienes %s y %d de madera" % ["dinero infinito" if Game.infinite() else UiKit.money(Game.money), Game.builds.material("madera")], 27, UiKit.GREEN))
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	for type: String in Data.buildings:
		var b: Dictionary = Data.buildings[type]
		var no := Game.builds.why_not_pay(b["levels"][0])
		_line(v, Art.tex("b_" + type), b["name"], b["desc"], "%s · %d h de obra · ocupa %d x %d" % [cost_text(b["levels"][0]), Game.builds.work_hours(type), int(b["size"]), int(b["size"])], no, func() -> void:
			close()
			Events.start_building.emit(type))
	_line(v, Art.icon("cerca"), "Cerca", "Arrastra el dedo para ponerla. Con la cerca en la mano, acércate a un tramo para hacerle una puerta.", "1 de madera por tramo", "", func() -> void:
		Game.tools.equip("cerca")
		close(), "Poner")
	_line(v, Art.icon("piso_ladrillo"), "Pisos y caminos", "Tierra, grava, madera, piedra, ladrillo, cemento o asfalto. Elige abajo y arrastra el dedo por tu terreno. Sobre un piso caminas más rápido.", "Gratis a $18 por casilla", "", func() -> void:
		Game.tools.equip("camino")
		close(), "Poner")

static func cost_text(c: Dictionary) -> String: return "%s y %d de madera" % [UiKit.money(int(c["money"])), Game.builds.wood(c)]

func _line(v: Control, picture: Texture2D, name_: String, desc: String, cost: String, no: String, action: Callable, verb := "Construir") -> void:
	var r := UiKit.row(16)
	var p := TextureRect.new()
	p.texture = picture
	p.custom_minimum_size = Vector2(130, 110)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_child(p)
	var c := UiKit.column(0)
	c.add_child(UiKit.label(name_, 40))
	var d := UiKit.label(desc, 27)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(d)
	c.add_child(UiKit.label(cost, 27, Color("8a5b40")))
	if no != "": c.add_child(UiKit.label(no, 27, UiKit.RED))
	r.add_child(UiKit.grow(c))
	var b := UiKit.button(verb, action, true)
	b.custom_minimum_size.x = 170
	b.disabled = no != ""
	r.add_child(b)
	v.add_child(UiKit.inset(r))
