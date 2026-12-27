class_name PadPointer
extends Control
## Control de consola: los botones hacen lo del teclado y una flecha en pantalla hace de ratón en los menús.

const SPEED := 900.0
const DEAD := 0.25
const DPAD := {JOY_BUTTON_DPAD_UP: "inventory", JOY_BUTTON_DPAD_RIGHT: "builder", JOY_BUTTON_DPAD_DOWN: "story", JOY_BUTTON_DPAD_LEFT: "deals", JOY_BUTTON_BACK: "map", JOY_BUTTON_START: "pause"}

## Lo último que se usó fue el control.
static var using := false
var main: Node
var at := Vector2(640, 360)
var _down := false
var _triggers := {JOY_AXIS_TRIGGER_LEFT: false, JOY_AXIS_TRIGGER_RIGHT: false}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

## Con un menú abierto, colocando algo o fuera de la partida, A hace clic con la flecha.
func in_menu() -> bool: return main.hud == null or not main.hud._root.visible or not main.hud._build.is_empty()

## Jugando, la palanca derecha señala una casilla; al caminar se deja de señalar.
func _aiming() -> bool: return main.hud != null and not in_menu() and main.hud.world.player.hover != Vector2.INF

func _use() -> void:
	if not using and main.hud != null: main.hud.world.player.hover = Vector2.INF
	using = true

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton: _button(e)
	elif e is InputEventJoypadMotion:
		if absf(e.axis_value) > DEAD: _use()
		if _triggers.has(e.axis): _trigger(e.axis, e.axis_value > 0.5)
	elif e is InputEventKey or e is InputEventMouse and e.device != DEVICE and e.device != InputEvent.DEVICE_ID_EMULATION:
		if using and (e is InputEventKey or e is InputEventMouseButton or e is InputEventMouseMotion and e.relative.length() > 3.0): using = false

const DEVICE := 77

func _trigger(axis: int, on: bool) -> void:
	if on and not _triggers[axis] and main.hud != null and not in_menu(): main.hud.zoom_step(-1 if axis == JOY_AXIS_TRIGGER_LEFT else 1)
	_triggers[axis] = on

func _button(e: InputEventJoypadButton) -> void:
	_use()
	if e.button_index == JOY_BUTTON_A and (in_menu() or _aiming() or _down):
		_click(e.pressed)
		get_viewport().set_input_as_handled()
		return
	if not e.pressed: return
	if e.button_index == JOY_BUTTON_B or e.button_index == JOY_BUTTON_START and in_menu():
		if main.hud != null and not main.hud._build.is_empty(): main.hud.cancel_build()
		elif in_menu() and main.hud != null: main._back()
		return
	if in_menu(): return
	match e.button_index:
		JOY_BUTTON_X: main.hud.interact()
		JOY_BUTTON_Y: main.hud.interact(1)
		JOY_BUTTON_RIGHT_STICK: main.hud.interact(2)
		JOY_BUTTON_LEFT_SHOULDER: main.hud.cycle_tool(-1)
		JOY_BUTTON_RIGHT_SHOULDER: main.hud.cycle_tool(1)
		_: if DPAD.has(e.button_index): main.hud._open(DPAD[e.button_index], "")

func _process(delta: float) -> void:
	visible = using and (in_menu() or _aiming())
	if not using: return
	var v := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if in_menu():
		var l := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		if l.length() > v.length(): v = l
	if v.length() < DEAD: return
	var before := at
	at = (at + v * v.length() * SPEED * delta).clamp(Vector2.ZERO, size - Vector2(4, 4))
	var m := InputEventMouseMotion.new()
	m.position = _screen(at)
	m.global_position = m.position
	m.relative = _screen(at) - _screen(before)
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if _down else 0
	m.device = DEVICE
	Input.parse_input_event(m)
	queue_redraw()

func _click(on: bool) -> void:
	_down = on
	var b := InputEventMouseButton.new()
	b.position = _screen(at)
	b.global_position = b.position
	b.button_index = MOUSE_BUTTON_LEFT
	b.button_mask = MOUSE_BUTTON_MASK_LEFT if on else 0
	b.pressed = on
	b.device = DEVICE
	Input.parse_input_event(b)

func _screen(p: Vector2) -> Vector2: return get_window().get_final_transform() * p

func _draw() -> void:
	var shape := PackedVector2Array([Vector2.ZERO, Vector2(0, 34), Vector2(9, 26), Vector2(15, 39), Vector2(22, 36), Vector2(16, 24), Vector2(27, 23)])
	for k in shape.size(): shape[k] += at
	draw_colored_polygon(shape, UiKit.CREAM)
	shape.append(shape[0])
	draw_polyline(shape, UiKit.INK, 3.0)
