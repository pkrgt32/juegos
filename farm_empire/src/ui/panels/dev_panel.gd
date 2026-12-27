class_name DevPanel
extends GamePanel
## Modo desarrollador: atajos para probar cualquier parte del juego.

signal travel(to: Vector2)
signal reload

func _init() -> void: super("Modo desarrollador")

func build() -> void:
	var v := UiKit.column(6)
	var sc := UiKit.scroll(v)
	content.add_child(sc)
	var old: int = get_meta("scroll", 0)
	sc.get_v_scroll_bar().value_changed.connect(func(y: float) -> void: set_meta("scroll", int(y)))
	(func() -> void: if is_instance_valid(sc): sc.scroll_vertical = old).call_deferred()
	_group(v, "Dinero", [["Infinito: " + ("Sí" if Settings.infinite else "No"), func() -> void:
		Settings.infinite = not Settings.infinite
		Settings.save()
		Events.money_changed.emit(Game.money), "", Settings.infinite], ["+ $1,000", func() -> void: Game.earn(1000)], ["+ $100,000", func() -> void: Game.earn(100000)]])
	_group(v, "Tiempo: %s %d, %02d:00" % [Game.clock.season_name(), Game.clock.day_of_season(), Game.clock.hour()], [["+1 hora", DevTools.skip.bind(1)], ["+1 día", DevTools.skip.bind(24)], ["Otra estación", DevTools.next_season], ["Ir a la subasta", DevTools.to_auction],
		["Rápido x20", func() -> void: Game.clock.speed = 1 if Game.clock.speed == 20 else 20, "", Game.clock.speed == 20]])
	_group(v, "Clima: " + Game.weather.display_name(), ["sol", "nublado", "lluvia", "tormenta", "nieve"].map(func(w: String) -> Array: return [Data.config["weather"]["names"][w], DevTools.weather.bind(w), "", Game.weather.today == w]))
	_group(v, "Cultivos y terrenos", [["Madurar todo", DevTools.ripen], ["Regar y curar todo", DevTools.tend], ["Comprar todos los terrenos", DevTools.all_land], ["Terminar obras", DevTools.finish_builds], ["Que lleguen pájaros", DevTools.birds]])
	var pairs: Array = Data.animals.keys().map(func(s: String) -> Array: return ["Pareja: " + str(Data.animals[s]["name"]).to_lower(), func() -> void:
		if not DevTools.couple(s): Events.toast.emit("Falta un corral vacío o con espacio", "kit_corral")])
	_group(v, "Animales", [["Corral nuevo", DevTools.give.bind({"kit_corral": 1})], ["Sanos, adultos y listos", DevTools.animals_ready]] + pairs)
	_group(v, "Escuchar", Data.animals.keys().map(func(s: String) -> Array: return [str(Data.animals[s]["name"]), Sfx.play.bind(s)]))
	_group(v, "Mochila", [["Materiales", DevTools.give.bind({"madera": 100, "hierba": 40, "pienso": 40, "medicina": 5, "fertilizante": 10, "remedio": 5})], ["Semillas de todo", DevTools.seeds], ["Llenar práctica", DevTools.full_practice], ["Tractor con todo", DevTools.machines], ["Subir experiencia", DevTools.level_up], ["Ingredientes", DevTools.ingredients], ["Terminar fábricas", DevTools.finish_work], ["Herramientas al máximo", DevTools.max_tools]])
	_group(v, "Pedidos y misiones", [["Pedidos nuevos", DevTools.new_orders], ["Dame lo que piden", DevTools.fill_orders], ["Confianza al máximo", DevTools.full_trust], ["Saltar misión", DevTools.skip_quest]])
	_group(v, "Historia: capítulo %d" % (Game.story.chapter + 1), [["Reparar la casa", Game.story.restore], ["Pasar capítulo", Game.story.advance], ["Ver el final", func() -> void:
		close()
		Events.story_ending.emit()]])
	var places: Array = [["Mi casa", _go.bind(Vector2(138.5, 159.5))]]
	for id: String in Data.npcs:
		if not Data.npcs[id].has("role") or not (Data.npcs[id].has("buys") or Data.npcs[id].has("land") or Data.npcs[id].has("auction")): continue
		places.append([Data.npcs[id]["name"], _go.bind(Vector2(Data.npcs[id]["at"][0], Data.npcs[id]["at"][1]) + Vector2(0, 1))])
	_group(v, "Viajar", places)
	_group(v, "Tu partida", [["Volver a como estaba antes de las pruebas", func() -> void:
		confirm("¿Volver a la partida guardada al activar este modo? Se pierde lo hecho después.", func() -> void: reload.emit())]] if DevTools.has_copy() else [])

func _go(to: Vector2) -> void:
	travel.emit(to)
	close()

## Cada opción: [texto, acción, icono, encendida].
func _group(v: Control, title_: String, options: Array) -> void:
	if options.is_empty(): return
	v.add_child(UiKit.label(title_, 27, Color("8a5b40")))
	var f := HFlowContainer.new()
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	for o: Array in options:
		f.add_child(UiKit.button(o[0], func() -> void:
			o[1].call()
			# La acción pudo cerrar la ventana o abrir una pregunta.
			if is_inside_tree() and not is_queued_for_deletion() and not o[0].begins_with("Volver"): rebuild(), o.size() > 3 and o[3]))
	v.add_child(f)
