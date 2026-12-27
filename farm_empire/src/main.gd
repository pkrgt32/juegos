extends Node
## Coordina portada, mundo, interfaz y paneles. La lógica del juego vive en Game.

var world: WorldScene
var hud: Hud
var fx_layer: CanvasLayer
var ui_layer: CanvasLayer
var fader: ColorRect
var title: TitleScreen

func _ready() -> void:
	fx_layer = CanvasLayer.new()
	add_child(fx_layer)
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 2
	add_child(ui_layer)
	var top := CanvasLayer.new()
	top.layer = 3
	add_child(top)
	fader = ColorRect.new()
	fader.color = Color("231a2b")
	fader.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(fader)
	Events.story_ending.connect(_on_ending)
	if not Settings.touch:
		var pad := PadPointer.new()
		pad.main = self
		top.add_child(pad)
	show_title()

func show_title() -> void:
	Game.running = false
	_clear()
	Game.preview()
	_make_world()
	world.player.visible = false
	title = TitleScreen.new()
	title.start.connect(start_game)
	ui_layer.add_child(title)
	Sfx.refresh()
	_fade_in()

func start_game(fresh: bool) -> void:
	_clear()
	if fresh or not Game.load_game():
		if not fresh: push_warning("La partida guardada no se pudo leer")
		Game.new_game()
	_make_world()
	hud = Hud.new()
	hud.world = world
	hud.open_panel.connect(open_panel)
	ui_layer.add_child(hud)
	_fade_in()
	if Game.notice != "": Events.toast.emit(Game.notice, "mapa")
	Game.notice = ""
	if not Game.story.seen: tell(Data.story["intro"])

## Láminas de la historia sobre el juego en pausa.
func tell(slides: Array) -> void:
	var s := StorySlides.new(slides)
	s.finished.connect(func() -> void:
		if hud != null: hud.set_controls_visible(true)
		if not Game.story.seen:
			Game.story.seen = true
			Events.toast.emit("Doña Carmen te espera junto al rancho", "libro"))
	hud.set_controls_visible(false)
	hud.hide_toasts()
	ui_layer.add_child(s)

func _on_ending() -> void:
	var p := panel()
	if p != null: p.close()
	# El panel que se cierra vuelve a mostrar los controles al salir: se cuenta el final después.
	await get_tree().process_frame
	await get_tree().process_frame
	if hud != null: tell(Data.story["ending"])

func _clear() -> void:
	for n: Node in [world, hud, title]:
		if n != null and is_instance_valid(n):
			n.get_parent().remove_child(n)
			n.queue_free()
	for l: CanvasLayer in [fx_layer, ui_layer]: UiKit.clear(l)
	hud = null
	title = null

func _make_world() -> void:
	world = WorldScene.new()
	add_child(world)
	fx_layer.add_child(WeatherFx.new())

func panel() -> GamePanel:
	for c in ui_layer.get_children():
		if c is GamePanel and not c.is_queued_for_deletion(): return c
	return null

func open_panel(kind: String, id: String) -> void:
	if panel() != null or ui_layer.get_children().any(func(c: Node) -> bool: return c is StorySlides): return
	var p: GamePanel
	match kind:
		"travel":
			travel()
			return
		"inventory": p = InventoryPanel.new()
		"help": p = HelpPanel.new()
		"map":
			p = MapPanel.new()
			(p as MapPanel).travel.connect(func() -> void:
				panel().close()
				travel())
			(p as MapPanel).land.connect(func(id_: String) -> void:
				panel().close()
				open_panel("parcel", id_))
		"market": p = MarketPanel.new()
		"parcel", "land", "plot": p = LandPanel.new(id)
		"dev":
			p = DevPanel.new()
			(p as DevPanel).travel.connect(world.teleport)
			(p as DevPanel).reload.connect(func() -> void:
				if DevTools.restore_copy(): start_game(false))
		"deals": p = DealsPanel.new()
		"skills": p = ProgressPanel.new()
		"story", "repair":
			p = StoryPanel.new()
			(p as StoryPanel).replay.connect(func() -> void:
				panel().close()
				await get_tree().process_frame
				await get_tree().process_frame
				tell(Data.story["intro"]))
		"machine": p = MachinePanel.new()
		"builder": p = BuildPanel.new()
		"build": p = BuildingPanel.new(int(id))
		"npc" when Data.npcs[id].has("story"):
			open_panel("story", "")
			return
		"npc": p = LandPanel.new() if Data.npcs[id].get("land", false) else AuctionPanel.new() if Data.npcs[id].get("auction", false) else ShopPanel.new(id)
		"corral": p = HerdPanel.new(int(id))
		"animal": p = HerdPanel.new(-1, int(id))
		"feed":
			p = HerdPanel.new(int(id))
			p.feeding = true
		"sleep":
			_sleep()
			return
		"pause":
			p = PausePanel.new()
			(p as PausePanel).help.connect(func() -> void:
				panel().close()
				open_panel("help", ""))
			(p as PausePanel).dev.connect(func() -> void:
				panel().close()
				open_panel("dev", ""))
			(p as PausePanel).quit_to_title.connect(func() -> void:
				Game.save_game()
				show_title())
	ui_layer.add_child(p)
	hud.set_controls_visible(false)
	p.tree_exited.connect(_on_panel_closed)

func _on_panel_closed() -> void:
	if hud == null or not is_instance_valid(hud) or not is_inside_tree(): return
	# De Pausa a Ayuda: sigue habiendo un menú abierto.
	if panel() != null: return
	hud.set_controls_visible(true)
	world.set_zoom(Settings.zoom)

## Pasa del rancho al pueblo o de regreso. El tractor se queda en el rancho.
func travel() -> void:
	if Game.machines.driving:
		Events.toast.emit("Baja del tractor: al pueblo se va a pie o a caballo", "tractor")
		return
	var town := Game.world.area(Iso.cell(world.player.tpos)) == WorldMap.Area.TOWN
	Game.pause_count += 1
	var tw := create_tween()
	tw.tween_property(fader, "modulate:a", 1.0, 0.35)
	tw.tween_callback(func() -> void: world.teleport(Game.world.gateway(WorldMap.Area.RANCH if town else WorldMap.Area.TOWN)))
	tw.tween_interval(0.15)
	tw.tween_property(fader, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func() -> void: Game.pause_count = maxi(0, Game.pause_count - 1))

func _sleep() -> void:
	Game.pause_count += 1
	var tw := create_tween()
	tw.tween_property(fader, "modulate:a", 1.0, 0.5)
	tw.tween_callback(func() -> void:
		Game.sleep_until_morning()
		Events.toast.emit("Buenos días. Hoy: %s" % Game.weather.display_name().to_lower(), Game.weather.today))
	tw.tween_interval(0.3)
	tw.tween_property(fader, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func() -> void: Game.pause_count -= 1)

func _fade_in() -> void:
	fader.modulate.a = 1.0
	create_tween().tween_property(fader, "modulate:a", 0.0, 0.7)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: _back()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and (e as InputEventKey).physical_keycode == KEY_F11 and not Settings.touch:
		Settings.set_fullscreen(not Settings.fullscreen)
		return
	if e.is_action_pressed("ui_cancel"): _back()

## Botón Atrás de Android: cierra el panel, abre la pausa o sale desde la portada.
func _back() -> void:
	var p := panel()
	var slides := ui_layer.get_children().filter(func(c: Node) -> bool: return c is StorySlides)
	if not slides.is_empty(): slides[0].skip()
	elif p != null: p.close()
	elif hud != null: open_panel("pause", "")
	elif Settings.touch: get_tree().quit()
