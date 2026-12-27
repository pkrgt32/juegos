class_name StorySlides
extends Control
## Láminas de la historia: dibujo, texto que se va escribiendo y botones para seguir o saltar.

signal finished

var slides: Array
var index := 0
var _picture: TextureRect
var _text: Label
var _next: Button
var _tween: Tween
var _shown := 0.0

func _init(slides_: Array = []) -> void: slides = slides_

func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	Game.pause_count += 1
	var dark := ColorRect.new()
	dark.color = Color("1a1420")
	dark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dark)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var v := UiKit.column(14)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(v)
	_picture = TextureRect.new()
	_picture.custom_minimum_size = Vector2(960, 450)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_picture)
	_text = UiKit.hud_label("", 40)
	_text.custom_minimum_size = Vector2(1100, 130)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(_text)
	var r := UiKit.row(24)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UiKit.button("Saltar", skip))
	_next = UiKit.button("Siguiente", advance, true)
	_next.custom_minimum_size.x = 260
	r.add_child(_next)
	v.add_child(r)
	_show()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: advance()

func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_pressed() and not e.is_echo() and (e as InputEventKey).physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
		get_viewport().set_input_as_handled()
		advance()

func _show() -> void:
	_picture.texture = load("res://assets/story/%s.png" % slides[index][0])
	_text.text = slides[index][1]
	_text.visible_ratio = 0.0
	_picture.modulate.a = 0.0
	_next.text = "Siguiente" if index < slides.size() - 1 else "¡A trabajar!"
	if _tween != null: _tween.kill()
	_tween = create_tween()
	_tween.tween_property(_picture, "modulate:a", 1.0, 0.4)
	_tween.parallel().tween_property(_text, "visible_ratio", 1.0, _text.text.length() * 0.022)

## El primer toque completa el texto; el siguiente pasa de lámina.
func advance() -> void:
	Sfx.play("clic")
	if _text.visible_ratio < 1.0:
		_tween.kill()
		_text.visible_ratio = 1.0
		_picture.modulate.a = 1.0
	elif index < slides.size() - 1:
		index += 1
		_show()
	else: skip()

func skip() -> void:
	if is_queued_for_deletion(): return
	finished.emit()
	queue_free()

func _exit_tree() -> void: Game.pause_count = maxi(0, Game.pause_count - 1)
