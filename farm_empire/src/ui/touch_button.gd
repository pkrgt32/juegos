class_name TouchButton
extends Control
## Botón del HUD que sigue su propio dedo: funciona a la vez que el joystick.

signal pressed
signal released

var icon_id := "": set = _set_icon
var caption := "": set = _set_caption
var held := false
var highlighted := false: set = _set_highlight
var style := "round"
## Tecla que hace lo mismo; solo se dibuja en computadora.
var key := "": set = _set_key
var _finger := -1

func _init(icon_ := "", size_ := 96.0, style_ := "round") -> void:
	icon_id = icon_
	style = style_
	custom_minimum_size = Vector2(size_, size_)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP

func _set_icon(v: String) -> void:
	icon_id = v
	queue_redraw()
func _set_caption(v: String) -> void:
	caption = v
	queue_redraw()
func _set_key(v: String) -> void:
	if key == v: return
	key = v
	queue_redraw()
func _set_highlight(v: bool) -> void:
	highlighted = v
	queue_redraw()

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		_release()
		return
	if not e is InputEventScreenTouch: return
	if e.pressed and _finger < 0 and get_global_rect().has_point(e.position):
		_finger = e.index
		held = true
		queue_redraw()
		pressed.emit()
	elif not e.pressed and e.index == _finger: _release()

func _release() -> void:
	if _finger < 0: return
	_finger = -1
	held = false
	queue_redraw()
	released.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_APPLICATION_FOCUS_OUT: _release()

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if style == "round":
		draw_texture_rect(UiKit.tex("round_down" if held or highlighted else "round"), r, false)
	else:
		draw_style_box(UiKit.box("slot_on" if held or highlighted else "slot", 6, 0), r)
	if icon_id != "":
		var k := floorf(size.x * 0.6 / 16.0) * 16.0
		draw_texture_rect(Art.icon(icon_id), Rect2((size - Vector2(k, k)) * 0.5, Vector2(k, k)), false)
	if key != "" and not Settings.touch:
		var kf := UiKit.theme().default_font
		var kw := maxf(24.0, kf.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 12)
		draw_rect(Rect2(-4, -4, kw, 26), UiKit.INK)
		draw_rect(Rect2(-2, -2, kw - 4, 22), UiKit.CREAM)
		draw_string(kf, Vector2(-4 + (kw - kf.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x) * 0.5, 18), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UiKit.INK)
	if caption != "":
		var f := UiKit.theme().default_font
		var w := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
		# Sin icono, el texto va centrado.
		var at := Vector2((size.x - w) * 0.5, size.y - 5 if icon_id != "" else size.y * 0.5 + 9)
		draw_string_outline(f, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, 8, UiKit.INK)
		draw_string(f, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, UiKit.CREAM)
