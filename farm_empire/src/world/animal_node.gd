class_name AnimalNode
extends Node2D
## Dibuja un animal: pasea dentro de su corral, se detiene si lo van a atender y muestra lo que pide.

var animal: Animal
var tpos := Vector2.ZERO
## El jugador viene hacia aquí: espera quieto.
var called := false
var _body: Sprite2D
var _pin: Sprite2D
var _goal := Vector2.ZERO
var _wait := 0.0
var _t := 0.0
var _shown := ""
var _need := ""
var _hop := 0.0
var _k := 1.0
var _asleep := false

func setup(a: Animal) -> void:
	animal = a
	tpos = _spot()
	_goal = tpos
	_wait = randf_range(0.0, 3.0)
	_body = Art.sprite(a.sprite())
	add_child(_body)
	_pin = Sprite2D.new()
	_pin.z_index = 2
	add_child(_pin)
	position = Iso.to_world(tpos)
	refresh()

func _spot() -> Vector2:
	return Vector2(Game.herd.corrals[animal.corral]["at"]) + Vector2(randf_range(1.5, 4.6), randf_range(2.4, 4.6))

func refresh() -> void:
	var k := 1.0 if animal.is_adult() else 0.6 if animal.growth() < 0.5 else 0.8
	_body.scale = Vector2(k * signf(_body.scale.x), k)
	_k = k
	var ask := animal.needs()
	var need := ask[0] if not ask.is_empty() else ""
	if need != _need:
		_need = need
		_pin.visible = need != ""
		if need != "": _pin.texture = Art.tex("pin_" + need)
	_pin.position.y = -float(_body.texture.get_height()) * k - 5.0

## Hace su voz y da un saltito, para que se note cuál fue. db: más bajo cuanto más lejos.
func speak(db := 0.0) -> void:
	# Las crías suenan más agudas.
	Sfx.play(animal.species, db, 1.0 if animal.is_adult() else 1.45)
	_hop = 1.0

func height() -> float: return _body.texture.get_height() * _body.scale.y

func _process(delta: float) -> void:
	if Game.pause_count > 0: return
	visible = Game.herd.riding != animal.id
	# De noche duermen, salvo que pidan algo.
	var sleep := Game.clock.is_night() and _need in ["", "corazon", "listo"] and not called
	if sleep != _asleep:
		_asleep = sleep
		queue_redraw()
	if _asleep:
		_t += delta
		_wait = maxf(_wait, randf_range(0.5, 3.0))
		queue_redraw()
	_hop = maxf(0.0, _hop - delta * 2.5)
	_body.position.y = -roundf(sin(_hop * PI) * 3.0)
	var frame := 0
	if not called and _wait <= 0.0:
		var to := _goal - tpos
		if to.length() < 0.1:
			_wait = randf_range(1.5, 6.0)
			_goal = _spot()
		else:
			tpos += to.normalized() * 0.7 * delta
			_t += delta
			frame = 1 + int(_t * 5.0) % 2
			var dx := to.x - to.y
			if absf(dx) > 0.05: _body.scale.x = absf(_body.scale.x) * signf(dx)
			position = Iso.to_world(tpos)
	_wait -= delta
	# Respira cuando está quieto.
	_body.scale.y = _k * (0.95 if frame == 0 and sin((Time.get_ticks_msec() * 0.001 + animal.id) * (1.6 if _asleep else 2.6)) > 0.3 else 1.0)
	var id := animal.sprite(frame)
	if id != _shown:
		_shown = id
		Art.apply(_body, id)

## Tres letras z que suben mientras duerme.
func _draw() -> void:
	if not _asleep: return
	for i in 2:
		var a := fposmod(_t * 0.35 + i * 0.5, 1.0)
		var at := Vector2(8 + a * 6.0 + i * 2, -height() * 0.8 - a * 14.0).round()
		var c := Color(1.6, 1.6, 2.0, 1.0 - a)
		draw_rect(Rect2(at, Vector2(5, 1)), c)
		draw_rect(Rect2(at + Vector2(3, 1), Vector2(1, 1)), c)
		draw_rect(Rect2(at + Vector2(2, 2), Vector2(1, 1)), c)
		draw_rect(Rect2(at + Vector2(1, 3), Vector2(1, 1)), c)
		draw_rect(Rect2(at + Vector2(0, 4), Vector2(5, 1)), c)
