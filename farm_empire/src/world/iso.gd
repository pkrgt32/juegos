class_name Iso
extends RefCounted
## Conversión entre casillas (x hacia abajo-derecha, y hacia abajo-izquierda) y píxeles del mundo.

const HALF_W := 16.0
const HALF_H := 8.0

static func to_world(t: Vector2) -> Vector2:
	return Vector2((t.x - t.y) * HALF_W, (t.x + t.y) * HALF_H)

static func to_tile(w: Vector2) -> Vector2:
	var a := w.x / HALF_W
	var b := w.y / HALF_H
	return Vector2((a + b) * 0.5, (b - a) * 0.5)

static func center(t: Vector2i) -> Vector2:
	return to_world(Vector2(t) + Vector2(0.5, 0.5))

static func cell(t: Vector2) -> Vector2i:
	return Vector2i(floori(t.x), floori(t.y))
