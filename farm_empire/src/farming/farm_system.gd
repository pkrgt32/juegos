class_name FarmSystem
extends GameModule
## Agricultura: tierra, agua, fertilidad, malezas, enfermedad y crecimiento hora a hora.

const DRY := 0.15
## Se avisa la sed antes de que el cultivo empiece a frenarse.
const THIRST := 0.25
const NEED_TEXT := {"agua": "agua", "maleza": "quitar maleza (hoz)", "enfermo": "remedio"}
## Un riego completo dura unos 3 días con suelo y clima normales.
const EVAPORATION := 0.0125
## Por hora: cada día brota en 1 de cada 20 casillas y tarda 5 días más en volverse espesa.
const WEED_CHANCE := 0.002
const WEED_GROWTH := 0.003
const SEASON_HEAT := [1.0, 1.35, 0.9, 0.6]

var tiles: Dictionary[Vector2i, FarmTile] = {}

## Fertilidad de la tierra que dejó de estar arada: quitar y volver a arar no la renueva.
var fallow: Dictionary[Vector2i, float] = {}

func new_game() -> void:
	_pending.clear()
	tiles.clear()
	fallow.clear()

func get_tile(t: Vector2i) -> FarmTile: return tiles.get(t)

func can_till(t: Vector2i) -> bool:
	return not tiles.has(t) and Game.land.is_owned(t) and Game.world.is_arable(t) and not Game.land.is_path(t) and not Game.herd.tile_at.has(t) and not Game.builds.has(t) \
		and _tillable_object(Game.world.object_at(t)) and t != Game.land.sign_tile(Game.land.parcel_at(t))

## Flores, hierba y hongos se quitan solos al arar; árboles y piedras no.
func _tillable_object(id: String) -> bool: return id == "" or Data.objects[id].get("soft", false)

func till(t: Vector2i) -> bool:
	if not can_till(t): return false
	if Game.world.object_at(t) != "": Game.world.remove_object(t)
	var ft := FarmTile.new()
	ft.fertility = float(fallow.get(t, Game.land.info(Game.land.parcel_at(t))["fertility"]))
	fallow.erase(t)
	if Game.weather.is_raining(): ft.water = 1.0
	tiles[t] = ft
	_changed(t)
	return true

func untill(t: Vector2i) -> void:
	if not tiles.has(t): return
	fallow[t] = tiles[t].fertility
	tiles.erase(t)
	_changed(t)
	if Game.land.is_path(t): Events.path_changed.emit(t)

func plant(t: Vector2i, crop: String) -> bool:
	var ft := get_tile(t)
	if ft == null or (ft.crop != "" and not ft.is_dead()): return false
	ft.plant(crop)
	_changed(t)
	return true

func water(t: Vector2i) -> bool:
	var ft := get_tile(t)
	if ft == null or ft.water > 0.9: return false
	ft.water = 1.0
	_changed(t)
	return true

func fertilize(t: Vector2i) -> bool:
	var ft := get_tile(t)
	if ft == null or ft.fertility >= 0.98: return false
	ft.fertility = minf(1.0, ft.fertility + 0.35)
	_changed(t)
	return true

func cure(t: Vector2i) -> bool:
	var ft := get_tile(t)
	if ft == null or not ft.sick or ft.is_dead(): return false
	ft.sick = false
	_changed(t)
	return true

func weed(t: Vector2i) -> bool:
	var ft := get_tile(t)
	if ft == null or ft.weeds < 0.2: return false
	ft.weeds = 0.0
	_changed(t)
	return true

func remove_crop(t: Vector2i) -> void:
	var ft := get_tile(t)
	if ft == null: return
	ft.plant("")
	_changed(t)

## Devuelve {item, amount, quality} o {} si no hay nada maduro. Las perennes vuelven a brotar.
func harvest(t: Vector2i) -> Dictionary:
	var ft := get_tile(t)
	if ft == null or not ft.is_ripe(): return {}
	var c: Dictionary = Data.crops[ft.crop]
	var base := Game.rng.randi_range(int(c["yield"][0]), int(c["yield"][1]))
	var amount := maxi(1, roundi(base * (0.5 + 0.5 * ft.health) * (0.7 + 0.6 * ft.fertility) * (1.0 + Game.progress.bonus("cosecha"))))
	var score := 0.45 * ft.care_average() + 0.35 * ft.fertility + 0.2 * ft.health + Game.rng.randf_range(-0.08, 0.08)
	var out := {"item": c["item"], "amount": amount, "quality": 2 if score > 0.86 else 1 if score > 0.7 else 0}
	if not c.has("regrow") and Game.rng.randf() < Game.progress.bonus("semillas"): out["seed"] = "semilla_" + ft.crop
	ft.fertility = maxf(0.05, ft.fertility - float(c["drain"]))
	if c.has("regrow"):
		ft.growth = float(c["regrow"])
		ft.care = 0.0
		ft.hours = 0
	else: ft.plant("")
	_changed(t)
	return out

func on_hour(_hour: int) -> void:
	var raining := Game.weather.is_raining()
	var heat: float = SEASON_HEAT[Game.clock.season()]
	finish()
	if not lazy:
		for t: Vector2i in tiles: _tick(t, tiles[t], raining, heat)
		return
	_pending = tiles.keys()
	_rain = raining
	_heat = heat

## Jugando, la hora se reparte en varios fotogramas para que un campo enorme no trabe el teléfono.
const PER_FRAME := 120
var lazy := false
var _pending: Array[Vector2i] = []
var _rain := false
var _heat := 1.0

func work(count: int) -> void:
	for i in mini(count, _pending.size()):
		var t: Vector2i = _pending.pop_back()
		if tiles.has(t): _tick(t, tiles[t], _rain, _heat)

func finish() -> void: work(_pending.size())

func _tick(t: Vector2i, ft: FarmTile, raining: bool, heat: float) -> void:
	var look := _look(ft)
	if raining: ft.water = 1.0
	else: ft.water = maxf(0.0, ft.water - EVAPORATION * heat / Game.land.water_retention(t) / (1.0 + Game.progress.bonus("humedad")))
	# La maleza brota en casillas sueltas, no en todo el campo a la vez.
	if ft.weeds > 0.0: ft.weeds = minf(1.0, ft.weeds + WEED_GROWTH)
	elif Game.rng.randf() < WEED_CHANCE: ft.weeds = 0.3
	if ft.crop == "":
		ft.fertility = minf(1.0, ft.fertility + 0.0006)
	elif not ft.is_dead(): _grow(t, ft, raining)
	if look != _look(ft): _changed(t)

## Dentro del invernadero siempre es temporada.
func in_season(t: Vector2i, crop: String) -> bool:
	return Game.builds.under_glass(t) or float(Game.clock.season()) in Data.crops[crop]["seasons"]

func _grow(t: Vector2i, ft: FarmTile, raining: bool) -> void:
	var c: Dictionary = Data.crops[ft.crop]
	var on_time := in_season(t, ft.crop)
	var enough := ft.water >= float(c.get("min_water", DRY))
	var rate := 1.0 if enough else 0.35
	rate *= 0.65 + 0.7 * ft.fertility
	rate *= 1.0 - 0.6 * ft.weeds
	if not on_time: rate *= 0.0 if c.get("hardy", false) else 0.4
	if ft.sick: rate *= 0.5
	rate *= 1.0 + Game.progress.bonus("crecimiento") + Game.land.crop_gift(t, ft.crop)
	ft.growth = minf(1.0, ft.growth + rate / (float(c["days"]) * 24.0))
	ft.hours += 1
	ft.care += (0.5 if enough else 0.0) + 0.3 * (1.0 - ft.weeds) + (0.0 if ft.sick else 0.2)
	var risk := 0.0004 + (0.0012 if ft.weeds > 0.6 else 0.0) + (0.0005 if raining else 0.0)
	if not ft.sick and Game.rng.randf() < risk: ft.sick = true
	var harm := 0.0
	if ft.water <= 0.0: harm += 0.005
	if ft.sick: harm += 0.004
	if not on_time and not c.get("hardy", false): harm += 0.003
	ft.health = maxf(0.0, ft.health - harm) if harm > 0.0 else minf(1.0, ft.health + 0.01)

## Solo se redibuja la casilla cuando cambia algo que se ve.
func _look(ft: FarmTile) -> int:
	return (ft.stage() if ft.crop != "" else 7) + 8 * water_level(ft) + 32 * weed_level(ft) + 128 * int(ft.sick) + 256 * needs(ft).size() + 2048 * int(ft.is_dead())

## 0 seca, 1 húmeda, 2 recién regada.
static func water_level(ft: FarmTile) -> int: return 0 if ft.water <= THIRST else 1 if ft.water < 0.65 else 2

## Lo que pide el cultivo, de lo más a lo menos urgente. "listo" y "marchito" van solos.
static func needs(ft: FarmTile) -> Array[String]:
	var out: Array[String] = []
	if ft.crop == "": return out
	if ft.is_dead(): return ["marchito"]
	if ft.is_ripe(): return ["listo"]
	if ft.sick: out.append("enfermo")
	if ft.water <= maxf(THIRST, float(Data.crops[ft.crop].get("min_water", 0.0))): out.append("agua")
	if weed_level(ft) > 0: out.append("maleza")
	return out

## La necesidad que se marca según lo que se lleva en la mano: con la regadera solo se ve la sed,
## con la hoz lo que se corta y con el remedio lo enfermo. Con lo demás, la más urgente.
static func shown_need(ft: FarmTile, held: String) -> String:
	var ask := needs(ft)
	var only: Array = []
	if held == "regadera": only = ["agua"]
	elif held == "hoz": only = ["maleza", "listo", "marchito"]
	elif Data.items.get(held, {}).get("use", "") == "cure": only = ["enfermo"]
	for n in ask:
		if only.is_empty() or n in only: return n
	return ""

## Cuántas casillas hay con cada necesidad principal.
func summary() -> Dictionary[String, int]:
	var out: Dictionary[String, int] = {}
	for ft: FarmTile in tiles.values():
		for n in needs(ft): out[n] = out.get(n, 0) + 1
	return out

static func weed_level(ft: FarmTile) -> int: return 0 if ft.weeds < 0.3 else 1 if ft.weeds < 0.65 else 2

func tiles_of(parcel: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for t: Vector2i in tiles:
		if Game.land.parcel_at(t) == parcel: out.append(t)
	return out
func tilled_in(parcel: String) -> int: return tiles_of(parcel).size()

func describe(t: Vector2i) -> String:
	var ft := get_tile(t)
	if ft == null: return ""
	var s := "Tierra lista: siembra algo\n(azadón: quitar el arado)"
	if ft.is_dead(): s = "Cultivo marchito: siembra encima o quítalo"
	elif ft.crop != "":
		s = "%s %s" % [Data.crops[ft.crop]["name"], "listo" if ft.is_ripe() else "%d%%" % int(ft.growth * 100)]
		if not in_season(t, ft.crop): s += " · fuera de temporada"
	var ask := needs(ft)
	if ft.crop != "" and not ft.is_dead() and not ft.is_ripe():
		s += "\nNecesita: " + ", ".join(ask.map(func(n: String) -> String: return NEED_TEXT[n])) if not ask.is_empty() else "\nEstá bien"
	return "%s\nAgua %d%%  Fertilidad %d%%  Maleza %d%%" % [s, int(ft.water * 100), int(ft.fertility * 100), int(ft.weeds * 100)]

func _changed(t: Vector2i) -> void: Events.tile_changed.emit(t)

func to_save() -> Dictionary:
	finish()
	var d := {}
	for t: Vector2i in tiles: d[t] = tiles[t].to_dict()
	return {"tiles": d, "weeds_v": 2, "fallow": fallow}

func from_save(d: Dictionary) -> void:
	tiles.clear()
	fallow.assign(d.get("fallow", {}))
	var saved: Dictionary = d.get("tiles", {})
	for t: Vector2i in saved:
		tiles[t] = FarmTile.from_dict(saved[t])
		# Antes todo el campo acumulaba maleza invisible: se descarta para que no salga de golpe.
		if not d.has("weeds_v") and tiles[t].weeds < 0.3: tiles[t].weeds = 0.0
