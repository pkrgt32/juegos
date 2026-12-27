class_name GamePanel
extends Control
## Base de las ventanas: fondo oscuro, marco, título, cerrar y pausa del juego mientras está abierta.

var title := ""
var content: VBoxContainer
var header: HBoxContainer
var panel_size := Vector2(1120, 640)
var ui: Node

func _init(title_ := "") -> void: title = title_

func _ready() -> void:
	theme = UiKit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.08, 0.05, 0.12, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var p := PanelContainer.new()
	p.custom_minimum_size = panel_size
	center.add_child(p)
	var col := UiKit.column(14)
	p.add_child(col)
	header = UiKit.row(12)
	header.add_child(UiKit.grow(UiKit.label(title, 54)))
	var x := UiKit.button("", close, false, "cerrar")
	x.name = "close"
	header.add_child(x)
	col.add_child(header)
	content = UiKit.column(12)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(content)
	# Entrada breve; el juego ya está en pausa.
	p.pivot_offset = panel_size * 0.5
	p.scale = Vector2(0.95, 0.95)
	p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.1).set_ease(Tween.EASE_OUT)
	Game.pause_count += 1
	build()

func build() -> void: pass

func rebuild() -> void:
	UiKit.clear(content)
	build()

func close() -> void:
	queue_free()

func _exit_tree() -> void:
	Game.pause_count = maxi(0, Game.pause_count - 1)

func tabs(names: Array, current: int, pick: Callable) -> void:
	var r := UiKit.row(8)
	for i in names.size():
		var b := UiKit.button(names[i], func() -> void: pick.call(i), i == current)
		b.custom_minimum_size.x = 190
		r.add_child(b)
	content.add_child(r)

func confirm(text: String, action: Callable) -> void:
	UiKit.clear(content)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(gap)
	var l := UiKit.label(text, 40)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(l)
	var r := UiKit.row(30)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UiKit.button("Cancelar", rebuild))
	r.add_child(UiKit.button("Sí, adelante", func() -> void: action.call(), true))
	content.add_child(r)
	content.add_child(gap.duplicate())
