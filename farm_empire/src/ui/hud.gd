class_name Hud
extends Control
## Controles e información permanentes durante el juego.

signal open_panel(kind: String, id: String)

var world: WorldScene
var stick: Joystick
var use_button: TouchButton
var talk_button: TouchButton
## Barra siempre visible: herramientas abajo; semillas e insumos encima.
var _bar: HBoxContainer
var _bag: HBoxContainer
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
var _toasts: VBoxContainer
var _near := {}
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
	Events.weather_changed.connect(func(_w: String) -> void: _refresh())
	Events.hour_passed.connect(func(_h: int) -> void: _refresh())
	Events.toast.connect(toast)
	Events.region_entered.connect(_show_region)
	_refresh()
	_layout()

## Con un panel abierto se ocultan los controles, pero los avisos siguen a la vista.
func set_controls_visible(on: bool) -> void:
	_root.visible = on
	z_index = 0 if on else 1

func _build_controls() -> void:
	stick = Joystick.new()
	_root.add_child(stick)
	use_button = _touch("azadon", 150.0)
	talk_button = _touch("hablar", 100.0)
	talk_button.highlighted = true
	talk_button.visible = false
	talk_button.pressed.connect(interact)
	for d: Array in [["mapa", "map"], ["bolsa", "inventory"], ["engrane", "pause"]]:
		var b := _touch(d[0], 84.0)
		b.name = "btn_" + str(d[1])
		b.pressed.connect(func() -> void: _open(d[1], ""))
	_speed = _touch("", 60.0, "square")
	_speed.pressed.connect(_cycle_speed)
	_bar = UiKit.row(6)
	_bag = UiKit.row(6)
	for r: HBoxContainer in [_bar, _bag]:
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(r)

func _touch(icon: String, s: float, style := "round") -> TouchButton:
	var b := TouchButton.new(icon, s, style)
	_root.add_child(b)
	return b

func _tag(child: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.box("tag", 9, 12))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	talk_button.position = b - Vector2(136, 282)
	_root.get_node("btn_pause").position = Vector2(b.x - 84, a.y)
	_root.get_node("btn_inventory").position = Vector2(b.x - 178, a.y)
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
	_info_box.position = Vector2(date.position.x, _quest_box.position.y + (_quest_box.size.y + 8 if _quest_box.visible else 0.0))
	_bar.reset_size()
	_bag.reset_size()
	_bar.position = Vector2((size.x - _bar.size.x) * 0.5, size.y - _bar.size.y - 12)
	_bag.position = Vector2((size.x - _bag.size.x) * 0.5, _bar.position.y - _bag.size.y - 8)
	_toasts.reset_size()
	_toasts.position = Vector2((size.x - _toasts.size.x) * 0.5, 116 if _root.visible else size.y - _toasts.size.y - 8)

func _process(_delta: float) -> void:
	if world == null: return
	_taps.mouse_filter = Control.MOUSE_FILTER_STOP if _root.visible else Control.MOUSE_FILTER_IGNORE
	world.player.stick = stick.value
	world.player.holding = use_button.held or Input.is_physical_key_pressed(KEY_SPACE)
	_time.text = "%02d:%02d" % [Game.clock.hour(), Game.clock.minute() / 10 * 10]
	_date.text = "%s %d · Año %d" % [Game.clock.season_name(), Game.clock.day_of_season(), Game.clock.year()]
	_speed.caption = "x%d" % Game.clock.speed
	_near = world.nearest_interactable()
	talk_button.visible = not _near.is_empty()
	var text := Game.farm.describe(world.player.target())
	if not _near.is_empty() and text == "": text = _near["name"]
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
	_fill(_bar, ToolSystem.TOOLS)
	_fill(_bag, Game.inventory.usables())

## Rehace los botones solo si cambió la lista; si no, actualiza cantidades y selección.
func _fill(row: HBoxContainer, ids: Array[String]) -> void:
	var old: Array[String] = []
	for b: TouchButton in row.get_children(): old.append(b.icon_id)
	if old != ids:
		UiKit.clear(row)
		var s := clampf((size.x - 620) / maxi(1, ids.size()) - 6, 52, 84)
		for id in ids:
			var b := TouchButton.new(id, s, "square")
			b.pressed.connect(func() -> void:
				Sfx.play("clic")
				Game.tools.equip(id))
			row.add_child(b)
	for b: TouchButton in row.get_children():
		b.highlighted = b.icon_id == Game.tools.equipped
		b.caption = str(Game.inventory.count(b.icon_id)) if Data.items.has(b.icon_id) else str(Game.tools.can_water) if b.icon_id == "regadera" else ""

func _equip_slot(i: int) -> void:
	var ids: Array[String] = []
	ids.assign(ToolSystem.TOOLS + Game.inventory.usables())
	if i < ids.size(): Game.tools.equip(ids[i])

func _cycle_speed() -> void:
	var s := GameClock.SPEEDS
	Game.clock.speed = s[(s.find(Game.clock.speed) + 1) % s.size()]
	Sfx.play("clic")

func _open(kind: String, id: String) -> void:
	Sfx.play("clic")
	open_panel.emit(kind, id)

func interact() -> void:
	if _near.is_empty(): return
	if _near["kind"] == "refill":
		if not Game.tools.refill(): toast("La regadera está llena", "")
	else: _open(_near["kind"], _near["id"])

func _on_world_tap(e: InputEvent) -> void:
	if world == null: return
	var at: Vector2 = world.get_canvas_transform().affine_inverse() * (e as InputEventMouse).global_position if e is InputEventMouse else Vector2.ZERO
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: world.player.tap(at)
	elif e is InputEventMouseMotion and e.button_mask & MOUSE_BUTTON_MASK_LEFT: world.player.paint(at)

func _unhandled_key_input(e: InputEvent) -> void:
	if not _root.visible or not e.is_pressed() or e.is_echo(): return
	var key := (e as InputEventKey).physical_keycode
	if key >= KEY_1 and key <= KEY_9: _equip_slot(key - KEY_1)
	match key:
		KEY_E: interact()
		KEY_I: _open("inventory", "")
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
