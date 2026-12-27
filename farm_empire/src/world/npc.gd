class_name Npc
extends Actor
## Vecino: pasea cerca de su puesto de día y se retira de noche.

var id := ""
var home := Vector2.ZERO
var wander := 1.0
var player: Player
var _goal := Vector2.ZERO
var _wait := 0.0

func setup_npc(npc_id: String) -> void:
	id = npc_id
	var d: Dictionary = Data.npcs[id]
	home = Vector2(d["at"][0], d["at"][1])
	wander = float(d.get("wander", 1.0))
	setup(d["look"], home)
	_goal = home
	_wait = randf_range(0.5, 3.0)

func _process(delta: float) -> void:
	visible = is_available()
	if not visible or Game.pause_count > 0: return
	if player.tpos.distance_to(tpos) < 2.2:
		facing = dir_index((player.position - position) * Vector2(1, 2))
		pose(0)
		return
	if _wait > 0.0:
		_wait -= delta
		pose(0)
		if _wait <= 0.0: _goal = home + Vector2.from_angle(randf() * TAU) * randf() * wander
		return
	var to := Iso.to_world(_goal) - position
	if to.length() < 3.0 or not walk((to * Vector2(1, 2)).normalized(), 1.4, delta, true):
		_wait = randf_range(1.5, 5.0)

func is_available() -> bool:
	return Data.npcs[id].get("all_day", false) or (Game.clock.hour() >= 6 and Game.clock.hour() < 21)
