extends Node
## Pruebas de reglas. Uso: godot --headless res://tests/test_sim.tscn

var fails := 0
var checks := 0

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FALLA: ", what)

func _ready() -> void:
	Game.save_path = "user://test.save"
	for m in get_method_list():
		if m["name"].begins_with("test_"):
			Game.new_game()
			Game.running = false
			no_builds()
			call(m["name"])
	for s: String in ["", ".bak", ".tmp"]: DirAccess.remove_absolute(Game.save_path + s)
	print("PRUEBAS: %d comprobaciones, %d fallas" % [checks, fails])
	get_tree().quit(1 if fails > 0 else 0)

## Sin el espantapájaros del principio: las pruebas de edificios cuentan desde cero.
func no_builds() -> void:
	Game.builds.list.clear()
	Game.builds._index()

func sown(n: int, at := Vector2i(136, 159)) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in n:
		for x in n:
			var t := at + Vector2i(x, y)
			Game.world.removed[t] = 0
			if Game.farm.till(t) and Game.farm.plant(t, "trigo"): out.append(t)
	return out

func test_birds() -> void:
	var b := Game.birds
	Game.weather.today = "sol"
	ok(not b.come(), "sin semillas no hay pájaros")
	var f := sown(5)
	ok(f.size() == 25 and b.come() and b.flock.size() == 4, "llega la parvada: %d" % b.flock.size())
	var at: Array = b.flock.values()
	ok(at.all(func(t: Vector2i) -> bool: return b.is_seed(t)), "caen sobre semillas")
	b._eat()
	ok(at.all(func(t: Vector2i) -> bool: return Game.farm.get_tile(t).crop == "") and f.filter(b.is_seed).size() == 21, "se comen la semilla, no el arado")
	ok(b.flock.size() == 4 and b.flock.values().all(b.is_seed), "saltan a la siguiente")
	b.scare(Vector2(100, 100))
	ok(b.flock.size() == 4, "lejos no se asustan")
	for k in 5:
		if not b.flock.is_empty(): b.scare(Vector2(b.flock.values()[0]))
	ok(b.flock.is_empty(), "al acercarse se van")
	b._eat()
	ok(f.filter(b.is_seed).size() == 21, "espantados ya no comen")
	ok(b.come(), "vuelven")
	for k in 4: b._eat()
	ok(b.flock.is_empty() and f.filter(b.is_seed).size() == 12, "se van solos: quedan %d" % f.filter(b.is_seed).size())
	for t in f: Game.farm.tiles[t].plant("trigo")
	# un espantapájaros en medio del campo, entre lo sembrado
	Game.earn(5000)
	Game.inventory.add("madera", 60)
	Game.farm.remove_crop(f[12])
	ok(b.come() and not b.flock.is_empty(), "parvada antes del espantapájaros")
	ok(Game.builds.place("espantapajaros", f[12]), "se pone entre los cultivos: " + Game.builds.why_not_place("espantapajaros", f[12]))
	ok(not b.flock.is_empty(), "en obra todavía no asusta")
	Game.builds.on_hour(0)
	ok(b.flock.is_empty() and b.guarded(f[0]) and b.guarded(f[24]), "terminado los espanta")
	var repelled := [0]
	var heard := func(_t: Vector2i) -> void: repelled[0] += 1
	Events.birds_repelled.connect(heard)
	ok(b.come() and b.flock.is_empty() and repelled[0] == 1, "con todo cuidado no bajan")
	Events.birds_repelled.disconnect(heard)
	var far := sown(3, Vector2i(136, 172)) if Game.land.buy("p_vecina", 0) else ([] as Array[Vector2i])
	ok(far.size() > 5 and b.come() and b.flock.values().all(func(t: Vector2i) -> bool: return t in far), "comen lo que nadie cuida")
	# moverlo cuida el otro campo
	Game.farm.remove_crop(far[4])
	ok(Game.builds.move(0, far[4]) and b.flock.is_empty() and b.guarded(far[0]) and not b.guarded(f[0]), "moverlo cambia lo que cuida")
	var before := Game.builds.list.size()
	Game.running = true
	ok(b.come() and not b.flock.is_empty() and Game.save_game(), "guardar con pájaros")
	var birds := b.flock.duplicate()
	b.flock.clear()
	ok(Game.load_game() and b.flock == birds and Game.builds.list.size() == before, "cargar con pájaros")
	for t in f + far:
		if Game.farm.tiles.has(t): Game.farm.tiles[t].growth = 0.5
	b.flock.clear()
	ok(not b.come(), "lo crecido no les interesa")

func test_birds_by_hour() -> void:
	var f := sown(6)
	hours(23)
	ok(f.all(Game.birds.is_seed), "el primer día no llegan")
	var came := 0
	for k in 24 * 6:
		for t in f: Game.farm.tiles[t].plant("trigo")
		hours(1)
		if not Game.birds.flock.is_empty(): ok(Game.birds.can_fly() or Game.weather.is_raining(), "solo de día")
		came += int(not Game.birds.flock.is_empty())
	ok(came > 2 and came < 24, "llegan de vez en cuando: %d horas en 6 días" % came)

func test_scarecrow_over_crops() -> void:
	var f := sown(3)
	var b := Game.builds
	Game.earn(5000)
	Game.inventory.add("madera", 60)
	var seeds := Game.inventory.count("semilla_trigo")
	ok(b.place("espantapajaros", f[4]) and not Game.farm.tiles.has(f[4]), "se pone sobre lo sembrado")
	ok(Game.inventory.count("semilla_trigo") == seeds + 1, "devuelve la semilla")
	Game.farm.tiles[f[0]].growth = 0.5
	ok(b.move(0, f[0]) and Game.farm.tiles.has(f[4]) and not Game.farm.tiles.has(f[0]), "al moverlo la casilla queda arada")
	ok(Game.inventory.count("semilla_trigo") == seeds + 1, "una planta crecida no da semilla")
	ok(b.move(0, f[0]) and b.move(0, Vector2i(146, 164)) and Game.farm.tiles.has(f[0]), "moverlo al mismo lugar no olvida el arado")
	Game.farm.tiles[f[1]].growth = 1.0
	ok(b.why_not_place("espantapajaros", f[1], 0) != "", "no tapa lo que ya se puede cosechar")
	ok(b.move(0, f[5]) and b.remove(0) and Game.farm.tiles.has(f[5]) and not b.has(f[5]), "al quitarlo también queda arada")

func test_first_scarecrow() -> void:
	Game.builds.new_game()
	ok(Game.builds.of_kind("scare").size() == 1 and Game.builds.has(Vector2i(146, 157)), "el rancho trae su espantapájaros")
	ok(Game.builds.move(0, Vector2i(140, 161)) and not Game.builds.has(Vector2i(146, 157)), "se puede mover")
	var d := Game.builds.to_save()
	Game.builds.from_save(d)
	ok(Game.builds.list.size() == 1, "no se duplica al cargar")
	d.erase("first")
	d["list"] = []
	Game.builds.from_save(d)
	ok(Game.builds.list.size() == 1, "una partida de antes recibe el suyo")

func free_tile() -> Vector2i:
	var r := Game.land.rect("p_hogar")
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if Game.farm.can_till(Vector2i(x, y)): return Vector2i(x, y)
	return Vector2i(-1, -1)

func hours(n: int) -> void:
	for i in n: Game.run_hours(Game.clock.skip_hour())

func test_iso_roundtrip() -> void:
	for t: Vector2 in [Vector2(0, 0), Vector2(5.25, 3.5), Vector2(200.9, 17.1)]:
		ok(Iso.to_tile(Iso.to_world(t)).is_equal_approx(t), "iso ida y vuelta %s" % t)
	ok(Actor.dir_index(Vector2.DOWN) == 0 and Actor.dir_index(Vector2.RIGHT) == 2 and Actor.dir_index(Vector2.UP) == 4 and Actor.dir_index(Vector2.LEFT) == 6, "direcciones")
	for i in 8:
		var w := Iso.to_world(Vector2(Actor.DIR_TILE[i]))
		ok(Actor.dir_index(Vector2(w.x, w.y * 2)) == i, "la casilla de enfrente coincide con la dirección %d" % i)

func test_data_refs() -> void:
	for id: String in Data.crops:
		ok(Data.items.has(Data.crops[id]["item"]) and Data.items.has("semilla_" + id), "cultivo " + id)
		for s in 5: ok(Art.has("crop_%s_%d" % [id, s]), "sprite de %s etapa %d" % [id, s])
	for id: String in Data.items: ok(Art.has("icon_" + id), "icono " + id)
	for id: String in Data.objects:
		for k: String in ["sprites", "autumn", "winter"]:
			for s: String in Data.objects[id].get(k, []): ok(Art.has(s), "sprite de objeto " + s)
	for id: String in Data.npcs:
		ok(Art.has(str(Data.npcs[id]["look"]) + "_s_0"), "vecino " + id)
		ok(not Actor.blocked(Vector2(Data.npcs[id]["at"][0], Data.npcs[id]["at"][1])), "vecino atrapado: " + id)
		for s: String in Data.npcs[id].get("sells", []): ok(Data.items.has(s), "vende " + s)
	for id: String in Data.animals:
		for s: String in ["h", "m"]:
			for coat in 3:
				for f in 3: ok(Art.has("%s_%s_%d_%d" % [id, s, coat, f]), "sprite de " + id)
	for id: String in Data.tools: ok(Art.has("icon_" + id), "icono " + id)
	for s: Array in Data.structures: ok(Art.has(s[0]) and Data.structure_types.has(s[0]), "estructura " + str(s[0]))

func test_world_layout() -> void:
	var seen := {}
	for i in Data.structures.size():
		var s: Array = Data.structures[i]
		var n := int(Data.structure_types[s[0]]["size"])
		for y in n:
			for x in n:
				var t := Vector2i(int(s[1]) + x, int(s[2]) + y)
				ok(not seen.has(t), "edificios encimados %s %s" % [s[0], t])
				seen[t] = true
				ok(not Game.world.feature(t) in [WorldMap.F.WATER, WorldMap.F.ROAD, WorldMap.F.ASPHALT, WorldMap.F.BRIDGE], "%s sobre camino o agua en %s" % [s[0], t])
	for id: String in Data.parcels:
		var r := Game.land.rect(id)
		var arable := 0
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if Game.world.is_arable(Vector2i(x, y)): arable += 1
		ok(arable > r.get_area() * 0.75, "%s tiene poca tierra útil: %d de %d" % [id, arable, r.get_area()])
		for other: String in Data.parcels: ok(other == id or not Game.land.rect(other).intersects(r), "parcelas encimadas %s %s" % [id, other])
	var found := {}
	for y in range(0, 320, 4):
		for x in range(0, 320, 4): found[Game.world.region_at(Vector2i(x, y))] = true
	ok(found.size() == Data.regions.size(), "todas las regiones existen: %s" % [found.keys()])

## Todo lo importante debe ser alcanzable a pie desde el inicio.
func test_reachable() -> void:
	var start := Iso.cell(Game.player_tile)
	ok(not Actor.blocked(Game.player_tile), "el jugador empieza libre")
	var first := _reach(start)
	ok(first.has(Iso.cell(Game.world.gateway(WorldMap.Area.RANCH))), "de la casa se llega a la carretera")
	for id: String in Data.parcels: ok(not Game.land.is_open(id) or first.has(Game.land.sign_tile(id)) or range(Game.world.bridges.size()).any(func(i: int) -> bool: return Game.world.bridge_offer(i) == id and first.has(Game.world.bridge_head(i))), "no se puede llegar al letrero de " + id)
	ok(first.keys().all(func(t: Vector2i) -> bool: return not Game.land.is_closed(t)), "no se entra a lo cerrado")
	ok(not first.keys().any(func(t: Vector2i) -> bool: return Game.world.area(t) == WorldMap.Area.TOWN), "al pueblo no se llega caminando por el monte")
	var town := _reach(Iso.cell(Game.world.gateway(WorldMap.Area.TOWN)))
	for id: String in Data.npcs:
		var at := Iso.cell(Vector2(Data.npcs[id]["at"][0], Data.npcs[id]["at"][1]))
		ok(town.has(at) or first.has(at), "no se puede llegar a " + id)
	for i in Data.structures.size():
		var st: Array = Data.structures[i]
		if st.size() > 4 and st[3] == "": ok(WorldView.NEIGHBORS.any(func(d: Vector2i) -> bool: return first.has(Vector2i(st[1], st[2]) + d) or town.has(Vector2i(st[1], st[2]) + d)), "letrero de viaje al alcance")
	ok(not first.has(Game.land.sign_tile("p_pradera")), "el puente caído no deja cruzar")
	for id: String in Data.parcels: Game.land.owned[id] = true
	Game.world.fix_bridges()
	var all := _reach(start)
	for id: String in Data.parcels: ok(all.has(Game.land.sign_tile(id)), "no se puede llegar a " + id)
	print("  casillas caminables: %d al empezar, %d con todo, %d en el pueblo" % [first.size(), all.size(), town.size()])

func _reach(start: Vector2i) -> Dictionary:
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	var i := 0
	while i < queue.size():
		var t := queue[i]
		i += 1
		for d in WorldView.NEIGHBORS:
			var q := t + d
			if seen.has(q) or Game.world.is_solid(q): continue
			seen[q] = true
			queue.append(q)
	return seen

func test_time_only_by_delta() -> void:
	var before := Game.clock.minutes
	OS.delay_msec(150)
	ok(Game.clock.minutes == before, "el reloj no avanza solo")
	Game.clock.advance(3600.0)
	ok(Game.clock.minutes - before < 2.0, "un fotograma enorme no adelanta el tiempo")
	var sum := 0
	for k in 360 * 4: sum += Game.clock.advance(0.25).size()
	ok(absi(sum - 24) <= 1, "un día dura day_seconds (horas: %d)" % sum)

func test_farming_cycle() -> void:
	var t := free_tile()
	ok(not Game.farm.plant(t, "zanahoria"), "no se siembra sin arar")
	ok(not Game.farm.can_till(Vector2i(138, 176)), "no se ara fuera de lo propio")
	ok(Game.farm.till(t) and not Game.farm.till(t), "arar una sola vez")
	ok(Game.farm.plant(t, "zanahoria"), "sembrar")
	var stages := {}
	for d in 60:
		Game.farm.water(t)
		stages[Game.farm.get_tile(t).stage()] = true
		if Game.farm.get_tile(t).is_ripe(): break
		hours(1)
	ok(stages.size() == 5, "pasa por las 5 etapas: %s" % [stages.keys()])
	var f := Game.farm.get_tile(t).fertility
	var h := Game.farm.harvest(t)
	ok(h.get("item", "") == "zanahoria" and h["amount"] >= 1, "cosecha")
	ok(Game.farm.get_tile(t).fertility < f and Game.farm.get_tile(t).crop == "", "la cosecha gasta la tierra")
	ok(Game.farm.harvest(t).is_empty(), "no se cosecha dos veces")

func test_neglect_kills() -> void:
	var t := free_tile()
	Game.farm.till(t)
	Game.farm.plant(t, "trigo")
	for i in 500:
		Game.weather.today = "sol"
		Game.weather.tomorrow = "sol"
		hours(1)
	ok(Game.farm.get_tile(t).is_dead(), "sin agua se marchita")
	ok(Game.farm.plant(t, "papa") and not Game.farm.get_tile(t).is_dead(), "se puede sembrar sobre lo marchito")

## Un jugador que riega una sola vez al sembrar debe lograr su primera cosecha.
func test_first_harvest_is_forgiving() -> void:
	var plot: Array[Vector2i] = []
	for i in 20:
		var t := free_tile()
		Game.farm.till(t)
		Game.farm.plant(t, "trigo" if i < 10 else "zanahoria")
		Game.farm.water(t)
		plot.append(t)
	for i in 24 * 3:
		Game.weather.today = "sol"
		Game.weather.tomorrow = "sol"
		hours(1)
	var ripe := 0
	for t in plot: ripe += int(Game.farm.get_tile(t).is_ripe())
	ok(ripe >= 17, "con un solo riego maduran casi todos: %d de 20" % ripe)
	for i in 24 * 3:
		Game.weather.today = "sol"
		Game.weather.tomorrow = "sol"
		hours(1)
	var dead := 0
	for t in plot: dead += int(Game.farm.get_tile(t).is_dead())
	ok(dead == 0, "seis días sin volver a regar no matan: %d" % dead)

func test_watered_beats_dry_and_regrow() -> void:
	var a := free_tile()
	Game.farm.till(a)
	var b := free_tile()
	Game.farm.till(b)
	Game.farm.plant(a, "fresa")
	Game.farm.plant(b, "fresa")
	for i in 30:
		Game.weather.today = "sol"
		Game.weather.tomorrow = "sol"
		Game.farm.water(a)
		hours(1)
	ok(Game.farm.get_tile(a).growth > Game.farm.get_tile(b).growth * 1.2, "regar acelera")
	Game.farm.get_tile(a).growth = 1.0
	Game.farm.harvest(a)
	ok(Game.farm.get_tile(a).crop == "fresa" and Game.farm.get_tile(a).growth < 1.0, "la fresa rebrota")

func test_tools() -> void:
	var t := free_tile()
	Game.tools.equip("azadon")
	ok(Game.tools.use(t, Vector2i(1, 0))["ok"], "azadón ara")
	Game.tools.equip("semilla_trigo")
	var n := Game.inventory.count("semilla_trigo")
	ok(Game.tools.use(t, Vector2i(1, 0))["ok"] and Game.inventory.count("semilla_trigo") == n - 1, "sembrar gasta una semilla")
	Game.tools.equip("regadera")
	Game.tools.can_water = 0
	ok(not Game.tools.use(t, Vector2i(1, 0))["ok"], "regadera vacía no riega")
	Game.tools.refill()
	ok(Game.tools.use(t, Vector2i(1, 0))["ok"] and Game.tools.can_water == Game.tools.can_capacity() - 1, "regar gasta agua")
	Game.tools.equip("pala")
	ok(not Game.tools.use(t, Vector2i(1, 0))["ok"], "la pala no arranca un cultivo vivo")
	Game.farm.get_tile(t).growth = 1.0
	Game.tools.equip("hoz")
	ok(Game.tools.use(t, Vector2i(1, 0))["ok"] and Game.inventory.count("trigo") > 0, "la hoz cosecha")
	for lv: Array in [[1, 1], [2, 3], [3, 9]]:
		Game.tools.levels["azadon"] = lv[0]
		for d in Actor.DIR_TILE:
			var got := {}
			for q in Game.tools.area(t, d, "azadon"): got[q] = true
			ok(got.size() == lv[1] and got.has(t), "alcance nivel %d hacia %s" % [lv[0], d])

func test_needs() -> void:
	var t := free_tile()
	Game.farm.till(t)
	ok(FarmSystem.needs(Game.farm.get_tile(t)).is_empty(), "tierra vacía no pide nada")
	Game.farm.plant(t, "trigo")
	var ft := Game.farm.get_tile(t)
	ok(FarmSystem.needs(ft) == (["agua"] as Array[String]), "recién sembrado pide agua")
	Game.farm.water(t)
	ok(FarmSystem.needs(ft).is_empty() and "Está bien" in Game.farm.describe(t), "regado está bien")
	ft.sick = true
	ft.weeds = 0.5
	ft.water = 0.2
	ok(FarmSystem.needs(ft) == (["enfermo", "agua", "maleza"] as Array[String]), "orden de urgencia")
	ok(FarmSystem.needs(ft).size() == 3 and Game.farm.summary()["agua"] == 1, "resumen")
	for tool: Array in [["hoz", "maleza"], ["regadera", "agua"]]:
		Game.tools.equip(tool[0])
		Game.tools.use(t, Vector2i(1, 0))
		ok(not tool[1] in FarmSystem.needs(ft), "%s quita el aviso %s" % tool)
	ft.growth = 1.0
	ok(FarmSystem.needs(ft) == (["listo"] as Array[String]), "maduro")
	ft.health = 0.0
	ok(FarmSystem.needs(ft) == (["marchito"] as Array[String]), "marchito")
	for n: String in ["agua", "maleza", "enfermo", "listo", "marchito"]: ok(Art.has("pin_" + n) and Art.has("area_" + n), "marca " + n)

func test_soft_and_foreign() -> void:
	var soft := 0
	var r := Game.land.rect("p_hogar")
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var t := Vector2i(x, y)
			var o := Game.world.object_at(t)
			if o in ["flowers", "tallgrass"] and Game.world.is_arable(t):
				soft += 1
				Game.tools.equip("azadon")
				ok(Game.tools.use(t, Vector2i(1, 0))["ok"] and Game.farm.get_tile(t) != null and Game.world.object_at(t) == "", "arar sobre " + o)
	ok(soft > 0, "había flores o hierba en la finca")
	var tried := 0
	for id: String in Data.parcels:
		var p := Game.land.rect(id)
		if Game.land.owned.has(id) or Game.land.can_clear(p.position): continue
		for y in range(p.position.y, p.end.y):
			for x in range(p.position.x, p.end.x):
				var t := Vector2i(x, y)
				var o := Game.world.object_at(t)
				if o == "" or not Data.objects[o].has("tool"): continue
				tried += 1
				Game.tools.equip(Data.objects[o]["tool"])
				for k in 9: Game.tools.use(t, Vector2i(1, 0))
				if Game.world.object_at(t) != o: ok(false, "se limpió terreno ajeno en %s" % t)
	ok(tried > 50, "terreno ajeno protegido: %d objetos" % tried)
	var near := Vector2i.ZERO
	for y in range(100, 210):
		for x in range(90, 200):
			var t := Vector2i(x, y)
			if Game.world.object_at(t) == "forest" and Game.land.can_clear(t) and t.distance_to(Vector2i(130, 160)) < near.distance_to(Vector2i(130, 160)): near = t
	ok(near != Vector2i.ZERO, "hay árboles silvestres para empezar")
	print("  árbol silvestre más cercano: ", near)

func test_weeds_slow() -> void:
	for y in 40:
		for x in 50:
			var ft := FarmTile.new()
			ft.crop = "maiz"
			Game.farm.tiles[Vector2i(x, y)] = ft
	for h in 72: Game.farm.on_hour(h % 24)
	var n := 0
	for ft: FarmTile in Game.farm.tiles.values(): n += int(FarmSystem.weed_level(ft) > 0)
	ok(n > 150 and n < 400, "maleza en 3 días: %d de 2000" % n)

func test_shown_need() -> void:
	var ft := FarmTile.new()
	ft.plant("trigo")
	ft.sick = true
	ft.weeds = 0.5
	for c: Array in [["azadon", "enfermo"], ["regadera", "agua"], ["hoz", "maleza"], ["remedio", "enfermo"]]:
		ok(FarmSystem.shown_need(ft, c[0]) == c[1], "con %s se marca %s" % c)
	ft.water = 1.0
	ok(FarmSystem.shown_need(ft, "regadera") == "", "regado: sin marca con la regadera")

func test_auto_tool() -> void:
	var got := {}
	Game.land.owned["p_oeste"] = true
	for y in range(115, 146):
		for x in range(95, 128):
			var t := Vector2i(x, y)
			var o := Game.world.object_at(t)
			if got.has(o) or not Data.objects.get(o, {}).has("tool") or not Game.land.can_clear(t): continue
			got[o] = true
			Game.tools.equip("azadon" if got.size() % 2 else "semilla_trigo")
			if Data.objects[o].get("soft", false): Game.tools.equip("regadera")
			var held := Game.tools.equipped
			for k in int(Data.objects[o]["hits"]): ok(Game.tools.use(t, Vector2i(1, 0))["ok"], "golpe a " + o)
			ok(Game.world.object_at(t) == "" and Game.tools.equipped == held, "%s sale con %s en la mano" % [o, held])
	ok(got.has("rock_1") and got.has("rock_2") and got.has("rock_3"), "tres tamaños de roca: %s" % [got.keys()])
	ok(Game.tools.practice["pala"] > 0 and Game.tools.practice["hacha"] > 0, "quitar cosas da práctica")

func test_practice() -> void:
	Game.money = 10000
	Game.inventory.add("madera", 200)
	ok(not Game.tools.upgrade("azadon") and Game.money == 10000, "sin práctica no hay mejora")
	var t := free_tile()
	for i in 200:
		Game.tools.adding = true
		Game.tools.equip("azadon")
		Game.tools.use(t, Vector2i(1, 0))
		Game.farm.untill(t)
	ok(Game.tools.practice["azadon"] == 80 and Game.tools.practiced("azadon"), "arar llena la práctica y ahí se queda")
	Game.quests.index = 0
	Game.money = 10000
	ok(Game.tools.upgrade("azadon") and Game.tools.level("azadon") == 2 and Game.money == 9600 and Game.inventory.count("madera") == 180, "mejorar cobra dinero y madera")
	ok(Game.tools.practice_needed("azadon") == 350 and not Game.tools.practiced("azadon"), "el siguiente nivel empieza de cero")
	DevTools.full_practice()
	ok(Game.tools.upgrade("azadon") and Game.tools.level("azadon") == 3 and Game.tools.practice_needed("azadon") == 0, "nivel máximo")
	var saved := Game.tools.to_save().duplicate(true)
	Game.tools.new_game()
	Game.tools.from_save(saved)
	ok(Game.tools.practice["hoz"] == 60 and Game.tools.level("azadon") == 3, "la práctica se guarda")

func test_no_stone() -> void:
	ok(not Data.items.has("piedra") and not Data.tools.has("pico"), "sin piedra ni pico")
	for id: String in Data.parcels:
		var r := Game.land.rect(id)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if Game.world.natural_object(Vector2i(x, y)).begins_with("rock"): ok(false, "roca en " + id)
	# partida vieja con piedra y pico
	var d := Game.tools.to_save().duplicate(true)
	d["levels"].merge({"pico": 3, "pala": 2}, true)
	d["bar"] = ["azadon", "regadera", "hoz", "pico", "hacha", ""]
	d["equipped"] = "pico"
	Game.tools.from_save(d)
	ok(Game.tools.level("pala") == 3 and not Game.tools.levels.has("pico") and Game.tools.equipped == "azadon" and not "pico" in Game.tools.bar and "hacha" in Game.tools.bar, "el pico viejo pasa a la pala: %s" % [Game.tools.bar])
	var m := Game.money
	Game.inventory.from_save({"stacks": [{"id": "piedra", "q": 0, "n": 60}, {"id": "madera", "q": 0, "n": 4}]})
	ok(Game.money == m + 300 and Game.inventory.stacks.size() == 1, "la piedra guardada se paga")
	Game.deals.from_save({"offers": [{"item": "piedra"}, {"item": "trigo"}], "active": [{"item": "piedra"}], "trust": {}, "completed": 0, "next": 5})
	ok(Game.deals.offers.size() == 1 and Game.deals.active.is_empty(), "pedidos de piedra fuera")

func test_crop_feed() -> void:
	pen()
	var hen := couple("gallina")[0]
	hen.age = 400
	var c: Dictionary = Game.herd.corrals[0]
	c["food"] = 80.0
	c["water"] = 80.0
	hen.fed = 1.0
	hen.watered = 1.0
	var base := Game.herd.output_rate(hen)
	Game.inventory.stacks.clear()
	Game.inventory.add("trigo", 20, 2)
	Game.inventory.add("trigo", 20, 0)
	Game.inventory.add("papa", 5)
	Game.inventory.add("hierba", 5)
	ok(Feed.foods(["gallina"] as Array[String]) == (["trigo", "papa", "hierba"] as Array[String]), "primero lo favorito")
	ok(Game.herd.add_food(0, "hierba") == 0, "lleno de hierba no cabe más hierba")
	ok(Game.herd.add_food(0, "trigo") == 26 and c["food"] == 80.0, "la cosecha reemplaza lo simple")
	ok(Game.inventory.count("trigo", 2) == 14 and Game.inventory.count("trigo", 0) == 0, "gasta primero lo de menor calidad")
	ok(Game.herd.diet(0, "gallina") > 0.47 and Game.herd.output_rate(hen) > base * 1.4, "favorito: casi 50%% más: %.2f" % Game.herd.diet(0, "gallina"))
	ok(is_equal_approx(Game.herd.diet(0, "oveja") * 2.0, Game.herd.diet(0, "gallina")), "a otra especie le ayuda la mitad")
	var d0 := Game.herd.diet(0, "gallina")
	hours(24)
	ok(c["food"] < 80.0 and Feed.crops_in(c) < 78.0 and absf(Game.herd.diet(0, "gallina") - d0) < 0.01, "comen parejo")
	c["food"] = 0.02
	c["mix"] = {"trigo": 0.02}
	hours(2)
	ok(Game.herd.diet(0, "gallina") <= 0.5 and Game.herd.output_rate(hen) > 0.0, "comedero casi vacío")
	var silo := {"feed": 100.0, "mix": {"trigo": 50.0}}
	var trough := {"food": 0.0}
	Feed.pour(silo, "feed", trough, "food", 40.0)
	ok(silo["feed"] == 60.0 and is_equal_approx(silo["mix"]["trigo"], 30.0) and is_equal_approx(trough["mix"]["trigo"], 20.0), "el silo reparte la mezcla")

func test_trees() -> void:
	var w := Game.world
	var spot := Vector2i(-1, -1)
	var r := Game.land.rect("p_hogar")
	for y in range(r.position.y + 1, r.end.y - 2):
		for x in range(r.position.x + 1, r.end.x - 4):
			if spot.x < 0 and [0, 1, 2].all(func(k: int) -> bool: return w.why_not_plant(Vector2i(x + k, y)) == "") : spot = Vector2i(x, y)
	ok(spot.x >= 0, "hay pasto para árboles")
	Game.player_tile = Vector2(100, 100)
	Game.inventory.add("semilla_roble", 5)
	Game.tools.equip("semilla_roble")
	ok(Game.tools.use(spot, Vector2i(1, 0))["ok"] and Game.inventory.count("semilla_roble") == 4 and w.is_growing(spot) and not w.is_solid(spot), "sembrar un roble")
	for d: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
		ok(w.why_not_plant(spot + d) != "" and w.tree_near(spot + d), "pegado no se puede")
	ok(Game.tools.use(spot + Vector2i(2, 0), Vector2i(1, 0))["ok"], "con una casilla libre sí")
	ok(not Game.farm.can_till(spot) and "falta" in Game.tools.use(spot, Vector2i(1, 0))["msg"], "dice cuánto le falta")
	ok(w.why_not_plant(Vector2i(260, 128)) != "", "fuera de lo tuyo no")
	Game.player_tile = Vector2(spot) + Vector2(0.5, 0.5)
	hours(70)
	ok(not w.is_solid(spot) and w.is_solid(spot + Vector2i(2, 0)), "no encierra al jugador")
	Game.player_tile = Vector2(100, 100)
	var saved := w.to_save().duplicate(true)
	w.from_save(saved)
	hours(100)
	ok(w.object_at(spot) == "oak" and not w.is_growing(spot), "a los 6 días es adulto")
	Game.tools.equip("azadon")
	var had := Game.inventory.count("madera")
	for i in 4: Game.tools.use(spot, Vector2i(1, 0))
	ok(w.object_at(spot) == "" and Game.inventory.count("madera") >= had + 8, "da el doble de madera")
	Game.tools.equip("semilla_roble")
	Game.tools.use(spot, Vector2i(1, 0))
	Game.tools.equip("pala")
	ok(Game.tools.use(spot, Vector2i(1, 0))["ok"] and not w.planted.has(spot), "la pala quita el brote")
	# frutales
	var a := free_tile()
	w.remove_object(a + Vector2i(1, 0))
	Game.farm.till(a)
	Game.farm.till(a + Vector2i(1, 0))
	Game.inventory.add("semilla_naranjo", 2)
	Game.tools.equip("semilla_naranjo")
	ok(Game.tools.use(a, Vector2i(1, 0))["ok"] and not Game.tools.use(a + Vector2i(1, 0), Vector2i(1, 0))["ok"] and Game.inventory.count("semilla_naranjo") == 1, "los frutales también se separan")

func test_many_matings() -> void:
	pen()
	var m := couple("gallina")[1]
	for i in 4: Game.herd._join(Game.herd.random_animal("gallina", "h"), 0)
	for a in Game.herd.members(0): a.age = 400
	var hens := Game.herd.members(0).filter(func(a: Animal) -> bool: return a.sex == "h")
	for i in 3:
		ok(Game.herd.why_not_breed(hens[i], m) == "", "cruza %d seguida" % (i + 1))
		Game.herd.breed(hens[i], m)
	ok("descansa" in Game.herd.why_not_breed(hens[3], m) and HerdSystem.matings(m) == 0, "a la cuarta descansa")
	feed_all()
	hours(7)
	ok(HerdSystem.matings(m) == 0, "todavía descansa")
	hours(1)
	ok(HerdSystem.matings(m) == 1 and Game.herd.why_not_breed(hens[3], m) == "", "a las 8 horas recupera una")
	feed_all()
	hours(16)
	ok(HerdSystem.matings(m) == 3, "a las 24 horas, todas")
	hours(20)
	ok(HerdSystem.matings(m) == 3, "no pasa del máximo")

func test_paths_and_beds() -> void:
	for id: String in Data.parcels:
		Game.land.owned[id] = true
		var r := Game.land.rect(id)
		var beds := 0
		for t: Vector2i in Game.land.tiles_of(id):
			if Game.land.is_path(t) or Game.world.feature(t) == WorldMap.F.ROAD: ok(false, "camino que nadie puso en %s" % t)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x): beds += int(Game.world.is_arable(Vector2i(x, y)))
		ok(beds > r.get_area() * 0.75, "%s: %d para cultivar" % [id, beds])
	var bed := free_tile()
	Game.tools.equip("camino")
	Game.tools.adding = true
	ok(Game.tools.use(bed, Vector2i(1, 0))["ok"] and Game.land.is_path(bed) and not Game.farm.can_till(bed), "poner camino")
	Game.tools.adding = false
	ok(Game.tools.use(bed, Vector2i(1, 0))["ok"] and not Game.land.is_path(bed) and Game.farm.till(bed), "quitar camino y arar")
	Game.tools.adding = true
	ok(not Game.tools.use(bed, Vector2i(1, 0))["ok"], "no se pone camino sobre un cultivo")

func pen() -> Vector2i:
	var r := Game.land.rect("p_hogar")
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if Game.herd.why_not_place(Vector2i(x, y)) == "":
				Game.herd.place(Vector2i(x, y))
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func couple(species: String) -> Array[Animal]:
	var out: Array[Animal] = []
	for s: String in ["h", "m"]:
		var a := Game.herd.random_animal(species, s)
		Game.herd._join(a, 0)
		out.append(a)
	return out

func feed_all() -> void:
	Game.herd.corrals[0]["food"] = 80.0
	Game.herd.corrals[0]["water"] = 80.0

func test_corral() -> void:
	ok(Game.herd.why_not_place(Vector2i(141, 176)) != "", "no se pone fuera de lo propio")
	var at := pen()
	ok(at.x > 0, "cabe un corral en la finca inicial")
	ok(Game.herd.why_not_place(at + Vector2i(2, 0)) != "", "no se enciman")
	var o := HerdSystem.footprint(at).position
	ok(Game.world.is_solid(o) and not Game.world.is_solid(o + Vector2i(2, 5)) and not Game.world.is_solid(o + Vector2i(2, 3)), "cerca con entrada")
	ok(not PathFinder.find(Vector2(138.5, 159.5), Vector2(o) + Vector2(2.5, 3.5), 0.3).is_empty(), "se puede entrar caminando")
	ok(not Game.farm.can_till(o + Vector2i(2, 3)), "no se ara dentro")
	Game.land.owned["p_vecina"] = true
	ok(not Game.land.sell("p_hogar"), "no se vende el terreno con corral")
	Game.money = 100000
	for k in 20:
		for a: Animal in Game.herd.offers.duplicate(): Game.herd.buy(a)
		Game.herd._new_offers()
	ok(Game.herd.kinds(0).size() == 1, "un solo tipo por corral: %s" % [Game.herd.kinds(0)])
	ok(Game.herd.room(0) >= 0 and Game.herd.room(0) < 3 and Game.herd.animals.size() > 3, "se llena sin pasarse: %d" % Game.herd.animals.size())
	ok(not Game.herd.remove_corral(0), "no se quita con animales")
	for a: Animal in Game.herd.animals.values(): ok(Game.herd.sell(a) > 0 and Game.herd.interest[a.species] < 1.0 and Game.herd.sell(a) == 0, "vender una sola vez")
	ok(Game.herd.remove_corral(0) and not Game.world.is_solid(o) and Game.inventory.count("kit_corral") == 1, "quitar corral vacío")

func test_gate_and_move() -> void:
	Game.land.owned["p_vecina"] = true
	var at := pen()
	couple("oveja")
	Game.herd.corrals[0]["food"] = 33.0
	var doors := {}
	for y in range(-1, 7):
		for x in range(-1, 7):
			var g := HerdSystem.gate_from(Vector2i(x, y))
			var side := (x in [0, 5]) != (y in [0, 5]) and x >= 0 and y >= 0 and x < 6 and y < 6
			ok((g.size() == 2) == side, "puerta posible en %d,%d" % [x, y])
			if g.is_empty(): continue
			ok(Vector2i(x, y) in g, "la puerta incluye lo tocado")
			if Game.herd.why_not_place(at, g, 0) != "": continue
			ok(Game.herd.move(0, at, g), "cambiar puerta")
			doors[g] = true
			var o: Vector2i = Game.herd.corrals[0]["at"]
			for start: Vector2i in g:
				if Game.world.is_solid(o + HerdSystem.outside(start)): ok(false, "puerta tapada")
			ok(not PathFinder.find(Vector2(o + HerdSystem.outside(g[0])) + Vector2(0.5, 0.5), Vector2(o) + Vector2(2.5, 3.5), 0.3).is_empty(), "se entra por %s" % [g])
	ok(doors.size() >= 6, "puertas distintas: %d" % doors.size())
	var old: Vector2i = Game.herd.corrals[0]["at"]
	ok(Game.herd.move(0, at + Vector2i(1, 0), HerdSystem.GATE) or Game.herd.why_not_place(at + Vector2i(1, 0), HerdSystem.GATE, 0) != "", "mover encima de sí mismo")
	var to := Vector2i(-1, -1)
	var r := Game.land.rect("p_vecina")
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if to.x < 0 and Game.herd.why_not_place(Vector2i(x, y)) == "": to = Vector2i(x, y)
	ok(Game.herd.move(0, to, HerdSystem.GATE) and Game.herd.members(0).size() == 2 and Game.herd.corrals[0]["food"] == 33.0, "mover a otro terreno con animales y comida")
	ok(not Game.world.is_solid(old) and Game.world.is_solid(Game.herd.corrals[0]["at"]), "lo viejo queda libre")
	ok(not Game.herd.move(0, Vector2i(260, 128), HerdSystem.GATE), "no se mueve al pueblo")

func test_one_kind() -> void:
	pen()
	couple("oveja")
	var hen := Game.herd.random_animal("gallina", "h")
	ok(Game.herd.corral_for("gallina", "h") == -1 and Game.herd.corral_for("oveja", "h") == 0, "no se mezclan tipos")
	Game.herd._join(hen, 0)
	ok(Game.herd.corral_name(0) == "Corral mezclado" and Game.herd.corral_for("oveja", "h") == -1, "partida vieja mezclada")
	Game.land.owned["p_oeste"] = true
	var r := Game.land.rect("p_oeste")
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if Game.herd.corrals.size() < 2: Game.herd.place(Vector2i(x, y))
	ok(Game.herd.transfer(hen, 1) and hen.corral == 1 and Game.herd.corral_name(1) == "Corral de gallinas" and Game.herd.corral_name(0) == "Corral de ovejas", "separar a otro corral")
	ok(not Game.herd.transfer(Game.herd.members(0)[0], 1), "una oveja no entra con gallinas")
	var d := Game.herd.to_save().duplicate(true)
	d["corrals"][0].erase("gate")
	Game.herd.from_save(d)
	ok(Game.herd.corrals[0]["gate"].size() == 2, "corral de la versión anterior recibe su puerta")

func test_untill() -> void:
	var t := free_tile()
	Game.tools.equip("azadon")
	Game.tools.begin_stroke(t)
	ok(Game.tools.use(t, Vector2i(1, 0))["ok"], "arar")
	Game.farm.get_tile(t).fertility = 0.11
	Game.tools.begin_stroke(t)
	ok(Game.tools.use(t, Vector2i(1, 0))["ok"] and Game.farm.get_tile(t) == null, "el azadón quita el arado")
	Game.tools.begin_stroke(t)
	ok(Game.tools.use(t, Vector2i(1, 0))["ok"] and Game.farm.get_tile(t).fertility == 0.11, "volver a arar no regala fertilidad")
	Game.farm.plant(t, "trigo")
	Game.tools.begin_stroke(t)
	ok(not Game.tools.use(t, Vector2i(1, 0))["ok"] and Game.farm.get_tile(t).crop == "trigo", "no arranca un cultivo vivo")

func test_feeding_and_products() -> void:
	pen()
	var c := couple("vaca")
	# Vaca media: lo que se prueba es el ciclo, no la suerte al nacer.
	for k: String in c[0].genes: c[0].genes[k] = [0.5, 0.5]
	Game.inventory.add("hierba", 30)
	ok(Game.herd.add_food(0, "hierba") == 30 and Game.herd.corrals[0]["food"] == 30.0 and Game.inventory.count("hierba") == 0, "echar hierba")
	Game.tools.can_water = 4
	ok(Game.herd.add_water(0) == 4 and Game.tools.can_water == 0 and Game.herd.add_water(0) == 0, "echar agua gasta la regadera")
	var got := 0
	for d in 5:
		feed_all()
		for k in 4:
			hours(6)
			for a: Animal in Game.herd.animals.values(): a.sick = false
		for a: Animal in Game.herd.animals.values():
			if a.ready: got += Game.herd.collect(a)["amount"]
	ok(got >= 5 and Game.inventory.count("leche") == got, "la vaca da leche: %d en 5 días" % got)
	ok(not c[1].ready, "el toro no da leche")
	# sin comida ni agua: primero avisa, después enferma, y tarda días en morir
	Game.herd.corrals[0]["food"] = 0.0
	Game.weather.today = "sol"
	var alive := 0
	while not Game.herd.animals.is_empty() and alive < 400:
		Game.herd.corrals[0]["water"] = 0.0
		Game.herd.on_hour(0)
		alive += 1
		if alive == 30: ok(c[0].needs().has("hambre"), "avisa que tiene hambre")
	ok(alive > 60 and alive < 200, "aguanta %d horas sin nada" % alive)

func test_genetics() -> void:
	pen()
	var c := couple("cerdo")
	var f := c[0]
	var m := c[1]
	for k: String in Data.genes:
		f.genes[k] = [0.2, 0.4]
		m.genes[k] = [0.6, 0.8]
	f.color = [0, 2]
	m.color = [1, 2]
	var mate := {"id": m.id, "genes": m.genes, "color": m.color, "generation": 1, "kin": false}
	var mean := 0.0
	var coats := {}
	for i in 600:
		var a := Game.herd.make_child(f, mate)
		mean += a.gene("tamano") / 600.0
		coats[a.coat()] = coats.get(a.coat(), 0) + 1
	ok(absf(mean - 0.5) < 0.03, "la cría promedia a sus padres: %.2f" % mean)
	ok(coats[2] > 100 and coats[2] < 200, "color oculto sale en 1 de cada 4: %s" % coats)
	mate["kin"] = true
	var weak := 0.0
	for i in 300: weak += Game.herd.make_child(f, mate).gene("resistencia") / 300.0
	ok(weak < mean - 0.1, "parientes: cría más débil")
	# elegir a los mejores mejora la raza
	var best := [0.4, 0.4]
	for g in 8:
		var kids: Array[Animal] = []
		for i in 6: kids.append(Game.herd.make_child(f, {"id": 1, "genes": m.genes, "color": m.color, "generation": g, "kin": false}))
		kids.sort_custom(func(a: Animal, b: Animal) -> bool: return a.gene("produccion") > b.gene("produccion"))
		f = kids[0]
		m = kids[1]
	ok(f.gene("produccion") > 0.65, "seleccionar 8 generaciones mejora: %.2f" % f.gene("produccion"))

func test_breeding() -> void:
	pen()
	for species: String in Data.animals:
		for a: Animal in Game.herd.animals.values(): Game.herd.sell(a)
		var c := couple(species)
		ok(Game.herd.why_not_breed(c[1], c[0]) != "", "el orden hembra y macho importa")
		var tries := 0
		while c[0].preg == 0 and tries < 40:
			c[0].rest = 0
			c[1].used = 0
			Game.herd.breed(c[0], c[1])
			tries += 1
		ok(c[0].preg > 0 and Game.herd.why_not_breed(c[0], c[1]) != "", "%s espera cría" % species)
		for d in 6:
			feed_all()
			hours(24)
			for a: Animal in Game.herd.animals.values(): a.sick = false
		var kids := Game.herd.animals.size() - 2
		ok(kids >= 1 and Game.herd.room(0) >= 0, "%s: %d crías, espacio %d" % [species, kids, Game.herd.room(0)])
		var kid: Animal = Game.herd.animals.values()[-1]
		ok(kid.dam == c[0].id and kid.sire == c[1].id and kid.generation == 2 and HerdSystem.are_kin(kid, c[0]), "conoce a sus padres")
		for d in 7:
			feed_all()
			hours(24)
			for a: Animal in Game.herd.animals.values(): a.sick = false
		ok(kid.is_adult() and kid.weight > kid.full_weight() * 0.9, "%s crece: %.1f kg de %.1f" % [species, kid.weight, kid.full_weight()])

func test_herd_balance() -> void:
	pen()
	for species: String in Data.animals:
		for a: Animal in Game.herd.animals.values(): Game.herd.sell(a)
		var a := Game.herd.random_animal(species, "h")
		var cost := Game.herd.price(a)
		Game.herd._join(a, 0)
		var made := 0.0
		for d in 10:
			feed_all()
			for h in 24:
				hours(1)
				a.sick = false
				if a.ready:
					var got := Game.herd.collect(a)
					made += got["amount"] * float(Data.items[got["item"]]["price"])
		var food: float = a.info()["feed"] * 10 / 5.0 * 10.0
		print("  %s cuesta $%d; en 10 días da $%d y come $%d" % [species, cost, made, food])
		if a.info().has("product"): ok(made > food * 1.5 and made - food < cost * 3.0, "negocio razonable con " + species)

func test_herd_save() -> void:
	pen()
	couple("oveja")
	Game.land.set_path(free_tile(), true)
	Game.running = true
	ok(Game.save_game(), "guardar con animales")
	var before := var_to_str(Game.herd.to_save()) + var_to_str(Game.land.to_save())
	Game.new_game()
	ok(Game.herd.animals.is_empty(), "partida nueva sin animales")
	ok(Game.load_game() and var_to_str(Game.herd.to_save()) + var_to_str(Game.land.to_save()) == before, "cargar animales, corral y caminos")
	hours(5)
	Game.running = false
	Game.herd.from_save({})
	ok(Game.herd.animals.is_empty() and Game.herd.offers.size() > 0, "partida anterior a los animales")

func order(item: String, n: int, extra := {}) -> Dictionary:
	var d := {"id": 999, "npc": "tomas", "item": item, "q": 0, "n": n, "done": 0, "pay": 100, "days": 3, "due": -1, "rounds": 1, "round": 1, "every": 3, "bonus": 0, "fine": 0, "expires": 99}
	d.merge(extra, true)
	Game.deals.offers.append(d)
	return d

func test_deals_offers() -> void:
	ok(Game.deals.offers.size() == 3, "tres pedidos al empezar")
	Game.herd.corrals.append({"at": Vector2i(134, 158), "gate": Array(HerdSystem.GATE), "food": 80.0, "water": 80.0})
	Game.herd._index_tiles()
	Game.herd._join(Game.herd.random_animal("vaca", "h"), 0)
	for npc: String in Data.npcs: Game.deals.trust[npc] = 2.0
	var seen := {}
	var long := 0
	var pays := 0.0
	var n := 0
	for d in 112:
		feed_all()
		hours(24)
		for a: Animal in Game.herd.animals.values(): a.sick = false
		ok(Game.deals.offers.size() in range(1, 6), "entre 1 y 5 pedidos")
		for o in Game.deals.offers:
			if seen.has(o["id"]): continue
			seen[o["id"]] = o
			n += 1
			if o["rounds"] > 1: long += 1
			pays += o["pay"] / (o["n"] * Game.market.price(o["item"]) * Data.deals["quality_pay"][o["q"]])
			if o["n"] < 1 or o["n"] > 40 or o["pay"] <= 0 or Game.market.multiplier(o["npc"], o["item"]) <= 0.0: ok(false, "pedido raro %s" % o)
			var c := Game.deals._crop_of(o["item"])
			if not c.is_empty(): ok(float(Game.clock.season()) in c["seasons"] and o["days"] > c["days"], "%s da tiempo de crecer" % o["item"])
			ok(not o["item"] in ["huevo", "lana"], "no pide de animales que no tienes")
	print("  %d pedidos en 112 días, %d contratos, pagan x%.2f del mercado" % [n, long, pays / n])
	ok(n > 80 and long > 10 and pays / n > 1.2 and pays / n < 1.9, "cantidad y paga razonables")
	var makers := {}
	for o: Dictionary in seen.values(): makers[o["npc"]] = true
	ok(makers.size() >= 6, "piden varios vecinos: %d" % makers.size())

func test_deal_delivery() -> void:
	Game.deals.offers.clear()
	var d := order("trigo", 10)
	ok(Game.deals.accept(d) and not Game.deals.accept(d) and d["due"] == 3, "aceptar una vez")
	Game.inventory.add("trigo", 4)
	ok(Game.deals.deliver(d) == {"given": 4, "pay": 0} and Game.inventory.count("trigo") == 0 and Game.money == 300, "entrega parcial")
	ok(Game.deals.deliver(d)["given"] == 0, "sin producto no entrega")
	Game.inventory.add("trigo", 20, 1)
	ok(Game.deals.can_finish(d) and Game.deals.ready_for("tomas") == 1 and Game.deals.ready_for("rosa") == 0, "sabe que ya alcanza")
	ok(Game.deals.deliver(d) == {"given": 6, "pay": 100} and Game.inventory.count("trigo") == 14 and Game.money == 400, "completar paga y no toma de más")
	ok(Game.deals.deliver(d)["pay"] == 0 and Game.money == 400 and Game.deals.trust_of("tomas") == 0.5, "no se cobra dos veces y sube la confianza")
	# calidad mínima
	var fine := order("trigo", 5, {"q": 2})
	Game.deals.accept(fine)
	ok(Game.deals.deliver(fine)["given"] == 0, "no acepta calidad menor")
	Game.inventory.add("trigo", 5, 2)
	ok(Game.deals.deliver(fine)["pay"] == 100 and Game.inventory.count("trigo", 1) == 14, "acepta la calidad pedida")
	# vencer: paga menos lo entregado y baja la confianza
	var late := order("maiz", 10)
	Game.deals.accept(late)
	Game.inventory.add("maiz", 5)
	Game.deals.deliver(late)
	var m := Game.money
	hours(24 * 3)
	ok(late in Game.deals.active, "el último día todavía vale")
	hours(24)
	ok(not late in Game.deals.active and Game.money == m + 30 and Game.deals.trust_of("tomas") == 0.5, "vencido: paga lo entregado a menos")
	for i in 5: Game.deals.accept(order("papa", 1, {"id": 100 + i}))
	ok(Game.deals.active.size() == 4, "máximo 4 a la vez")

func test_contracts() -> void:
	Game.deals.offers.clear()
	var d := order("madera", 5, {"rounds": 3, "bonus": 40, "fine": 30})
	Game.deals.accept(d)
	Game.inventory.add("madera", 15)
	ok(Game.deals.deliver(d)["pay"] == 100 and d["round"] == 2 and d["due"] == 6 and d["done"] == 0, "primera entrega abre la segunda")
	ok(Game.deals.deliver(d)["pay"] == 100 and Game.deals.deliver(d)["pay"] == 140 and Game.deals.active.is_empty() and Game.money == 640, "la última suma el premio")
	Game.deals.accept(order("madera", 5, {"rounds": 3, "fine": 30, "due": -1}))
	hours(24 * 5)
	ok(Game.deals.active.is_empty() and Game.money == 610, "fallar cuesta la multa")
	Game.deals.accept(order("madera", 5, {"id": 5, "rounds": 3, "fine": 9999}))
	hours(24 * 5)
	ok(Game.money == 0, "la multa no deja deudas")

func run_auction(limit: int) -> void:
	var guard := 0
	while not Game.auction.live["over"] and guard < 20000:
		if limit > 0 and Game.auction.can_bid() and Game.auction.next_bid() <= limit: Game.auction.bid()
		Game.auction.tick(0.05)
		guard += 1
	ok(Game.auction.live["over"], "la puja termina")

func test_auction() -> void:
	ok(Game.auction.days_until() == 3 and not Game.auction.is_open() and Game.auction.lots.size() == 4, "lotes a la vista antes del día")
	Game.money = 100000
	ok(not Game.auction.start(0), "no se puja antes")
	pen()
	hours(24 * 3 + 2)
	ok(Game.auction.is_open(), "abre al cuarto día")
	var a := Game.auction
	ok(a.start(0) and not a.start(1), "una puja a la vez")
	var v: int = a.lots[0]["value"]
	run_auction(1000000)
	ok(a.live["leader"] == "tu" and Game.herd.animals.size() == 1 and Game.money == 100000 - a.live["price"], "ganar entrega y cobra")
	ok(a.live["price"] > v * 0.95 and a.live["price"] < v * 1.7, "precio cercano al valor: %d de %d" % [a.live["price"], v])
	ok(not a.bid(), "cerrada no admite pujas")
	a.leave()
	ok(not a.start(0), "un lote no se repite")
	var land := a.lots.size() - 1
	ok(a.start(land), "pujar por el terreno")
	run_auction(0)
	ok(not Game.land.owned.has(a.lots[land]["parcel"]) and a.lots[land]["result"].begins_with("Se lo llevó"), "sin pujar lo gana otro: " + a.lots[land]["result"])
	a.leave()
	var money := Game.money
	ok(a.start(1) or a.why_not(1) != "", "segundo animal")
	a.leave()
	ok(Game.money == money and a.why_not(1) != "", "irse a media puja pierde el lote sin cobrar")
	hours(24)
	ok(not a.is_open() and a.lots.size() == 4 and a.lots[0]["result"] == "", "después hay lotes nuevos")
	# terrenos: ganar siempre, sin poder revender con ganancia
	var cheap := 0
	var wins := 0
	for i in 60:
		Game.new_game()
		Game.running = false
		Game.money = 1000000
		Game.clock.minutes = 1440.0 * 3 + 600
		if i > 0: Game.auction._new_lots()
		land = Game.auction.lots.size() - 1
		var id: String = Game.auction.lots[land]["parcel"]
		Game.auction.start(land)
		run_auction(1000000)
		if Game.land.owned.has(id): wins += 1
		if Game.auction.live["price"] < Game.land.sale_value(id): cheap += 1
	ok(wins == 60 and cheap <= 3, "terreno ganado %d/60, por menos de su reventa %d" % [wins, cheap])

func test_auction_own() -> void:
	pen()
	hours(24 * 3 + 2)
	var paid := 0.0
	for i in 80:
		Game.auction.shown.clear()
		var a := Game.herd.random_animal("oveja", "h")
		Game.herd._join(a, 0)
		ok(Game.auction.show_own(a) and not Game.auction.can_bid(), "presentar; no pujas por lo tuyo")
		run_auction(0)
		paid += float(Game.auction.live["price"]) / a.value() / 80.0
		var m := Game.money
		if i % 2 == 0:
			var got := Game.auction.finish_own(true)
			ok(got > 0 and Game.money == m + got and Game.herd.animals.is_empty() and Game.auction.finish_own(true) == 0, "vender una vez")
		else:
			ok(Game.auction.finish_own(false) == 0 and Game.money == m and Game.herd.animals.size() == 1, "quedárselo")
			ok(not Game.auction.show_own(a), "no se presenta dos veces")
			Game.herd.sell(a)
	print("  subastar un animal propio paga x%.2f de su valor" % paid)
	ok(paid > 0.95 and paid < 1.3, "vale la pena, sin ser negocio de reventa")

func test_deals_save() -> void:
	Game.deals.offers.clear()
	Game.deals.accept(order("trigo", 10))
	Game.deals.trust["rosa"] = 1.5
	Game.running = true
	Game.save_game()
	var before := _snapshot()
	Game.new_game()
	ok(Game.load_game() and _snapshot() == before and Game.deals.active.size() == 1, "guardar pedidos y subasta")
	Game.running = false
	# partida de la versión anterior, ya en invierno
	Game.clock.minutes = 1440.0 * 24
	Game.deals.from_save({})
	Game.auction.from_save({})
	ok(Game.deals.offers.size() > 0 and Game.deals.offers.all(func(d: Dictionary) -> bool: return d["expires"] > 24), "partida vieja recibe pedidos de hoy")
	hours(24)

func test_zones() -> void:
	Game.money = 10000000
	var total := 0
	for id: String in Data.parcels:
		total += Game.land.area(id)
		ok(Game.land.area(id) > 400, "%s tiene %d casillas" % [id, Game.land.area(id)])
		var r := Game.land.rect(id)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if Game.land.parcel_at(Vector2i(x, y)) != id: ok(false, "el centro de %s se sale en %s" % [id, Vector2i(x, y)])
		ok(Game.land.parcel_at(Game.land.sign_tile(id)) == id, "el letrero de %s está en su tierra" % id)
		for n: String in Data.parcels[id]["next"]:
			var touch := 0
			for t: Vector2i in Game.land.tiles_of(id):
				for d in WorldView.NEIGHBORS: touch += int(Game.land.parcel_at(t + d) == n)
			ok(touch > 5, "%s toca a %s: %d" % [id, n, touch])
	print("  casillas del rancho: ", total)
	ok(Game.land.owned.size() == 1 and Game.land.is_open("p_vecina") and Game.land.is_open("p_bosque"), "se empieza con la casa y cuatro tierras abiertas")
	ok(not Game.land.is_open("p_dorada") and not Game.land.buy("p_dorada") and Game.money == 10000000, "lo cerrado no se vende")
	ok(Game.land.for_sale(Vector2i(138, 175)) == "p_vecina" and Game.land.for_sale(Vector2i(170, 187)) == "" and Game.land.for_sale(Vector2i(260, 128)) == "", "en venta solo lo abierto")
	for l: Dictionary in Game.auction.lots: ok(l["kind"] != "land" or Game.land.is_open(l["parcel"]), "no se subasta lo cerrado")
	# Se puede abrir todo comprando siempre la más barata, y cada una cuesta más.
	var last := 0
	while Game.land.owned.size() < Data.parcels.size():
		var best := ""
		for id: String in Data.parcels:
			if not Game.land.owned.has(id) and Game.land.is_open(id) and (best == "" or Game.land.price(id) < Game.land.price(best)): best = id
		ok(best != "", "siempre hay una tierra abierta")
		if best == "": break
		ok(Game.land.price(best) > last, "%s cuesta más que la anterior" % best)
		last = Game.land.price(best)
		ok(Game.land.buy(best) and not Game.land.buy(best), "comprar " + best)
	ok(Game.land.recovered() == 9 or Game.land.recovered() == 8, "todas recuperadas: %d" % Game.land.recovered())
	# guardar y cargar
	Game.running = true
	Game.save_game()
	var snap := _snapshot()
	Game.new_game()
	ok(Game.load_game() and _snapshot() == snap and Game.land.owned.size() == Data.parcels.size(), "se guardan las tierras")
	Game.running = false

## Cada puente se arregla al tener los dos lados, y se queda arreglado.
func test_bridges() -> void:
	Game.money = 10000000
	var w := Game.world
	ok(w.bridges.size() == 4, "cuatro puentes")
	for i in w.bridges.size(): ok(w.bridges[i]["tiles"].size() >= 8 and w.bridges[i]["tiles"].any(func(t: Vector2i) -> bool: return w.feature(t) == WorldMap.F.WATER), "puente %d caído: %s" % [i, w.bridges[i]])
	ok(w.bridge_offer(0) == "p_pradera" and w.bridge_offer(1) == "" and Game.land.parcel_at(w.bridge_head(0)) == "p_hogar", "solo se ofrece el que toca lo tuyo")
	Game.land.buy("p_pradera")
	ok(w.fixed.has(0) and w.fixed.size() == 1 and w.bridges[0]["tiles"].all(func(t: Vector2i) -> bool: return not w.is_solid(t)), "comprar arregla el puente")
	ok(not PathFinder.find(Game.player_tile, Vector2(Game.land.sign_tile("p_pradera")) + Vector2(1.5, 0.5), 0.3).is_empty(), "se cruza caminando")
	Game.running = true
	Game.save_game()
	Game.new_game()
	ok(w.fixed.is_empty(), "partida nueva con puentes caídos")
	ok(Game.load_game() and w.fixed.has(0), "guardar puentes")
	Game.running = false
	Game.land.sell("p_pradera")
	ok(w.fixed.has(0), "vender no tira el puente")

## Lo que promete cada tierra se nota de verdad.
func test_gifts() -> void:
	for id: String in Data.parcels: Game.land.owned[id] = true
	var speed := func(id: String, crop: String) -> float:
		var ft := FarmTile.new()
		ft.plant(crop)
		ft.water = 1.0
		ft.fertility = 0.5
		var t: Vector2i = Game.land.tiles_of(id)[50]
		Game.farm._grow(t, ft, false)
		return ft.growth
	ok(is_equal_approx(speed.call("p_vecina", "maiz") / speed.call("p_hogar", "maiz"), 1.25), "el maíz corre en La Milpa")
	ok(is_equal_approx(speed.call("p_vecina", "papa"), speed.call("p_hogar", "papa")), "la papa no")
	ok(is_equal_approx(speed.call("p_dorada", "papa") / speed.call("p_hogar", "papa"), 1.2), "todo corre en La Dorada")
	for id: String in Data.parcels:
		var g: Dictionary = Data.parcels[id].get("gift", {})
		if g.get("crops") is Array:
			for c: String in g["crops"]: ok(Data.crops.has(c), "%s: %s existe" % [id, c])
	var eaten := {}
	for id: String in ["p_hogar", "p_pradera"]:
		var h := Game.herd
		h.corrals.append({"at": Game.land.rect(id).position + Vector2i(3, 3), "gate": Array(HerdSystem.GATE), "food": 80.0, "water": 80.0})
		h._index_tiles()
		var a := h.random_animal("oveja", "h")
		a.corral = h.corrals.size() - 1
		h.animals[900 + a.corral] = a
		h._tick(a)
		eaten[id] = 80.0 - float(h.corrals[a.corral]["food"])
	ok(eaten["p_hogar"] > 0.0 and is_equal_approx(eaten["p_pradera"] / eaten["p_hogar"], 0.6), "en La Pradera comen menos: %s" % eaten)

## Una partida del mapa anterior: conserva lo que cabe, paga lo demás y deja una copia.
func test_map_update() -> void:
	Game.running = true
	Game.land.owned["p_vecina"] = true
	var keep := Vector2i(136, 172)
	Game.farm.till(free_tile())
	for t: Vector2i in [keep, Vector2i(300, 190), Vector2i(60, 200)]:
		var ft := FarmTile.new()
		ft.plant("trigo")
		Game.farm.tiles[t] = ft
	Game.herd.corrals = [{"at": Vector2i(140, 171), "gate": Array(HerdSystem.GATE), "food": 5.0, "water": 5.0}, {"at": Vector2i(290, 190), "gate": Array(HerdSystem.GATE), "food": 5.0, "water": 5.0}]
	for i in 2: Game.herd._join(Game.herd.random_animal("oveja", "h"), i)
	Game.builds.list = [{"type": "silo", "at": Vector2i(330, 60), "level": 1, "left": 0, "feed": 3.0}]
	for t: Vector2i in [Vector2i(60, 201), Vector2i(133, 180)]: Game.builds.fences[t] = false
	Game.inventory.add("miel" if Data.items.has("miel") else "trigo", 7)
	Game.money = 500
	Game.player_tile = Vector2(370, 370)
	Game.machines.level = 1
	Game.machines.at = Vector2(330.5, 60.5)
	Game.save_game()
	var d := SaveFile.read(Game.save_path)
	d.erase("map")
	d["land"]["owned"]["p_valle"] = true
	d["land"]["plots"] = {"x_1_2": 300}
	d["world"]["visited"] = {"valle": true, "agricola": true}
	SaveFile.write(Game.save_path, d)
	ok(Game.load_game(), "la partida vieja abre")
	ok(Game.land.owned.keys() == ["p_hogar", "p_vecina"], "conserva las tierras que siguen: %s" % [Game.land.owned.keys()])
	ok(not Game.world.visited_regions.has("valle"), "olvida regiones que ya no existen")
	ok(Game.farm.tiles.has(keep) and not Game.farm.tiles.has(Vector2i(300, 190)), "conserva los cultivos que caben")
	ok(Game.herd.animals.size() == 2 and Game.herd.corrals[0]["at"] == Vector2i(140, 171) and Game.land.is_owned(Game.herd.corrals[1]["at"]), "los corrales siguen en tierra propia")
	ok(Game.builds.list[0] != null and Game.land.is_owned(Game.builds.list[0]["at"]) and Game.builds.list[0]["feed"] == 3.0, "el silo se muda con su comida")
	ok(Game.builds.fences.size() == 1, "las cercas de fuera se quitan")
	ok(Game.money >= 500 + 4000 + 300 and Game.notice != "", "paga lo que ya no existe: %d" % Game.money)
	ok(not Actor.blocked(Game.player_tile) and Game.land.is_owned(Iso.cell(Game.player_tile)) and Game.land.is_owned(Game.machines.tile()), "jugador y tractor en casa")
	ok(FileAccess.file_exists(Game.save_path + MapUpdate.COPY), "deja una copia")
	Game.notice = ""
	var money := Game.money
	Game.save_game()
	ok(Game.load_game() and Game.money == money and Game.notice == "", "solo se hace una vez")
	Game.running = false

func test_corral_across_lands() -> void:
	Game.money = 1000000
	Game.land.buy("p_vecina")
	var placed := false
	for t: Vector2i in Game.land.tiles_of("p_vecina"):
		if placed or t.x < 134 or t.x > 150 or Game.land.parcel_at(t - Vector2i(0, 1)) != "p_hogar": continue
		var c := t
		for q in HerdSystem.SIZE * HerdSystem.SIZE:
			var o := HerdSystem.footprint(c).position + Vector2i(q % HerdSystem.SIZE, q / HerdSystem.SIZE)
			if Game.world.object_at(o) != "": Game.world.remove_object(o)
		if Game.herd.why_not_place(c) == "": placed = Game.herd.place(c)
	ok(placed, "un corral cabe entre dos terrenos propios")
	ok(not Game.land.sell("p_vecina") and Game.land.owned.size() == 2, "no se vende el suelo bajo el corral")

func test_one_male() -> void:
	pen()
	var c := couple("oveja")
	var ram := c[1]
	for a in c: a.age = a.adult_hours() + 10
	ok(Game.herd.corral_for("oveja", "m") == -1 and Game.herd.corral_for("oveja", "h") == 0, "un macho por corral")
	ok("macho" in Game.herd.why_no_home("oveja", "m") and Game.herd.why_no_home("oveja", "h") == "", "explica por qué no cabe otro macho")
	Game.money = 100000
	var offer := Game.herd.random_animal("oveja", "m")
	Game.herd.offers.append(offer)
	ok(not Game.herd.buy(offer) and Game.money == 100000 and not Game.herd.adopt(offer), "no se compra un segundo macho")
	# los hijos se quedan con su padre, también de adultos
	c[0].mate = {"id": ram.id, "genes": ram.genes, "color": ram.color, "generation": 1, "kin": false}
	var son: Animal = null
	while son == null:
		Game.herd._birth(c[0])
		for a in Game.herd.members(0):
			if a.sire == ram.id and a.sex == "m": son = a
			elif a.sire == ram.id: Game.herd.sell(a)
		c[0].mate = {"id": ram.id, "genes": ram.genes, "color": ram.color, "generation": 1, "kin": false}
	c[0].mate = {}
	son.age = son.adult_hours() + 5
	feed_all()
	hours(1)
	ok(not Game.herd.is_spare(son) and Game.herd.stud(0, "oveja") == ram, "el hijo adulto se queda")
	ok(son.timer > 0.0, "el hijo adulto produce")
	c[0].rest = 0
	ok(Game.herd.why_not_breed(c[0], son) == "", "el hijo adulto cruza: " + Game.herd.why_not_breed(c[0], son))
	# partida vieja: otro macho de fuera sí sobra
	var extra := Game.herd.random_animal("oveja", "m")
	Game.herd._join(extra, 0)
	extra.age = extra.adult_hours() + 2
	extra.timer = 0.0
	hours(3)
	ok(Game.herd.is_spare(extra) and extra.timer == 0.0 and Game.herd.why_not_breed(c[0], extra) != "", "otro macho de fuera sobra")
	Game.herd.sell(extra)
	var old := Game.herd.to_save()
	for d: Dictionary in old["animals"]: d.erase("born")
	Game.herd.from_save(old)
	ok(Game.herd.is_son(Game.herd.animals[son.id]) and not Game.herd.is_son(Game.herd.animals[ram.id]), "partida anterior reconoce a los hijos")
	son = Game.herd.animals[son.id]
	ram = Game.herd.animals[ram.id]
	c = [Game.herd.animals[c[0].id], ram]
	# listo y recoger todo desde el menú
	var wait := Game.herd.next_output(0)
	ok(wait > 0, "avisa cuánto falta")
	for i in 80:
		feed_all()
		hours(1)
		if wait > 0 and i + 1 == wait: ok(Game.herd.members(0).any(func(a: Animal) -> bool: return a.ready), "acierta la hora: %d" % wait)
	var before := Game.inventory.count("lana")
	HerdPanel.take_all(0)
	ok(Game.inventory.count("lana") > before and not c[0].ready and not ram.ready, "recoger todo")
	Game.herd.sell(ram)
	ok(Game.herd.corral_for("oveja", "m") == 0, "sin el padre cabe un macho nuevo aunque estén los hijos")

## Lugar libre para un edificio, lo más cerca posible de `near`.
func build_spot(type: String, near: Vector2i) -> Vector2i:
	var best := Vector2i(-1, -1)
	for y in range(-14, 15):
		for x in range(-14, 15):
			var c := near + Vector2i(x, y)
			if Game.builds.why_not_place(type, c) == "" and (best.x < 0 or Vector2(c - near).length() < Vector2(best - near).length()): best = c
	return best

func rich() -> void:
	Game.money = 1000000
	Game.inventory.add("madera", 900)

func test_builds() -> void:
	var b := Game.builds
	for id: String in Data.parcels: Game.land.owned[id] = true
	var c := pen()
	var spot := build_spot("granero", c + Vector2i(0, 9))
	ok(spot.x >= 0, "hay lugar para el granero")
	Game.money = 300
	ok(not b.place("granero", spot) and Game.money == 300 and b.list.is_empty() and "madera" in b.why_not_pay(Data.buildings["granero"]["levels"][0]), "sin recursos no se construye")
	rich()
	var m := Game.money
	ok(b.place("granero", spot) and Game.money == m - 600 and Game.inventory.count("madera") == 850, "construir cobra dinero y materiales")
	var t: Vector2i = b.rect(0).position
	ok(b.is_solid(t) and Game.world.is_solid(t) and not Game.farm.can_till(t) and not Game.land.can_edit_path(t), "ocupa su lugar")
	ok(not b.place("granero", spot) and b.why_not_place("silo", spot) != "" and Game.herd.why_not_place(spot) != "", "nada se encima")
	ok(b.store.capacity() == 0 and not b.upgrade(0), "en obra no sirve ni se mejora")
	hours(19)
	ok(not b.works(0), "la obra tarda")
	hours(1)
	ok(b.works(0) and b.store.capacity() == 24, "obra terminada")
	# guardar y sacar
	Game.inventory.add("tomate", 150, 2)
	var seeds := Game.inventory.count("semilla_trigo")
	BuildSystem.transfer_all(Game.inventory, b.store, true)
	ok(b.store.count("tomate", 2) == 150 and Game.inventory.count("tomate") == 0 and Game.inventory.count("semilla_trigo") == seeds, "guardar cosechas conserva calidad y deja semillas")
	ok(b.material("madera") == 850, "los materiales del granero cuentan para construir")
	ok(b.upgrade(0) and b.material("madera") == 770 and b.store.capacity() == 24, "mejorar paga desde el granero y sigue funcionando")
	hours(20)
	ok(b.store.capacity() == 48, "nivel 2")
	for i in 2000:
		if b.store.stacks.size() >= 30: break
		b.store.stacks.append({"id": "papa", "q": 0, "n": 99})
	ok(b.why_not_remove(0) != "" and not b.remove(0), "no se quita un granero lleno")
	b.store.stacks.clear()
	b.store.add("papa", 5)
	while Game.inventory.stacks.size() < Game.inventory.capacity(): Game.inventory.stacks.append({"id": "maiz", "q": 0, "n": 99})
	ok(not BuildSystem.transfer(b.store, Game.inventory, 0) and b.store.count("papa") == 5, "mochila llena no pierde nada")
	Game.inventory.stacks.clear()
	BuildSystem.transfer_all(b.store, Game.inventory, false)
	ok(Game.inventory.count("papa") == 5 and b.store.stacks.is_empty(), "sacar todo")
	var back := b.refund(0)
	ok(back == 65 and b.remove(0) and Game.inventory.count("madera") == 65 and not Game.world.is_solid(t) and b.list[0] == null, "quitar devuelve la mitad del material")
	hours(2)

func test_build_help() -> void:
	var b := Game.builds
	for id: String in Data.parcels: Game.land.owned[id] = true
	rich()
	var c := pen()
	couple("gallina")
	var hen := Game.herd.members(0)[0]
	hen.age = 400
	var rate := Game.herd.output_rate(hen)
	var room := Game.herd.room(0)
	for type: String in ["gallinero", "silo", "pozo"]:
		var spot := build_spot(type, c)
		ok(b.place(type, spot), "poner " + type)
	ok(Game.herd.room(0) == room, "en obra no ayuda")
	hours(12)
	ok(b.served(0) == ([0] as Array[int]) and Game.herd.room(0) == room + 6 and Game.herd.output_rate(hen) > rate * 1.05, "el gallinero amplía y mejora")
	ok(Game.herd.capacity(0, "vaca") == 18, "el corral cuenta por sus animales")
	Game.herd.corrals[0]["food"] = 0.0
	Game.herd.corrals[0]["water"] = 0.0
	Game.inventory.add("pienso", 40)
	ok(b.add_feed(1, "pienso") == 40 and b.list[1]["feed"] == 200.0, "llenar el silo")
	hours(1)
	ok(Game.herd.corrals[0]["food"] > 75.0 and b.list[1]["feed"] <= 125.0 and Game.herd.corrals[0]["water"] > 75.0, "silo y bomba llenan solos: %s" % [Game.herd.corrals[0]])
	# mover lejos deja de ayudar; guardar y cargar conserva todo
	Game.running = true
	b.set_fence(free_tile(), true)
	Game.save_game()
	var before := var_to_str(b.to_save())
	Game.new_game()
	ok(b.list.size() == 1 and b.of_kind("scare").size() == 1 and b.fences.is_empty(), "partida nueva: solo el espantapájaros")
	ok(Game.load_game() and var_to_str(b.to_save()) == before and Game.herd.capacity(0) == 18, "se guardan los edificios")
	Game.running = false
	b.remove(0)
	ok(Game.herd.capacity(0) == 12, "sin gallinero vuelve al espacio normal")
	ok(not Game.land.sell(Game.land.parcel_at(b.rect(1).position)), "no se vende suelo con edificios")
	# un establo no sirve a gallinas
	ok(b.reach("establo", 1, Game.herd.rect(0).grow(2)).is_empty(), "cada refugio con su especie")

func test_fences() -> void:
	var b := Game.builds
	var t := free_tile()
	Game.inventory.remove("madera", Game.inventory.count("madera"))
	ok(not b.set_fence(t, true) and "madera" in b.why_not_fence(t), "sin madera no hay cerca")
	Game.inventory.add("madera", 2)
	ok(b.set_fence(t, true) and Game.inventory.count("madera") == 1 and Game.world.is_solid(t) and not Game.farm.can_till(t), "la cerca gasta y estorba")
	b.toggle_gate(t)
	ok(b.fences[t] and not Game.world.is_solid(t), "por la puerta se pasa")
	Game.player_tile = Vector2(t) + Vector2(0.5, 0.5)
	b.toggle_gate(t)
	ok(b.fences[t], "no se cierra encima del jugador")
	Game.player_tile = Vector2.ZERO
	ok(b.set_fence(t, false) and Game.inventory.count("madera") == 2 and Game.farm.can_till(t), "quitar devuelve la madera")
	ok(b.why_not_fence(Vector2i(20, 20)) != "", "no en terreno ajeno")
	Game.tools.equip("cerca")
	Game.tools.begin_stroke(t)
	ok(Game.tools.use(t, Vector2i(1, 0))["ok"] and b.fences.has(t), "herramienta pone")
	Game.tools.begin_stroke(t)
	ok(Game.tools.use(t, Vector2i(1, 0))["ok"] and not b.fences.has(t), "herramienta quita")

func test_dev() -> void:
	Settings.dev = true
	Settings.infinite = true
	ok(Game.money == Game.PLENTY and Game.land.buy("p_vecina") and Game.pay(5000) and Game.money == Game.PLENTY, "dinero infinito no se gasta")
	Game.running = true
	ok(DevTools.keep_copy(), "copia de la partida")
	Settings.infinite = false
	ok(Game.money == 300, "al apagarlo vuelve el dinero de verdad")
	pen()
	for s: String in ["gallina"]: ok(DevTools.couple(s), "pareja de prueba")
	DevTools.animals_ready()
	ok(Game.herd.animals.values().any(func(a: Animal) -> bool: return a.ready), "animales listos")
	var t := free_tile()
	Game.farm.till(t)
	Game.farm.plant(t, "trigo")
	DevTools.tend()
	ok(DevTools.ripen() == 1 and Game.farm.get_tile(t).is_ripe(), "madurar")
	DevTools.next_season()
	ok(Game.clock.season() == 1 and Game.clock.hour() == 8, "siguiente estación: %s %d:00" % [Game.clock.season_name(), Game.clock.hour()])
	DevTools.to_auction()
	ok(Game.auction.is_open(), "ir a la subasta")
	for f: Callable in [DevTools.new_orders, DevTools.full_trust, DevTools.max_tools, DevTools.seeds, DevTools.all_land, DevTools.skip_quest, DevTools.weather.bind("lluvia")]: f.call()
	ok(Game.deals.offers.size() == 5 and Game.tools.level("azadon") == 3 and Game.land.owned.size() == Data.parcels.size() and Game.quests.index >= 1, "atajos")
	Game.deals.accept(Game.deals.offers[0])
	DevTools.fill_orders()
	ok(Game.deals.can_finish(Game.deals.active[0]), "dame lo que piden")
	Game.save_game()
	ok(DevTools.restore_copy() and Game.load_game() and Game.money == 300 and Game.clock.day() == 0, "volver a la partida de antes")
	Game.running = false
	Settings.dev = false
	DirAccess.remove_absolute(Game.save_path + DevTools.COPY)

func test_bar() -> void:
	var bar := Game.tools.bar
	ok(bar == (["azadon", "regadera", "hoz", "hacha", "semilla_trigo", "semilla_zanahoria"] as Array[String]), "barra inicial %s" % [bar])
	Game.inventory.remove("semilla_trigo", 12)
	ok(not "semilla_trigo" in bar and "semilla_zanahoria" in bar, "lo agotado cede su cuadro")
	for id in ToolSystem.TOOLS: Game.tools.equip(id)
	ok(bar.size() == 6 and not "" in bar and "mano" in bar and "pala" in bar, "siempre 6 cuadros %s" % [bar])

func test_paths() -> void:
	var from := Game.world.gateway(WorldMap.Area.TOWN)
	var n := 0
	for i in Data.structures.size():
		var s: Array = Data.structures[i]
		if s.size() < 5 or s[1] < 200: continue
		n += 1
		var half := float(Data.structure_types[s[0]]["size"]) * 0.5
		var path := PathFinder.find(from, Vector2(s[1] + half, s[2] + half), half + 1.2)
		ok(not path.is_empty(), "hay ruta a " + str(s[4]))
	ok(n >= 10, "locales en el pueblo: %d" % n)
	var t := Time.get_ticks_usec()
	ok(PathFinder.find(Game.player_tile, Vector2(111, 190), 0.3).is_empty(), "sin ruta al centro del lago")
	print("  ruta imposible: %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))

func test_chop_and_regrow() -> void:
	var t := Vector2i(-1, -1)
	for y in range(118, 126):
		for x in range(130, 152):
			if t.x < 0 and Game.world.object_at(Vector2i(x, y)) == "forest": t = Vector2i(x, y)
	ok(t.x >= 0, "hay árboles en el bosque")
	Game.tools.equip("hacha")
	for i in 4: Game.tools.use(t, Vector2i(1, 0))
	ok(Game.world.object_at(t) == "" and Game.inventory.count("madera") >= 4 and not Game.world.is_solid(t), "talar da madera y libera el paso")
	hours(24 * 15)
	ok(Game.world.object_at(t) == "forest", "el árbol vuelve a crecer")
	# También si el bosque ya es tuyo: esa es su gracia. En otra tierra propia no.
	Game.land.buy("p_bosque", 0)
	for i in 4: Game.tools.use(t, Vector2i(1, 0))
	ok(Game.world.object_at(t) == "", "talar en el bosque propio")
	hours(24 * 15)
	ok(Game.world.object_at(t) == "forest", "el bosque propio da madera siempre")
	Game.land.owned.erase("p_bosque")
	Game.land.owned["p_vecina"] = true
	var u := Vector2i(-1, -1)
	for q: Vector2i in Game.land.tiles_of("p_vecina"): if Game.world.object_at(q) == "oak": u = q
	ok(u.x > 0, "hay un roble en La Milpa")
	Game.world.remove_object(u)
	hours(24 * 15)
	ok(Game.world.object_at(u) == "", "lo limpiado en otra tierra propia se queda limpio")

func test_market() -> void:
	var p := Game.market.price("trigo")
	Game.inventory.add("trigo", 90)
	var money := Game.money
	var q := Game.market.quote("tomas", "trigo", 60)
	ok(q < Game.market.quote("tomas", "trigo", 1) * 60, "vender mucho abarata cada unidad")
	ok(Game.market.sell("tomas", "trigo", 60) == q and Game.money == money + q and Game.inventory.count("trigo") == 30, "venta exacta")
	ok(Game.market.price("trigo") < p * 0.75, "el precio cae")
	ok(Game.market.sell("tomas", "trigo", 999) == 0, "no se vende lo que no se tiene")
	ok(Game.market.quote("bruno", "tomate", 5) == 0, "el molinero no compra tomate")
	var low := Game.market.price("trigo")
	Game.market.event = ""
	hours(24 * 6)
	Game.market.event = ""
	ok(Game.market.price("trigo") > low * 1.1, "el precio se recupera")
	ok(Game.market.history["trigo"].size() == 7, "historial diario")
	Game.market.event = "sequia"
	var dry := Game.market.price("trigo")
	Game.market.event = ""
	ok(dry > Game.market.price("trigo"), "la sequía encarece")
	hours(24 * 60)
	for id in Game.market.goods():
		var r := Game.market.price(id) / float(Data.items[id]["price"])
		ok(r > 0.29 and r < 3.01 and is_finite(r), "precio estable de %s: %.2f" % [id, r])
	Game.money = 0
	ok(not Game.market.buy("semilla_maiz", 1) and Game.money == 0, "no se compra sin dinero")
	ok(not Game.market.buy("semilla_maiz", -5), "cantidades negativas rechazadas")

func test_no_buy_sell_loop() -> void:
	for id: String in Data.npcs:
		for s: String in Data.npcs[id].get("sells", []):
			for other: String in Data.npcs: ok(Game.market.quote(other, s, 1) < Game.market.buy_price(s), "reventa infinita de " + s)

func test_inventory() -> void:
	Game.inventory.stacks.clear()
	ok(Game.inventory.add("trigo", 99 * 24 + 5) == 5, "devuelve lo que no cabe")
	ok(Game.inventory.add("papa", 1) == 1, "llena")
	ok(not Game.inventory.remove("trigo", 99999) and Game.inventory.count("trigo") == 99 * 24, "retiro todo o nada")
	ok(Game.inventory.remove("trigo", 150) and Game.inventory.count("trigo") == 99 * 24 - 150, "retiro entre pilas")

func test_land() -> void:
	var t := Game.land.rect("p_vecina").get_center()
	ok(not Game.farm.can_till(t), "ajeno no se ara")
	Game.money = 10
	ok(not Game.land.buy("p_vecina"), "sin dinero no se compra")
	Game.money = 100000
	var c := Game.land.price("p_vecina")
	ok(Game.land.buy("p_vecina") and Game.money == 100000 - c and Game.land.is_owned(t), "comprar")
	ok(not Game.land.buy("p_vecina"), "no se compra dos veces")
	ok(Game.land.sale_value("p_vecina") < c, "revender pierde dinero")
	var tilled := 0
	for x in 6: tilled += int(Game.farm.till(t + Vector2i(x - 3, 0)))
	ok(tilled > 0 and Game.land.sell("p_vecina") and Game.farm.tiles.is_empty(), "vender limpia lo sembrado")
	ok(not Game.land.sell("p_hogar"), "no se vende el único terreno")
	for id: String in Data.parcels: print("  ", id, " $", Game.land.price(id))

func test_save() -> void:
	var t := free_tile()
	Game.farm.till(t)
	Game.farm.plant(t, "trigo")
	Game.farm.water(t)
	hours(30)
	Game.money = 777
	Game.player_tile = Vector2(140.5, 160.25)
	Game.world.remove_object(Vector2i(141, 122))
	Game.running = true
	ok(Game.save_game() and Game.save_game(), "guardar dos veces")
	var before := _snapshot()
	Game.new_game()
	ok(Game.load_game() and _snapshot() == before, "cargar restaura todo exactamente")
	Game.running = false
	hours(20)
	var a := _snapshot()
	Game.load_game()
	Game.running = false
	hours(20)
	ok(_snapshot() == a, "tras cargar, el azar continúa igual")
	var f := FileAccess.open(Game.save_path, FileAccess.WRITE)
	f.store_string("basura")
	f.close()
	ok(Game.load_game() and Game.money == 777, "archivo dañado: usa el respaldo")
	Game.running = false

func _snapshot() -> String:
	var d := {"money": Game.money, "p": Game.player_tile, "rng": Game.rng.state}
	for k: String in Game.modules: d[k] = Game.modules[k].to_save()
	return var_to_str(d)

func test_quests() -> void:
	for q: Dictionary in Data.quests: Events.deed.emit(q["deed"], int(q["n"]))
	ok(Game.quests.current().is_empty(), "las misiones terminan")
	Events.deed.emit("till", 1)

## Un jugador promedio debe poder prosperar: simula 12 días cuidando 24 casillas.
func test_balance() -> void:
	var r := Game.land.rect("p_hogar")
	var plot: Array[Vector2i] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if plot.size() < 24 and Game.farm.till(Vector2i(x, y)): plot.append(Vector2i(x, y))
	for day in 12:
		for t in plot:
			var ft := Game.farm.get_tile(t)
			if ft.is_dead(): Game.farm.remove_crop(t)
			if ft.is_ripe():
				var h := Game.farm.harvest(t)
				Game.inventory.add(h["item"], h["amount"], h["quality"])
			if ft.crop == "":
				var s := "zanahoria" if Game.clock.season() == 0 else "girasol"
				if Game.inventory.count("semilla_" + s) == 0: Game.market.buy("semilla_" + s, 5)
				if Game.inventory.remove("semilla_" + s, 1): Game.farm.plant(t, s)
			Game.farm.water(t)
			Game.farm.weed(t)
		for s in Game.inventory.stacks.duplicate():
			var k := Game.market.affordable("tomas", s["id"], s["n"], s["q"])
			if Game.market.multiplier("tomas", s["id"]) > 0 and k > 0: Game.market.sell("tomas", s["id"], k, s["q"])
		hours(24)
	print("  dinero tras 12 días: $", Game.money)
	ok(Game.money > 700 and Game.money < 20000, "economía equilibrada: %d" % Game.money)

func tractor() -> MachineSystem:
	rich()
	var m := Game.machines
	m.buy("tractor")
	return m

## Un cuadro de n x n casillas propias, limpias y arables.
func field(n: int) -> Vector2i:
	Game.land.buy("p_pradera", 0)
	Game.land.owned["p_pradera"] = true
	var all := Game.land.rect("p_pradera")
	Game.farm.tiles.clear()
	for y in range(all.position.y, all.end.y - n):
		for x in range(all.position.x, all.end.x - n):
			var good := true
			for k in n * n:
				var t := Vector2i(x + k % n, y + k / n)
				if t == Game.land.sign_tile("p_pradera") or not Game.world.is_arable(t) or Game.world.structure_at.has(t) or (Game.world.is_solid(t) and Game.world.natural_object(t) == ""):
					good = false
					break
			if not good: continue
			for k in n * n:
				var t := Vector2i(x + k % n, y + k / n)
				if Game.world.natural_object(t) != "": Game.world.remove_object(t)
				Game.land.path_edits[t] = false
			return Vector2i(x, y)
	ok(false, "no hay campo de %d" % n)
	return Vector2i.ZERO

func test_tractor_works_the_land() -> void:
	var m := tractor()
	ok(m.level == 1 and m.fuel == m.tank() and m.at != Vector2.ZERO and Game.world.is_solid(m.tile()), "tractor comprado y estacionado")
	ok(m.why_not_buy("arado") == "" and m.buy("arado") and m.hitched == "arado", "arado enganchado")
	ok(not m.buy("arado"), "un solo arado")
	var f := field(12)
	m.enter()
	ok(not Game.world.is_solid(m.tile()), "manejando no estorba")
	m.working = true
	for x in 9: m.moved(Vector2(f) + Vector2(x + 0.5, 1.5), Vector2(f) + Vector2(x + 1.5, 1.5))
	# El jugador mira a la derecha en casillas.
	Game.player_facing = 1
	m._last = Vector2i.ZERO
	for x in 9: m.moved(Vector2(f) + Vector2(x + 0.5, 1.5), Vector2(f) + Vector2(x + 1.5, 1.5))
	var tilled := 0
	for y in 3:
		for x in range(1, 10): tilled += int(Game.farm.tiles.has(f + Vector2i(x, y)))
	ok(tilled == 27, "franja de 3 arada: %d" % tilled)
	ok(m.fuel < m.tank() and m.wear > 0.0, "gasta diésel y se desgasta")
	for t: Vector2i in Game.farm.tiles.keys(): ok(Game.land.is_owned(t), "solo ara terreno propio")
	# sembrar
	Game.inventory.stacks.clear()
	Game.inventory.add("semilla_trigo", 20)
	ok(m.buy("sembradora") and m.hitched == "arado", "comprar otro no cambia el enganche")
	m.hitch("sembradora")
	m.working = true
	for x in range(1, 10): m.work(f + Vector2i(x, 1), Vector2i(1, 0))
	var planted := 0
	for t: Vector2i in Game.farm.tiles: planted += int(Game.farm.tiles[t].crop == "trigo")
	ok(planted == 20 and Game.inventory.count("semilla_trigo") == 0 and not m.working, "siembra lo que hay y se detiene: %d" % planted)
	# regar
	m.buy("pipa")
	m.hitch("pipa")
	m.water = 5
	m.working = true
	for t: Vector2i in Game.farm.tiles: Game.farm.tiles[t].water = 0.0
	for x in range(1, 10): m.work(f + Vector2i(x, 1), Vector2i(1, 0))
	ok(m.water == 0 and not m.working, "la pipa se vacía")
	# maleza y fertilizante
	var one := f + Vector2i(1, 1)
	m.buy("cultivadora")
	m.hitch("cultivadora")
	Game.farm.tiles[one].weeds = 0.8
	ok(m.work(one, Vector2i(1, 0)) >= 1 and Game.farm.tiles[one].weeds == 0.0, "cultivadora")
	m.buy("fertilizadora")
	m.hitch("fertilizadora")
	Game.inventory.add("fertilizante", 1)
	for t: Vector2i in Game.farm.tiles: Game.farm.tiles[t].fertility = 0.3
	m.work(one, Vector2i(1, 0))
	ok(Game.farm.tiles[one].fertility > 0.3 and Game.inventory.count("fertilizante") == 0 and m.bag_left == 1, "un saco para cuatro: quedan %d" % m.bag_left)
	# cosechar
	m.buy("cosechadora")
	m.hitch("cosechadora")
	for t: Vector2i in Game.farm.tiles:
		if Game.farm.tiles[t].crop != "": Game.farm.tiles[t].growth = 1.0
	ok(m.work(one, Vector2i(1, 0)) == 3 and Game.inventory.count("trigo") > 0, "cosechadora")
	# remolque
	var cap := Game.inventory.capacity()
	m.buy("remolque")
	m.hitch("remolque")
	ok(Game.inventory.capacity() == cap + 24, "remolque da espacio")
	for i in cap + 1: Game.inventory.stacks.append({"id": "trigo", "n": 1, "q": 0})
	ok(not m.hitch(""), "no se suelta cargado")
	Game.inventory.stacks.clear()
	ok(m.hitch(""), "vacío sí se suelta")

func test_tractor_care() -> void:
	var m := tractor()
	m.buy("arado")
	var f := field(6)
	m.fuel = 0.0
	ok(m.work(f + Vector2i(2, 2), Vector2i(1, 0)) == 0 and m.speed() == 2.0, "sin diésel no trabaja")
	Game.inventory.add("diesel", 2)
	ok(m.add_fuel() and m.fuel == 25.0 and Game.inventory.count("diesel") == 1, "echar diésel")
	m.wear = 1.0
	ok(m.work(f + Vector2i(2, 2), Vector2i(1, 0)) == 0, "descompuesto no trabaja")
	var cost := m.repair_cost()
	var had := Game.money
	ok(cost > 0 and m.repair() and Game.money == had - cost and m.wear == 0.0, "reparar cuesta")
	ok(m.buy("tractor") and m.buy("tractor") and not m.buy("tractor") and m.level == 3, "tres niveles")
	ok(m.strip(Vector2i(5, 5), Vector2i(1, 0)).size() == 5, "franja de cinco")
	# diagonal sin huecos
	var seen := {}
	for i in 6: for q in m.strip(Vector2i(i, i), Vector2i(1, 1)): seen[q] = true
	for i in range(1, 5): ok(seen.has(Vector2i(i, i)) and seen.has(Vector2i(i + 1, i)), "diagonal rellena")
	m.wear = 0.5
	m.driving = false
	var at := build_spot("taller", Iso.cell(Game.player_tile))
	Game.inventory.add("madera", 200)
	ok(Game.builds.place("taller", at), "taller " + Game.builds.why_not_place("taller", at))
	hours(17)
	m.at = Vector2(at) + Vector2(3.5, 1.5)
	hours(5)
	ok(m.wear < 0.45, "el taller repara: %.2f" % m.wear)
	var d := m.to_save()
	m.new_game()
	ok(m.level == 0, "partida nueva sin tractor")
	m.from_save(d)
	ok(m.level == 3 and "arado" in m.owned and m.hitched == "arado" and not m.driving, "guardar tractor")
	m.from_save({})
	ok(m.level == 0, "partida vieja sin máquinas")

func test_sprinkler_and_greenhouse() -> void:
	rich()
	Game.inventory.add("madera", 500)
	var f := field(14)
	for y in range(1, 13):
		for x in range(1, 13): Game.farm.till(f + Vector2i(x, y))
	var mid := f + Vector2i(6, 6)
	ok(Game.builds.place("aspersor", mid), "aspersor entre cultivos: " + Game.builds.why_not_place("aspersor", mid))
	ok(not Game.farm.tiles.has(mid), "ocupa su casilla")
	hours(4)
	for t: Vector2i in Game.farm.tiles: Game.farm.tiles[t].water = 0.1
	Game.weather.today = "soleado"
	Game.builds.on_hour(12)
	ok(Game.farm.tiles[mid + Vector2i(2, 2)].water > 0.5 and Game.farm.tiles[mid + Vector2i(3, 0)].water < 0.2, "riega solo lo cercano")
	var g := f + Vector2i(3, 3)
	ok(Game.builds.place("invernadero", g), "invernadero sobre el campo: " + Game.builds.why_not_place("invernadero", g))
	g = Game.builds.rect(1).position
	ok(Game.farm.tiles.has(g + Vector2i(2, 2)) and not Game.builds.under_glass(g), "en obra no protege, y respeta lo arado")
	ok(Game.builds.why_not_place("invernadero", g + Vector2i(2, 2)) != "", "no se enciman")
	hours(25)
	ok(Game.builds.under_glass(g) and not Game.world.is_solid(g), "terminado y se puede entrar")
	var bad := ""
	for c: String in Data.crops:
		if not float(Game.clock.season()) in Data.crops[c]["seasons"]: bad = c
	ok(bad != "" and Game.farm.in_season(g, bad) and not Game.farm.in_season(f + Vector2i(12, 12), bad), "dentro siempre es temporada")
	var door := Game.builds.glass_door(Game.builds.glass_at[g])
	ok(not Game.builds.glass_wall(door, door + Vector2i(0, 1)) and Game.builds.glass_wall(g, g - Vector2i(1, 0)) and Game.builds.glass_wall(g - Vector2i(0, 1), g), "solo se entra por la puerta")
	var way := PathFinder.find(Vector2(g) + Vector2(-0.5, 1.5), Vector2(g) + Vector2(0.5, 1.5), 0.3)
	ok(way.size() > 3, "el camino rodea hasta la puerta: %d" % way.size())
	ok(Game.farm.till(g + Vector2i(1, 1)) or Game.farm.tiles.has(g + Vector2i(1, 1)), "se ara dentro")

func test_factories() -> void:
	rich()
	var seen := {}
	for r: String in Data.recipes:
		var d: Dictionary = Data.recipes[r]
		var cost := 0.0
		for use: Array in d["use"]:
			for id: String in Factory.options(use): ok(Data.items.has(id), "ingrediente " + id)
			cost += float(Data.items[Factory.options(use)[0]]["price"]) * float(use[1])
		ok(float(Data.items[d["out"][0]]["price"]) * float(d["out"][1]) > cost * 1.1, "%s vale más que sus ingredientes" % r)
		ok(Data.buildings[d["in"]]["kind"] == "factory" and int(d.get("level", 1)) <= Data.buildings[d["in"]]["levels"].size(), "edificio de " + r)
		seen[d["in"]] = true
	for b: String in Data.buildings: if Data.buildings[b]["kind"] == "factory": ok(seen.has(b), "recetas en " + b)
	var at := build_spot("molino", Iso.cell(Game.player_tile))
	ok(Game.builds.place("molino", at), "molino")
	hours(15)
	ok(Game.builds.works(0), "molino listo")
	Game.inventory.stacks.clear()
	ok(Factory.possible(0, "harina") == 0 and Factory.order(0, "harina", 1) == 0, "sin trigo no muele")
	Game.inventory.add("trigo", 6, 2)
	Game.inventory.add("trigo", 3, 0)
	Game.inventory.add("girasol", 9)
	ok(Factory.possible(0, "harina") == 3 and Factory.possible(0, "aceite") == 0, "tandas posibles; aceite pide nivel 2")
	ok(Factory.order(0, "harina", 2) == 2 and Game.inventory.count("trigo") == 3 and Game.inventory.count("trigo", 0) == 0, "gasta primero lo sencillo")
	ok(Factory.busy(Game.builds.list[0]) and Game.builds.why_not_remove(0) != "", "trabajando no se quita")
	hours(1)
	ok(Factory.ready_count(Game.builds.list[0]) == 2, "una tanda por hora")
	hours(1)
	ok(Factory.ready_count(Game.builds.list[0]) == 4 and not Factory.busy(Game.builds.list[0]), "terminó")
	ok(Factory.collect(0) == 4 and Game.inventory.count("harina", 1) == 4, "calidad media")
	ok(Factory.can_make("harina") and not Factory.can_make("queso") and "harina" in Game.deals.wanted("bruno"), "piden lo que puedes fabricar")
	# con granero: se guarda solo y se repite
	Game.inventory.add("madera", 300)
	ok(Game.builds.place("granero", build_spot("granero", Iso.cell(Game.player_tile))), "granero")
	hours(21)
	Game.builds.store.add("trigo", 7)
	Game.inventory.stacks.clear()
	Game.inventory.add("trigo", 30)
	Game.builds.list[0]["auto"] = "harina"
	hours(6)
	ok(Game.builds.store.count("harina") == 4 and Game.builds.store.count("trigo") == 1, "repetir usa solo el granero: %d" % Game.builds.store.count("harina"))
	ok(Game.inventory.count("trigo") == 30, "no toca la mochila")
	var save := Game.builds.to_save()
	Game.builds.from_save(save)
	ok(Game.builds.list[0]["auto"] == "harina", "guardar fábrica")
	# partida vieja sin campos nuevos
	Game.builds.list[0].erase("jobs"); Game.builds.list[0].erase("out"); Game.builds.list[0].erase("auto")
	hours(2)
	ok(not Factory.busy(Game.builds.list[0]), "fábrica sin datos no falla")
	# mermelada mezcla frutas
	Game.builds.list[0]["type"] = "fabrica"
	Game.inventory.add("fresa", 2)
	Game.inventory.add("durazno", 2)
	ok(Factory.order(0, "mermelada", 1) == 1 and Game.inventory.count("fresa") == 0 and Game.inventory.count("durazno") == 0, "mezcla de frutas")

func test_old_market_gets_new_goods() -> void:
	var d := Game.market.to_save().duplicate(true)
	for k: String in ["supply", "demand", "history"]: d[k].erase("queso")
	Game.market.from_save(d)
	ok(Game.market.price("queso") > 10.0, "producto nuevo en partida vieja")

func test_progress() -> void:
	var p := Game.progress
	ok(p.level() == 1 and p.points() == 0 and p.why_not_learn("cosecha") == "Sin puntos", "se empieza en nivel 1")
	Events.deed.emit("harvest", 10)
	ok(p.xp["agricultura"] == 50.0 and p.xp["comercio"] == 0.0 and p.branch_level("agricultura") == 1, "cosechar da experiencia de agricultura")
	Events.deed.emit("harvest", 200)
	ok(p.branch_level("agricultura") > 3 and p.level() > 3 and p.points() == p.level() - 1, "sube de nivel: %d" % p.level())
	for i in range(1, ProgressSystem.MAX_LEVEL): ok(ProgressSystem.level_need(i + 1) > ProgressSystem.level_need(i), "cada nivel pide más")
	var had := p.points()
	ok(p.learn("cosecha") and p.points() == had - 1 and is_equal_approx(p.bonus("cosecha"), 0.08), "aprender gasta un punto")
	ok(not p.learn("venta") or p.branch_level("comercio") >= 1, "venta")
	ok(p.why_not_learn("compra").begins_with("Comercio nivel"), "pide nivel de la especialidad")
	Game.money = 100000
	ok(p.forget() and p.points() == had and Game.money < 100000, "repartir de nuevo")
	# efectos
	for b: String in Data.skills: p.xp[b] = 999999.0
	p._measure()
	ok(p.level() == ProgressSystem.MAX_LEVEL and p.branch_level("industria") == ProgressSystem.MAX_BRANCH, "tope de nivel")
	var cost := {"money": 0, "madera": 100}
	var before := {"venta": Game.market.quote("tomas", "trigo", 10), "obra": Game.builds.work_hours("granero"), "madera": Game.builds.wood(cost), "compra": Game.market.buy_price("semilla_uva"), "pedidos": Game.deals.max_active(), "riego": Game.builds.watered(Rect2i(0, 0, 1, 1), 2).size.x}
	for s: String in p._where: while p.learn(s): pass
	ok(p.points() == 0, "los puntos no alcanzan para todo")
	for s: String in p._where: p.ranks[s] = p.max_rank(s)
	ok(Game.market.quote("tomas", "trigo", 10) > before["venta"], "vende más caro")
	ok(Game.builds.work_hours("granero") < before["obra"] and Game.builds.wood(cost) < before["madera"], "obras más rápidas y baratas")
	ok(Game.market.buy_price("semilla_uva") < before["compra"], "compra más barato")
	ok(Game.deals.max_active() == before["pedidos"] + 3, "más pedidos")
	ok(Game.builds.watered(Rect2i(0, 0, 1, 1), 2).size.x == before["riego"] + 4, "aspersor más amplio")
	for s: String in p._where:
		ok(p.describe(s, 2).length() > 5 and not "%" in p.describe(s, 2).replace("% ", "").replace("%%", "%").trim_suffix("%"), "texto de " + s)
		ok(Art.has("icon_" + str(Data.skills[p._where[s]]["icon"])), "icono")
	# comprar y vender lo mismo nunca da ganancia
	for id in Game.market.goods():
		for npc: String in Data.npcs:
			if id in Data.npcs[npc].get("sells", []): ok(Game.market.quote(npc, id, 1) <= Game.market.buy_price(id), "sin ganancia fácil " + id)
	var d := p.to_save().duplicate(true)
	p.from_save({})
	ok(p.level() == 1, "partida vieja empieza en 1")
	p.from_save(d)
	ok(p.level() == ProgressSystem.MAX_LEVEL and p.rank("cosecha") == 3, "guardar progreso")

func test_mood_and_horse() -> void:
	pen()
	var c := couple("caballo")
	var h := c[0]
	h.mood = 0.2
	var slow := h.ride_speed()
	feed_all()
	ok(Game.herd.pet(h) and not Game.herd.pet(h) and h.mood > 0.3, "una caricia al día")
	for k in 4:
		feed_all()
		hours(12)
	ok(h.mood > 0.45 and h.ride_speed() > slow, "bien cuidado se alegra: %.2f" % h.mood)
	Game.herd.corrals[0]["food"] = 0.0
	Game.herd.corrals[0]["water"] = 0.0
	var glad := h.mood
	h.fed = 0.0
	hours(10)
	ok(h.mood < glad, "con hambre se entristece")
	h.health = 1.0; h.sick = false; h.fed = 1.0
	ok(Game.herd.ride(h) and Game.mounted() and Game.herd.mount() == h, "montar")
	ok(not Game.herd.ride(c[1]), "uno a la vez")
	Game.herd.animals.erase(h.id)
	ok(not Game.mounted(), "si el caballo ya no está, va a pie")
	Game.herd.dismount()
	h.age = 5
	ok(not h.can_ride(), "un potro no se monta")
	var d := h.to_dict()
	d.erase("mood"); d.erase("petted")
	ok(Animal.from_dict(d).mood == 0.6, "animal de partida vieja")

func test_new_species() -> void:
	for id: String in Data.animals:
		var a: Dictionary = Data.animals[id]
		ok(a["breeds"].size() == 3 and Sfx._streams.has(id), "raza y voz de " + id)
		for l: String in a["likes"]: ok(Feed.is_crop(l), "favorito " + l)
		if a.has("product"): ok(Data.items.has(a["product"]) and Game.market.goods().has(a["product"]), "producto de " + id)
		var housed := false
		for b: Dictionary in Data.buildings.values(): housed = housed or id in b.get("species", [])
		ok(housed, "refugio para " + id)
	pen()
	var c := couple("cabra")
	for k: String in c[0].genes: c[0].genes[k] = [0.5, 0.5]
	for d in 3:
		feed_all()
		hours(24)
		c[0].sick = false
	ok(c[0].ready and Game.herd.collect(c[0])["item"] == "leche_cabra", "la cabra da leche")
	for i in 3: for coat: String in ["s", "se", "e", "ne", "n"]: for f in 3: ok(Art.has("monta_%d_%s_%d" % [i, coat, f]), "sprite de monta")

func test_lazy_hours_match() -> void:
	var f := field(8)
	for y in 8:
		for x in 8:
			Game.farm.till(f + Vector2i(x, y))
			Game.farm.plant(f + Vector2i(x, y), "trigo")
			Game.farm.water(f + Vector2i(x, y))
	Game.farm.lazy = true
	Game.farm.on_hour(1)
	var t := f + Vector2i(3, 3)
	ok(Game.farm.tiles[t].growth == 0.0, "la hora queda pendiente")
	Game.farm.work(10)
	Game.farm.on_hour(2)
	Game.farm.to_save()
	Game.farm.lazy = false
	var done := 0
	for q: Vector2i in Game.farm.tiles: done += int(Game.farm.tiles[q].hours == 2)
	ok(done == 64, "nadie pierde ni repite horas: %d" % done)

func test_background_save() -> void:
	Game.running = true
	Game.money = 4321
	ok(Game.save_game(true), "guardar en segundo plano")
	Game.money = 1
	ok(Game.save_game(true), "dos seguidos no chocan")
	Game.money = 77
	ok(Game.load_game() and Game.money == 1, "se lee el último guardado")
	Game.running = false

func test_story() -> void:
	var s := Game.story
	Game.running = true
	ok(s.house == 0 and not s.repair(), "sin madera no se repara")
	Game.inventory.add("madera", 20)
	ok(s.repair() and s.house == 1 and s.chapter == 1 and Game.inventory.count("madera") == 0, "reparar cobra y avanza")
	Events.deed.emit("harvest", 40)
	ok(s.chapter == 2, "cosechar despierta la tierra")
	var before := Game.land.recovered()
	Game.land.buy("p_vecina", 0)
	ok(Game.land.recovered() == before + 1 and s.chapter == 3, "recuperar una tierra")
	Game.save_game()
	ok(Game.load_game() and s.chapter == 3 and s.house == 1 and s.counts["harvest"] == 40, "guardar la historia")
	s.from_save({})
	ok(s.house == 1 and not s.seen and s.chapter == 0, "una partida vieja conserva la casa y ve la introducción")
	Game.running = false

func test_floors() -> void:
	var t := free_tile()
	Game.world.remove_object(t)
	Game.money = 100
	ok(Game.land.lay_floor(t, "asfalto") == "" and Game.money == 82 and Game.land.floor_at(t) == "asfalto", "asfalto se cobra")
	ok(not Game.farm.can_till(t) and Game.world.is_firm(t), "en el piso no se ara y es firme")
	ok(Game.land.lay_floor(t, "asfalto") != "" and Game.money == 82, "no se cobra dos veces")
	ok(Game.land.lay_floor(t, "ladrillo") == "" and Game.land.floor_at(t) == "ladrillo", "cambiar de piso")
	ok(Game.land.lay_floor(t, "madera") != "", "sin madera no hay piso de madera")
	Game.money = 5
	ok(Game.land.lay_floor(t, "cemento") != "" and Game.land.floor_at(t) == "ladrillo", "sin dinero no cambia")
	ok(Game.land.lay_floor(Vector2i(138, 176), "tierra") != "", "fuera de lo tuyo no")
	Game.running = true
	Game.save_game()
	ok(Game.load_game() and Game.land.floor_at(t) == "ladrillo", "guardar pisos")
	Game.running = false
	ok(Game.land.set_path(t, false) and Game.land.floor_at(t) == "" and not Game.land.floors.has(t), "quitar el piso")

func test_highways() -> void:
	for h: Array in Data.terrain["highways"]:
		var a := Vector2i(h[0][0], h[0][1])
		var b := Vector2i(h[1][0], h[1][1])
		var step := (b - a).sign()
		while a != b:
			if Game.world.area(a) != WorldMap.Area.NONE and not Game.world.feature(a) in [WorldMap.F.ASPHALT, WorldMap.F.PAVE, WorldMap.F.BRIDGE]: ok(false, "carretera cortada en %s" % a)
			a += step
	ok(Game.world.feature(Vector2i(111, 190)) == WorldMap.F.WATER, "hay lago")
