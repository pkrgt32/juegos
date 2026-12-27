class_name WeatherFx
extends Control
## Lluvia y nieve en una sola llamada de dibujo, más el destello de la tormenta.

const DROPS := 110

var _pos := PackedVector2Array()
var _t := 0.0
var _flash := 0.0
var _next_flash := 6.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in DROPS: _pos.append(Vector2(randf(), randf()))

func _process(delta: float) -> void:
	_t += delta
	_flash = maxf(0.0, _flash - delta * 3.0)
	if Game.weather.today == "tormenta":
		_next_flash -= delta
		if _next_flash <= 0.0:
			_flash = 0.7
			_next_flash = randf_range(5.0, 14.0)
	queue_redraw()

func _draw() -> void:
	var w := Game.weather.today
	if _flash > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, _flash * 0.5))
	if Game.weather.is_raining():
		var pts := PackedVector2Array()
		for p in _pos:
			var q := Vector2(fposmod(p.x - _t * 0.12, 1.0), fposmod(p.y + _t * (1.1 + p.x * 0.4), 1.0)) * (size + Vector2(40, 40))
			pts.append(q.snappedf(3.0))
			pts.append(q.snappedf(3.0) + Vector2(-6, 24))
		draw_multiline(pts, Color(0.72, 0.87, 0.97, 0.5), 3.0)
	elif w == "nieve":
		for p in _pos:
			var q := Vector2(fposmod(p.x + sin(_t * 0.7 + p.y * 9.0) * 0.02, 1.0), fposmod(p.y + _t * (0.08 + p.x * 0.07), 1.0)) * size
			draw_rect(Rect2(q.snappedf(3.0), Vector2(6, 6)), Color(1, 1, 1, 0.85))
	elif Game.clock.season() in [0, 2]:
		# Pétalos en primavera y hojas en otoño: pocos y lentos.
		var tint := Color("f2b8cc") if Game.clock.season() == 0 else Color("d9822e")
		for i in 10:
			var p := _pos[i]
			var q := Vector2(fposmod(p.x + _t * 0.03 + sin(_t * 0.9 + i) * 0.02, 1.0), fposmod(p.y + _t * (0.05 + p.x * 0.03), 1.0)) * size
			draw_rect(Rect2(q.snappedf(3.0), Vector2(9, 6) if sin(_t * 3.0 + i) > 0.0 else Vector2(6, 6)), Color(tint, 0.8))
