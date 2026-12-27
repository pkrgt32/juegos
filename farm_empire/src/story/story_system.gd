class_name StorySystem
extends GameModule
## La historia del rancho de don Francisco: el estado de la casa y los capítulos.
## Los capítulos miden el mundo real (tierras, animales, fortuna) o lo hecho desde que empezó la partida.

enum House { RUIN, FIXED, GRAND }

## Ya vio la introducción.
var seen := false
var house := House.RUIN
var chapter := 0
## Hay algo nuevo que leer en el libro.
var news := false
var ended := false
var counts: Dictionary[String, int] = {}

func _init() -> void:
	Events.deed.connect(_on_deed)
	Events.money_changed.connect(func(_m: int) -> void: check())
	Events.land_changed.connect(func(_id: String) -> void: check())
	Events.herd_changed.connect(check)

func new_game() -> void:
	seen = false
	house = House.RUIN
	chapter = 0
	news = true
	ended = false
	counts.clear()

func _on_deed(kind: String, amount: int) -> void:
	if not kind in ["harvest", "make"]: return
	counts[kind] = counts.get(kind, 0) + amount
	check()

func current() -> Dictionary: return Data.story["chapters"][chapter] if chapter < Data.story["chapters"].size() else {}

func measure(what: String) -> int:
	match what:
		"house": return int(house != House.RUIN)
		"lands": return Game.land.recovered()
		"animals": return Game.herd.animals.size()
		"wealth": return wealth()
	return counts.get(what, 0)

## Dinero real (sin el infinito de pruebas) más lo que valen tus tierras.
func wealth() -> int:
	var n: int = Game._cash
	for id: String in Game.land.owned: n += Game.land.sale_value(id)
	return n

func check() -> void:
	if not Game.running: return
	while not current().is_empty() and measure(current()["measure"]) >= int(current()["n"]): advance()

func on_hour(_hour: int) -> void: check()

func advance() -> void:
	var c := current()
	if c.is_empty(): return
	if c["measure"] == "house" and house == House.RUIN: house = House.FIXED
	chapter += 1
	news = true
	# Con todas las tierras de vuelta, la casa recupera su esplendor.
	if c["measure"] == "lands" and int(c["n"]) == 9: house = House.GRAND
	if int(c["money"]) > 0: Game.earn(int(c["money"]))
	Events.toast.emit("Capítulo cumplido: %s%s" % [c["title"], "  +%s" % UiKit.money(int(c["money"])) if int(c["money"]) > 0 else ""], "libro")
	Sfx.play("logro")
	Events.story_changed.emit()
	if current().is_empty() and not ended:
		ended = true
		Events.story_ending.emit()

func why_not_restore() -> String:
	var c: Dictionary = Data.story["house"]
	var wood := int(c["madera"]) - Game.builds.material("madera")
	if wood > 0: return "Te falta%s %d de madera" % ["n" if wood > 1 else "", wood]
	return "Te falta dinero" if Game.money < int(c["money"]) else ""

## Repara la casa con madera y dinero.
func repair() -> bool:
	if house != House.RUIN or why_not_restore() != "" or not Game.pay(int(Data.story["house"]["money"])): return false
	Game.builds.spend("madera", int(Data.story["house"]["madera"]))
	restore()
	return true

func restore() -> void:
	if house == House.RUIN: house = House.FIXED
	Events.story_changed.emit()
	check()

func house_sprite() -> String: return ["farmhouse_ruin", "farmhouse", "farmhouse_grand"][house]

## La página del diario de don Francisco que toca leer ahora.
func page() -> String:
	var all: Array = Data.story["chapters"]
	var said := str(all[chapter - 1]["after"]) if chapter > 0 else str(Data.story["start_with"])
	return said if current().is_empty() else said + " " + str(current()["before"])

## Para el recuadro de objetivos cuando ya se acabó la guía.
func short_goal() -> String:
	var c := current()
	if c.is_empty(): return ""
	return "%s  (%s)" % [c["goal"], progress_text()]

func progress_text() -> String:
	var c := current()
	var n := mini(measure(c["measure"]), int(c["n"]))
	return "%s de %s" % [UiKit.money(n), UiKit.money(int(c["n"]))] if c["measure"] == "wealth" else "%d/%d" % [n, int(c["n"])]

func to_save() -> Dictionary: return {"seen": seen, "house": house, "chapter": chapter, "news": news, "ended": ended, "counts": counts}

## Una partida de antes de la historia: verá la introducción, pero conserva su casa en buen estado.
func from_save(d: Dictionary) -> void:
	seen = d.get("seen", false)
	house = d.get("house", House.FIXED) as House
	chapter = d.get("chapter", 0)
	news = d.get("news", true)
	ended = d.get("ended", false)
	counts.assign(d.get("counts", {}))
