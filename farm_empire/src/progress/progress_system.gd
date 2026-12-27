class_name ProgressSystem
extends GameModule
## Experiencia por lo que hace el jugador, en cinco especialidades, y habilidades que se compran con puntos.
## Nada de lo que ya existía queda bloqueado: las habilidades solo mejoran.

const MAX_BRANCH := 20
const MAX_LEVEL := 45
const RANKS := 3

## Experiencia acumulada por especialidad.
var xp: Dictionary[String, float] = {}
## Rango (0 a 3) de cada habilidad.
var ranks: Dictionary[String, int] = {}
var _where: Dictionary[String, String] = {}
var _levels := {}
var _level := 0

func _init() -> void:
	for b: String in Data.skills:
		for s: String in Data.skills[b]["skills"]: _where[s] = b
	Events.deed.connect(_on_deed)

func new_game() -> void:
	xp.clear()
	ranks.clear()
	for b: String in Data.skills: xp[b] = 0.0
	_measure()

## Experiencia total para llegar a ese nivel.
static func branch_need(level: int) -> float: return 0.0 if level <= 1 else 45.0 * (level - 1) + 22.0 * pow(level - 1, 2.4)
static func level_need(level: int) -> float: return 0.0 if level <= 1 else 70.0 * (level - 1) + 26.0 * pow(level - 1, 2.3)

static func _reached(points: float, top: int, need: Callable) -> int:
	var l := 1
	while l < top and points >= need.call(l + 1): l += 1
	return l

func branch_level(b: String) -> int: return _levels.get(b, 1)
func level() -> int: return _level
func total() -> float:
	var n := 0.0
	for b: String in xp: n += xp[b]
	return n

## Avance (0 a 1) dentro del nivel actual.
func branch_part(b: String) -> float:
	var l := branch_level(b)
	return 1.0 if l >= MAX_BRANCH else inverse_lerp(branch_need(l), branch_need(l + 1), xp[b])
func level_part() -> float: return 1.0 if _level >= MAX_LEVEL else inverse_lerp(level_need(_level), level_need(_level + 1), total())

## Un punto por cada nivel general ganado.
func points() -> int:
	var used := 0
	for s: String in ranks: used += ranks[s]
	return maxi(0, _level - 1 - used)

func rank(skill: String) -> int: return ranks.get(skill, 0)
func info(skill: String) -> Dictionary: return Data.skills[_where[skill]]["skills"][skill]
func max_rank(skill: String) -> int: return int(info(skill).get("max", RANKS))
## Lo que suma la habilidad ahora (0 si no se tiene).
func bonus(skill: String) -> float: return rank(skill) * float(info(skill)["step"])

func describe(skill: String, at_rank: int) -> String:
	var v := at_rank * float(info(skill)["step"])
	return str(info(skill)["desc"]) % (roundi(v) if info(skill).get("flat", false) else roundi(v * 100))

func why_not_learn(skill: String) -> String:
	if rank(skill) >= max_rank(skill): return "Completa"
	# Cada rango siguiente pide dos niveles más de la especialidad.
	var need := int(info(skill)["level"]) + rank(skill) * 2
	if branch_level(_where[skill]) < need: return "%s nivel %d" % [Data.skills[_where[skill]]["name"], need]
	return "" if points() > 0 else "Sin puntos"

func learn(skill: String) -> bool:
	if why_not_learn(skill) != "": return false
	ranks[skill] = rank(skill) + 1
	Events.deed.emit("learn", 1)
	Events.progress_changed.emit()
	return true

func reset_cost() -> int:
	var used := 0
	for s: String in ranks: used += ranks[s]
	return used * 150

## Devuelve todos los puntos para repartirlos de otra forma.
func forget() -> bool:
	if ranks.is_empty() or not Game.pay(reset_cost()): return false
	ranks.clear()
	Events.progress_changed.emit()
	return true

func _on_deed(kind: String, amount: int) -> void:
	var gained := false
	for b: String in Data.skills:
		var v: float = Data.skills[b]["deeds"].get(kind, 0.0)
		if v <= 0.0: continue
		xp[b] = xp.get(b, 0.0) + v * amount
		gained = true
	if not gained: return
	var before := _levels.duplicate()
	var general := _level
	_measure()
	for b: String in _levels:
		if _levels[b] > before.get(b, 1): Events.toast.emit("%s: nivel %d" % [Data.skills[b]["name"], _levels[b]], Data.skills[b]["icon"])
	if _level > general:
		Events.toast.emit("¡Subiste al nivel %d! Tienes %d %s de habilidad" % [_level, points(), "punto" if points() == 1 else "puntos"], "estrella")
		Events.level_up.emit(_level)
	Events.progress_changed.emit()

func _measure() -> void:
	for b: String in Data.skills: _levels[b] = _reached(xp.get(b, 0.0), MAX_BRANCH, branch_need)
	_level = _reached(total(), MAX_LEVEL, level_need)

func to_save() -> Dictionary: return {"xp": xp, "ranks": ranks}
func from_save(d: Dictionary) -> void:
	new_game()
	for b: String in d.get("xp", {}): if xp.has(b): xp[b] = d["xp"][b]
	for s: String in d.get("ranks", {}): if _where.has(s): ranks[s] = mini(max_rank(s), d["ranks"][s])
	_measure()
