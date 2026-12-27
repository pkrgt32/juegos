class_name QuestSystem
extends GameModule
## Objetivos guiados en secuencia. Escucha las acciones reales del jugador.

var index := 0
var progress := 0

func _init() -> void: Events.deed.connect(_on_deed)

func new_game() -> void:
	index = 0
	progress = 0

func current() -> Dictionary: return Data.quests[index] if index < Data.quests.size() else {}

func _on_deed(kind: String, amount: int) -> void:
	var q := current()
	if q.is_empty() or q["deed"] != kind: return
	progress += amount
	if progress >= int(q["n"]):
		Game.earn(int(q["money"]))
		Events.toast.emit("¡Objetivo cumplido! +$%d" % int(q["money"]), "estrella")
		Sfx.play("logro")
		index += 1
		# Las regiones ya visitadas cuentan aunque el objetivo empiece después.
		progress = Game.world.visited_regions.size() if current().get("deed", "") == "region" else 0
		if not current().is_empty() and progress >= int(current()["n"]): _on_deed(current()["deed"], 0)
	Events.quest_changed.emit()

func to_save() -> Dictionary: return {"index": index, "progress": progress}
func from_save(d: Dictionary) -> void:
	index = d.get("index", 0)
	progress = d.get("progress", 0)
