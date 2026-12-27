class_name Inventory
extends GameModule
## Mochila por espacios. Una pila es {id, q (calidad 0-2), n}.

var stacks: Array[Dictionary] = []

func new_game() -> void:
	stacks.clear()
	for id: String in Data.config["start_items"]: add(id, int(Data.config["start_items"][id]))

func capacity() -> int:
	return int(Data.config["inventory_slots"]) + int(Data.tools["carretilla"]["capacity"][Game.tools.level("carretilla") - 1]) + Game.machines.extra_slots()

## Añade lo que quepa y devuelve lo que sobró.
func add(id: String, n: int, q := 0) -> int:
	var limit := int(Data.config["stack"])
	for s in stacks:
		if n <= 0: break
		if s["id"] == id and s["q"] == q and s["n"] < limit:
			var k := mini(n, limit - int(s["n"]))
			s["n"] += k
			n -= k
	while n > 0 and stacks.size() < capacity():
		var k := mini(n, limit)
		stacks.append({"id": id, "q": q, "n": k})
		n -= k
	Events.inventory_changed.emit()
	return n

func room_for(id: String, q := 0) -> int:
	var limit := int(Data.config["stack"])
	var room := (capacity() - stacks.size()) * limit
	for s in stacks:
		if s["id"] == id and s["q"] == q: room += limit - int(s["n"])
	return room

func count(id: String, q := -1) -> int:
	var n := 0
	for s in stacks:
		if s["id"] == id and (q < 0 or s["q"] == q): n += s["n"]
	return n

## Quita n unidades (o nada, si no alcanza).
func remove(id: String, n: int, q := -1) -> bool:
	if n <= 0 or count(id, q) < n: return false
	for i in range(stacks.size() - 1, -1, -1):
		var s := stacks[i]
		if s["id"] != id or (q >= 0 and s["q"] != q): continue
		var k := mini(n, int(s["n"]))
		s["n"] -= k
		n -= k
		if s["n"] == 0: stacks.remove_at(i)
		if n == 0: break
	Events.inventory_changed.emit()
	return true

## Objetos que se usan sobre el terreno: semillas e insumos, sin repetir.
func usables() -> Array[String]:
	var out: Array[String] = []
	for s in stacks:
		var it: Dictionary = Data.items[s["id"]]
		if (it.has("crop") or it.has("use")) and not s["id"] in out: out.append(s["id"])
	return out

## Lo que se quitó del juego se paga a su precio al cargar una partida vieja.
const RETIRED := {"piedra": 5}

func to_save() -> Dictionary: return {"stacks": stacks}
func from_save(d: Dictionary) -> void:
	stacks.clear()
	for s: Dictionary in d.get("stacks", []):
		if Data.items.has(s["id"]): stacks.append(s.duplicate())
		elif RETIRED.has(s["id"]): Game.earn(int(s["n"]) * int(RETIRED[s["id"]]))
