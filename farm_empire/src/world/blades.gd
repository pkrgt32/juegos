class_name Blades
extends Sprite2D
## Aspas del molino.

var _t := 0.0

func _ready() -> void:
	texture = Art.tex("blades_0")

func _process(delta: float) -> void:
	_t += delta * 5.0
	texture = Art.tex("blades_%d" % (int(_t) % 4))
