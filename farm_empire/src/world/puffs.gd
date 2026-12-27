class_name Puffs
extends Node2D
## Partículas cuadradas de tierra, agua, hojas, astillas y humo. Un solo nodo dibuja todas.

const KINDS := {
	"azadon": [Color("8a5b3a"), Color("6b4630")], "arado": [Color("8a5b3a"), Color("6b4630")],
	"pala": [Color("8a5b3a"), Color("6b4630")],
	"regadera": [Color("8fd0ee"), Color("5aa7d8")], "pipa": [Color("8fd0ee"), Color("5aa7d8")],
	"hoz": [Color("a8d05a"), Color("6cab42")], "cosechadora": [Color("f0d060"), Color("a8d05a")], "cultivadora": [Color("a8d05a"), Color("6cab42")],
	"hacha": [Color("d9a566"), Color("a8703c")],
	"humo": [Color("6d6377"), Color("948c9e")], "polvo": [Color("c9a878"), Color("b08e60")], "chispa": [Color("fff0a0"), Color("f0b840")]}
const MOST := 160

## [posición, velocidad, vida, color, lado]
var _list: Array[Array] = []

func burst(at: Vector2, kind: String, n := 7) -> void:
	if not KINDS.has(kind) or _list.size() > MOST: return
	var smoke := kind in ["humo", "polvo"]
	for i in n:
		var v := Vector2(randf_range(-9, 9), randf_range(-22, -10)) if smoke else Vector2(randf_range(-26, 26), randf_range(-62, -28))
		_list.append([at + Vector2(randf_range(-6, 6), randf_range(-3, 3)), v, randf_range(0.35, 0.65), KINDS[kind][randi() % 2], 2.0 if randf() < 0.6 else 3.0, 0.0 if smoke else 190.0])
	queue_redraw()

func _process(delta: float) -> void:
	if _list.is_empty(): return
	for p in _list:
		p[1].y += p[5] * delta
		p[0] += p[1] * delta
		p[2] -= delta
	_list = _list.filter(func(p: Array) -> bool: return p[2] > 0.0)
	queue_redraw()

func _draw() -> void:
	for p in _list:
		draw_rect(Rect2((p[0] as Vector2).round(), Vector2(p[4], p[4])), Color(p[3], clampf(p[2] * 4.0, 0.0, 1.0)))
