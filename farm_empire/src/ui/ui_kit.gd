class_name UiKit
extends RefCounted
## Tema pixel art y fábricas de controles compartidas por todos los paneles.

const INK := Color("231a2b")
const BROWN := Color("5a3535")
const CREAM := Color("fbf4d8")
const GREEN := Color("2c6b3f")
const RED := Color("a83a30")

static var _theme: Theme

## Se guardan: lo dibujado en _draw no retiene la textura y saldría en blanco.
static var _textures := {}
static var _boxes := {}

static func tex(id: String) -> Texture2D:
	if not _textures.has(id): _textures[id] = load("res://assets/ui/%s.png" % id)
	return _textures[id]

static func box(id: String, margin: int, pad: int) -> StyleBoxTexture:
	var key := "%s:%d:%d" % [id, margin, pad]
	if _boxes.has(key): return _boxes[key]
	var s := StyleBoxTexture.new()
	_boxes[key] = s
	s.texture = tex(id)
	s.set_texture_margin_all(margin)
	s.set_content_margin_all(pad)
	return s

static func theme() -> Theme:
	if _theme != null: return _theme
	var t := Theme.new()
	var font: FontFile = load("res://assets/fonts/jersey_15.woff2")
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	t.default_font = font
	t.default_font_size = 27
	t.set_color("font_color", "Label", BROWN)
	for k: String in ["font_color", "font_hover_color", "font_focus_color", "font_hover_pressed_color", "font_pressed_color"]: t.set_color(k, "Button", CREAM)
	t.set_color("font_disabled_color", "Button", Color("cdd2ca"))
	t.set_color("font_outline_color", "Button", INK)
	t.set_constant("outline_size", "Button", 6)
	t.set_stylebox("normal", "Button", box("button", 9, 14))
	t.set_stylebox("hover", "Button", box("button", 9, 14))
	t.set_stylebox("pressed", "Button", box("button_down", 9, 14))
	t.set_stylebox("hover_pressed", "Button", box("button_down", 9, 14))
	t.set_stylebox("disabled", "Button", box("button_off", 9, 14))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", box("panel", 18, 26))
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color("7f4f3c")
	var track := StyleBoxFlat.new()
	track.bg_color = Color("b59a7c")
	track.content_margin_left = 6
	track.content_margin_right = 6
	for k: String in ["grabber", "grabber_highlight", "grabber_pressed"]: t.set_stylebox(k, "VScrollBar", grab)
	t.set_stylebox("scroll", "VScrollBar", track)
	_theme = t
	return t

static func label(text: String, size := 27, color := BROWN) -> Label:
	var l := Label.new()
	l.text = Settings.say(text)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

## Texto claro con contorno, para leerse encima del mundo.
static func hud_label(text: String, size := 27) -> Label:
	var l := label(text, size, CREAM)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 8)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func icon(id: String, size := 48) -> TextureRect:
	var r := TextureRect.new()
	r.texture = Art.icon(id)
	r.custom_minimum_size = Vector2(size, size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

static func button(text: String, action: Callable, green := false, icon_id := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(72, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	if green:
		b.add_theme_stylebox_override("normal", box("green", 9, 14))
		b.add_theme_stylebox_override("hover", box("green", 9, 14))
	if icon_id != "":
		b.icon = Art.icon(icon_id)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 40)
		if text != "": b.custom_minimum_size.x = 84 + text.length() * 13
		if text == "": b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.pressed.connect(func() -> void:
		Sfx.play("clic")
		# Diferido: la acción suele reconstruir el panel que contiene este botón.
		action.call_deferred())
	return b

static func inset(child: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box("inset", 6, 12))
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_child(child)
	return p

static func row(gap := 12) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", gap)
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	return r

static func column(gap := 10) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", gap)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	return c

static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s

static func grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c

static func clear(c: Node) -> void:
	for k in c.get_children():
		c.remove_child(k)
		k.queue_free()

static func stars(q: int) -> HBoxContainer:
	var r := row(0)
	for i in q: r.add_child(icon("estrella", 22))
	return r

## Barra de 0 a 1.
static func bar(v: float, color: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(120, 26)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), INK)
		c.draw_rect(Rect2(3, 3, c.size.x - 6, c.size.y - 6), Color("b59a7c"))
		c.draw_rect(Rect2(3, 3, (c.size.x - 6) * clampf(v, 0.0, 1.0), c.size.y - 6), color))
	return c

static func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(-3)
	return ("-$" if n < 0 else "$") + s + out

## Márgenes por la muesca o las esquinas de la pantalla, en unidades de la interfaz.
static func safe_margins(node: Node) -> Vector4:
	var win := DisplayServer.window_get_size()
	if not OS.has_feature("mobile") or win.x <= 0: return Vector4.ZERO
	var safe := DisplayServer.get_display_safe_area()
	var k := node.get_viewport().get_visible_rect().size.x / win.x
	return Vector4(maxf(0, safe.position.x), maxf(0, safe.position.y), maxf(0, win.x - safe.end.x), maxf(0, win.y - safe.end.y)) * k
