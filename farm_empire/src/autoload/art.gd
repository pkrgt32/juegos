extends Node
## Acceso al atlas único de sprites. Un solo atlas permite dibujar casi todo en pocos lotes.

const ATLAS: Texture2D = preload("res://assets/sprites/atlas.png")
const GROUND: Texture2D = preload("res://assets/sprites/ground.png")
const SWAY: Shader = preload("res://src/world/sway.gdshader")

var regions: Dictionary
var sway_material: ShaderMaterial
var _cache := {}

func _init() -> void:
	regions = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sprites/atlas.json"))
	sway_material = ShaderMaterial.new()
	sway_material.shader = SWAY

func has(id: String) -> bool:
	return regions.has(id)

func tex(id: String) -> AtlasTexture:
	if not _cache.has(id):
		assert(regions.has(id), "Sprite inexistente: " + id)
		var r: Array = regions[id]
		var t := AtlasTexture.new()
		t.atlas = ATLAS
		t.region = Rect2(r[0], r[1], r[2], r[3])
		_cache[id] = t
	return _cache[id]

func anchor(id: String) -> Vector2:
	var r: Array = regions[id]
	return Vector2(r[4], r[5])

func icon(id: String) -> AtlasTexture:
	return tex("icon_" + id)

func apply(sprite: Sprite2D, id: String) -> void:
	sprite.texture = tex(id)
	sprite.offset = -anchor(id)

func sprite(id: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	apply(s, id)
	return s
