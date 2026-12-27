class_name Critter
extends Node2D
## Pájaros y mariposas de ambiente. Los pájaros se espantan al acercarse.

var kind := "bird"
var player: Player
var _sprite: Sprite2D
var _t := 0.0
var _vel := Vector2.ZERO

func _ready() -> void:
	_sprite = Art.sprite(kind + "_0")
	add_child(_sprite)
	_t = randf() * 9.0
	if kind == "butterfly": _sprite.position.y = -12

func _process(delta: float) -> void:
	_t += delta
	var far := position.distance_to(player.position)
	if far > 520.0 or modulate.a <= 0.0:
		queue_free()
		return
	if kind == "butterfly":
		_sprite.texture = Art.tex("butterfly_%d" % (int(_t * 8) % 2))
		position += Vector2(sin(_t * 1.3), cos(_t * 0.9) * 0.6) * 18.0 * delta
	elif _vel != Vector2.ZERO:
		_sprite.texture = Art.tex("bird_%d" % (int(_t * 12) % 2))
		_sprite.position += _vel * delta
		modulate.a -= delta * 0.5
	else:
		if far < 42.0:
			_vel = Vector2(signf(position.x - player.position.x) * 60.0, -70.0)
			_sprite.scale.x = signf(_vel.x)
			z_index = 2
		elif fmod(_t, 3.0) < 0.3: _sprite.position.y = -2.0 * sin(fmod(_t, 3.0) / 0.3 * PI)
