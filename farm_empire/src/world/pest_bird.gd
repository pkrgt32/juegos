class_name PestBird
extends Node2D
## Pájaro que baja volando a una casilla, picotea la semilla y se va por el aire.

const FAR := Vector2(150, -190)
const FLIGHT := 1.1

var tile := Vector2i(-1, -1)
var leaving := false
## Se asusta solo a los pocos segundos: vio al espantapájaros.
var shy := false
var _sprite: Sprite2D
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _fly := 0.0
var _t := randf() * 5.0

func _ready() -> void:
	# Por encima de las marcas de agua y maleza: hay que verlos.
	z_index = 3
	_sprite = Art.sprite("crow_1")
	add_child(_sprite)
	_sprite.position = _from

func land_on(t: Vector2i) -> void:
	if t == tile or leaving: return
	var at := Iso.center(t) + Vector2(randf_range(-4, 4), randf_range(-1, 3))
	_from = position - at if tile.x >= 0 else FAR * Vector2([-1.0, 1.0].pick_random(), randf_range(0.8, 1.2))
	tile = t
	position = at
	_to = Vector2.ZERO
	_fly = 0.0
	if _sprite != null: _sprite.position = _from

func leave(from: Vector2) -> void:
	if leaving: return
	leaving = true
	_from = _sprite.position
	_to = FAR * Vector2(1.0 if position.x >= from.x else -1.0, randf_range(0.8, 1.2))
	_fly = 0.0

func _process(delta: float) -> void:
	if Game.pause_count > 0: return
	_t += delta
	if _fly < 1.0:
		_fly = minf(1.0, _fly + delta / FLIGHT)
		# Un salto corto sube un poco; llegar o irse es una curva suave.
		var up := -14.0 * sin(_fly * PI) if not leaving and _from.length() < 120.0 else 0.0
		_sprite.position = _from.lerp(_to, _fly * _fly if leaving else 1.0 - (1.0 - _fly) * (1.0 - _fly)) + Vector2(0, up)
		_sprite.texture = Art.tex("crow_%d" % (int(_t * 12) % 2))
		if _from.x != _to.x: _sprite.scale.x = signf(_to.x - _from.x) * absf(_sprite.scale.x)
		if leaving:
			modulate.a = 1.0 - _fly * _fly
			if _fly >= 1.0: queue_free()
		return
	_sprite.position = Vector2.ZERO
	_sprite.texture = Art.tex("crow_2" if fmod(_t, 0.9) < 0.5 else "crow_0")
	if shy: leave(position + Vector2(-1, 0) if randf() < 0.5 else position + Vector2(1, 0))
