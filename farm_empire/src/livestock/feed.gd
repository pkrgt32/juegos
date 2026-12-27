class_name Feed
extends RefCounted
## Comida de un comedero o silo. box[key] es el total; box["mix"] dice cuánto viene de cada cosecha.
## La hierba y el pienso solo quitan el hambre; la cosecha además sube la producción y el peso.

const BONUS := 0.25
const FAVORITE := 0.5

static func is_crop(id: String) -> bool: return Data.items[id]["cat"] in ["grano", "verdura", "fruta", "fibra"]
static func bonus_of(id: String, species: String) -> float: return FAVORITE if id in Data.animals[species]["likes"] else BONUS

## Lo comestible que hay en la mochila: primero lo favorito, luego otras cosechas y al final lo simple.
static func foods(species: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for id: String in Data.items:
		if Data.items[id].has("feed") and Game.inventory.count(id) > 0: out.append(id)
	var rank := func(id: String) -> int: return 2 if not is_crop(id) else 0 if species.any(func(s: String) -> bool: return id in Data.animals[s]["likes"]) else 1
	out.sort_custom(func(a: String, b: String) -> bool: return rank.call(a) < rank.call(b))
	return out

static func crops_in(box: Dictionary) -> float:
	var n := 0.0
	for v: float in box.get("mix", {}).values(): n += v
	return n

## Unidades que aún caben. La cosecha puede ocupar el lugar de la hierba y el pienso.
static func fits(box: Dictionary, key: String, cap: float, id: String) -> int:
	return maxi(0, floori((cap - (crops_in(box) if is_crop(id) else float(box[key]))) / float(Data.items[id]["feed"]) + 0.001))

## Pasa hasta n unidades de la mochila; gasta primero las de menor calidad. Devuelve cuántas.
static func add(box: Dictionary, key: String, cap: float, id: String, n: int) -> int:
	n = mini(mini(n, Game.inventory.count(id)), fits(box, key, cap, id))
	if n <= 0: return 0
	var left := n
	for q in 3:
		var k := mini(left, Game.inventory.count(id, q))
		if k > 0 and Game.inventory.remove(id, k, q): left -= k
	var units := n * float(Data.items[id]["feed"])
	box[key] = minf(cap, float(box[key]) + units)
	if is_crop(id):
		var mix: Dictionary = box.get_or_add("mix", {})
		mix[id] = mix.get(id, 0.0) + units
		Events.deed.emit("feed_crop", n)
	return n

## Saca comida pareja y devuelve qué cosechas iban en ella.
static func take(box: Dictionary, key: String, units: float) -> Dictionary:
	var share := clampf(units / maxf(0.0001, float(box[key])), 0.0, 1.0)
	box[key] = maxf(0.0, float(box[key]) - units)
	var out := {}
	var mix: Dictionary = box.get("mix", {})
	for id: String in mix.keys():
		out[id] = mix[id] * share
		mix[id] -= out[id]
		if mix[id] < 0.01: mix.erase(id)
	return out

static func pour(from: Dictionary, from_key: String, to: Dictionary, to_key: String, units: float) -> void:
	var got := take(from, from_key, units)
	to[to_key] = float(to[to_key]) + units
	var mix: Dictionary = to.get_or_add("mix", {})
	for id: String in got: mix[id] = mix.get(id, 0.0) + got[id]

## Mejora que da lo que hay servido a esa especie: 0 con pura hierba, 0.5 con puro favorito.
static func bonus(box: Dictionary, key: String, species: String) -> float:
	var sum := 0.0
	var mix: Dictionary = box.get("mix", {})
	for id: String in mix: sum += float(mix[id]) * bonus_of(id, species)
	return sum / float(box[key]) if float(box[key]) > 0.01 else 0.0
