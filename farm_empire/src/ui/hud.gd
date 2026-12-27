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
var _arrow: Control
var _date: Label
var _time: Label
var _weather: TextureRect
var _money: Label
var _speed: TouchButton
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
	resized.connect(_layout)
	Events.money_changed.connect(func(_m: int) -> void: _refresh())
	Events.tool_changed.connect(func(_t: String) -> void: _refresh())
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

func _build_controls() -> void:
	stick = Joystick.new()
	_root.add_child(stick)
	use_button = _touch("azadon", 150.0)
	for i in 3:
		var b := _touch("hablar", 100.0)
		b.highlighted = true
		b.visible = false
		b.pressed.connect(interact.bind(i))
		talk_buttons.append(b)
	for d: Array in [["mapa", "map"], ["grafica", "market"], ["engrane", "pause"]]:
		var b := _touch(d[0], 84.0)
		b.name = "btn_" + str(d[1])
		b.pressed.connect(func() -> void: _open(d[1], ""))
	_speed = _touch("", 60.0, "square")
	_speed.pressed.connect(_cycle_speed)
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
	_root.get_node("date").position = a
	_quest_box.position = a + Vector2(0, 86)
	_region.position = Vector2(0, 170)
	_region.size.x = size.x
	_arrange()

func _arrange() -> void:
	var date: Control = _root.get_node("date")
	date.reset_size()
	_speed.position = date.position + Vector2(date.size.x + 10, 6)
	var money: Control = _root.get_node("money")
	money.reset_size()
	money.position = Vector2(_root.get_node("btn_map").position.x - money.size.x - 16, date.position.y)
	_quest_box.reset_size()
	_info_box.reset_size()
	var y := _quest_box.position.y + (_quest_box.size.y + 8 if _quest_box.visible else 0.0)
	_needs_box.position = Vector2(date.position.x, y)
	if _needs_box.visible: y += _needs_box.size.y + 8
	_info_box.position = Vector2(date.position.x, y)
	_bar.reset_size()
	_bar.position = Vector2((size.x - _bar.size.x) * 0.5, size.y - _bar.size.y - 12)
	_toasts.reset_size()
	_toasts.position = Vector2((size.x - _toasts.size.x) * 0.5, 116 if _root.visible else size.y - _toasts.size.y - 8)

func _process(_delta: float) -> void:
	if world == null: return
	_taps.mouse_filter = Control.MOUSE_FILTER_STOP if _root.visible else Control.MOUSE_FILTER_IGNORE
	world.player.stick = stick.value
	world.player.holding = use_button.held or Input.is_physical_key_pressed(KEY_SPACE)
	_time.text = "%02d:%02d" % [Game.clock.hour(), Game.clock.minute() / 10 * 10]
	_date.text = "%s\n%s %d · Año %d" % [Game.weather.display_name() + (": riega sola" if Game.weather.is_raining() else ""), Game.clock.season_name(), Game.clock.day_of_season(), Game.clock.year()]
	_speed.caption = "x%d" % Game.clock.speed
	_near = world.interactables()
	for i in 3:
		var b := talk_buttons[i]
		b.visible = i < _near.size()
		if b.visible:
			var icon: String = {"npc": "hablar", "sleep": "luna", "refill": "gota", "parcel": "mapa", "corral": "kit_corral"}[_near[i]["kind"]]
			if b.icon_id != icon: b.icon_id = icon
	_arrow.queue_redraw()
	if _needs_dirty: _refresh_needs()
	var text := Game.farm.describe(world.player.target())
	if not _near.is_empty() and text == "": text = "\n".join(_near.map(func(n: Dictionary) -> String: return n["name"]))
	_info.text = text
	_info_box.visible = text != ""
	_arrange()

func _refresh() -> void:
	_money.text = UiKit.money(Game.money)
	_weather.texture = Art.icon("luna" if Game.clock.is_night() and Game.weather.today == "sol" else Game.weather.today)
	var id := Game.tools.equipped
	use_button.icon_id = id
	use_button.caption = "%d/%d" % [Game.tools.can_water, Game.tools.can_capacity()] if id == "regadera" else "x%d" % Game.inventory.count(id) if Data.items.has(id) else ""
	var q := Game.quests.current()
	_quest_box.visible = not q.is_empty()
	if not q.is_empty(): _quest.text = "%s  (%d/%d)" % [q["text"], mini(Game.quests.progress, int(q["n"])), int(q["n"])]
	var bar := Game.tools.bar
	for i in bar.size():
		var b: TouchButton = _bar.get_child(i)
		b.icon_id = bar[i]
		b.highlighted = bar[i] != "" and bar[i] == id
		b.caption = str(Game.inventory.count(bar[i])) if Data.items.has(bar[i]) else str(Game.tools.can_water) if bar[i] == "regadera" else ""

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
	var q := Game.quests.current()
	if not q.has("at") or world == null: return
	var at := Vector2(q["at"][0], q["at"][1])
	if at.distance_to(world.player.tpos) < 5.0: return
	var dir := (Iso.to_world(at) - world.player.position).normalized()
	var c: Vector2 = world.get_canvas_transform() * (world.player.position + Vector2(0, -14)) + dir * 120.0
	var side := dir.orthogonal()
	for k: Array in [[1.35, UiKit.INK], [1.0, Color("f6d95a")]]:
		var r: float = 22.0 * k[0]
		_arrow.draw_colored_polygon(PackedVector2Array([c + dir * r, c - dir * r * 0.7 + side * r * 0.8, c - dir * r * 0.7 - side * r * 0.8]), k[1])

func _cycle_speed() -> void:
	var s := GameClock.SPEEDS
	Game.clock.speed = s[(s.find(Game.clock.speed) + 1) % s.size()]
	Sfx.play("clic")

func _open(kind: String, id: String) -> void:
	Sfx.play("clic")
	open_panel.emit(kind, id)

func interact(i := 0) -> void:
	if i < _near.size(): _do(_near[i])

func _do(what: Dictionary) -> void:
	if what["kind"] == "refill":
		if not Game.tools.refill(): toast("La regadera está llena", "")
	elif what["kind"] == "trough":
		var t: Vector2i = str_to_var(what["id"])
		var i: int = Game.herd.tile_at[t]
		if t - Game.herd.corrals[i]["at"] == HerdSystem.FOOD_SPOT: HerdPanel.feed(i)
		else: HerdPanel.give_water(i)
	elif what["kind"] == "animal" and Game.herd.animals[int(what["id"])].ready: HerdPanel.take(Game.herd.animals[int(what["id"])])
	else: _open(what["kind"], what["id"])

func _on_world_tap(e: InputEvent) -> void:
	if world == null: return
	var at: Vector2 = world.get_canvas_transform().affine_inverse() * (e as InputEventMouse).global_position if e is InputEventMouse else Vector2.ZERO
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		if not world.visit(at): world.player.tap(at)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: world.player.paint(at)

func _unhandled_key_input(e: InputEvent) -> void:
	if not _root.visible or not e.is_pressed() or e.is_echo(): return
	var key := (e as InputEventKey).physical_keycode
	if key >= KEY_1 and key <= KEY_9: _equip_slot(key - KEY_1)
	match key:
		KEY_E: interact()
		KEY_I: _open("inventory", "")
		KEY_P: _open("market", "")
		KEY_M: _open("map", "")
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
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
	_region.text = Data.regions[id]["name"]
	var tw := _region.create_tween()
	tw.tween_property(_region, "modulate:a", 1.0, 0.4)
	tw.tween_interval(1.6)
	tw.tween_property(_region, "modulate:a", 0.0, 0.6)
