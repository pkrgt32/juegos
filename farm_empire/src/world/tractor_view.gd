class_name TractorView
extends Node2D
## Tractor con su implemento detrás. Sirve para el estacionado y para el que va manejando el jugador.

var _body: Sprite2D
var _tool: Sprite2D
var _shown := ""

func _ready() -> void:
	_tool = Art.sprite("arado_s")
	add_child(_tool)
	_body = Art.sprite("tractor_s_0")
	add_child(_body)

func show_state(facing: int, driver: bool, frame: int) -> void:
	var tool := Game.machines.hitched
	var key := "%d %s %d %s" % [facing, driver, frame, tool]
	if key == _shown: return
	_shown = key
	var d: String = Actor.DIR_SPRITE[facing]
	var flip := -1.0 if facing >= 5 else 1.0
	Art.apply(_body, "tractor_%s_%s" % [d, str(frame % 2) if driver else "p"])
	_body.scale.x = flip
	_tool.visible = tool != ""
	if tool == "": return
	Art.apply(_tool, "%s_%s" % [tool, d])
	_tool.scale.x = flip
	_tool.position = Iso.to_world(-Vector2(Actor.DIR_TILE[facing]).normalized() * 1.25)
	# Lo que queda más abajo en la pantalla está más cerca y se dibuja encima.
	move_child(_tool, 1 if _tool.position.y > 0.0 else 0)
