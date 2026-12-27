class_name HerdPanel
extends GamePanel
## Corral (comida, agua y lista) y ficha de cada animal, con sus genes y la cruza.

var corral := -1
var animal: Animal
var mating := false
var moving := false
var feeding := false

func _init(corral_ := -1, animal_id := 0) -> void:
	corral = corral_
	if animal_id > 0:
		animal = Game.herd.animals[animal_id]
		corral = animal.corral
	super("Corral")

func build() -> void:
	if Game.herd.corrals[corral] != null: (header.get_child(0) as Label).text = Game.herd.corral_name(corral)
	if Game.herd.corrals[corral] == null: close()
	elif feeding: _feeding()
	elif animal == null: _corral()
	elif mating: _mates()
	elif moving: _homes()
	else: _animal()

static func portrait(a: Animal, s := 84) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Art.tex(a.sprite())
	r.custom_minimum_size = Vector2(s, s)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func gene_text(a: Animal) -> String:
	var parts: Array[String] = []
	for k: String in Data.genes: parts.append("%s %d" % [Data.genes[k], int(a.gene(k) * 100)])
	return "  ".join(parts)

func _supply(icon: String, name_: String, v: float, top: float, text: String, action: Callable) -> void:
	var r := UiKit.row(14)
	r.add_child(UiKit.icon(icon, 48))
	var l := UiKit.label(name_, 40)
	l.custom_minimum_size.x = 130
	r.add_child(l)
	r.add_child(UiKit.grow(UiKit.bar(v / top, Color("e6973c") if icon == "pienso" else Color("4274b5"))))
	var b := UiKit.button(text, action, true)
	b.custom_minimum_size.x = 250
	r.add_child(b)
	content.add_child(r)

func _corral() -> void:
	var c: Dictionary = Game.herd.corrals[corral]
	_supply("pienso", "Comida", c["food"], HerdSystem.FOOD_MAX, "Echar comida", func() -> void:
		feeding = true
		rebuild())
	_diet()
	_supply("gota", "Agua", c["water"], HerdSystem.WATER_MAX, "Echar agua (%d)" % Game.tools.can_water, func() -> void:
		give_water(corral)
		rebuild())
	var list := Game.herd.members(corral)
	_output(list)
	var top := UiKit.row(14)
	top.add_child(UiKit.grow(UiKit.label("Espacio ocupado: %d de %d" % [Game.herd.capacity(corral) - Game.herd.room(corral), Game.herd.capacity(corral)], 27)))
	top.add_child(UiKit.button("Mover corral o puerta", func() -> void:
		close()
		Events.edit_corral.emit(corral)))
	content.add_child(top)
	if Game.herd.kinds(corral).size() > 1: content.add_child(UiKit.label("Hay varios tipos juntos. Toca Ver y luego Otro corral para separarlos.", 27, UiKit.RED))
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	for a in list:
		var r := _row(a, Game.herd.detail(a), "Ver", func() -> void:
			animal = a
			rebuild())
		if a.ready:
			var line := r.get_child(0)
			line.add_child(UiKit.button("Recoger", func() -> void:
				take(a)
				rebuild(), true))
			line.move_child(line.get_child(-1), line.get_child_count() - 2)
		v.add_child(r)
	if list.is_empty():
		v.add_child(UiKit.label("Está vacío. Compra animales a Fermín, en el Rancho del este.", 27))
		v.add_child(UiKit.button("Quitar el corral y guardarlo", func() -> void:
			if Game.herd.remove_corral(corral): close()
			else: Events.toast.emit("No cabe en la mochila", "bolsa")))

## Lo que ha producido el corral, con su botón para guardarlo en la mochila.
func _diet() -> void:
	var kinds := Game.herd.kinds(corral)
	if kinds.is_empty(): return
	var k := Game.herd.diet(corral, kinds[0])
	var likes := " y ".join(Data.animals[kinds[0]]["likes"].map(func(id: String) -> String: return Data.item_name(id).to_lower()))
	content.add_child(UiKit.label(("Comen cosechas: +%d%% de mejora. Lo que más les gusta: %s" % [roundi(k * 100), likes]) if k > 0.005 else "Dales cosechas para que den más. Lo que más les gusta: " + likes, 27, UiKit.GREEN if k > 0.005 else Color("8a5b40")))

func _feeding() -> void:
	var c: Dictionary = Game.herd.corrals[corral]
	var r := UiKit.row(14)
	r.add_child(UiKit.icon("pienso", 48))
	r.add_child(UiKit.label("Comedero", 27))
	r.add_child(UiKit.grow(UiKit.bar(float(c["food"]) / HerdSystem.FOOD_MAX, Color("e6973c"))))
	content.add_child(r)
	_diet()
	FoodList.fill(content, c, "food", HerdSystem.FOOD_MAX, Game.herd.kinds(corral), rebuild)
	content.add_child(UiKit.button("Ver corral", func() -> void:
		feeding = false
		rebuild()))

func _output(list: Array[Animal]) -> void:
	if list.is_empty(): return
	var info := list[0].info()
	for a in list:
		if a.info().has("product"): info = a.info()
	if not info.has("product"):
		content.add_child(UiKit.label("Los %s no dan producto: %s" % [str(info["name"]).to_lower(), "se montan para recorrer el valle más rápido, y se venden bien." if info.has("ride") else "se venden por su peso. Con cosechas engordan más."], 27))
		return
	var ready := list.filter(func(a: Animal) -> bool: return a.ready).size()
	var wait := Game.herd.next_output(corral)
	var r := UiKit.row(14)
	r.add_child(UiKit.icon(info["product"], 48))
	var l := UiKit.label(Data.item_name(info["product"]), 40)
	l.custom_minimum_size.x = 130
	r.add_child(l)
	var text := "Listo para recoger: %d" % ready if ready > 0 else "El próximo en %d h" % wait if wait > 0 else "Aún no hay adultos que produzcan"
	r.add_child(UiKit.grow(UiKit.label(text, 27, UiKit.GREEN if ready > 0 else Color("8a5b40"))))
	var b := UiKit.button("Recoger (%d)" % ready, func() -> void:
		take_all(corral)
		rebuild(), true)
	b.custom_minimum_size.x = 250
	b.disabled = ready == 0
	r.add_child(b)
	content.add_child(r)

func _row(a: Animal, detail: String, text: String, action: Callable) -> Control:
	var r := UiKit.row(14)
	r.add_child(portrait(a, 72))
	var c := UiKit.column(0)
	c.add_child(UiKit.label(a.title(), 27))
	c.add_child(UiKit.label(detail, 27, UiKit.RED if a.sick or a.fed < 0.4 or a.watered < 0.4 else UiKit.GREEN))
	r.add_child(UiKit.grow(c))
	for n in a.needs(): r.add_child(_pin(n))
	r.add_child(UiKit.button(text, action))
	return UiKit.inset(r)

func _pin(n: String) -> TextureRect:
	var p := UiKit.icon("gota", 42)
	p.texture = Art.tex("pin_" + n)
	return p

func _animal() -> void:
	var a := animal
	var body := UiKit.row(20)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	var left := UiKit.column(4)
	left.custom_minimum_size.x = 440
	left.add_child(portrait(a, 130))
	left.add_child(UiKit.label(a.title(), 40))
	for t: String in ["Estado: " + Game.herd.detail(a), "Salud %d%%   Comida %d%%   Agua %d%%" % [int(a.health * 100), int(a.fed * 100), int(a.watered * 100)], "Ánimo %d%%: %s" % [int(a.mood * 100), a.mood_text()],
			"Edad: %d días   Peso: %.1f kg" % [a.age / 24, a.weight], "Generación %d   Vale %s" % [a.generation, UiKit.money(Game.herd.sale_value(a))]]:
		left.add_child(UiKit.label(t, 27))
	body.add_child(left)
	var right := UiKit.column(8)
	right.add_child(UiKit.label("Genes", 40))
	for k: String in Data.genes:
		var r := UiKit.row(12)
		var l := UiKit.label(Data.genes[k], 27)
		l.custom_minimum_size.x = 140
		r.add_child(l)
		r.add_child(UiKit.grow(UiKit.bar(a.gene(k), Color("6cab42"))))
		r.add_child(UiKit.label("%d" % int(a.gene(k) * 100), 27))
		right.add_child(r)
	var hidden: int = maxi(int(a.color[0]), int(a.color[1]))
	right.add_child(UiKit.label("Raza: %s%s" % [a.info()["breeds"][a.coat()], "" if hidden == a.coat() else " · lleva oculto el gen " + str(a.info()["breeds"][hidden])], 27))
	if a.sire > 0: right.add_child(UiKit.label("Padre: %s   Madre: %s" % [_name(a.sire), _name(a.dam)], 27))
	body.add_child(UiKit.grow(UiKit.inset(right)))
	if a.sex == "m" and a.is_adult(): right.add_child(UiKit.label(mating_text(a), 27))
	var row := UiKit.row(12)
	row.add_child(UiKit.button("Ver corral", func() -> void:
		animal = null
		rebuild()))
	var love := UiKit.button("Acariciar", func() -> void:
		if Game.herd.pet(a): Sfx.play(a.species)
		rebuild(), true, "corazon")
	love.disabled = a.petted > 0
	row.add_child(love)
	if a.can_ride(): row.add_child(UiKit.button("Montar", func() -> void:
		if Game.herd.ride(a): Sfx.play("caballo")
		close(), true, "herradura"))
	if a.ready: row.add_child(UiKit.button("Recoger", func() -> void:
		take(a)
		rebuild(), true, a.info()["product"]))
	if a.sick: row.add_child(UiKit.button("Dar medicina (%d)" % Game.inventory.count("medicina"), func() -> void:
		if Game.herd.cure(a): Sfx.play("logro")
		else: Events.toast.emit("No tienes medicina. La vende Fermín en el Rancho", "medicina")
		rebuild(), true, "medicina"))
	if a.is_adult(): row.add_child(UiKit.button("Cruzar", func() -> void:
		mating = true
		rebuild(), true, "corazon"))
	row.add_child(UiKit.button("Otro corral", func() -> void:
		moving = true
		rebuild()))
	content.add_child(row)

func _homes() -> void:
	content.add_child(UiKit.label("¿A qué corral pasa %s? Un solo tipo por corral y un macho, sin contar a sus hijos." % animal.name, 27))
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	for i in Game.herd.corrals.size():
		if not Game.herd.admits(i, animal.species, animal.sex) or i == corral: continue
		var r := UiKit.row(14)
		r.add_child(UiKit.icon("kit_corral", 48))
		r.add_child(UiKit.grow(UiKit.label("%d. %s · espacio libre %d" % [i + 1, Game.herd.corral_name(i), Game.herd.room(i, animal.species)], 40)))
		r.add_child(UiKit.button("Pasar aquí", func() -> void:
			Game.herd.transfer(animal, i)
			Sfx.play(animal.species)
			corral = i
			moving = false
			rebuild(), true))
		v.add_child(UiKit.inset(r))
	if v.get_child_count() == 0: v.add_child(UiKit.label("No hay otro corral vacío o de %s con espacio%s. Fermín vende corrales." % [str(animal.info()["name"]).to_lower(), " y sin otro macho" if animal.sex == "m" else ""], 27))
	content.add_child(UiKit.button("Volver", func() -> void:
		moving = false
		rebuild()))

func _name(id: int) -> String: return Game.herd.animals[id].name if Game.herd.animals.has(id) else "vendido"

func _mates() -> void:
	content.add_child(UiKit.label("¿Con quién cruzar a %s? Cada cría hereda la mitad de los genes de cada uno." % animal.name, 27))
	if animal.sex == "m": content.add_child(UiKit.label(mating_text(animal), 27, UiKit.GREEN if HerdSystem.matings(animal) > 0 else UiKit.RED))
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	for b in Game.herd.members(corral):
		if b.species != animal.species or b.sex == animal.sex or not b.is_adult(): continue
		var f := animal if animal.sex == "h" else b
		var m := b if animal.sex == "h" else animal
		var no := Game.herd.why_not_breed(f, m)
		var detail := no if no != "" else "%d%% de probabilidad%s · %s" % [int(Game.herd.chance(f, m) * 100), " · SON PARIENTES: cría débil" if HerdSystem.are_kin(f, m) else "", gene_text(b)]
		var r := _row(b, detail, "Cruzar", func() -> void: _breed(f, m))
		if no != "": (r.get_child(0).get_child(-1) as Button).disabled = true
		v.add_child(r)
	if v.get_child_count() == 0: v.add_child(UiKit.label("No hay pareja adulta en este corral. Compra %s a Fermín." % ("un " + str(animal.info()["m"]).to_lower() if animal.sex == "h" else "una " + str(animal.info()["h"]).to_lower()), 27))
	content.add_child(UiKit.button("Volver", func() -> void:
		mating = false
		rebuild()))

static func mating_text(m: Animal) -> String:
	return "Cruzas disponibles: %d de %d%s" % [HerdSystem.matings(m), HerdSystem.MATINGS, "" if m.used == 0 else " · recupera una en %d h" % m.rest]

func _breed(f: Animal, m: Animal) -> void:
	if Game.herd.breed(f, m):
		Sfx.play("logro")
		Events.toast.emit("¡%s espera cría!" % f.name, "corazon")
	else: Events.toast.emit("Esta vez no se logró. %s descansa 8 horas" % f.name, "corazon")
	# Desde el macho se sigue en la lista, para cruzarlo con otra hembra.
	mating = animal.sex == "m" and HerdSystem.matings(animal) > 0
	rebuild()

# --- acciones compartidas con tocar directamente en el mundo ---

static func give_water(i: int) -> void:
	if Game.herd.add_water(i) > 0: Sfx.play("agua")
	elif Game.tools.can_water <= 0: Events.toast.emit("Regadera vacía: llénala en un pozo o en el río", "gota")
	else: Events.toast.emit("El bebedero está lleno", "gota")

static func take_all(i: int) -> void:
	var got: Dictionary[String, int] = {}
	var full := false
	for a in Game.herd.members(i):
		if not a.ready: continue
		var g := Game.herd.collect(a)
		if g.is_empty(): full = true
		else: got[g["item"]] = got.get(g["item"], 0) + int(g["amount"])
	if not got.is_empty(): Sfx.play("cosecha")
	for id in got: Events.toast.emit("+%d %s" % [got[id], Data.item_name(id)], id)
	if full: Events.toast.emit("Mochila llena", "bolsa")

static func take(a: Animal) -> bool:
	var got := Game.herd.collect(a)
	if got.is_empty():
		Events.toast.emit("Mochila llena", "bolsa")
		return false
	Sfx.play("cosecha")
	Events.toast.emit("+%d %s" % [got["amount"], Data.item_name(got["item"])], got["item"])
	return true
