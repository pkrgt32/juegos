class_name TitleScreen
extends Control
## Portada sobre el mundo real del juego.

signal start(new_game: bool)

var _menu: VBoxContainer

func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.07, 0.15, 0.3)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var c := CenterContainer.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	_menu = UiKit.column(16)
	_menu.custom_minimum_size.x = 460
	c.add_child(_menu)
	_main()

func _main() -> void:
	UiKit.clear(_menu)
	var t := UiKit.hud_label("Farm Empire", 108)
	t.add_theme_constant_override("outline_size", 24)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(t)
	var v := UiKit.hud_label("Versión " + str(ProjectSettings.get_setting("application/config/version")), 27)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(v)
	if Game.has_save(): _menu.add_child(_wide("Continuar", func() -> void: start.emit(false), true))
	_menu.add_child(_wide("Nueva partida", _ask_new if Game.has_save() else func() -> void: start.emit(true), not Game.has_save()))
	if not Settings.touch: _menu.add_child(_wide("Salir del juego", func() -> void: get_tree().quit(), false))

func _ask_new() -> void:
	UiKit.clear(_menu)
	var l := UiKit.hud_label("Ya tienes una partida.\nSi empiezas otra, la anterior se reemplaza.", 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(l)
	_menu.add_child(_wide("Volver", _main, true))
	_menu.add_child(_wide("Empezar de cero", func() -> void: start.emit(true), false))

func _wide(text: String, action: Callable, green: bool) -> Button:
	var b := UiKit.button(text, action, green)
	b.custom_minimum_size = Vector2(420, 84)
	b.add_theme_font_size_override("font_size", 40)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return b
