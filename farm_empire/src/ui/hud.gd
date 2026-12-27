class_name Hud
extends Control
## Controles e información permanentes durante el juego.

signal open_panel(kind: String, id: String)

var world: WorldScene
var stick: Joystick
var use_button: TouchButton
## Un botón por cada cosa cercana, para que ninguna tape a otra.
var talk_buttons: Array[TouchButton] = []
## Barra siempre visible: 6 cuadros y uno más que abre el inventario.
var _bar: HBoxContainer
var bag_button: TouchButton
## Pisos para elegir, a la vista solo con la herramienta Pisos en la mano.
var _floors: HBoxContainer
var _arrow: Control
var _date: Label
var _time: Label
var _weather: TextureRect
var _money: Label
var _speed: TouchButton
var _dev: TouchButton
var _level: TouchButton
var _quest: Label
var _quest_box: Control
var _info: Label
var _info_box: Control
var _region: Label
## Resumen de toda la finca: cuántas plantas piden cada cosa.
var _needs: HBoxContainer
var _needs_box: TouchButton
var _needs_dirty := true
var _toasts: VBoxContainer
var _near: Array[Dictionary] = []
var _root: Control
## Colocando algo: {type ("" = corral), index (-1 = nuevo), center, gate, drag}. Vacío si no se está colocando.
var _build := {}
var _build_box: Control
var _build_text: Label
var _build_ok: Button
var _turn: Button
var _taps: Control

func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_taps = Control.new()
	_taps.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_taps.mouse_filter = Control.MOUSE_FILTER_STOP
	_taps.gui_input.connect(_on_world_tap)
	add_child(_taps)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_controls()
	_build_info()
	_build_placer()
	resized.connect(_layout)
	Events.money_changed.connect(func(_m: int) -> void: _refresh())
	Events.tool_changed.connect(func(t: String) -> void:
		_refresh()
		if t == "kit_corral": start_build(-1)
		else: end_build())
	Events.edit_corral.connect(start_build)
	Events.start_building.connect(func(type: String) -> void: _place_building(type, -1))
	Events.edit_building.connect(func(i: int) -> void: _place_building(Game.builds.list[i]["type"], i))
	Events.deals_changed.connect(_refresh)
	Events.story_changed.connect(_refresh)
	Events.inventory_changed.connect(_refresh)
	Events.quest_changed.connect(_refresh)
	Events.weather_changed.connect(func(_w: String) -> void:
		_refresh()
		if Game.weather.is_raining(): toast("Está lloviendo: tus cultivos se riegan solos", Game.weather.today))
	Events.hour_passed.connect(func(_h: int) -> void: _refresh())
	Events.toast.connect(toast)
	Events.region_entered.connect(_show_region)
	_refresh()
	_layout()
	world.reached.connect(_do)

## Con un panel abierto se ocultan los controles, pero los avisos siguen a la vista.
func set_controls_visible(on: bool) -> void:
	_root.visible = on
	z_index = 0 if on else 1

## Durante la historia nada tapa el dibujo.
func hide_toasts() -> void:
	UiKit.clear(_toasts)
	z_index = 0

func _build_controls() -> void:
	stick = Joystick.new()
	_root.add_child(stick)
	use_button = _touch("azadon", 150.0)
	use_button.pressed.connect(_toggle_work)
	stick.visible = Settings.touch
	Events.machine_changed.connect(_refresh)
	for i in 3:
		var b := _touch("hablar", 100.0)
		b.highlighted = true
		b.visible = false
		b.pressed.connect(interact.bind(i))
		talk_buttons.append(b)
	for d: Array in [["construir", "builder"], ["pedido", "deals"], ["mapa", "map"], ["grafica", "market"], ["engrane", "pause"], ["libro", "story"]]:
		var b := _touch(d[0], 84.0)
		b.name = "btn_" + str(d[1])
		b.pressed.connect(func() -> void: _open(d[1], ""))
	_level = _touch("estrella", 84.0)
	_level.name = "btn_skills"
	_level.pressed.connect(func() -> void: _open("skills", ""))
	Events.progress_changed.connect(_refresh_level)
	Events.game_loaded.connect(_refresh_level)
	_refresh_level()
	_speed = _touch("", 60.0, "square")
	_speed.pressed.connect(_cycle_speed)
	_dev = _touch("", 60.0, "square")
	_dev.caption = "DEV"
	_dev.pressed.connect(func() -> void: _open("dev", ""))
	_bar = UiKit.row(6)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bar)
	for i in ToolSystem.BAR_SIZE + 1:
		var b := TouchButton.new("", 84.0, "square")
		_bar.add_child(b)
		if i < ToolSystem.BAR_SIZE: b.pressed.connect(_equip_slot.bind(i))
		else:
			b.icon_id = "bolsa"
			b.pressed.connect(func() -> void: _open("inventory", ""))
			bag_button = b
	_floors = UiKit.row(6)
	_floors.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_floors)
	for id: String in Data.floors:
		var f := TouchButton.new("piso_" + id, 72.0, "square")
		var cost: Dictionary = Data.floors[id]
		f.caption = "1 mad." if cost.has("madera") else "gratis" if int(cost["money"]) == 0 else "$%d" % int(cost["money"])
		f.pressed.connect(func() -> void:
			Game.tools.floor_id = id
			Sfx.play("clic")
			toast("%s: arrastra el dedo para ponerlo" % cost["name"], "piso_" + id)
			_refresh())
		_floors.add_child(f)
	_arrow = Control.new()
	_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arrow.draw.connect(_draw_arrow)
	_root.add_child(_arrow)

func _touch(icon: String, s: float, style := "round") -> TouchButton:
	var b := TouchButton.new(icon, s, style)
	_root.add_child(b)
	return b

func _tag(child: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box("tag", 9, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(child)
	_root.add_child(p)
	return p

func _build_info() -> void:
	var r := UiKit.row(12)
	_weather = UiKit.icon("sol", 48)
	_date = UiKit.hud_label("", 27)
	_time = UiKit.hud_label("", 40)
	for c: Control in [_weather, _date, _time]: r.add_child(c)
	_tag(r).name = "date"
	var m := UiKit.row(8)
	_money = UiKit.hud_label("", 40)
	m.add_child(UiKit.icon("moneda", 40))
	m.add_child(_money)
	_tag(m).name = "money"
	var q := UiKit.row(8)
	_quest = UiKit.hud_label("", 27)
	q.add_child(UiKit.icon("estrella", 32))
	q.add_child(_quest)
	_quest_box = _tag(q)
	_needs = UiKit.row(6)
	_needs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_needs_box = _touch("", 60.0, "square")
	_needs_box.add_child(_needs)
	_needs.position = Vector2(8, 6)
	_needs_box.pressed.connect(func() -> void: _open("help", ""))
	Events.tile_changed.connect(func(_t: Vector2i) -> void: _needs_dirty = true)
	Events.herd_changed.connect(func() -> void: _needs_dirty = true)
	_info = UiKit.hud_label("", 27)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info_box = _tag(_info)
	_region = UiKit.hud_label("", 54)
	_region.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_region.modulate.a = 0.0
	_root.add_child(_region)
	_toasts = UiKit.column(6)
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toasts)

func _build_placer() -> void:
	var v := UiKit.column(8)
	_build_text = UiKit.hud_label("", 27)
	_build_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_build_text)
	var r := UiKit.row(12)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UiKit.button("Cancelar", cancel_build))
	_turn = UiKit.button("Girar puerta", _turn_gate)
	r.add_child(_turn)
	_build_ok = UiKit.button("Poner aquí", _confirm_build, true)
	r.add_child(_build_ok)
	v.add_child(r)
	_build_box = _tag(v)
	_build_box.visible = false

func start_build(index: int) -> void:
	var at: Vector2i = Iso.cell(world.player.tpos) if index < 0 else Game.herd.corrals[index]["at"] + Vector2i.ONE * 3
	var gate: Array = Array(HerdSystem.GATE) if index < 0 else Game.herd.corrals[index]["gate"]
	world.player.cancel()
	_build = {"type": "", "index": index, "center": at, "gate": gate, "drag": null}
	_show_build()

func _place_building(type: String, index: int) -> void:
	var b := Game.builds
	# Uno nuevo aparece delante del jugador, no encima.
	var at: Vector2i = Iso.cell(world.player.tpos) + Player.DIR_TILE[world.player.facing] * (b.size(type) / 2 + 2) if index < 0 else b.list[index]["at"] + Vector2i.ONE * (b.size(type) / 2)
	world.player.cancel()
	_build = {"type": type, "index": index, "center": at, "gate": [], "drag": null}
	_show_build()

func _build_rect() -> Rect2i:
	return HerdSystem.footprint(_build["center"]) if _build["type"] == "" else Game.builds.footprint(_build["type"], _build["center"])

func cancel_build() -> void:
	if _build["index"] < 0 and _build["type"] == "": Game.tools.equip("azadon")
	end_build()

func end_build() -> void:
	if _build.is_empty(): return
	_build = {}
	world.view.hide_ghost()
	_show_build()

func _show_build() -> void:
	var on := not _build.is_empty()
	_build_box.visible = on
	_bar.visible = not on
	use_button.visible = not on
	if not on: return
	_turn.visible = _build["type"] == ""
	if _build["type"] != "":
		_show_building()
		return
	var no := Game.herd.why_not_place(_build["center"], _build["gate"], _build["index"])
	_build_ok.disabled = no != ""
	_build_text.text = no if no != "" else Settings.say("Arrastra el corral. Toca la cerca para poner ahí la puerta.")
	world.view.show_ghost(HerdSystem.footprint(_build["center"]).position, _build["gate"], no == "")

func _show_building() -> void:
	var type: String = _build["type"]
	var i: int = _build["index"]
	var no := Game.builds.why_not_place(type, _build["center"], i)
	_build_ok.disabled = no != ""
	var text := "Arrastra el edificio adonde lo quieras."
	var kind: String = Data.buildings[type]["kind"]
	var level := Game.builds.list[i]["level"] as int if i >= 0 else 1
	var far := int(Data.buildings[type]["levels"][maxi(0, level - 1)].get("range", 0))
	if kind in ["sprinkler", "scare"]:
		var n := 0
		var r := _build_rect().grow(far)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): n += int(Game.farm.tiles.has(Vector2i(x, y)))
		text = ("Regará lo azul: %d casillas aradas." if kind == "sprinkler" else "Cuidará lo naranja: %d casillas aradas.") % n
		var under := Game.farm.get_tile(_build["center"])
		if under != null and under.crop != "" and not under.is_dead(): text += "\nSe quita la planta de abajo" + (" y te devuelve la semilla." if Game.birds.is_seed(_build["center"]) else ".")
	elif kind == "glass": text = "Ponlo sobre tu tierra de cultivo, o ara dentro después."
	elif kind != "workshop" and far > 0:
		var n := Game.builds.reach(type, Game.builds.list[i]["level"] if i >= 0 else 1, _build_rect()).size()
		text = "Aquí no alcanza a ningún corral que le sirva: acércalo a uno." if n == 0 else "Aquí ayuda a %d %s." % [n, "corral" if n == 1 else "corrales"]
	_build_text.text = no if no != "" else text
	world.view.show_build_ghost(type, _build_rect(), no == "", far)

## La puerta pasa al centro del siguiente lado.
func _turn_gate() -> void:
	var last := HerdSystem.SIZE - 1
	var sides: Array[Vector2i] = [Vector2i(2, last), Vector2i(last, 2), Vector2i(2, 0), Vector2i(0, 2)]
	var g: Vector2i = _build["gate"][0]
	var now := 0 if g.y == last else 1 if g.x == last else 2 if g.y == 0 else 3
	_build["gate"] = HerdSystem.gate_from(sides[(now + 1) % 4])
	_show_build()

func _confirm_build() -> void:
	var b := _build
	if b.is_empty(): return
	if b["type"] != "":
		if b["index"] >= 0: Game.builds.move(b["index"], b["center"])
		elif Game.builds.place(b["type"], b["center"]): toast("Obra empezada: lista en %d horas" % int(Data.buildings[b["type"]]["hours"]), "construir")
	elif b["index"] >= 0: Game.herd.move(b["index"], b["center"], b["gate"])
	elif Game.herd.place(b["center"], b["gate"]):
		Game.inventory.remove("kit_corral", 1)
		Game.tools.equip("mano", false)
		toast("¡Corral listo! Toca el comedero y el bebedero para llenarlos", "kit_corral")
	Sfx.play("caida")
	end_build()

func _build_tap(e: InputEvent, at: Vector2) -> void:
	var t := Iso.cell(Iso.to_tile(at))
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_build["drag"] = null
		if not e.pressed: return
		var p: Vector2i = t - _build_rect().position
		var gate := HerdSystem.gate_from(p) if _build["type"] == "" else [] as Array[Vector2i]
		if not gate.is_empty():
			_build["gate"] = gate
			Sfx.play("clic")
		else:
			# Dentro: se arrastra desde donde se tocó. Fuera: salta hasta ahí.
			if not Rect2i(Vector2i.ZERO, _build_rect().size).has_point(p): _build["center"] = t
			_build["drag"] = t - _build["center"]
		_show_build()
	elif e is InputEventMouseMotion and _build["drag"] != null and e.button_mask & MOUSE_BUTTON_MASK_LEFT and t - _build["drag"] != _build["center"]:
		_build["center"] = t - _build["drag"]
		_show_build()

func _layout() -> void:
	var m := UiKit.safe_margins(self)
	var a := Vector2(m.x + 20, m.y + 16)
	var b := size - Vector2(m.z + 20, m.w + 16)
	stick.position = Vector2(m.x, size.y - 300)
	stick.size = Vector2(300, 300)
	use_button.position = b - Vector2(160, 160)
	for i in 3: talk_buttons[i].position = b - Vector2(136 + i * 112, 282)
	_root.get_node("btn_pause").position = Vector2(b.x - 84, a.y)
	_root.get_node("btn_market").position = Vector2(b.x - 178, a.y)
	_root.get_node("btn_map").position = Vector2(b.x - 272, a.y)
	_root.get_node("btn_deals").position = Vector2(b.x - 366, a.y)
	_root.get_node("btn_builder").position = Vector2(b.x - 460, a.y)
	_level.position = Vector2(b.x - 84, a.y + 96)
	_root.get_node("btn_story").position = Vector2(b.x - 178, a.y + 96)
	_root.get_node("date").position = a
	_quest_box.position = a + Vector2(0, 86)
	_region.position = Vector2(0, 170)
	_region.size.x = size.x
	_arrange()

func _arrange() -> void:
	var date: Control = _root.get_node("date")
	date.reset_size()
	_speed.position = date.position + Vector2(date.size.x + 10, 6)
	_dev.position = _speed.position + Vector2(68, 0)
	var money: Control = _root.get_node("money")
	money.reset_size()
	money.position = Vector2(_root.get_node("btn_builder").position.x - money.size.x - 16, date.position.y)
	_quest_box.reset_size()
	_info_box.reset_size()
	var y := _quest_box.position.y + (_quest_box.size.y + 8 if _quest_box.visible else 0.0)
	_needs_box.position = Vector2(date.position.x, y)
	if _needs_box.visible: y += _needs_box.size.y + 8
	_info_box.position = Vector2(date.position.x, y)
	_bar.reset_size()
	_bar.position = Vector2((size.x - _bar.size.x) * 0.5, size.y - _bar.size.y - 12)
	_floors.reset_size()
	_floors.position = Vector2((size.x - _floors.size.x) * 0.5, _bar.position.y - _floors.size.y - 10)
	_build_box.reset_size()
	_build_box.position = Vector2((size.x - _build_box.size.x) * 0.5, size.y - _build_box.size.y - 12)
	_toasts.reset_size()
	_toasts.position = Vector2((size.x - _toasts.size.x) * 0.5, 116 if _root.visible else size.y - _toasts.size.y - 8)

func _process(_delta: float) -> void:
	if world == null: return
	_taps.mouse_filter = Control.MOUSE_FILTER_STOP if _root.visible else Control.MOUSE_FILTER_IGNORE
	world.player.stick = stick.value
	world.player.holding = use_button.held or (_build.is_empty() and _root.visible and (Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A) and world.player.hover == Vector2.INF))
	if world.player.hover != Vector2.INF: world.player.hover = world.get_canvas_transform().affine_inverse() * _pointer
	_time.text = "%02d:%02d" % [Game.clock.hour(), Game.clock.minute() / 10 * 10]
	_date.text = "%s\n%s %d · Año %d" % [Game.weather.display_name() + (": riega sola" if Game.weather.is_raining() else ""), Game.clock.season_name(), Game.clock.day_of_season(), Game.clock.year()]
	_speed.caption = "x%d" % Game.clock.speed
	_near = world.interactables()
	var driving := Game.machines.driving
	_bar.visible = _build.is_empty() and Game.herd.mount() == null and (not driving or Game.machines.hitched == "sembradora")
	use_button.visible = _build.is_empty() and Game.herd.mount() == null and not (driving and Game.machines.hitched in ["", "remolque"])
	_floors.visible = _bar.visible and not driving and Game.tools.equipped == "camino"
	use_button.highlighted = driving and Game.machines.working
	for i in 3:
		var b := talk_buttons[i]
		b.visible = i < _near.size() and _build.is_empty()
		if b.visible:
			var icon: String = {"npc": "hablar", "sleep": "luna", "refill": "gota", "parcel": "mapa", "corral": "kit_corral", "plot": "moneda", "travel": "mapa", "build": "construir", "gate": "puerta", "drive": "volante", "drive_off": "bajar", "machine": "llave", "collect": "cosecha", "ride": "herradura", "dismount": "bajar", "repair": "martillo", "story": "libro"}[_near[i]["kind"]]
			if b.icon_id != icon: b.icon_id = icon
	var plot := ""
	for n in _near:
		if n["kind"] == "plot" and _build.is_empty(): plot = n["id"]
	world.view.show_plot(plot)
	world.view.show_guard(_guard_areas())
	_arrow.queue_redraw()
	if _needs_dirty: _refresh_needs()
	var text := _machine_text() if driving else Game.farm.describe(world.player.target())
	if not _near.is_empty() and (text == "" or plot != ""): text = "\n".join(_near.map(func(n: Dictionary) -> String: return n["name"]))
	_info.text = Settings.say(text)
	_hints()
	_info_box.visible = text != ""
	_arrange()

## Lo que cuidan los espantapájaros se ve al arar, al sembrar, al colocar uno o al estar junto a uno.
func _guard_areas() -> Array[Rect2i]:
	if not _build.is_empty():
		if _build["type"] == "espantapajaros": return Game.birds.guards(_build["index"])
		return []
	var held := Game.tools.equipped
	var farming: bool = held == "azadon" or Data.items.get(held, {}).has("crop")
	if farming or _near.any(func(n: Dictionary) -> bool: return n["kind"] == "build" and Game.builds.info(int(n["id"]))["kind"] == "scare"): return Game.birds.guards()
	return []

func _refresh() -> void:
	_money.text = "Infinito" if Game.infinite() else UiKit.money(Game.money)
	_dev.visible = Settings.dev
	_weather.texture = Art.icon("luna" if Game.clock.is_night() and Game.weather.today == "sol" else Game.weather.today)
	var id := Game.tools.equipped
	use_button.icon_id = id
	use_button.caption = "%d/%d" % [Game.tools.can_water, Game.tools.can_capacity()] if id == "regadera" else "x%d" % Game.inventory.count(id) if Data.items.has(id) else ""
	# La libreta se ilumina cuando ya llevas algo que te pidieron.
	if Game.machines.driving:
		use_button.icon_id = Game.machines.hitched if Game.machines.hitched != "" else "volante"
		use_button.caption = ""
	var book: TouchButton = _root.get_node("btn_deals")
	book.caption = str(Game.deals.active.size()) if not Game.deals.active.is_empty() else ""
	book.highlighted = Game.deals.ready_for() > 0
	var q := Game.quests.current()
	if q.is_empty(): _quest.text = Game.story.short_goal()
	_quest_box.visible = _quest.text != ""
	if not q.is_empty(): _quest.text = "%s  (%d/%d)" % [Settings.say(q["text"]), mini(Game.quests.progress, int(q["n"])), int(q["n"])]
	for i in _floors.get_child_count(): (_floors.get_child(i) as TouchButton).highlighted = Data.floors.keys()[i] == Game.tools.floor_id
	(_root.get_node("btn_story") as TouchButton).highlighted = Game.story.news
	var bar := Game.tools.bar
	for i in bar.size():
		var b: TouchButton = _bar.get_child(i)
		b.icon_id = bar[i]
		b.highlighted = bar[i] != "" and bar[i] == id
		b.caption = str(Game.inventory.count(bar[i])) if Data.items.has(bar[i]) else str(Game.tools.can_water) if bar[i] == "regadera" else ""

## Con puntos por gastar, el botón de la estrella se ilumina.
func _refresh_level() -> void:
	_level.caption = "Nv %d" % Game.progress.level()
	_level.highlighted = Game.progress.points() > 0

func _toggle_work() -> void:
	var m := Game.machines
	if not m.driving: return
	m.working = not m.working
	if m.working: m.work(m.tile(), Actor.DIR_TILE[m.facing])

func _machine_text() -> String:
	var m := Game.machines
	var s := "Diésel %d%%  Estado %d%%" % [int(m.fuel), int((1.0 - m.wear) * 100)]
	match m.hitched:
		"": s += "\nSin implemento: toca la llave para enganchar uno"
		"remolque": s += "\nRemolque: %d espacios más" % m.extra_slots()
		"pipa": s += "\nAgua: %d de %d" % [m.water, m.water_max()]
		"sembradora": s += "\nSemilla: " + (Data.item_name(m.seed_id()) if m.seed_id() != "" else "no llevas")
	if not m.hitched in ["", "remolque"]: s += "\n" + (("%s trabajando: avanza sobre el campo" if m.working else "%s levantado: toca el botón grande para bajarlo") % m.info(m.hitched)["name"])
	return s

func _refresh_needs() -> void:
	_needs_dirty = false
	UiKit.clear(_needs)
	var sum := Game.farm.summary()
	var cattle := Game.herd.summary()
	for n: String in cattle: sum[n] = sum.get(n, 0) + cattle[n]
	for n: String in ["listo", "agua", "hambre", "maleza", "enfermo", "marchito"]:
		if not sum.has(n): continue
		var pic := UiKit.icon("gota", 48)
		pic.texture = Art.tex("pin_" + n)
		_needs.add_child(pic)
		_needs.add_child(UiKit.label("%d " % sum[n], 27))
	_needs_box.visible = _needs.get_child_count() > 0
	var s := Vector2(_needs.get_combined_minimum_size().x + 16, 60)
	_needs.reset_size()
	_needs_box.custom_minimum_size = s
	_needs_box.size = s

func _equip_slot(i: int) -> void:
	Sfx.play("clic")
	if i >= Game.tools.bar.size(): return
	# Un cuadro libre lleva al inventario para llenarlo.
	if Game.tools.bar[i] == "": _open("inventory", "")
	else: Game.tools.equip(Game.tools.bar[i])

## Flecha alrededor del jugador hacia el lugar del objetivo actual.
func _draw_arrow() -> void:
	if world == null: return
	var goal: Dictionary = Game.quests.current() if Game.deals.guide == "" else Data.npcs[Game.deals.guide]
	if not goal.has("at"): return
	var at := Vector2(goal["at"][0], goal["at"][1])
	var here := Game.world.area(Iso.cell(world.player.tpos))
	# Si está en el otro mapa, la flecha lleva al letrero de salida.
	if Game.world.area(Iso.cell(at)) != here: at = Game.world.gateway(here)
	elif at.distance_to(world.player.tpos) < 5.0:
		Game.deals.guide = ""
		return
	var dir := (Iso.to_world(at) - world.player.position).normalized()
	var c: Vector2 = world.get_canvas_transform() * (world.player.position + Vector2(0, -14)) + dir * 120.0
	var side := dir.orthogonal()
	for k: Array in [[1.35, UiKit.INK], [1.0, Color("f6d95a")]]:
		var r: float = 22.0 * k[0]
		_arrow.draw_colored_polygon(PackedVector2Array([c + dir * r, c - dir * r * 0.7 + side * r * 0.8, c - dir * r * 0.7 - side * r * 0.8]), k[1])

## Teclas a la vista: cambian si el último mando usado fue el control.
const KEYS := {"story": KEY_H, "builder": KEY_C, "deals": KEY_L, "map": KEY_M, "market": KEY_P, "skills": KEY_K, "pause": KEY_ESCAPE}
func _hints() -> void:
	if Settings.touch: return
	var pad := PadPointer.using
	for i in 3: talk_buttons[i].key = ["X", "Y", "RS"][i] if pad else ["E", "R", "F"][i]
	use_button.key = "A" if pad else "Espacio"
	for k: String in KEYS: (_root.get_node("btn_" + k) as TouchButton).key = {"pause": "≡", "map": "SELECT"}.get(k, "") if pad else "Esc" if k == "pause" else OS.get_keycode_string(KEYS[k])
	for i in ToolSystem.BAR_SIZE: (_bar.get_child(i) as TouchButton).key = "" if pad else str(i + 1)
	bag_button.key = "↑" if pad else "I"

## Siguiente o anterior cuadro ocupado de la barra.
func cycle_tool(step: int) -> void:
	if not _root.visible or not _build.is_empty() or not _bar.visible: return
	var bar := Game.tools.bar
	var i := bar.find(Game.tools.equipped)
	for k in bar.size():
		i = posmod(i + step, bar.size())
		if bar[i] != "":
			Game.tools.equip(bar[i])
			Sfx.play("clic")
			return

func zoom_step(step: int) -> void:
	Settings.zoom = Settings.ZOOMS[clampi(Settings.ZOOMS.find(Settings.zoom) + step, 0, Settings.ZOOMS.size() - 1)]
	Settings.save()
	world.set_zoom(Settings.zoom)

var _pointer := Vector2.ZERO
## Casilla bajo el ratón, para señalarla antes de hacer clic.
func _hover(e: InputEvent) -> void:
	if Settings.touch or not e is InputEventMouseMotion: return
	_pointer = (e as InputEventMouse).global_position
	world.player.hover = world.get_canvas_transform().affine_inverse() * _pointer

func _wheel(e: InputEvent) -> bool:
	if not e is InputEventMouseButton or not e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: return false
	if e.pressed:
		var up: bool = e.button_index == MOUSE_BUTTON_WHEEL_UP
		if e.ctrl_pressed: zoom_step(1 if up else -1)
		else: cycle_tool(-1 if up else 1)
	return true

func _cycle_speed() -> void:
	var s := GameClock.SPEEDS
	Game.clock.speed = s[(s.find(Game.clock.speed) + 1) % s.size()]
	Sfx.play("clic")

func _open(kind: String, id: String) -> void:
	# Los avisos viejos no deben tapar el panel.
	UiKit.clear(_toasts)
	Sfx.play("clic")
	open_panel.emit(kind, id)

func interact(i := 0) -> void:
	if _build.is_empty() and i < _near.size(): _do(_near[i])

func _do(what: Dictionary) -> void:
	if what["kind"] in ["drive", "drive_off"]:
		world.drive(what["kind"] == "drive")
		Sfx.play("golpe")
		_refresh()
	elif what["kind"] == "refill":
		if not Game.tools.refill(): toast("La regadera está llena", "")
	elif what["kind"] == "collect":
		if Factory.collect(int(what["id"])) > 0: Sfx.play("cosecha")
		else: toast("Mochila llena", "bolsa")
	elif what["kind"] == "ride":
		if Game.herd.ride(Game.herd.animals[int(what["id"])]): Sfx.play("caballo")
	elif what["kind"] == "dismount": Game.herd.dismount()
	elif what["kind"] == "gate":
		Game.builds.toggle_gate(str_to_var(what["id"]))
		Sfx.play("golpe")
	elif what["kind"] == "trough":
		var t: Vector2i = str_to_var(what["id"])
		var i: int = Game.herd.tile_at[t]
		if t - Game.herd.corrals[i]["at"] == HerdSystem.FOOD_SPOT: _open("feed", str(i))
		else: HerdPanel.give_water(i)
	elif what["kind"] == "animal" and Game.herd.animals[int(what["id"])].ready: HerdPanel.take(Game.herd.animals[int(what["id"])])
	else: _open(what["kind"], what["id"])

func _on_world_tap(e: InputEvent) -> void:
	if world == null: return
	_hover(e)
	if _wheel(e): return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT and _build.is_empty():
		# Clic derecho: solo caminar.
		world.player.go_to(Iso.to_tile(world.get_canvas_transform().affine_inverse() * (e as InputEventMouse).global_position), 0.3)
		return
	var at: Vector2 = world.get_canvas_transform().affine_inverse() * (e as InputEventMouse).global_position if e is InputEventMouse else Vector2.ZERO
	if not _build.is_empty():
		_build_tap(e, at)
		return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if not world.visit(at): world.player.tap(at)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: world.player.paint(at)

func _unhandled_key_input(e: InputEvent) -> void:
	if not _root.visible or not e.is_pressed() or e.is_echo(): return
	var key := (e as InputEventKey).physical_keycode
	if key >= KEY_1 and key <= KEY_9: _equip_slot(key - KEY_1)
	match key:
		KEY_E: interact()
		KEY_R: interact(1)
		KEY_F: interact(2)
		KEY_K: _open("skills", "")
		KEY_H: _open("story", "")
		KEY_T: _cycle_speed()
		KEY_EQUAL, KEY_KP_ADD: zoom_step(1)
		KEY_MINUS, KEY_KP_SUBTRACT: zoom_step(-1)
		KEY_ENTER, KEY_KP_ENTER: if not _build.is_empty() and not _build_ok.disabled: _confirm_build()
		KEY_I: _open("inventory", "")
		KEY_P: _open("market", "")
		KEY_M: _open("map", "")
		KEY_L: _open("deals", "")
		KEY_C: _open("builder", "")
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			if not _build.is_empty():
				cancel_build()
				return
			_open("pause", "")

func toast(text: String, icon: String) -> void:
	# Un mismo aviso repetido no se apila.
	for c in _toasts.get_children():
		if c.get_meta("text", "") == text: return
	if _toasts.get_child_count() >= 3: _toasts.get_child(0).free()
	var r := UiKit.row(8)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	# Un aviso no debe tapar los toques al mundo.
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icon != "": r.add_child(UiKit.icon(icon, 36))
	r.add_child(UiKit.hud_label(text, 40))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box("tag", 9, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.set_meta("text", text)
	p.add_child(r)
	_toasts.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)

func _show_region(id: String) -> void:
	if id == "monte": return
	var land := Game.land.parcel_at(Iso.cell(world.player.tpos))
	_region.text = Data.parcels[land]["name"] if land != "" else Data.regions[id]["name"]
	var tw := _region.create_tween()
	tw.tween_property(_region, "modulate:a", 1.0, 0.4)
	tw.tween_interval(1.6)
	tw.tween_property(_region, "modulate:a", 0.0, 0.6)
