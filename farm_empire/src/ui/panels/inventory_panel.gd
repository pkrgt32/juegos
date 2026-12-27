class_name InventoryPanel
extends GamePanel
## Mochila y herramientas.

var chosen := -1

func _init() -> void: super("Mochila")

func build() -> void:
	var inv := Game.inventory
	content.add_child(UiKit.label("Espacios: %d de %d" % [inv.stacks.size(), inv.capacity()], 27))
	var body := UiKit.row(18)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(body)
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	for i in inv.capacity(): grid.add_child(_slot(i))
	body.add_child(UiKit.scroll(grid))
	var side := UiKit.column(8)
	side.custom_minimum_size.x = 350
	body.add_child(UiKit.inset(side))
	if chosen >= 0 and chosen < inv.stacks.size(): _details(side, inv.stacks[chosen])
	else:
		side.add_child(UiKit.label("Herramientas", 40))
		for id: String in Data.tools:
			if id == "mano": continue
			var r := UiKit.row(10)
			r.add_child(UiKit.icon(id, 40))
			r.add_child(UiKit.label("%s · nivel %d" % [Data.tools[id]["name"], Game.tools.level(id)], 27))
			side.add_child(r)

func _slot(i: int) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(80, 80)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for k: String in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(k, UiKit.box("slot_on" if i == chosen else "slot", 6, 6))
	if i >= Game.inventory.stacks.size():
		b.disabled = true
		return b
	var s := Game.inventory.stacks[i]
	var ic := UiKit.icon(s["id"], 48)
	ic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	b.add_child(ic)
	var n := UiKit.hud_label(str(s["n"]), 27)
	n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	n.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	n.grow_vertical = Control.GROW_DIRECTION_BEGIN
	n.offset_right = -6
	b.add_child(n)
	if s["q"] > 0:
		var st := UiKit.stars(s["q"])
		st.position = Vector2(4, 4)
		b.add_child(st)
	b.pressed.connect(func() -> void:
		Sfx.play("clic")
		chosen = -1 if chosen == i else i
		rebuild())
	return b

func _details(side: Control, s: Dictionary) -> void:
	var id: String = s["id"]
	var it: Dictionary = Data.items[id]
	side.add_child(UiKit.icon(id, 96))
	var name_ := UiKit.label(it["name"], 40)
	name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(name_)
	var text: String = it.get("desc", "")
	if it.get("traded", false): text = "Calidad: %s\nPrecio de hoy: %s" % [["normal", "buena", "excelente"][s["q"]], UiKit.money(int(Game.market.price(id) * Market.QUALITY[s["q"]]))]
	if it.has("crop"):
		var seasons: Array = Data.crops[it["crop"]]["seasons"].map(func(x: float) -> String: return Data.config["season_names"][int(x)])
		text = "Se siembra en: " + ", ".join(seasons)
	var l := UiKit.label(text, 27)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(l)
	if it.has("crop") or it.has("use"):
		side.add_child(UiKit.button("Tener en la mano", func() -> void:
			Game.tools.equip(id)
			close(), true))
