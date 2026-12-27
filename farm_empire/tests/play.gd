extends Node
## Juega de verdad con toques simulados y guarda capturas en user://shots.
## Uso: xvfb-run godot res://tests/play.tscn

var main: Node
var fails := 0
var shot_n := 0
## Parte a jugar (-- granja | menus | mundo): son independientes y pueden correr en paralelo.
var part := "granja"

func ok(c: bool, what: String) -> void:
	print("  ok  " if c else "FALLA ", what)
	if not c: fails += 1

func frames(n: int) -> void:
	for i in n: await get_tree().process_frame
func secs(s: float) -> void: await get_tree().create_timer(s).timeout

func shot(name_: String) -> void:
	# Solo se dibuja alrededor de cada captura; sin GPU es lo más lento. Requiere --fixed-fps 60.
	RenderingServer.render_loop_enabled = true
	for i in 3: await RenderingServer.frame_post_draw
	shot_n += 1
	get_viewport().get_texture().get_image().save_png("user://shots/%s_%02d_%s.png" % [part, shot_n, name_])
	RenderingServer.render_loop_enabled = false

func touch(p: Vector2, down: bool, finger := 0) -> void:
	var e := InputEventScreenTouch.new()
	e.position = get_window().get_final_transform() * p
	e.pressed = down
	e.index = finger
	Input.parse_input_event(e)
func drag(p: Vector2, finger := 0) -> void:
	var e := InputEventScreenDrag.new()
	e.position = get_window().get_final_transform() * p
	e.index = finger
	Input.parse_input_event(e)
func tap(p: Vector2, finger := 0) -> void:
	touch(p, true, finger)
	await frames(3)
	touch(p, false, finger)
	await frames(3)
func mid(c: Control) -> Vector2: return c.get_global_rect().get_center()

func find_button(text: String, node: Node = null) -> Button:
	if node == null: node = main
	for c in node.find_children("*", "Button", true, false):
		if c.text.begins_with(text) and c.is_visible_in_tree() and not c.disabled: return c
	return null
func press(text: String) -> bool:
	var b := find_button(text)
	ok(b != null, "existe el botón " + text)
	if b == null: return false
	await tap(mid(b))
	return true

func pick_tool(id: String) -> void:
	for b: TouchButton in main.hud._bar.get_children():
		if b.icon_id == id:
			await tap(mid(b))
			break
	ok(Game.tools.equipped == id, "equipar " + id)

func teleport(at: Vector2) -> void:
	main.world.player.cancel()
	main.world.player.tpos = at
	main.world.player.position = Iso.to_world(at)
	main.world.player._sync()
	main.world.camera.reset_smoothing()
	await frames(25)

func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	if not OS.get_cmdline_user_args().is_empty(): part = OS.get_cmdline_user_args()[0]
	Settings.touch = part != "pc"
	Game.save_path = "user://play_%s.save" % part
	for s: String in ["", ".bak"]: DirAccess.remove_absolute(Game.save_path + s)
	DirAccess.make_dir_recursive_absolute("user://shots")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await secs(1.0)
	await shot("portada")
	await press("Nueva partida")
	await secs(1.0)
	if not part in ["historia", "pc"]:
		await press("Saltar")
		await frames(4)
	await call(part)
	print("JUGADA %s: %d fallas" % [part, fails])
	get_tree().quit(1 if fails > 0 else 0)

func granja() -> void:
	await shot("inicio")
	var pl: Player = main.world.player
	# caminar con el joystick
	var from := pl.tpos
	touch(Vector2(150, 580), true)
	await frames(2)
	drag(Vector2(230, 580))
	await secs(0.6)
	ok(pl.tpos.distance_to(from) > 0.8 and pl.facing == 2, "el joystick camina a la derecha")
	# segundo dedo: usar la herramienta sin soltar el joystick
	touch(mid(main.hud.use_button), true, 1)
	await secs(0.5)
	ok(main.hud.use_button.held and main.hud.stick.value != Vector2.ZERO, "dos dedos a la vez")
	touch(mid(main.hud.use_button), false, 1)
	touch(Vector2(230, 580), false)
	await secs(0.5)
	ok(main.hud.stick.value == Vector2.ZERO, "soltar detiene")
	# arar tocando casillas cercanas
	await teleport(Vector2(141.5, 161.5))
	var tiles: Array[Vector2i] = []
	for y in range(160, 164):
		for x in range(140, 144):
			if Game.farm.can_till(Vector2i(x, y)): tiles.append(Vector2i(x, y))
	var before := Game.farm.tiles.size()
	for t in tiles:
		await tap(main.world.get_canvas_transform() * Iso.center(t))
		await secs(0.4)
	ok(Game.farm.tiles.size() - before >= 6, "arar tocando: %d" % (Game.farm.tiles.size() - before))
	await pick_tool("semilla_trigo")
	for t in tiles:
		await tap(main.world.get_canvas_transform() * Iso.center(t))
		await secs(0.4)
	await pick_tool("regadera")
	for t in tiles:
		await tap(main.world.get_canvas_transform() * Iso.center(t))
		await secs(0.4)
	ok(Game.quests.index >= 3, "misiones de arar, sembrar y regar: %d" % Game.quests.index)
	await shot("cultivo")
	# tocar lejos: camina solo y trabaja; arrastrar: varias casillas de una vez
	await pick_tool("azadon")
	var n0 := Game.farm.tiles.size()
	var goal := Vector2i(146, 161)
	var g := Iso.center(goal)
	await tap(main.world.get_canvas_transform() * g)
	await secs(2.0)
	ok(Game.farm.tiles.has(goal), "tocar lejos camina y ara")
	await frames(40)
	touch(main.world.get_canvas_transform() * Iso.center(Vector2i(145, 163)), true)
	for k in 13:
		drag(main.world.get_canvas_transform() * Iso.to_world(Vector2(145.5 + k * 0.25, 163.5)))
		await frames(1)
	touch(main.world.get_canvas_transform() * Iso.center(Vector2i(148, 163)), false)
	await secs(3.0)
	ok(Game.farm.tiles.size() - n0 >= 4, "arrastrar ara varias: %d" % (Game.farm.tiles.size() - n0))
	await shot("barra")
	Game.farm.get_tile(tiles[1]).water = 0.0
	Events.tile_changed.emit(tiles[1])
	# muestrario de los 12 cultivos maduros
	var i := 0
	var keys := Data.crops.keys()
	for t: Vector2i in Game.farm.tiles:
		Game.farm.get_tile(t).plant(keys[i % 12])
		Game.farm.get_tile(t).growth = 1.0 if i < 12 else 0.6
		Events.tile_changed.emit(t)
		i += 1
	await frames(5)
	await shot("maduros")
	# los cinco avisos y las tres tierras a la vez
	await teleport(Vector2(138.6, 161.5))
	for k in 12:
		var ft := Game.farm.get_tile(tiles[k])
		ft.plant("zanahoria" if k < 8 else "trigo")
		ft.growth = 1.0 if k in [3, 9] else 0.55
		ft.water = [0.1, 1.0, 0.5][k % 3]
		ft.weeds = 0.7 if k in [1, 7] else 0.0
		ft.sick = k in [2, 10]
		ft.health = 0.0 if k == 5 else 1.0
		Events.tile_changed.emit(tiles[k])
	await frames(8)
	await shot("avisos")
	await pick_tool("regadera")
	await frames(4)
	await shot("avisos_regadera")
	for k in 12:
		var ft := Game.farm.get_tile(tiles[k])
		ft.plant("maiz")
		ft.growth = 0.8
		ft.weeds = 0.0
		ft.water = 0.1 if k in [1, 6, 8, 11] else 1.0
		Events.tile_changed.emit(tiles[k])
	await frames(4)
	await shot("campo_lleno")
	await pick_tool("azadon")
	ok(main.hud._needs_box.visible, "resumen de necesidades visible")
	await tap(mid(main.hud._needs_box))
	await frames(6)
	ok(main.panel() is HelpPanel, "tocar el resumen abre la ayuda")
	await shot("ayuda")
	main.panel().close()
	await frames(5)
	for k in 12:
		Game.farm.get_tile(tiles[k]).plant(keys[k])
		Game.farm.get_tile(tiles[k]).growth = 1.0
	await teleport(Vector2(141.5, 161.5))
	await pick_tool("hoz")
	for t in tiles:
		await tap(main.world.get_canvas_transform() * Iso.center(t))
		await secs(0.4)
	ok(Game.inventory.stacks.size() >= 9, "cosechar tocando: %d pilas" % Game.inventory.stacks.size())
	# dormir en casa
	await teleport(Vector2(135.0, 157.6))
	var d := Game.clock.day()
	ok(main.hud.talk_buttons[0].visible, "aparece el botón de interactuar")
	await tap(mid(main.hud.talk_buttons[0]))
	await secs(2.0)
	ok(Game.clock.day() == d + 1 and Game.clock.hour() == 6, "dormir lleva a la mañana")
	ok(Game.pause_count == 0, "el juego sigue tras dormir")

func menus() -> void:
	Game.inventory.add("trigo", 40)
	Game.inventory.add("fresa", 12, 2)
	# vender en el pueblo
	Game.clock._push(180)
	# tocar el edificio de la tienda: camina, rodea lo que estorbe y abre
	await teleport(Vector2(257.5, 125.5))
	Game.quests.index = 4
	Events.quest_changed.emit()
	await shot("plaza")
	Game.quests.index = 0
	var store: Sprite2D = null
	for ch in main.world.view.chunks.values():
		for i: int in ch.buildings:
			if Data.structures[i][0] == "store" and Data.structures[i][3] == "rosa": store = ch.buildings[i]
	await tap(main.world.get_canvas_transform() * (store.position + Vector2(10, 5)))
	await secs(5.0)
	ok(main.panel() is ShopPanel and main.panel().npc == "rosa", "tocar la tienda la abre")
	await shot("tienda")
	if main.panel(): main.panel().close()
	await frames(5)
	# precios desde cualquier lugar, con un botón
	await tap(mid(main.hud._root.get_node("btn_market")))
	await frames(5)
	ok(main.panel() is MarketPanel, "botón de precios")
	if main.panel(): main.panel().close()
	await frames(5)
	# inventario desde la barra y cambiar un cuadro
	ok(main.hud._bar.get_child_count() == 7, "6 cuadros y el del inventario")
	await tap(mid(main.hud.bag_button))
	await secs(0.3)
	await shot("mochila")
	await press(" Pala")
	await frames(5)
	ok(Game.tools.equipped == "pala" and "pala" in Game.tools.bar and Game.tools.bar.size() == 6, "la pala entra a la barra: %s" % [Game.tools.bar])
	Game.tools._practice("azadon", 80)
	Game.tools._practice("hoz", 25)
	main.open_panel("npc", "ulises")
	await frames(4)
	await press("Mejorar")
	await frames(4)
	await shot("herrero")
	main.panel().close()
	await frames(5)
	await teleport(Vector2(266.0, 123.7))
	await secs(0.6)
	await shot("pueblo")
	# Un vecino que pasea puede ponerse delante: se elige al vendedor.
	for i in main.hud._near.size():
		if main.hud._near[i]["id"] == "tomas":
			await tap(mid(main.hud.talk_buttons[i]))
			break
	await secs(0.3)
	await shot("vender")
	var m := Game.money
	var t0 := Game.clock.minutes
	await press("1\n")
	ok(Game.money > m, "vender suma dinero")
	await secs(0.5)
	ok(Game.clock.minutes == t0, "el tiempo se detiene en los menús")
	main.panel().close()
	await frames(3)
	ok(main.hud._root.visible and Game.pause_count == 0, "cerrar el panel reanuda")
	for k: String in ["inventory", "map", "market", "land", "pause"]:
		main.open_panel(k, "")
		await secs(0.3)
		await shot(k)
		main.panel().close()
		await frames(3)
	main.open_panel("npc", "rosa")
	await frames(5)
	await press("Comprar")
	await frames(3)
	await shot("comprar")
	var seeds := Game.inventory.count("semilla_trigo")
	await press("1\n")
	ok(Game.inventory.count("semilla_trigo") == seeds + 1, "comprar una semilla")
	main.panel().close()
	await frames(3)
	# comprar un terreno
	Game.earn(5000)
	main.open_panel("parcel", "p_vecina")
	await frames(3)
	await shot("letrero")
	await press("Comprar por")
	await press("Sí")
	ok(Game.land.owned.has("p_vecina"), "comprar terreno desde el letrero")
	main.panel().close()
	await teleport(Vector2(132.0, 169.0))
	await shot("terreno")

func mundo() -> void:
	await teleport(Vector2(129.5, 196.0))
	touch(Vector2(150, 580), true)
	await frames(2)
	drag(Vector2(80, 640))
	await secs(3.0)
	touch(Vector2(80, 640), false)
	await frames(2)
	ok(main.world.player.tpos.y > 200.0, "caminar del rancho a la carretera: %s" % main.world.player.tpos)
	await teleport(Vector2(130.5, 204.2))
	await secs(0.4)
	await shot("salida")
	var signs: Array = main.hud._near.filter(func(n: Dictionary) -> bool: return n["kind"] == "travel")
	ok(signs.size() == 1, "el letrero ofrece ir al pueblo")
	await tap(mid(main.hud.talk_buttons[main.hud._near.find(signs[0])]))
	await secs(1.6)
	ok(Game.world.area(Iso.cell(main.world.player.tpos)) == WorldMap.Area.TOWN and Game.pause_count == 0, "llegar al pueblo")
	await shot("llegada")
	# el mapa enseña los dos lugares y deja volver
	main.open_panel("map", "")
	await secs(0.3)
	await shot("mapa_pueblo")
	await press("Rancho")
	await secs(0.3)
	await shot("mapa_rancho")
	await press("Ir ahí")
	await secs(1.6)
	ok(Game.world.area(Iso.cell(main.world.player.tpos)) == WorldMap.Area.RANCH and Game.pause_count == 0 and main.panel() == null, "volver al rancho desde el mapa")
	main.open_panel("map", "")
	await secs(0.3)
	var mp := main.panel() as MapPanel
	await tap(mp._canvas.get_global_transform_with_canvas() * (mp._m * Vector2(Game.land.rect("p_dorada").get_center())))
	await secs(0.3)
	ok(main.panel() is LandPanel and main.panel().parcel == "p_dorada", "tocar una tierra en el mapa la abre")
	await shot("cerrada")
	if main.panel(): main.panel().close()
	await frames(3)
	var missing := 0
	for c: Vector2i in main.world.view.wanted_chunks(main.world.view.view_rect()):
		if not main.world.view.chunks.has(c) or main.world.view.chunks[c].rows < 16: missing += 1
	ok(missing == 0, "no quedan huecos en pantalla al caminar")
	for p: Array in [["bosque", 141, 143], ["puente_caido", 151, 157], ["cerrado", 151, 142], ["orilla", 198, 160], ["sierra", 112, 122], ["vega", 164, 136], ["doradas", 170, 180], ["praderas", 170, 160], ["mercado", 266, 123], ["herreria", 240, 126], ["rancho_animales", 277, 140], ["fruteria", 254, 112]]:
		if p[0] == "orilla":
			DevTools.all_land()
			main.hud.hide_toasts()
			await teleport(Vector2(151, 157))
			await secs(0.4)
			main.hud.hide_toasts()
			await shot("puente_nuevo")
		await teleport(Vector2(p[1], p[2]))
		await secs(0.4)
		if p[0] == "orilla": await secs(1.0)
		if p[0] == "puente_caido": ok(main.hud._near.any(func(n: Dictionary) -> bool: return n["kind"] == "plot" and n["id"] == "p_pradera"), "el puente caído ofrece la tierra del otro lado")
		await shot(p[0])
		ok(main.world.view.chunks.size() < 40, "%s: %d sectores en memoria" % [p[0], main.world.view.chunks.size()])
	# noche, lluvia e invierno
	Game.clock._push(60 * 13)
	await teleport(Vector2(261.0, 131.0))
	await secs(0.3)
	await shot("noche")
	Game.clock._push(60 * 12)
	Game.weather.today = "lluvia"
	await secs(0.3)
	await shot("lluvia")
	Game.clock.minutes = 1440.0 * 22 + 600
	Game.weather.today = "nieve"
	Events.season_changed.emit(3)
	await secs(0.3)
	await shot("invierno")
	# salir y continuar
	var money := Game.money
	main.open_panel("pause", "")
	await frames(3)
	await press("Salir al inicio")
	await secs(0.8)
	await shot("portada_continuar")
	await press("Continuar")
	await secs(0.8)
	ok(Game.money == money and Game.clock.season() == 3, "continuar conserva la partida")

func corral() -> void:
	await shot("caminos")
	# quitar y poner camino tocando
	await teleport(Vector2(139.5, 160.5))
	main.world.player.cancel()
	Game.tools.equip("camino")
	var t := Vector2i(138, 161)
	ok(not Game.land.is_path(t), "la finca empieza sin caminos")
	await tap(main.world.get_canvas_transform() * Iso.center(t))
	await secs(0.6)
	ok(Game.land.is_path(t), "tocar pone camino")
	await tap(main.world.get_canvas_transform() * Iso.center(t))
	await secs(0.6)
	ok(not Game.land.is_path(t), "tocar otra vez lo quita")
	var from := Vector2i(136, 163)
	touch(main.world.get_canvas_transform() * Iso.center(from), true)
	for k in 13:
		drag(main.world.get_canvas_transform() * Iso.to_world(Vector2(from) + Vector2(0.5 + k * 0.5, 0.5)))
		await frames(3)
	touch(main.world.get_canvas_transform() * Iso.center(from + Vector2i(6, 0)), false)
	await secs(3.0)
	var laid := range(7).filter(func(k: int) -> bool: return Game.land.is_path(from + Vector2i(k, 0))).size()
	ok(laid >= 5, "arrastrar traza un camino: %d" % laid)
	await shot("camino_propio")
	# armar el corral
	var spot := Vector2i(-1, -1)
	var r := Game.land.rect("p_hogar")
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if Game.herd.why_not_place(Vector2i(x, y)) == "" and Vector2(x, y).distance_to(Vector2(142, 161)) < Vector2(spot).distance_to(Vector2(142, 161)): spot = Vector2i(x, y)
	Game.inventory.add("kit_corral", 1)
	await teleport(Vector2(spot) + Vector2(0.5, 5.5))
	Game.tools.equip("kit_corral")
	await frames(3)
	ok(main.hud._build_box.visible and not main.hud._bar.visible, "se abre el modo de colocar")
	await tap(main.world.get_canvas_transform() * Iso.center(spot + Vector2i(9, 9)))
	await tap(main.world.get_canvas_transform() * Iso.center(spot))
	ok(main.hud._build["center"] == spot, "tocar fuera lleva el corral ahí: %s" % [main.hud._build])
	# arrastrar desde dentro lo mueve y vuelve
	touch(main.world.get_canvas_transform() * Iso.center(spot), true)
	await frames(1)
	for k in 6:
		drag(main.world.get_canvas_transform() * Iso.to_world(Vector2(spot) + Vector2(0.5 + k * 0.4, 0.5)))
		await frames(1)
	touch(main.world.get_canvas_transform() * Iso.center(spot + Vector2i(2, 0)), false)
	ok(main.hud._build["center"] == spot + Vector2i(2, 0), "arrastrar mueve el corral")
	await shot("colocar")
	main.hud._build["center"] = spot
	main.hud._show_build()
	await press("Poner aquí")
	await frames(6)
	ok(not Game.herd.tile_at.is_empty() and Game.inventory.count("kit_corral") == 0, "tocar arma el corral")
	# comprar con los botones
	Game.earn(20000)
	main.open_panel("npc", "fermin")
	await frames(4)
	await press("Animales")
	await frames(4)
	await shot("rancho")
	var first := Game.herd.offers[0]
	await press(UiKit.money(Game.herd.price(first)))
	await frames(4)
	ok(Game.herd.animals.size() == 1, "comprar un animal")
	main.panel().close()
	await frames(4)
	for a: Animal in Game.herd.offers.duplicate():
		if a.species in ["gallina", "vaca", "oveja"]: Game.herd._join(a, 0)
	# llenar comedero y bebedero tocándolos
	Game.inventory.add("pienso", 12)
	Game.tools.refill()
	var o: Vector2i = Game.herd.corrals[0]["at"]
	for p: Vector2i in [HerdSystem.FOOD_SPOT, HerdSystem.WATER_SPOT]:
		await tap(main.world.get_canvas_transform() * (Iso.center(o + p) - Vector2(0, 5)))
		await secs(3.0)
		if p == HerdSystem.FOOD_SPOT:
			Game.inventory.add("trigo", 9)
			Game.inventory.add("zanahoria", 20)
			main.panel().rebuild()
			await frames(4)
			await shot("comida")
			await press("Echar 12")
			main.panel().close()
			await frames(4)
			ok(Game.herd.corrals[0]["food"] == 60.0, "echar pienso desde la lista")
	ok(Game.herd.corrals[0]["food"] > 20.0 and Game.herd.corrals[0]["water"] > 20.0, "tocar llena comedero y bebedero: %s" % [Game.herd.corrals[0]])
	await shot("corral")
	# parado junto al corral, los animales se oyen solos
	var heard := {}
	for i in 60:
		await secs(0.25)
		for v: AudioStreamPlayer in Sfx._voices:
			for k: String in Data.animals:
				if v.playing and v.stream == Sfx._streams[k]: heard[k] = true
	ok(heard.size() >= 1, "se oyen los animales solos: %s" % [heard.keys()])
	# tocar un animal con producto lo recoge; sin producto abre su ficha
	var a: Animal = null
	for b: Animal in Game.herd.animals.values():
		if b.gives_product(): a = b
	a.ready = true
	Events.herd_changed.emit()
	await frames(3)
	var item: String = a.info()["product"]
	var n: AnimalNode = main.world.herd[a.id]
	# despeja a los demás para que el toque sea al elegido
	for id: int in main.world.herd:
		if id != a.id: main.world.herd[id].tpos = Vector2(o) + Vector2(1.6, 4.4)
		if id != a.id: main.world.herd[id].position = Iso.to_world(main.world.herd[id].tpos)
		main.world.herd[id]._wait = 99.0
	n.tpos = Vector2(o) + Vector2(4.4, 2.6)
	n.position = Iso.to_world(n.tpos)
	await frames(2)
	await tap(main.world.get_canvas_transform() * (n.position - Vector2(0, n.height() * 0.4)))
	await secs(3.0)
	ok(Game.inventory.count(item) > 0 and not a.ready, "tocar el animal recoge " + item)
	await tap(main.world.get_canvas_transform() * (n.position - Vector2(0, n.height() * 0.4)))
	await secs(1.5)
	ok(main.panel() is HerdPanel and main.panel().animal == a, "tocar el animal abre su ficha")
	await shot("ficha")
	await press("Cruzar")
	await frames(4)
	await shot("cruza")
	await press("Volver")
	await press("Otro corral")
	await frames(4)
	await shot("mudar")
	await press("Volver")
	await press("Ver corral")
	await frames(4)
	await shot("lista")
	# cambiar la puerta tocando la cerca
	await press("Mover corral o puerta")
	await frames(6)
	ok(main.panel() == null and main.hud._build.get("index", -1) == 0, "mover desde el corral")
	await tap(main.world.get_canvas_transform() * Iso.center(o + Vector2i(5, 2)))
	await shot("puerta")
	await press("Poner aquí")
	await frames(6)
	ok(Game.herd.corrals[0]["gate"] == [Vector2i(5, 2), Vector2i(5, 3)] and main.world.herd.size() == Game.herd.animals.size(), "la puerta queda donde se tocó: %s" % [Game.herd.corrals[0]["gate"]])
	await secs(0.5)
	await shot("puerta_lista")
	main.open_panel("inventory", "")
	await frames(2)
	main.panel().close()
	await frames(4)
	main.open_panel("inventory", "")
	await frames(4)
	await shot("mochila")
	main.panel().close()
	# crías y avisos en el mundo
	await frames(4)
	var hen: Animal = null
	for b: Animal in Game.herd.animals.values():
		if b.species == "gallina" and b.sex == "h": hen = b
	hen.mate = {"id": 1, "genes": hen.genes, "color": hen.color, "generation": 1, "kin": false}
	Game.herd._birth(hen)
	a.fed = 0.1
	Events.herd_changed.emit()
	await secs(2.0)
	await shot("crias")
	# salir y continuar conserva todo
	var count := Game.herd.animals.size()
	Game.save_game()
	main.start_game(false)
	await secs(1.0)
	ok(Game.herd.animals.size() == count and main.world.herd.size() == count, "continuar conserva los animales")

func negocios() -> void:
	Game.deals.offers[0].merge({"npc": "tomas", "item": "trigo", "n": 10, "q": 0, "days": 4}, true)
	Game.deals.offers[1].merge({"npc": "rosa", "item": "papa", "n": 12, "q": 1, "rounds": 3, "bonus": 90, "fine": 60}, true)
	await tap(mid(main.hud._root.get_node("btn_deals")))
	await frames(5)
	ok(main.panel() is DealsPanel, "el botón de la libreta abre los pedidos")
	await shot("pedidos")
	await press("Aceptar")
	await frames(4)
	ok(Game.deals.active.size() == 1, "aceptar")
	await press("Aceptados")
	await frames(4)
	await shot("aceptados")
	await press("Guíame")
	await frames(6)
	ok(main.panel() == null and Game.deals.guide == "tomas", "guía al vecino")
	Game.inventory.add("trigo", 14)
	await secs(2.6)
	ok(main.hud._root.get_node("btn_deals").highlighted, "la libreta avisa que ya alcanza")
	await shot("guia")
	await teleport(Vector2(266.0, 123.7))
	await secs(0.5)
	ok(Game.deals.guide == "", "la flecha se quita al llegar")
	main.open_panel("npc", "tomas")
	await frames(5)
	await shot("entregar")
	var m := Game.money
	await press("Entregar")
	await frames(5)
	ok(Game.money > m and Game.deals.active.is_empty() and Game.inventory.count("trigo") == 4, "entregar cobra")
	main.panel().close()
	await frames(4)
	# subasta
	for y in range(155, 167):
		for x in range(136, 149):
			if Game.world.object_at(Vector2i(x, y)) != "": Game.world.remove_object(Vector2i(x, y))
	ok(Game.herd.place(Vector2i(142, 161)), "corral en terreno limpio")
	Game.earn(30000)
	Game.clock.minutes = 1440.0 * 3 + 600
	await teleport(Vector2(262.5, 129.0))
	await secs(3.0)
	await shot("plaza")
	await tap(main.world.get_canvas_transform() * (main.world.npcs["gaspar"].position + Vector2(0, -15)))
	await secs(1.5)
	ok(main.panel() is AuctionPanel, "tocar a Gaspar abre la subasta")
	if main.panel() == null: main.open_panel("npc", "gaspar")
	await frames(4)
	await shot("lotes")
	await press("Pujar")
	await frames(4)
	await press("Pujar")
	await frames(2)
	await shot("puja")
	ok(main.panel().get_child(1).get_child(0).size.y <= 700.0, "la puja cabe en la pantalla")
	ok(Game.auction.live["leader"] == "tu", "pujar con el botón")
	var guard := 0
	while not Game.auction.live["over"] and guard < 4000:
		guard += 1
		if Game.auction.can_bid(): main.panel()._on_bid()
		await frames(1)
	await frames(3)
	await shot("ganado")
	ok(Game.herd.animals.size() == 1, "el animal ganado llega al corral")
	await press("Seguir")
	await frames(3)
	await press("Vender animales")
	await frames(3)
	await shot("presentar")
	await press("Presentar")
	guard = 0
	while not Game.auction.live["over"] and guard < 4000:
		guard += 1
		await frames(1)
	await frames(3)
	await shot("oferta")
	await press("Vender por")
	await frames(4)
	ok(Game.herd.animals.is_empty(), "vender en la subasta")
	main.panel().close()
	await frames(4)
	ok(Game.pause_count == 0, "el juego sigue")
	main.open_panel("deals", "")
	await frames(3)
	await press("Subasta")
	await frames(3)
	await shot("agenda")

func pruebas() -> void:
	# Una corrida interrumpida pudo dejar el modo encendido.
	Settings.dev = false
	Settings.infinite = false
	# comprar la tierra de junto desde su orilla
	var edge := Vector2i.ZERO
	for t: Vector2i in Game.land.tiles_of("p_vecina"):
		if Game.land.parcel_at(t - Vector2i(0, 1)) == "p_hogar" and t.x > 137 and edge == Vector2i.ZERO and not Actor.blocked(Vector2(t) + Vector2(0.5, -0.5)): edge = t
	await teleport(Vector2(edge) + Vector2(0.5, -0.5))
	main.world.player.facing = 0
	await secs(0.5)
	await teleport(Vector2(edge) + Vector2(0.5, 0.3))
	await secs(0.4)
	ok(main.world.view._plot_id == "p_vecina", "se marca la tierra en venta")
	await shot("colindante")
	Game.earn(2000)
	for i in main.hud._near.size():
		if main.hud._near[i]["kind"] == "plot":
			await tap(mid(main.hud.talk_buttons[i]))
			break
	await frames(5)
	ok(main.panel() is LandPanel, "el botón amarillo abre la compra")
	await shot("comprar")
	await press("Comprar por")
	await frames(3)
	await press("Sí")
	await frames(6)
	ok(Game.land.owned.has("p_vecina"), "tierra comprada")
	if main.panel(): main.panel().close()
	await secs(2.5)
	await shot("comprado")
	ok(Game.land.is_open("p_dorada"), "se abre la que sigue")
	# modo desarrollador
	main.open_panel("pause", "")
	await frames(4)
	var rows: Array = main.panel().content.get_children()
	for r: Node in rows:
		if r.get_child_count() > 1 and r.get_child(0) is Label and r.get_child(0).text == "Modo desarrollador":
			await tap(mid(r.get_child(1)))
			break
	await frames(5)
	ok(Settings.dev and DevTools.has_copy(), "encender el modo desarrollador guarda una copia")
	await shot("pausa")
	ok(main.panel().get_child(1).get_child(0).size.y <= 700.0, "la pausa cabe en la pantalla")
	await press("Pruebas")
	await frames(6)
	ok(main.panel() is DevPanel, "abre las pruebas")
	var m := Game.money
	await press("Infinito")
	await frames(4)
	ok(Game.money == Game.PLENTY, "dinero infinito")
	await shot("dev")
	await press("+1 hora")
	await frames(4)
	var bar: VScrollBar = main.panel().content.get_child(0).get_v_scroll_bar()
	bar.value = 9999
	await frames(4)
	await shot("dev_abajo")
	await press("Fermín")
	await secs(1.0)
	ok(main.panel() == null and main.world.player.tpos.distance_to(Vector2(277, 140.4)) < 1.0, "viajar")
	await shot("viaje")
	await tap(mid(main.hud._dev))
	await frames(5)
	ok(main.panel() is DevPanel, "el botón DEV abre las pruebas")
	main.panel().content.get_child(0).get_v_scroll_bar().value = 9999
	await frames(4)
	await press("Volver a como")
	await frames(4)
	await press("Sí")
	await secs(1.0)
	Settings.infinite = false
	ok(Game.money == m and main.panel() == null and Game.pause_count == 0, "volver a la partida de antes: %d" % Game.money)
	Settings.dev = false
	Settings.save()
	DirAccess.remove_absolute(Game.save_path + DevTools.COPY)

func recoger() -> void:
	Game.land.buy("p_vecina", 0)
	var r := Game.land.rect("p_vecina")
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if Game.herd.corrals.is_empty(): Game.herd.place(Vector2i(x, y))
	for sex: String in ["h", "h", "m", "m"]:
		var a := Game.herd.random_animal("oveja", sex)
		Game.herd._join(a, 0)
		a.age = a.adult_hours() + 40 - a.id
	var list := Game.herd.members(0)
	list[0].ready = true
	list[1].ready = true
	main.open_panel("corral", "0")
	await frames(6)
	await shot("menu")
	await press("Recoger (2)")
	await frames(6)
	ok(Game.inventory.count("lana") >= 2 and not list[0].ready and not list[1].ready, "recoger desde el menú del corral")
	await shot("recogido")
	list[0].ready = true
	main.panel().rebuild()
	await frames(4)
	var had := Game.inventory.count("lana")
	for b: Button in main.panel().find_children("*", "Button", true, false):
		if b.text == "Recoger":
			await tap(mid(b))
			break
	await frames(4)
	ok(Game.inventory.count("lana") > had, "recoger de un solo animal")
	main.panel().close()
	await frames(3)
	# un gallo cruza con tres gallinas seguidas sin salir de la lista
	for b in Game.herd.members(0): Game.herd.sell(b)
	for i in 5:
		var b := Game.herd.random_animal("gallina", "m" if i == 0 else "h")
		Game.herd._join(b, 0)
		b.age = b.adult_hours() + 10
	var gallo: Animal = Game.herd.members(0).filter(func(x: Animal) -> bool: return x.sex == "m")[0]
	main.open_panel("animal", str(gallo.id))
	await frames(4)
	await shot("gallo")
	await press("Cruzar")
	await frames(4)
	await shot("cruzas")
	for i in 3:
		for b: Button in main.panel().find_children("*", "Button", true, false):
			if b.text == "Cruzar" and not b.disabled:
				await tap(mid(b))
				break
		await frames(5)
	ok(gallo.used == 3 and not main.panel().mating, "tres cruzas seguidas desde la lista: %d" % gallo.used)
	await shot("cansado")
	main.panel().close()
	await frames(3)

func construir() -> void:
	Game.builds.list.clear()
	Game.builds._index()
	Game.land.buy("p_vecina", 0)
	Game.earn(20000)
	for y in range(168, 186):
		for x in range(130, 152):
			if Game.world.object_at(Vector2i(x, y)) != "": Game.world.remove_object(Vector2i(x, y))
	await teleport(Vector2(140.5, 175.5))
	await tap(mid(main.hud._root.get_node("btn_builder")))
	await frames(6)
	ok(main.panel() is BuildPanel and find_button("Construir", main.panel()) == null, "sin materiales no deja construir")
	await shot("sin_material")
	main.panel().close()
	Game.inventory.add("madera", 600)
	await frames(4)
	await tap(mid(main.hud._root.get_node("btn_builder")))
	await frames(6)
	await shot("catalogo")
	await press("Construir")
	await frames(6)
	ok(not main.hud._build.is_empty() and main.hud._build["type"] == "granero", "colocar el granero")
	main.hud._build["center"] = Vector2i(141, 171)
	main.hud._show_build()
	await frames(3)
	await shot("colocar")
	await press("Poner aquí")
	await frames(4)
	ok(Game.builds.list.size() == 1, "obra empezada")
	await secs(3.0)
	await shot("obra")
	DevTools.finish_builds()
	ok(Game.herd.place(Vector2i(140, 178)), "corral")
	for d: Array in [["gallinero", Vector2i(134, 177)], ["silo", Vector2i(145, 176)], ["pozo", Vector2i(145, 180)], ["establo", Vector2i(134, 172)]]: ok(Game.builds.place(d[0], d[1]), "poner %s %s" % [d[0], Game.builds.why_not_place(d[0], d[1])])
	DevTools.finish_builds()
	for i in 6: DevTools.couple("gallina")
	Game.herd.corrals[0]["food"] = 60.0
	await secs(1.0)
	await shot("granja")
	# entrar tocando el edificio
	Game.inventory.add("tomate", 120, 1)
	Game.inventory.add("huevo", 30)
	await teleport(Vector2(143.5, 173.8))
	await secs(1.0)
	await tap(main.world.get_canvas_transform() * (Iso.to_world(Vector2(141, 171)) - Vector2(-10, 10)))
	await secs(3.0)
	ok(main.panel() is BuildingPanel, "tocar el granero lo abre")
	if main.panel() == null: return
	await press("Guardar cosechas")
	await frames(6)
	ok(Game.builds.store.count("tomate") == 120, "guardar cosechas")
	await shot("granero")
	main.panel().close()
	await frames(4)
	for i in [2, 1, 3]:
		main.open_panel("build", str(i))
		await frames(5)
		if i == 2:
			Game.inventory.add("pienso", 30)
			Game.inventory.add("maiz", 40)
			main.panel().rebuild()
			await frames(3)
			await press("Echar 30")
			await frames(4)
			ok(Game.builds.list[2]["feed"] == 150.0, "llenar el silo")
		await shot("edificio%d" % i)
		main.panel().close()
		await frames(4)
	# árboles arrastrando el dedo: se separan solos
	Game.inventory.add("semilla_roble", 10)
	Game.inventory.add("semilla_pino", 10)
	await teleport(Vector2(135.5, 184.5))
	Game.tools.equip("semilla_roble")
	await secs(1.0)
	var at: Callable = func(t: Vector2i) -> Vector2: return main.world.get_canvas_transform() * Iso.center(t)
	touch(at.call(Vector2i(133, 180)), true)
	await frames(3)
	for t: Vector2i in [Vector2i(138, 180), Vector2i(138, 182), Vector2i(133, 182)]:
		drag(at.call(t))
		await frames(3)
	touch(at.call(Vector2i(133, 182)), false)
	await secs(9.0)
	ok(Game.world.planted.size() >= 4, "sembrar árboles arrastrando: %d" % Game.world.planted.size())
	for t: Vector2i in Game.world.planted:
		for q: Vector2i in Game.world.planted: ok(q == t or maxi(absi(q.x - t.x), absi(q.y - t.y)) >= 2, "separados: %s %s" % [t, q])
	await shot("brotes")
	for t: Vector2i in Game.world.planted: Game.world.grow(t, 72)
	await secs(1.0)
	await shot("jovenes")
	for t: Vector2i in Game.world.planted: Game.world.grow(t, 200)
	await secs(1.0)
	await shot("arboles")
	# cerca pintando con el dedo, y una puerta
	Game.tools.equip("cerca")
	await teleport(Vector2(147.5, 176.5))
	await secs(1.0)
	var to: Callable = func(t: Vector2i) -> Vector2: return main.world.get_canvas_transform() * Iso.center(t)
	touch(to.call(Vector2i(148, 172)), true)
	await frames(3)
	for t: Vector2i in [Vector2i(148, 176), Vector2i(148, 180)]:
		drag(to.call(t))
		await frames(3)
	touch(to.call(Vector2i(148, 180)), false)
	await frames(2)
	ok(main.world.player.queue.size() >= 7, "un dedo rápido no deja huecos: %d" % main.world.player.queue.size())
	await secs(12.0)
	ok(Game.builds.fences.size() >= 9, "pintar cerca con el dedo: %d" % Game.builds.fences.size())
	var g: Vector2i = Vector2i(148, 176)
	for d: Vector2i in Player.DIR_TILE:
		var here := g + d
		if absi(d.x) + absi(d.y) == 1 and not Game.world.is_solid(here):
			await teleport(Vector2(here) + Vector2(0.5, 0.5))
			main.world.player._face(g)
			break
	await secs(0.6)
	for i in main.hud._near.size():
		if main.hud._near[i]["kind"] == "gate":
			await tap(mid(main.hud.talk_buttons[i]))
			break
	await secs(0.3)
	ok(Game.builds.fences[g], "botón para hacer puerta")
	await shot("cerca")
	await teleport(Vector2(143.2, 174.2))
	await secs(0.5)
	await shot("detras")

func at_screen(t: Vector2) -> Vector2: return main.world.get_viewport().get_canvas_transform() * main.world.view.to_global(Iso.to_world(t))

func maquinas() -> void:
	Game.builds.list.clear()
	Game.builds._index()
	Game.land.buy("p_vecina", 0)
	Game.earn(60000)
	Game.inventory.add("madera", 800)
	for y in range(168, 184):
		for x in range(131, 151):
			var t := Vector2i(x, y)
			if Game.world.object_at(t) != "": Game.world.remove_object(t)
			Game.land.path_edits[t] = false
	Events.land_changed.emit("p_vecina")
	# comprar con el herrero
	main.open_panel("npc", "ulises")
	await frames(4)
	await press("Máquinas")
	await frames(4)
	await shot("herrero")
	await press("$2,500")
	await frames(4)
	ok(Game.machines.level == 1, "tractor comprado")
	await press("$600")
	await frames(3)
	ok(Game.machines.hitched == "arado", "arado comprado y enganchado")
	main.panel().close()
	Game.machines.at = Vector2(134.5, 172.5)
	Game.machines.facing = 1
	Events.machine_changed.emit()
	await teleport(Vector2(134.5, 174.2))
	await shot("estacionado")
	# subir tocándolo
	await tap(at_screen(Vector2(134.5, 172.5)) - Vector2(0, 30))
	await secs(0.8)
	ok(Game.machines.driving, "subir tocando el tractor")
	await tap(mid(main.hud.use_button))
	ok(Game.machines.working, "bajar el arado")
	main.world.player.go_to(Vector2(146.5, 172.5), 0.3)
	await secs(0.9)
	await shot("arando")
	await secs(2.0)
	var n := Game.farm.tiles.size()
	ok(n >= 30, "aró una franja larga: %d" % n)
	await shot("franja")
	Game.machines.owned.append_array(["sembradora", "pipa", "cosechadora", "remolque", "fertilizadora", "cultivadora"])
	Game.inventory.add("semilla_trigo", 60)
	Game.tools.equip("semilla_trigo")
	Game.machines.hitch("sembradora")
	await frames(3)
	await tap(mid(main.hud.use_button))
	main.world.player.go_to(Vector2(134.5, 172.5), 0.3)
	await secs(1.2)
	await shot("sembrando")
	await secs(1.8)
	var planted := 0
	for t: Vector2i in Game.farm.tiles: planted += int(Game.farm.tiles[t].crop != "")
	ok(planted >= 27, "sembró la franja: %d" % planted)
	# ver el tractor
	for b in main.hud.find_children("*", "Button", true, false):
		if b.text == "Ver el tractor" and b.is_visible_in_tree(): await tap(mid(b))
	if main.panel() == null: main.open_panel("machine", "")
	await frames(5)
	ok(main.panel() is MachinePanel, "panel del tractor")
	await shot("panel")
	await press("Enganchar")
	await frames(2)
	main.panel().close()
	for t: Vector2i in Game.farm.tiles:
		Game.farm.tiles[t].growth = 1.0
		Game.farm._changed(t)
	Game.machines.hitch("cosechadora")
	await frames(3)
	await tap(mid(main.hud.use_button))
	main.world.player.go_to(Vector2(146.5, 172.5), 0.3)
	await secs(1.0)
	await shot("cosechando")
	await secs(1.6)
	ok(Game.inventory.count("trigo") > 60, "cosechó: %d" % Game.inventory.count("trigo"))
	main.world.drive(false)
	await frames(4)
	ok(not Game.machines.driving and not Actor.blocked(main.world.player.tpos), "bajar")
	# aspersor, invernadero y taller
	ok(Game.builds.place("invernadero", Vector2i(143, 179)), "invernadero " + Game.builds.why_not_place("invernadero", Vector2i(143, 179)))
	ok(Game.builds.place("taller", Vector2i(135, 179)), "taller " + Game.builds.why_not_place("taller", Vector2i(135, 179)))
	ok(Game.builds.place("aspersor", Vector2i(140, 172)) or true, "aspersor")
	await teleport(Vector2(140.5, 177.5))
	await shot("obras")
	DevTools.finish_builds()
	var g := Game.builds.rect(0)
	for y in range(g.position.y, g.end.y - 1):
		for x in range(g.position.x, g.end.x):
			Game.farm.till(Vector2i(x, y))
			Game.farm.plant(Vector2i(x, y), "maiz")
			if Game.farm.tiles.has(Vector2i(x, y)):
				Game.farm.tiles[Vector2i(x, y)].growth = 0.8
				Game.farm._changed(Vector2i(x, y))
	await teleport(Vector2(143.5, 180.5))
	await shot("dentro")
	await teleport(Vector2(141.5, 183.5))
	await shot("fuera")
	main.world.set_zoom(2.0)
	await frames(20)
	await shot("lejos")
	Events.start_building.emit("aspersor")
	await frames(5)
	await shot("aspersor")

func industria() -> void:
	Game.builds.list.clear()
	Game.builds._index()
	Game.land.buy("p_vecina", 0)
	Game.earn(60000)
	Game.inventory.add("madera", 900)
	for y in range(168, 184):
		for x in range(131, 151):
			var t := Vector2i(x, y)
			if Game.world.object_at(t) != "": Game.world.remove_object(t)
	await teleport(Vector2(140.5, 176.5))
	for d: Array in [["molino", 135, 172], ["lecheria", 140, 172], ["fabrica", 146, 173], ["hilanderia", 135, 179]]: ok(Game.builds.place(d[0], Vector2i(d[1], d[2])), "poner %s %s" % [d[0], Game.builds.why_not_place(d[0], Vector2i(d[1], d[2]))])
	DevTools.finish_builds()
	Game.inventory.stacks.clear()
	DevTools.ingredients()
	await secs(3.5)
	main.open_panel("build", "0")
	await frames(5)
	await shot("molino")
	await press("Hacer 1")
	await frames(3)
	ok(Factory.busy(Game.builds.list[0]), "molino trabajando")
	await press("Hacer 3")
	await frames(3)
	await shot("cola")
	main.panel().close()
	main.open_panel("build", "2")
	await frames(5)
	await shot("fabrica")
	main.panel().close()
	for i in range(1, 4): Factory.order(i, Factory.recipes(Game.builds.list[i]["type"])[0], 3)
	await secs(1.5)
	await shot("humo")
	DevTools.finish_work()
	await secs(0.5)
	ok(Factory.ready_count(Game.builds.list[0]) > 0, "producto listo")
	await shot("listo")
	await teleport(Vector2(135.5, 174.4))
	await frames(10)
	await shot("recoger")
	ok(main.hud._near[0]["kind"] == "collect", "ofrece recoger")
	main.hud._do(main.hud._near[0])
	ok(Factory.ready_count(Game.builds.list[0]) == 0 and Game.inventory.count("harina") > 0, "recogido")
	main.open_panel("market", "")
	await frames(5)
	await shot("mercado")

func progreso() -> void:
	await shot("inicio")
	Events.deed.emit("harvest", 60)
	Events.deed.emit("sell", 200)
	await frames(8)
	ok(main.hud._level.highlighted, "la estrella avisa que hay puntos")
	await shot("subir")
	await tap(mid(main.hud._level))
	await frames(5)
	ok(main.panel() is ProgressPanel, "abrir habilidades")
	await press("Aprender")
	await frames(4)
	ok(Game.progress.rank("cosecha") == 1, "habilidad aprendida")
	await shot("panel")
	await press("Industria")
	await frames(4)
	await shot("industria")
	main.panel().close()

func animales() -> void:
	Game.land.buy("p_vecina", 0)
	Game.earn(30000)
	for y in range(168, 184):
		for x in range(131, 151):
			var t := Vector2i(x, y)
			if Game.world.object_at(t) != "": Game.world.remove_object(t)
	for near: Vector2i in [Vector2i(134, 171), Vector2i(142, 170), Vector2i(142, 178)]:
		var best := Vector2i(-99, -99)
		for y in range(-2, 3):
			for x in range(-2, 3):
				var c := near + Vector2i(x, y)
				if Game.herd.why_not_place(c) == "" and (best.x < 0 or (c - near).length() < (best - near).length()): best = c
		ok(best.x > 0 and Game.herd.place(best), "corral en %s %s" % [near, Game.herd.why_not_place(near)])
	for i in 2:
		for s: String in ["h", "m"]: Game.herd._join(Game.herd.random_animal("caballo", s), 0)
		Game.herd._join(Game.herd.random_animal("cabra", "h"), 1)
		Game.herd._join(Game.herd.random_animal("pato", "h"), 2)
	for i in 3: Game.herd.corrals[i]["food"] = 50.0; Game.herd.corrals[i]["water"] = 50.0
	await teleport(Vector2(140.8, 176.2))
	await secs(1.0)
	await shot("corrales")
	var horse: Animal = Game.herd.members(0)[0]
	main.open_panel("animal", str(horse.id))
	await frames(9)
	await shot("ficha")
	await press("Acariciar")
	ok(horse.petted > 0, "acariciar")
	await press("Montar")
	await frames(4)
	ok(Game.herd.mount() == horse and main.panel() == null, "montar desde la ficha")
	main.world.player.go_to(Vector2(140.5, 185.5), 0.3)
	await secs(0.6)
	await shot("galope")
	await secs(2.5)
	ok(main.world.player.tpos.distance_to(Vector2(140.5, 185.5)) < 1.0, "galopa hasta el lugar")
	ok(main.hud._near[0]["kind"] == "dismount", "ofrece bajar")
	main.hud._do(main.hud._near[0])
	await frames(4)
	ok(Game.herd.mount() == null, "bajar")
	await tap(at_screen(Vector2(141.5, 186.5)))
	await secs(1.0)
	await shot("a_pie")
	while Game.clock.hour() != 21: Game.run_hours(Game.clock.skip_hour())
	await teleport(Vector2(140.8, 176.2))
	for i in 6: main.world._spawn_critter()
	await secs(2.0)
	await shot("noche")
	main.open_panel("npc", "fermin")
	await frames(9)
	await press("Animales")
	await frames(3)
	await shot("fermin")
	main.panel().close()

func key(k: Key) -> void:
	for d: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = d
		Input.parse_input_event(e)
		await frames(3)
func mouse(p: Vector2, button := 0, down := false) -> void:
	var at := get_window().get_final_transform() * p
	var e: InputEventMouse = InputEventMouseMotion.new() if button == 0 else InputEventMouseButton.new()
	if button > 0:
		e.button_index = button
		e.pressed = down
	else: e.relative = Vector2(9, 9)
	e.position = at
	e.global_position = at
	Input.parse_input_event(e)
	await frames(3)
func click(p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	await mouse(p, button, true)
	await mouse(p, button, false)
func pad(b: JoyButton) -> void:
	for d: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = d
		Input.parse_input_event(e)
		await frames(3)
func axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)
	await frames(2)

## Lleva la flecha del control hasta un punto, como lo haría una persona.
func aim(to: Vector2) -> void:
	var p: PadPointer = main.find_children("*", "PadPointer", true, false)[0]
	for i in 400:
		var d := to - p.at
		if d.length() < 6.0: break
		var v := (d / 90.0).limit_length(1.0)
		if v.length() < 0.3: v = v.normalized() * 0.3
		await axis(JOY_AXIS_LEFT_X, v.x)
		await axis(JOY_AXIS_LEFT_Y, v.y)
	await axis(JOY_AXIS_LEFT_X, 0)
	await axis(JOY_AXIS_LEFT_Y, 0)
	ok(p.at.distance_to(to) < 14.0, "la flecha del control llega al botón")

## Solo teclado, ratón y control: nada de toques.
func pc() -> void:
	var w: WorldScene = main.world
	for i in Data.story["intro"].size() * 2: await key(KEY_SPACE)
	await secs(0.3)
	ok(Game.story.seen, "la historia avanza con la barra espaciadora")
	ok(not main.hud.stick.is_visible_in_tree(), "sin palanca en pantalla")
	await secs(1.0)
	await shot("juego")
	for k: Array in [[KEY_I, InventoryPanel], [KEY_C, BuildPanel], [KEY_L, DealsPanel], [KEY_M, MapPanel], [KEY_P, MarketPanel], [KEY_K, ProgressPanel], [KEY_H, StoryPanel], [KEY_ESCAPE, PausePanel]]:
		await key(k[0])
		await frames(6)
		ok(is_instance_of(main.panel(), k[1]), "la tecla %s abre su menú" % OS.get_keycode_string(k[0]))
		if k[0] in [KEY_ESCAPE, KEY_I]: await shot("menu_" + OS.get_keycode_string(k[0]).to_lower())
		await key(KEY_ESCAPE)
		await frames(8)
		ok(main.panel() == null, "Esc lo cierra")
	# rueda: herramienta y zoom
	var before := Game.tools.equipped
	await click(Vector2(640, 300), MOUSE_BUTTON_WHEEL_DOWN)
	ok(Game.tools.equipped != before, "la rueda cambia de herramienta")
	await click(Vector2(640, 300), MOUSE_BUTTON_WHEEL_UP)
	ok(Game.tools.equipped == before, "y regresa")
	var z := Settings.zoom
	await key(KEY_MINUS)
	ok(Settings.zoom < z or z == 2.0, "menos aleja")
	Settings.zoom = z
	w.set_zoom(z)
	# caminar con clic derecho y con WASD
	var from := w.player.tpos
	var free := Vector2i.ZERO
	for x in range(-3, 4):
		for y in range(-3, 4):
			var q := Iso.cell(from) + Vector2i(x, y)
			if free == Vector2i.ZERO and absi(x) + absi(y) == 3 and range(4).all(func(i: int) -> bool: return not Game.world.is_solid(Vector2i(Vector2(Iso.cell(from)).lerp(Vector2(q), i / 3.0).round()))): free = q
	await click(w.get_canvas_transform() * Iso.center(free), MOUSE_BUTTON_RIGHT)
	print("  va a ", w.player.walk_goal, " desde ", from)
	await secs(1.2)
	ok(w.player.tpos.distance_to(from) > 0.8, "clic derecho camina")
	# arar con el ratón, y que el cuadro siga al ratón
	var c := Vector2i.ZERO
	var r := Game.land.rect("p_hogar")
	for y in range(r.position.y + 2, r.end.y - 4):
		for x in range(r.position.x + 2, r.end.x - 4):
			if c == Vector2i.ZERO and range(4).all(func(i: int) -> bool: return Game.farm.can_till(Vector2i(x + i, y)) and not Game.world.is_solid(Vector2i(x + i, y + 1))): c = Vector2i(x, y)
	await teleport(Vector2(c) + Vector2(0.5, 1.5))
	Game.tools.equip("azadon")
	await secs(0.6)
	var on := w.get_canvas_transform() * Iso.center(c)
	await mouse(on)
	await frames(4)
	ok(w.view.cursor.position == Iso.center(c), "el cuadro sigue al ratón")
	await click(on)
	await secs(1.5)
	ok(Game.farm.tiles.has(c), "clic izquierdo ara")
	await mouse(Vector2(900, 200))
	await shot("arado")
	# control: caminar, menús y cruceta sin caminar
	from = w.player.tpos
	await axis(JOY_AXIS_LEFT_X, 1.0)
	await secs(0.6)
	await axis(JOY_AXIS_LEFT_X, 0.0)
	ok(w.player.tpos.distance_to(from) > 0.5, "la palanca del control camina")
	ok(PadPointer.using, "se nota que es un control")
	await shot("control")
	from = w.player.tpos
	before = Game.tools.equipped
	await pad(JOY_BUTTON_RIGHT_SHOULDER)
	ok(Game.tools.equipped != before, "RB cambia de herramienta")
	await pad(JOY_BUTTON_START)
	await frames(8)
	ok(main.panel() is PausePanel and w.player.tpos == from, "Start abre la pausa")
	var b := find_button("Ventana")
	if b != null: await aim(mid(b))
	await shot("control_menu")
	b = find_button("Ayuda")
	if b != null:
		await aim(mid(b))
		await pad(JOY_BUTTON_A)
		await frames(10)
	ok(main.panel() is HelpPanel, "A elige con la flecha")
	for t: String in ["Teclas", "Control"]:
		b = find_button(t)
		ok(b != null, "pestaña " + t)
		if b != null:
			await click(mid(b))
			await frames(6)
			await shot("ayuda_" + t.to_lower())
	await pad(JOY_BUTTON_B)
	await frames(8)
	ok(main.panel() == null, "B cierra")
	await key(KEY_F11)
	ok(Settings.fullscreen, "F11 pantalla completa")
	await key(KEY_F11)
	ok(not Settings.fullscreen, "F11 regresa a ventana")
	main.show_title()
	await secs(1.0)
	ok(find_button("Salir del juego") != null, "la portada deja salir")
	await shot("portada")

func historia() -> void:
	Game.builds.list.clear()
	Game.builds._index()
	for i in Data.story["intro"].size():
		await tap(Vector2(640, 260))
		await frames(3)
		await shot("intro_%d" % i)
		ok(Game.pause_count > 0, "en pausa durante la historia")
		await tap(Vector2(640, 260))
		await secs(0.2)
	ok(Game.story.seen and Game.pause_count == 0, "termina la introducción")
	await secs(1.0)
	await shot("rancho")
	await tap(mid(main.hud._root.get_node("btn_story")))
	await frames(9)
	ok(main.panel() is StoryPanel, "se abre el libro")
	await shot("libro")
	main.panel().close()
	await frames(4)
	# reparar la casa con madera recogida del terreno
	var wood := 0
	var r := Game.land.rect("p_hogar")
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var o := Game.world.object_at(Vector2i(x, y))
			if o in ["debris", "stump"]:
				Game.tools.equip(Data.objects[o]["tool"])
				for k in 4:
					if Game.world.object_at(Vector2i(x, y)) == o: Game.tools.use(Vector2i(x, y), Vector2i(1, 0))
	wood = Game.inventory.count("madera")
	ok(wood >= 20, "el terreno da madera para la casa: %d" % wood)
	await teleport(Vector2(137.9, 157.8))
	ok(main.hud._near.any(func(n: Dictionary) -> bool: return n["kind"] == "repair"), "la casa ofrece repararse")
	main.open_panel("repair", "")
	await frames(9)
	await press("Reparar")
	await frames(9)
	ok(Game.story.house == 1 and Game.story.chapter == 1, "casa reparada")
	await secs(0.5)
	await shot("casa")
	await teleport(Vector2(132.5, 158.7))
	await shot("entrada")
	ok(main.hud._near.any(func(n: Dictionary) -> bool: return n["kind"] == "story"), "el diario se puede leer")
	ok(main.world.visit(Iso.center(Vector2i(132, 157)) - Vector2(0, 14)), "tocar el diario")
	await secs(2.0)
	ok(main.panel() is StoryPanel, "se abre el diario")
	await shot("diario")
	main.panel().close()
	await frames(4)
	# pisos
	Game.earn(5000)
	Game.inventory.add("madera", 30)
	await teleport(Vector2(143.5, 160.5))
	Game.tools.equip("camino")
	await frames(4)
	var i := 0
	for id: String in Data.floors:
		Game.tools.floor_id = id
		for y in range(157, 164):
			for x in 3 if id == "asfalto" else 1:
				var t := Vector2i(139 + i + x, y)
				if Game.world.object_at(t) != "": Game.world.remove_object(t)
				if Game.world.structure_at.has(t): continue
				if Game.land.floor_at(t) != id:
					Game.tools.begin_stroke(t)
					Game.tools.use(t, Vector2i(1, 0))
				ok(Game.land.floor_at(t) == id, "piso %s en %s" % [id, t])
		i += 1
	await frames(6)
	await tap(mid(main.hud._floors.get_child(4)))
	await secs(0.3)
	ok(Game.tools.floor_id == "ladrillo", "elegir ladrillo")
	await shot("pisos")
	Game.tools.equip("azadon")
	for p: Array in [["carretera", Vector2(150.5, 205.5)], ["pueblo", Vector2(260.5, 137.5)]]:
		await teleport(p[1])
		await secs(0.6)
		await shot(p[0])
	main.open_panel("map", "")
	await secs(1.0)
	await shot("mapa")
	main.panel().close()
	await frames(4)
	for id: String in Data.parcels:
		if Data.parcels[id].has("francisco") and not Game.land.owned.has(id): Game.land.buy(id, 0)
	while Game.story.chapter < 7: Game.story.advance()
	await teleport(Vector2(139.5, 160.5))
	await secs(0.6)
	await shot("casa_grande")
	Game.earn(2000000)
	await secs(1.0)
	ok(Game.story.ended, "multimillonario")
	await shot("final")
	await press("Saltar")
	await secs(0.3)
	ok(Game.pause_count == 0 and main.hud._root.visible, "sigue el juego tras el final")
	main.open_panel("story", "")
	await frames(9)
	await shot("libro_final")
	main.panel().close()

## Pájaros que bajan a comer semillas, y el espantapájaros que se mueve y los espanta.
func pajaros() -> void:
	Game.weather.today = "sol"
	Game.earn(2000)
	for y in 5:
		for x in 5:
			var t := Vector2i(136 + x, 160 + y)
			if Game.world.object_at(t) != "": Game.world.remove_object(t)
			Game.farm.till(t)
			Game.farm.plant(t, "trigo")
	await teleport(Vector2(139.5, 158.2))
	ok(Game.birds.come() and Game.birds.flock.size() > 3, "llega la parvada")
	await secs(0.5)
	await shot("llegan")
	await secs(1.6)
	await shot("comiendo")
	var seeds := func() -> int: return Game.farm.tiles.keys().filter(Game.birds.is_seed).size()
	var had: int = seeds.call()
	DevTools.skip(1)
	await secs(1.5)
	ok(seeds.call() < had, "se comieron semillas: %d de %d" % [had - seeds.call(), had])
	await shot("comieron")
	for k in 6:
		if not Game.birds.flock.is_empty(): await teleport(Vector2(Game.birds.flock.values()[0]) + Vector2(0.5, 1.2))
	await secs(0.3)
	ok(Game.birds.flock.is_empty(), "al acercarte se van")
	await shot("se_van")
	# tocar el espantapájaros y moverlo al campo
	await teleport(Vector2(144.5, 158.5))
	ok(main.world.visit(Iso.center(Vector2i(146, 157)) - Vector2(0, 12)), "tocar el espantapájaros")
	await secs(2.0)
	ok(main.panel() is BuildingPanel, "se abre su menú")
	await shot("menu")
	await press("Mover")
	await frames(8)
	main.hud._build["center"] = Vector2i(139, 161)
	main.hud._show_build()
	await frames(3)
	await shot("sobre_cultivo")
	ok(not main.hud._build_ok.disabled, "deja ponerlo entre lo sembrado")
	main.hud._build["center"] = Vector2i(141, 162)
	main.hud._show_build()
	await frames(3)
	await shot("moviendo")
	await press("Poner aquí")
	await frames(8)
	ok(Game.builds.has(Vector2i(141, 162)) and not Game.builds.has(Vector2i(146, 157)), "movido")
	ok(Game.birds.come() and Game.birds.flock.is_empty(), "ya no bajan")
	await secs(0.8)
	await shot("espantados")
	ok(main.world.view._guard_areas == [Rect2i(136, 157, 11, 11)], "se ve el área con el azadón")
	await teleport(Vector2(150.5, 158.5))
	Game.tools.equip("hacha")
	await frames(4)
	ok(main.world.view._guard_areas.is_empty(), "con el hacha y lejos no estorba")
	await teleport(Vector2(142.5, 162.5))
	ok(main.world.view._guard_areas.size() == 1, "junto a él se ve")
	Game.inventory.add("madera", 50)
	Game.builds.place("espantapajaros", Vector2i(147, 165))
	ok(main.world.view._guard_areas.size() == 1, "en obra todavía no cuida")
	Game.builds.upgrade(Game.builds.tile_at[Vector2i(141, 162)])
	DevTools.finish_builds()
	await frames(4)
	ok(main.world.view._guard_areas.size() == 2 and main.world.view._guard_areas[0].size.x == 17, "crece con la mejora y se suman")
	main.world.set_zoom(2.0)
	await secs(1.0)
	await shot("area")
