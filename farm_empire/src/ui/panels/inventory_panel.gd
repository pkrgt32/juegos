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
	side.custom_minimum_size.x = 400
	body.add_child(UiKit.inset(side))
	if chosen >= 0 and chosen < inv.stacks.size(): _details(side, inv.stacks[chosen])
	else:
		side.add_child(UiKit.label("Toca para usar", 40))
		# Dos columnas: todas a la vista, sin tener que deslizar.
		var list := GridContainer.new()
		list.columns = 2
		list.add_theme_constant_override("h_separation", 8)
		list.add_theme_constant_override("v_separation", 8)
		side.add_child(list)
		for id: String in Data.tools:
			if Data.tools[id].get("passive", false): continue
			var b := UiKit.button(" %s\n nivel %d%s" % [Data.tools[id]["name"], Game.tools.level(id), "" if int(Data.tools[id]["levels"]) < 2 or Game.tools.practice_needed(id) == 0 else " · %d%%" % (100 * Game.tools.practice.get(id, 0) / Game.tools.practice_needed(id))], _take.bind(id), id in Game.tools.bar, id)
			b.custom_minimum_size = Vector2(196, 84)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			list.add_child(b)

func _slot(i: int) -> Control:
	if i < Game.inventory.stacks.size():
		var full := stack_button(Game.inventory.stacks[i], i == chosen)
		full.pressed.connect(func() -> void:
			Sfx.play("clic")
			chosen = -1 if chosen == i else i
			rebuild())
		return full
	var none := _frame(false)
	none.disabled = true
	return none

static func _frame(on: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(80, 80)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for k: String in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(k, UiKit.box("slot_on" if on else "slot", 6, 6))
	return b

## Cuadro con icono, cantidad y calidad de una pila.
static func stack_button(s: Dictionary, on: bool) -> Button:
	var b := _frame(on)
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
		side.add_child(UiKit.button("Usar y poner en la barra", _take.bind(id), true))

## Lo elegido pasa a la mano y ocupa un cuadro de la barra.
func _take(id: String) -> void:
	Game.tools.equip(id)
	close()
