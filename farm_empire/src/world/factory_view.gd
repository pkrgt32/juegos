class_name FactoryView
extends Node2D
## Vida de un edificio que produce: humo o aspas mientras trabaja y una burbuja cuando hay algo que recoger.

const COLORS: Array[Color] = [Color("d8d2dc"), Color("b9b2c0"), Color("948c9e")]

var index := -1
var chimney := Vector2.ZERO
var height := 60.0
var _blades: Blades
var _bubble: Sprite2D
var _t := 0.0
var _busy := false

func _ready() -> void:
	if Game.builds.list[index]["type"] == "molino":
		_blades = Blades.new()
		_blades.position = Vector2(8, -61)
		add_child(_blades)
	_bubble = Art.sprite("icon_madera")
	_bubble.scale = Vector2(1, 1)
	add_child(_bubble)
	Events.factory_changed.connect(func(i: int) -> void: if i == index: refresh())
	refresh()

func refresh() -> void:
	if index >= Game.builds.list.size() or Game.builds.list[index] == null: return
	var b: Dictionary = Game.builds.list[index]
	_busy = Factory.busy(b)
	if _blades != null: _blades.set_process(_busy)
	_bubble.visible = Factory.ready_count(b) > 0
	if _bubble.visible: Art.apply(_bubble, "icon_" + str(b["out"].keys()[0]).split("|")[0])
	queue_redraw()

func _process(delta: float) -> void:
	_t += delta
	if _bubble.visible:
		_bubble.position = Vector2(0, -height + roundf(sin(_t * 3.0) * 2.0))
	if _busy and _blades == null or _bubble.visible: queue_redraw()

func _draw() -> void:
	if _bubble.visible:
		var c := (_bubble.position + _bubble.offset + _bubble.texture.get_size() * 0.5).round() if not _bubble.centered else _bubble.position.round()
		draw_rect(Rect2(c - Vector2(12, 12), Vector2(24, 24)), Color("2b2431"))
		draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), Color("f3e6c4"))
	if not _busy or _blades != null: return
	for k in 5:
		var a := fposmod(_t * 0.45 + k * 0.2, 1.0)
		var s := roundf(4.0 + a * 8.0)
		var at := (chimney + Vector2(sin(a * 5.0 + k) * 3.0 + a * 9.0, -a * 30.0)).round()
		draw_rect(Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s)), Color(COLORS[k % 3], (1.0 - a) * 0.9))
