class_name WorldScene
extends Node2D
## Une mapa, jugador, cámara, vecinos y luz del día.

## Color ambiente por hora (se interpola entre puntos).
const SKY := [[0.0, "5a64a8"], [5.0, "6470b0"], [6.5, "ffc9a0"], [8.0, "ffffff"], [16.5, "ffffff"], [18.5, "ffb882"], [20.0, "8c80bc"], [21.5, "5a64a8"], [24.0, "5a64a8"]]

## Hasta cuántas casillas se oye a un animal.
const HEAR := 14.0

var view: WorldView
var player: Player
var camera: Camera2D
signal reached(what: Dictionary)

var npcs: Dictionary[String, Npc] = {}
var herd: Dictionary[int, AnimalNode] = {}
var _tint: CanvasModulate
var tractor: TractorView
var puffs: Puffs
## Lugar o vecino tocado hacia el que camina el jugador.
var _visit := {}
var _critter_wait := 2.0
var _npc_wait := 0.0
var _voice_wait := 2.0

func _ready() -> void:
	view = WorldView.new()
	add_child(view)
	player = Player.new()
	player.view = view
	player.steered.connect(func() -> void: _visit = {})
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
	puffs = Puffs.new()
	puffs.z_index = 3
	view.add_child(puffs)
	player.puffs = puffs
	Events.machine_worked.connect(func(t: Vector2i) -> void: puffs.burst(Iso.center(t), Game.machines.hitched, 10))
	tractor = TractorView.new()
	view.entities.add_child(tractor)
	Events.machine_changed.connect(_update_tractor)
	_update_tractor()
	Events.item_popup.connect(_popup)
	Events.herd_changed.connect(_update_herd)
	Events.birds_changed.connect(_update_pests)
	Events.birds_repelled.connect(_on_repelled)
	_update_pests()
	# Al mover un corral o cambiar de corral, los animales aparecen en su nuevo sitio.
	Events.corral_changed.connect(func(_r: Rect2i) -> void:
		_visit = {}
		for n: AnimalNode in herd.values(): n.queue_free()
		herd.clear()
		_update_herd())
	camera.reset_smoothing()
	camera.force_update_scroll()
	view.load_visible_now()
	_update_npcs()
	_update_herd()
	_update_light()
	player._sync()

## Lleva al jugador a otro lugar sin caminar (modo desarrollador).
func teleport(at: Vector2) -> void:
	_visit = {}
	player.cancel()
	player.tpos = at
	player.position = Iso.to_world(at)
	player._sync()
	camera.reset_smoothing()
	camera.force_update_scroll()
	view.load_visible_now()

## El tractor estacionado, donde se dejó.
func _update_tractor() -> void:
	var m := Game.machines
	tractor.visible = m.level > 0 and not m.driving
	if not tractor.visible: return
	tractor.position = Iso.to_world(m.at)
	tractor.show_state(m.facing, false, 0)

func drive(on: bool) -> void:
	_visit = {}
	if on:
		Game.machines.enter()
		player.facing = Game.machines.facing
		_put_player(Game.machines.at)
	else: _put_player(Game.machines.leave())

func _put_player(at: Vector2) -> void:
	player.cancel()
	player.tpos = at
	player.position = Iso.to_world(at)
	Game.player_tile = at
	player._sync()
	player.pose(0)

func set_zoom(z: float) -> void: camera.zoom = Vector2(z, z)

func _process(delta: float) -> void:
	_update_light()
	_check_visit()
	_npc_wait -= delta
	if _npc_wait <= 0.0:
		_npc_wait = 0.5
		_update_npcs()
		_update_herd()
	if Game.pause_count == 0:
		_voice_wait -= delta
		Game.birds.scare(player.tpos)
	if _voice_wait <= 0.0: _voice_wait = _animal_voice()
	_critter_wait -= delta
	if _critter_wait <= 0.0:
		_critter_wait = randf_range(3.0, 7.0)
		_spawn_critter()

var pests: Dictionary[int, PestBird] = {}

## Los pájaros comilones siguen a la parvada de Game.birds.
func _update_pests() -> void:
	var landed := false
	for id: int in pests.keys():
		if Game.birds.flock.has(id): continue
		pests[id].leave(player.position)
		pests.erase(id)
	for id: int in Game.birds.flock:
		if not pests.has(id):
			pests[id] = _new_pest()
			landed = true
		pests[id].land_on(Game.birds.flock[id])
	if landed: Sfx.play("cuervo")

func _new_pest() -> PestBird:
	var p := PestBird.new()
	view.entities.add_child(p)
	return p

func _on_repelled(t: Vector2i) -> void:
	Sfx.play("cuervo")
	for i in 4:
		var p := _new_pest()
		p.shy = true
		p.land_on(t + Vector2i(i % 2, i / 2))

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

func _update_herd() -> void:
	for id: int in herd.keys():
		var a: Animal = Game.herd.animals.get(id)
		if a != null and view.chunks.has(Game.world.chunk_of(Game.herd.corrals[a.corral]["at"])): herd[id].refresh()
		else:
			herd[id].queue_free()
			herd.erase(id)
	for id: int in Game.herd.animals:
		if herd.has(id) or not view.chunks.has(Game.world.chunk_of(Game.herd.corrals[Game.herd.animals[id].corral]["at"])): continue
		var n := AnimalNode.new()
		view.entities.add_child(n)
		n.setup(Game.herd.animals[id])
		herd[id] = n

## Un animal cercano hace su sonido. Devuelve los segundos hasta el siguiente.
func _animal_voice() -> float:
	var near: Array[AnimalNode] = []
	var asking := false
	for n: AnimalNode in herd.values():
		if n.tpos.distance_to(player.tpos) > HEAR: continue
		near.append(n)
		# El que tiene hambre o sed se queja más.
		if n.animal.fed < 0.4 or n.animal.watered < 0.4:
			asking = true
			near.append(n)
			near.append(n)
	if near.is_empty(): return 1.0
	var who: AnimalNode = near.pick_random()
	who.speak(lerpf(-3.0, -18.0, who.tpos.distance_to(player.tpos) / HEAR))
	var wait := randf_range(2.0, 4.0) if asking else randf_range(3.0, 7.0)
	return wait * (3.0 if Game.clock.is_night() else 1.0)

func _spawn_critter() -> void:
	if Game.weather.is_raining() or get_tree().get_node_count_in_group("critter") > 6: return
	var c := Critter.new()
	if Game.clock.is_night():
		if Game.clock.season() == 3:
			c.free()
			return
		c.kind = "firefly"
	else: c.kind = "bird" if randf() < 0.55 else "butterfly"
	c.player = player
	c.position = player.position + Vector2.from_angle(randf() * TAU) * Vector2(180, 110)
	if Game.world.is_solid(Iso.cell(Iso.to_tile(c.position))):
		c.free()
		return
	c.add_to_group("critter")
	view.entities.add_child(c)

const ACTION_NAMES := {"sleep": "Dormir", "refill": "Llenar regadera", "story": "Leer el diario"}

## Con qué se puede interactuar aquí, del más cercano al más lejano: [{kind, id, name, d}].
## Un vecino y su edificio son lo mismo, así que ninguno tapa al otro.
func interactables() -> Array[Dictionary]:
	var m := Game.machines
	if m.driving: return [{"kind": "drive_off", "id": "", "name": "Bajar del tractor", "d": 0.0}, {"kind": "machine", "id": "", "name": "Ver el tractor", "d": 1.0}]
	var found := {}
	var horse := Game.herd.mount()
	if horse != null: _offer(found, "dismount", "", "Bajar de " + horse.name, 0.0)
	elif m.level > 0:
		var far := m.at.distance_to(player.tpos)
		_offer(found, "drive", "", "Subir al tractor", far)
		_offer(found, "machine", "", "Ver el tractor", far + 0.01)
	for id: String in npcs:
		var n := npcs[id]
		if n.is_available(): _offer(found, "npc", id, "Hablar con " + str(Data.npcs[id]["name"]), n.tpos.distance_to(player.tpos))
	var here := Iso.cell(player.tpos)
	for y in range(-2, 3):
		for x in range(-2, 3):
			var t := here + Vector2i(x, y)
			var d := (Vector2(t) + Vector2(0.5, 0.5)).distance_to(player.tpos)
			if Game.herd.tile_at.has(t):
				if horse == null:
					for a in Game.herd.members(Game.herd.tile_at[t]):
						if a.can_ride():
							_offer(found, "ride", str(a.id), "Montar a " + a.name, d + 0.01)
							break
				_offer(found, "corral", str(Game.herd.tile_at[t]), Game.herd.corral_name(Game.herd.tile_at[t]), d)
			elif Game.builds.tile_at.has(t):
				var bi := Game.builds.tile_at[t]
				var ready := Factory.ready_count(Game.builds.list[bi])
				if ready > 0: _offer(found, "collect", str(bi), "Recoger %d productos" % ready, d - 0.01)
				_offer(found, "build", str(bi), ("Mover o mejorar: " if Game.builds.info(bi)["kind"] == "scare" else "Entrar: ") + str(Game.builds.info(bi)["name"]), d)
			elif Game.builds.glass_at.has(t) and t == Game.builds.glass_door(Game.builds.glass_at[t]): _offer(found, "build", str(Game.builds.glass_at[t]), "Ver: Invernadero", d)
			elif Game.world.structure_at.has(t):
				var w := structure_action(Game.world.structure_at[t])
				if not w.is_empty(): _offer(found, w["kind"], w["id"], w["name"], d)
				if w.get("kind", "") == "sleep" and Game.story.house == 0: _offer(found, "repair", "", "Reparar la casa", d + 0.01)
			else:
				var p := Game.land.parcel_at(t)
				if p != "" and Game.land.is_open(p) and Game.land.sign_tile(p) == t: _offer(found, "parcel", p, "Leer letrero", d)
	# Puente caído: arreglarlo es comprar la tierra del otro lado.
	for i in Game.world.bridges.size():
		var over := Game.world.bridge_offer(i)
		if over == "": continue
		var d := Game.world.bridge_area(i).grow(1).get_center() - here
		if maxi(absi(d.x), absi(d.y)) < 9 and Vector2(Game.world.bridge_head(i)).distance_to(Vector2(here)) < 5.0: _offer(found, "plot", over, "Arreglar puente y comprar %s: %s" % [Data.parcels[over]["name"], UiKit.money(Game.land.price(over))], 1.0)
	# Tierra en venta, donde está parado o en la casilla a la que mira. Si aún está cerrada, dice cómo abrirla.
	for t: Vector2i in [here, player.target()]:
		var id := Game.land.parcel_at(t)
		if id == "" or Game.land.owned.has(id): continue
		if Game.land.is_open(id): _offer(found, "plot", id, "Comprar %s: %s" % [Data.parcels[id]["name"], UiKit.money(Game.land.price(id))], 1.9)
		else: _offer(found, "parcel", id, "%s: cerrada" % Data.parcels[id]["name"], 1.95)
	var front := player.target()
	if Game.tools.equipped == "cerca" and Game.builds.fences.has(front): _offer(found, "gate", var_to_str(front), "Quitar la puerta" if Game.builds.fences[front] else "Hacer una puerta aquí", 0.0)
	var out: Array[Dictionary] = []
	out.assign(found.values())
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["d"] < b["d"])
	return out

func _offer(found: Dictionary, kind: String, id: String, name_: String, d: float) -> void:
	var key := kind + id
	if d < 2.1 and (not found.has(key) or d < found[key]["d"]): found[key] = {"kind": kind, "id": id, "name": name_, "d": d}

func structure_action(index: int) -> Dictionary:
	var s: Array = Data.structures[index]
	if Data.structure_types[s[0]].get("action", "") == "travel": return {"kind": "travel", "id": "", "name": "Ir al rancho" if s[1] > 200 else "Ir al pueblo"}
	if s.size() > 4: return {"kind": "npc", "id": s[3], "name": "Entrar: " + str(s[4])}
	var a: String = Data.structure_types[s[0]].get("action", "")
	return {} if a == "" else {"kind": a, "id": "", "name": ACTION_NAMES[a]}

## Tocar un vecino o un edificio con uso camina hasta él y lo abre. Devuelve false si ahí no hay ninguno.
func visit(at: Vector2) -> bool:
	if Game.mounted(): return false
	if tractor.visible and at.distance_to(tractor.position - Vector2(0, 12)) < 20.0:
		_start_visit({"kind": "drive", "id": ""}, Game.machines.at, 1.7)
		return true
	for t: Vector2i in view.troughs:
		if at.distance_to(Iso.center(t) - Vector2(0, 4)) < 11.0:
			_start_visit({"kind": "trough", "id": var_to_str(t)}, Vector2(t) + Vector2(0.5, 0.5), 1.6)
			return true
	for id: int in herd:
		var n := herd[id]
		if at.distance_to(n.position - Vector2(0, n.height() * 0.4)) < maxf(12.0, n.height() * 0.55):
			_start_visit({"kind": "animal", "id": str(id)}, n.tpos, 1.6)
			n.called = true
			n.speak()
			return true
	# El vecino más cercano al dedo; quien solo pasea no le quita el toque a quien atiende.
	var who := ""
	var best := INF
	for id: String in npcs:
		var n := npcs[id]
		var d := at.distance_to(n.position + Vector2(0, -15))
		if not n.is_available() or d >= 17.0: continue
		var info: Dictionary = Data.npcs[id]
		if not (info.has("buys") or info.has("land") or info.has("auction")): d += 12.0
		if d < best:
			best = d
			who = id
	if who != "":
		_start_visit({"kind": "npc", "id": who}, npcs[who].tpos, 1.5)
		return true
	var own := view.build_under(at)
	if own >= 0:
		var r := Game.builds.rect(own)
		_start_visit({"kind": "build", "id": str(own)}, Vector2(r.position) + Vector2(r.size) * 0.5, r.size.x * 0.5 + 1.2)
		return true
	var i := view.structure_under(at)
	if i < 0: return false
	var what := structure_action(i)
	if what.is_empty(): return false
	var s: Array = Data.structures[i]
	var half := float(Data.structure_types[s[0]]["size"]) * 0.5
	_start_visit(what, Vector2(s[1] + half, s[2] + half), half + 1.2)
	return true

func _start_visit(what: Dictionary, at: Vector2, reach: float) -> void:
	for n: AnimalNode in herd.values(): n.called = false
	player.go_to(at, reach)
	_visit = what

func _check_visit() -> void:
	if _visit.is_empty(): return
	if _visit["kind"] in ["animal", "trough"]:
		var goal := Vector2.INF
		if _visit["kind"] == "trough": goal = Vector2(str_to_var(_visit["id"]) as Vector2i) + Vector2(0.5, 0.5)
		elif herd.has(int(_visit["id"])): goal = herd[int(_visit["id"])].tpos
		if goal != Vector2.INF and goal.distance_to(player.tpos) < 2.0:
			var w := _visit
			_visit = {}
			player.cancel()
			for n: AnimalNode in herd.values(): n.called = false
			reached.emit(w)
			return
	for w in interactables():
		if w["kind"] == _visit["kind"] and w["id"] == _visit["id"]:
			_visit = {}
			player.cancel()
			reached.emit(w)
			return
	if player.walk_goal == Vector2.INF:
		_visit = {}
		Events.toast.emit("No puedo llegar ahí", "")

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
