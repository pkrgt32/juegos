class_name Player
extends Actor
## Jugador: lee el joystick o el teclado, camina y trabaja la casilla que tiene enfrente.

const SPEED := 6.0
const REACH := 2.3
const SWING := 0.34

var stick := Vector2.ZERO
var holding := false
var view: WorldView
## Casilla elegida tocando la pantalla; se olvida al caminar.
var picked := Vector2i(-1, -1)
var _busy := 0.0
var _tool: Sprite2D
var _last_msg := ""
var _msg_cool := 0.0
var _region := ""

func _ready() -> void:
	setup("player", Game.player_tile)
	facing = Game.player_facing
	_tool = Sprite2D.new()
	_tool.visible = false
	add_child(_tool)
	pose(0)

func input_dir() -> Vector2:
	var v := stick
	if v == Vector2.ZERO:
		v = Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
		if v == Vector2.ZERO: v = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	return dir_vector(dir_index(v)) if v.length() > 0.25 else Vector2.ZERO

func target() -> Vector2i:
	if picked.x >= 0: return picked
	return Iso.cell(tpos) + DIR_TILE[facing]

func _process(delta: float) -> void:
	_msg_cool -= delta
	if Game.pause_count > 0: 
		pose(0)
		return
	if _busy > 0.0:
		_animate_swing(delta)
	else:
		var d := input_dir()
		if d != Vector2.ZERO:
			picked = Vector2i(-1, -1)
			walk(d, SPEED, delta, true)
			_sync()
		else: pose(0)
		if holding: use_tool()
	var t := target()
	view.show_cursor(t, _cursor_color(t))

func _sync() -> void:
	Game.player_tile = tpos
	Game.player_facing = facing
	var t := Iso.cell(tpos)
	Game.world.discover(t)
	var id := Game.world.region_at(t)
	if id != _region:
		_region = id
		Events.region_entered.emit(id)

func stepped() -> void: Sfx.play("paso")

## Tocar una casilla cercana la trabaja; tocar una lejana solo hace que el jugador mire hacia allá.
func tap(world_pos: Vector2) -> void:
	if _busy > 0.0: return
	var tp := Iso.to_tile(world_pos)
	var t := Iso.cell(tp)
	var delta_w := Iso.center(t) - position
	if t != Iso.cell(tpos): facing = dir_index(Vector2(delta_w.x, delta_w.y * 2.0))
	Game.player_facing = facing
	if (Vector2(t) + Vector2(0.5, 0.5)).distance_to(tpos) <= REACH:
		picked = t
		use_tool()

func use_tool() -> void:
	if _busy > 0.0: return
	var t := target()
	var obj_before := Game.world.object_at(t)
	var r := Game.tools.use(t, DIR_TILE[facing])
	if r["ok"]:
		_busy = SWING
		_start_swing()
		if obj_before != "": view.shake_object(t)
		view.pop_crop(t)
		picked = Vector2i(-1, -1) if not holding else picked
	elif r["msg"] != "" and (_msg_cool <= 0.0 or r["msg"] != _last_msg):
		_last_msg = r["msg"]
		_msg_cool = 1.6
		Events.toast.emit(r["msg"], "")
		if not holding: Sfx.play("error")

func _start_swing() -> void:
	_tool.texture = Art.icon(Game.tools.equipped)
	_tool.visible = Game.tools.equipped != "mano"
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
	if _busy <= 0.0:
		_tool.visible = false
		pose(0)

## Blanco: neutro. Verde: hay algo que hacer. Amarillo: listo para cosechar.
func _cursor_color(t: Vector2i) -> int:
	var ft := Game.farm.get_tile(t)
	if ft != null and ft.is_ripe(): return 3
	var id := Game.tools.equipped
	var obj := Game.world.object_at(t)
	if obj != "" and Data.objects[obj].get("tool", "") == id: return 2
	match id:
		"azadon": return 2 if Game.farm.can_till(t) else 0
		"regadera": return 2 if ft != null and ft.water <= 0.9 or Game.world.feature(t) == WorldMap.F.WATER else 0
		"hoz": return 2 if ft != null and ft.weeds >= 0.2 else 0
		"pala": return 2 if ft != null and (ft.is_dead() or ft.crop == "") else 0
	if Data.items.has(id) and Data.items[id].has("crop"): return 2 if ft != null and ft.crop == "" else 0
	return 0
