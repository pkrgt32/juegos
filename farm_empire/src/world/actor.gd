class_name Actor
extends Node2D
## Personaje con 8 direcciones y animación de caminar. Lo comparten jugador y vecinos.

## 0 = abajo, y sigue en sentido antihorario en pantalla: abajo-derecha, derecha, arriba-derecha, arriba...
const DIR_SPRITE: Array[String] = ["s", "se", "e", "ne", "n", "ne", "e", "se"]
## Hacia qué casilla mira cada dirección de pantalla.
const DIR_TILE: Array[Vector2i] = [Vector2i(1, 1), Vector2i(1, 0), Vector2i(1, -1), Vector2i(0, -1), Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(0, 1)]

var look := "player"
var tpos := Vector2.ZERO
var facing := 0
var body: Sprite2D
var _walk := 0.0
var _shown := ""

func setup(look_: String, at: Vector2) -> void:
	look = look_
	tpos = at
	body = Art.sprite("%s_s_0" % look)
	body.material = null
	add_child(body)
	position = Iso.to_world(tpos)
	pose(0)

## Dirección de pantalla (y hacia abajo) a índice 0..7.
static func dir_index(v: Vector2) -> int:
	return posmod(roundi((PI / 2 - v.angle()) / (PI / 4)), 8)

static func dir_vector(i: int) -> Vector2:
	return Vector2.from_angle(PI / 2 - i * PI / 4)

func pose(frame: int) -> void:
	var id := "%s_%s_%d" % [look, DIR_SPRITE[facing], frame]
	var flip := facing >= 5
	if _shown == id + str(flip): return
	_shown = id + str(flip)
	body.texture = Art.tex(id)
	body.scale.x = -1.0 if flip else 1.0

## Mueve en la dirección de pantalla dada con deslizamiento por eje. Devuelve si avanzó.
func walk(dir: Vector2, speed: float, delta: float, collide: bool) -> bool:
	facing = dir_index(dir)
	var step := Iso.to_tile(Vector2(dir.x * Iso.HALF_W, dir.y * Iso.HALF_H)) * speed * delta
	var from := tpos
	if not collide: tpos += step
	else:
		var stuck := blocked(tpos)
		if stuck or not _wall(tpos, tpos + Vector2(step.x, 0)): tpos.x += step.x
		if stuck or not _wall(tpos, tpos + Vector2(0, step.y)): tpos.y += step.y
		var edge := Vector2.ONE * (Game.world.size - 1.0)
		tpos = tpos.clamp(Vector2.ONE, edge)
	position = Iso.to_world(tpos)
	var before := int(_walk)
	_walk += delta * 8.0
	pose(1 + int(_walk) % 4)
	if int(_walk) != before and int(_walk) % 2 == 0: stepped()
	return from.distance_to(tpos) > 0.0001

func stepped() -> void: pass

static func _wall(a: Vector2, b: Vector2) -> bool: return blocked(b) or Game.builds.glass_wall(Iso.cell(a), Iso.cell(b))

static func blocked(p: Vector2) -> bool:
	const R := 0.24
	for o: Vector2 in [Vector2(-R, -R), Vector2(R, -R), Vector2(-R, R), Vector2(R, R)]:
		if Game.world.is_solid(Iso.cell(p + o)): return true
	return false
