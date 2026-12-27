class_name Critter
extends Node2D
## Pájaros y mariposas de día; luciérnagas de noche. Los pájaros se espantan al acercarse.

var kind := "bird"
var player: Player
var _sprite: Sprite2D
var _t := 0.0
var _vel := Vector2.ZERO

func _ready() -> void:
	if kind == "firefly":
		_t = randf() * 9.0
		z_index = 2
		return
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
	if kind == "firefly":
		position += Vector2(sin(_t * 0.8), cos(_t * 1.1) * 0.6) * 10.0 * delta
		if not Game.clock.is_night(): modulate.a -= delta
		queue_redraw()
	elif kind == "butterfly":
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

func _draw() -> void:
	if kind != "firefly": return
	var glow := maxf(0.0, sin(_t * 2.2))
	# Más de 1 para que brille a pesar del tinte de la noche.
	draw_rect(Rect2(-3, -17, 6, 6), Color(2.0, 2.4, 0.8, glow * 0.25))
	draw_rect(Rect2(-1, -15, 2, 2), Color(2.6, 2.8, 1.2, glow))
