class_name Joystick
extends Control
## Joystick flotante: aparece donde se apoya el dedo dentro de su zona.

const RADIUS := 78.0

var value := Vector2.ZERO
var _finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _rest() -> Vector2: return Vector2(150, size.y - 140)

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		_release()
		return
	if e is InputEventScreenTouch:
		if e.pressed and _finger < 0 and get_global_rect().has_point(e.position):
			_finger = e.index
			_origin = e.position - global_position
			_move(e.position)
		elif not e.pressed and e.index == _finger: _release()
	elif e is InputEventScreenDrag and e.index == _finger: _move(e.position)

func _move(p: Vector2) -> void:
	_knob = (p - global_position - _origin).limit_length(RADIUS)
	value = _knob / RADIUS if _knob.length() > RADIUS * 0.22 else Vector2.ZERO
	queue_redraw()

func _release() -> void:
	if _finger < 0: return
	_finger = -1
	_knob = Vector2.ZERO
	value = Vector2.ZERO
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED or what == NOTIFICATION_APPLICATION_FOCUS_OUT: _release()

func _draw() -> void:
	var c := _origin if _finger >= 0 else _rest()
	var b := UiKit.tex("stick_base")
	var k := UiKit.tex("stick")
	draw_texture_rect(b, Rect2(c - Vector2(95, 95), Vector2(190, 190)), false)
	draw_texture_rect(k, Rect2(c + _knob - Vector2(42, 42), Vector2(84, 84)), false)
