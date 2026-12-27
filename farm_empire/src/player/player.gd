class_name Player
extends Actor
## Jugador: lee el joystick o el teclado, camina y trabaja la casilla que tiene enfrente.

const SPEED := 6.0
const REACH := 2.3
const SWING := 0.26
## Con esto en la mano se trabaja justo la casilla señalada, sin ajustar a la de al lado.
const EXACT: Array[String] = ["azadon", "camino", "cerca"]

## El jugador tomó el control con el joystick.
signal steered

var stick := Vector2.ZERO
var holding := false: set = _set_holding
var view: WorldView
## Casillas tocadas pendientes de trabajar, en orden. El joystick las cancela.
var queue: Array[Vector2i] = []
## Punto al que camina tras tocar un lugar sin trabajo (INF = ninguno).
var walk_goal := Vector2.INF
var goal_reach := 0.25
var _stuck := 0.0
var _path: Array[Vector2] = []
var _path_goal := Vector2.INF
var _busy := 0.0
var _tool: Sprite2D
var _last_msg := ""
var _msg_cool := 0.0
var _region := ""
var _rig: TractorView
var puffs: Puffs
## Punto del mundo bajo el ratón (INF si se está usando el teclado o el control).
var hover := Vector2.INF

func _ready() -> void:
	setup("player", Game.player_tile)
	facing = Game.player_facing
	_tool = Sprite2D.new()
	add_child(_tool)
	Events.tool_changed.connect(func(_id: String) -> void: cancel())
	_rig = TractorView.new()
	add_child(_rig)
	Events.machine_changed.connect(_board)
	_board()
	pose(0)
	_hold_tool()

func _board() -> void:
	var on := Game.machines.driving
	cancel()
	_rig.visible = on
	body.visible = not on
	_shown = ""
	pose(0)

func pose(frame: int) -> void:
	if _rig != null and Game.machines.driving: _rig.show_state(facing, true, frame)
	elif Game.herd.mount() != null:
		var id := "monta_%d_%s_%d" % [Game.herd.mount().coat(), DIR_SPRITE[facing], frame % 3]
		var flip := facing >= 5
		if _shown == id + str(flip): return
		_shown = id + str(flip)
		Art.apply(body, id)
		body.scale.x = -1.0 if flip else 1.0
	else:
		if _shown.begins_with("monta") or _shown == "": Art.apply(body, "player_s_0")
		super(frame)

## Sobre asfalto y pisos se avanza más rápido.
func speed() -> float: return _base_speed() * (1.15 if Game.world.is_firm(Iso.cell(tpos)) else 1.0)
func _base_speed() -> float: return Game.machines.speed() if Game.machines.driving else Game.herd.mount().ride_speed() if Game.herd.mount() != null else SPEED

## Al empezar a apretar se decide si el trazo pone o quita.
func _set_holding(v: bool) -> void:
	if v and not holding:
		hover = Vector2.INF
		Game.tools.begin_stroke(target())
	holding = v

func input_dir() -> Vector2:
	var v := stick
	if v == Vector2.ZERO:
		v = Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
		if v == Vector2.ZERO: v = Vector2(int(Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_LEFT)),
			int(Input.is_physical_key_pressed(KEY_DOWN)) - int(Input.is_physical_key_pressed(KEY_UP)))
		if v == Vector2.ZERO: v = Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	return dir_vector(dir_index(v)) if v.length() > 0.25 else Vector2.ZERO

func cancel() -> void:
	queue.clear()
	walk_goal = Vector2.INF
	goal_reach = 0.25
	_stuck = 0.0
	_path_goal = Vector2.INF

## La casilla de enfrente o, si ahí no hay nada que hacer, la más cercana hacia ese lado que sí lo tenga.
func target() -> Vector2i:
	if not queue.is_empty(): return queue[0]
	var here := Iso.cell(tpos)
	var front := here + DIR_TILE[facing]
	if can_work(front) or Game.tools.equipped in EXACT: return front
	for t: Vector2i in [here, here + DIR_TILE[(facing + 1) % 8], here + DIR_TILE[(facing + 7) % 8]]:
		if can_work(t) and Game.tools.tool_for(t) == Game.tools.equipped: return t
	return front

func can_work(t: Vector2i) -> bool: return not Game.mounted() and _cursor_color(t) >= 2

func _process(delta: float) -> void:
	_msg_cool -= delta
	if Game.pause_count > 0:
		pose(0)
		return
	if _busy > 0.0: _animate_swing(delta)
	else:
		var d := input_dir()
		if d != Vector2.ZERO:
			hover = Vector2.INF
			cancel()
			steered.emit()
			walk(d, speed(), delta, true)
			_sync()
		elif not queue.is_empty(): _work_queue(delta)
		elif walk_goal != Vector2.INF:
			if walk_goal.distance_to(tpos) < goal_reach or not _walk_to(walk_goal, goal_reach, delta): cancel()
		else: pose(0)
		if holding and queue.is_empty() and not Game.mounted(): use_tool()
	if _busy <= 0.0: _hold_tool()
	var t := Iso.cell(walk_goal) if walk_goal != Vector2.INF else target()
	if hover != Vector2.INF and queue.is_empty() and walk_goal == Vector2.INF: t = Iso.cell(Iso.to_tile(hover))
	view.show_cursor(t, _cursor_color(t))
	view.cursor.visible = not Game.mounted()

func _work_queue(delta: float) -> void:
	var t := queue[0]
	var c := Vector2(t) + Vector2(0.5, 0.5)
	if not can_work(t): queue.pop_front()
	elif c.distance_to(tpos) <= REACH:
		_face(t)
		var had := Game.world.object_at(t) != ""
		var ok := use_tool()
		# Un árbol necesita varios golpes: sigue en la cola mientras quede trabajo.
		if not ok or not can_work(t) or (had and Game.world.object_at(t) == ""): queue.erase(t)
	elif not _walk_to(c, REACH - 0.3, delta):
		cancel()
		Events.toast.emit("No puedo llegar ahí", "")

## Avanza por la ruta hacia el punto. Devuelve false si no hay camino o quedó atorado.
func _walk_to(goal: Vector2, reach: float, delta: float) -> bool:
	if _path_goal != goal:
		_path_goal = goal
		_path = PathFinder.find(tpos, goal, reach)
		_stuck = 0.0
	if _path.is_empty(): return false
	var p := _path[0]
	var before := p.distance_to(tpos)
	if before < maxf(0.12, speed() * 0.75 * delta):
		_path.pop_front()
		return not _path.is_empty() or goal.distance_to(tpos) <= reach + 0.3
	walk(((Iso.to_world(p) - position) * Vector2(1, 2)).normalized(), speed(), delta, true)
	_sync()
	_stuck = _stuck + delta if before - p.distance_to(tpos) < delta * 0.8 else 0.0
	return _stuck < 0.5

var _painted := Vector2.INF

func _face(t: Vector2i) -> void:
	if t == Iso.cell(tpos): return
	facing = dir_index((Iso.center(t) - position) * Vector2(1, 2))
	Game.player_facing = facing

func _sync() -> void:
	var from := Game.player_tile
	Game.player_tile = tpos
	Game.player_facing = facing
	if Game.machines.driving: Game.machines.moved(from, tpos)
	var t := Iso.cell(tpos)
	Game.world.discover(t)
	var id := Game.world.region_at(t)
	var place := Game.land.parcel_at(t) + id
	if place != _region:
		_region = place
		Events.region_entered.emit(id)

func stepped() -> void:
	if Game.machines.driving: puffs.burst(position + Vector2(0, -34), "humo", 2)
	elif Game.herd.mount() != null:
		Sfx.play("galope", -7.0)
		puffs.burst(position, "polvo", 3)
	else: Sfx.play("paso")

## Tocar una casilla la trabaja, caminando hasta ella si hace falta. Tocar otro lugar camina hacia allá.
func tap(world_pos: Vector2) -> void:
	var tp := Iso.to_tile(world_pos)
	if Game.mounted():
		go_to(tp, 0.4)
		return
	_painted = tp
	if queue.is_empty(): Game.tools.begin_stroke(Iso.cell(tp))
	var t := _snap(tp)
	# El dedo va al dibujo, no a su base: una roca gana siempre; un árbol, si detrás no hay trabajo.
	var under := view.object_under(world_pos, can_work(t))
	if under.x >= 0: t = under
	if can_work(t):
		walk_goal = Vector2.INF
		if not t in queue: queue.append(t)
		return
	cancel()
	if tp.distance_to(tpos) <= REACH or _cursor_color(t) == 1:
		_face(t)
		_say(Game.tools.use(t, DIR_TILE[facing])["msg"])
	else: go_to(tp, 0.25)

func go_to(goal: Vector2, reach: float) -> void:
	cancel()
	walk_goal = goal
	goal_reach = reach

## Arrastrar el dedo va añadiendo casillas, como pintar.
func paint(world_pos: Vector2) -> void:
	# Un dedo rápido salta casillas entre un aviso y otro: se rellenan las de en medio.
	var to := Iso.to_tile(world_pos)
	var from := _painted if _painted != Vector2.INF else to
	_painted = to
	if Game.mounted(): return
	for i in range(1, ceili(from.distance_to(to) * 3.0) + 1): _paint_tile(Iso.cell(from.move_toward(to, i / 3.0)))

static func _is_tree(id: String) -> bool:
	return Data.items.has(id) and (Data.items[id].get("use", "") == "tree" or (Data.items[id].has("crop") and Data.crops[Data.items[id]["crop"]].get("tree", false)))

func _paint_tile(t: Vector2i) -> void:
	# Al sembrar árboles arrastrando, se saltan solas las casillas que quedarían pegadas.
	if _is_tree(Game.tools.equipped) and queue.any(func(q: Vector2i) -> bool: return maxi(absi(q.x - t.x), absi(q.y - t.y)) < 2): return
	if can_work(t) and Game.tools.tool_for(t) == Game.tools.equipped and not t in queue and queue.size() < 60:
		walk_goal = Vector2.INF
		queue.append(t)

## El dedo es impreciso: si por poco no tocó una casilla con trabajo, usa esa.
## Al arar no se ajusta, para no abrir tierra donde no se pidió.
func _snap(tp: Vector2) -> Vector2i:
	var t := Iso.cell(tp)
	if can_work(t) or Game.tools.equipped in EXACT: return t
	var best := t
	var best_d := 0.95
	for y in range(-1, 2):
		for x in range(-1, 2):
			var q := t + Vector2i(x, y)
			var d := (Vector2(q) + Vector2(0.5, 0.5)).distance_to(tp)
			if d < best_d and can_work(q):
				best_d = d
				best = q
	return best

func use_tool() -> bool:
	if _busy > 0.0: return false
	var t := target()
	if holding: _face(t)
	var obj_before := Game.world.object_at(t)
	var r := Game.tools.use(t, DIR_TILE[facing])
	if r["ok"]:
		_busy = SWING
		puffs.burst(Iso.center(t), Game.tools.tool_for(t) if not Puffs.KINDS.has(Game.tools.equipped) else Game.tools.equipped)
		_start_swing()
		if obj_before != "": view.shake_object(t)
		view.pop_crop(t)
	else: _say(r["msg"])
	return r["ok"]

func _say(msg: String) -> void:
	if msg == "" or (_msg_cool > 0.0 and msg == _last_msg): return
	_last_msg = msg
	_msg_cool = 1.6
	Events.toast.emit(msg, "")
	if not holding: Sfx.play("error")

## En reposo y al caminar la herramienta se ve en la mano.
func _hold_tool() -> void:
	var side := -1.0 if facing >= 5 else 1.0
	_tool.texture = Art.icon(Game.tools.equipped)
	_tool.visible = Game.tools.equipped != "mano" and not Game.mounted()
	_tool.flip_h = side < 0
	_tool.position = Vector2(8 * side, -12)
	_tool.rotation = side * 0.15
	_tool.show_behind_parent = facing in [3, 4, 5]

func _start_swing() -> void:
	_tool.texture = Art.icon(Game.tools.last_used)
	_tool.visible = Game.tools.last_used != "mano"
	_animate_swing(0.0)

func _animate_swing(delta: float) -> void:
	_busy -= delta
	var k := 1.0 - maxf(_busy, 0.0) / SWING
	var side := -1.0 if facing >= 5 else 1.0
	pose(5 if k < 0.4 else 6)
	var up := k < 0.4
	_tool.flip_h = side < 0
	_tool.position = Vector2((3 if up else 13) * side, -30 if up else -12)
	_tool.rotation = side * (-0.7 if up else 1.0)
	_tool.show_behind_parent = facing in [3, 4, 5]
	if _busy <= 0.0: pose(0)

## Blanco: neutro. Rojo: ajeno, no se puede. Verde: hay algo que hacer. Amarillo: listo para cosechar.
func _cursor_color(t: Vector2i) -> int:
	var ft := Game.farm.get_tile(t)
	if ft != null and ft.is_ripe(): return 3
	var id := Game.tools.equipped
	var obj := Game.world.object_at(t)
	if obj != "" and Data.objects[obj].get("tool", "") == Game.tools.tool_for(t): return 2 if Game.land.can_clear(t) else 1
	var dead := ft != null and ft.is_dead()
	if dead and id in ["azadon", "hoz", "mano"]: return 2
	match id:
		"camino": return 2 if Game.land.can_edit_path(t) and (Game.land.floor_at(t) != Game.tools.floor_id if Game.tools.adding else Game.land.is_path(t)) else 0
		"cerca": return 2 if (Game.builds.why_not_fence(t) == "" if Game.tools.adding else Game.builds.fences.has(t)) else 0
		"azadon": return 2 if (Game.farm.can_till(t) if Game.tools.adding else ft != null and ft.crop == "") else 0
		"regadera":
			if ToolSystem.is_water_source(t): return 2 if Game.tools.can_water < Game.tools.can_capacity() else 0
			return 2 if ft != null and ft.water <= 0.9 else 0
		"hoz": return 2 if ft != null and ft.weeds >= 0.2 else 0
		"pala": return 2 if Game.world.is_growing(t) or ft != null and (ft.is_dead() or ft.crop == "") else 0
	if _is_tree(id) and Game.world.tree_near(t): return 0
	if Data.items.has(id) and Data.items[id].get("use", "") == "tree": return 2 if Game.world.why_not_plant(t) == "" else 0
	if Data.items.has(id) and Data.items[id].has("crop"): return 2 if ft != null and (ft.crop == "" or dead) else 0
	return 0
