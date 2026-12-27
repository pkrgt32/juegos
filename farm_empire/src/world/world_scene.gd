class_name WorldScene
extends Node2D
## Une mapa, jugador, cámara, vecinos y luz del día.

## Color ambiente por hora (se interpola entre puntos).
const SKY := [[0.0, "5a64a8"], [5.0, "6470b0"], [6.5, "ffc9a0"], [8.0, "ffffff"], [16.5, "ffffff"], [18.5, "ffb882"], [20.0, "8c80bc"], [21.5, "5a64a8"], [24.0, "5a64a8"]]

var view: WorldView
var player: Player
var camera: Camera2D
var npcs: Dictionary[String, Npc] = {}
var _tint: CanvasModulate
var _critter_wait := 2.0
var _npc_wait := 0.0

func _ready() -> void:
	view = WorldView.new()
	add_child(view)
	player = Player.new()
	player.view = view
	view.entities.add_child(player)
	camera = Camera2D.new()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.0
	camera.offset = Vector2(0, -12)
	player.add_child(camera)
	camera.make_current()
	view.camera = camera
	set_zoom(Settings.zoom)
	_tint = CanvasModulate.new()
	add_child(_tint)
	Events.item_popup.connect(_popup)
	camera.reset_smoothing()
	camera.force_update_scroll()
	view.load_visible_now()
	_update_npcs()
	_update_light()
	player._sync()

func set_zoom(z: float) -> void: camera.zoom = Vector2(z, z)

func _process(delta: float) -> void:
	_update_light()
	_npc_wait -= delta
	if _npc_wait <= 0.0:
		_npc_wait = 0.5
		_update_npcs()
	_critter_wait -= delta
	if _critter_wait <= 0.0:
		_critter_wait = randf_range(3.0, 7.0)
		_spawn_critter()

func _update_light() -> void:
	var h := Game.clock.day_fraction() * 24.0
	var c := Color.WHITE
	for i in SKY.size() - 1:
		if h >= SKY[i][0] and h <= SKY[i + 1][0]:
			c = Color(SKY[i][1] as String).lerp(Color(SKY[i + 1][1] as String), inverse_lerp(SKY[i][0], SKY[i + 1][0], h))
	if Game.weather.is_raining(): c *= Color(0.74, 0.8, 0.9)
	elif Game.weather.today == "nublado": c *= Color(0.88, 0.9, 0.95)
	c.a = 1.0
	_tint.color = c
	var night := clampf((0.85 - c.get_luminance()) * 2.6, 0.0, 1.0)
	for l in view.lights:
		l.visible = night > 0.05
		l.modulate = Color(1.7, 1.35, 0.8, night * 0.6)

## Solo existen los vecinos cuyo sector está cargado.
func _update_npcs() -> void:
	for id: String in Data.npcs:
		var at := Vector2(Data.npcs[id]["at"][0], Data.npcs[id]["at"][1])
		var near := view.chunks.has(Game.world.chunk_of(Iso.cell(at)))
		if near and not npcs.has(id):
			var n := Npc.new()
			n.player = player
			view.entities.add_child(n)
			n.setup_npc(id)
			npcs[id] = n
		elif not near and npcs.has(id):
			npcs[id].queue_free()
			npcs.erase(id)

func _spawn_critter() -> void:
	if Game.clock.is_night() or Game.weather.is_raining() or get_tree().get_node_count_in_group("critter") > 6: return
	var c := Critter.new()
	c.kind = "bird" if randf() < 0.55 else "butterfly"
	c.player = player
	c.position = player.position + Vector2.from_angle(randf() * TAU) * Vector2(180, 110)
	if Game.world.is_solid(Iso.cell(Iso.to_tile(c.position))):
		c.free()
		return
	c.add_to_group("critter")
	view.entities.add_child(c)

## Lo que tiene enfrente o al lado con lo que se puede interactuar: {kind, id, name} o {}.
func nearest_interactable() -> Dictionary:
	var best := {}
	var best_d := 2.0
	for id: String in npcs:
		var n := npcs[id]
		var d := n.tpos.distance_to(player.tpos)
		if n.is_available() and d < best_d:
			best_d = d
			best = {"kind": "npc", "id": id, "name": "Hablar con " + str(Data.npcs[id]["name"])}
	if not best.is_empty(): return best
	var here := Iso.cell(player.tpos)
	for y in range(-2, 3):
		for x in range(-2, 3):
			var t := here + Vector2i(x, y)
			var d := (Vector2(t) + Vector2(0.5, 0.5)).distance_to(player.tpos)
			if d >= best_d: continue
			if Game.world.structure_at.has(t):
				var type: Dictionary = Data.structure_types[Data.structures[Game.world.structure_at[t]][0]]
				if type.has("action"):
					best_d = d
					best = {"kind": type["action"], "id": "", "name": {"sleep": "Dormir", "refill": "Llenar regadera", "market": "Ver mercado", "land": "Ver terrenos"}[type["action"]]}
			else:
				var p := Game.land.parcel_at(t)
				if p != "" and Game.land.sign_tile(p) == t and d < 1.8:
					best_d = d
					best = {"kind": "parcel", "id": p, "name": "Leer letrero"}
	return best

func _popup(t: Vector2i, item: String, text: String) -> void:
	var n := Node2D.new()
	n.position = Iso.center(t) + Vector2(0, -14)
	n.z_index = 5
	var s := Sprite2D.new()
	s.texture = Art.icon(item)
	n.add_child(s)
	var l := Label.new()
	l.text = text
	l.theme = UiKit.theme()
	l.add_theme_font_size_override("font_size", 40)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", Color("231a2b"))
	l.add_theme_constant_override("outline_size", 12)
	l.scale = Vector2.ONE / 3.0
	l.position = Vector2(9, -7)
	n.add_child(l)
	add_child(n)
	var tw := n.create_tween()
	tw.tween_property(n, "position:y", n.position.y - 22, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(n, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tw.tween_callback(n.queue_free)
