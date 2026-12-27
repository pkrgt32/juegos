extends Node
## Mide lo más pesado de la simulación y de la carga del mundo.
func _ready() -> void:
	Game.save_path = "user://perf.save"
	Game.new_game()
	Game.running = false
	for i in 2000:
		var ft := FarmTile.new()
		ft.plant("trigo")
		Game.farm.tiles[Vector2i(i % 50 + 130, i / 50 + 150)] = ft
	var t := Time.get_ticks_usec()
	for i in 20: Game.farm.on_hour(i)
	print("hora con 2000 cultivos: %.2f ms" % ((Time.get_ticks_usec() - t) / 20000.0))
	Game.farm.tiles.clear()
	for i in 10: Game.herd.corrals.append({"at": Vector2i(134 + i * 7, 180), "gate": Array(HerdSystem.GATE), "food": 50.0, "water": 50.0})
	Game.herd._index_tiles()
	for i in 120: Game.herd._join(Game.herd.random_animal(["gallina", "oveja", "vaca"][i % 3], "h"), i % 10)
	t = Time.get_ticks_usec()
	for i in 20: Game.herd.on_hour(i)
	print("hora con 120 animales: %.2f ms" % ((Time.get_ticks_usec() - t) / 20000.0))
	for i in 25: Game.builds.list.append({"type": ["gallinero", "silo", "pozo", "establo", "granero"][i % 5], "at": Vector2i(134 + i * 3, 188), "level": 3, "left": 0, "feed": 1000.0})
	for i in 300: Game.builds.fences[Vector2i(130 + i % 100, 195 + i / 100)] = false
	Game.builds._index()
	t = Time.get_ticks_usec()
	for i in 20:
		Game.herd.on_hour(i)
		Game.builds.on_hour(i)
	print("hora con 120 animales y 25 edificios: %.2f ms" % ((Time.get_ticks_usec() - t) / 20000.0))
	for i in 12: Game.builds.list.append({"type": ["molino", "lecheria", "fabrica", "hilanderia", "aspersor", "invernadero"][i % 6], "at": Vector2i(134 + i * 7, 200), "level": 1, "left": 0, "feed": 0.0, "auto": ""})
	Game.builds._index()
	for r: Dictionary in Data.recipes.values():
		for use: Array in r["use"]: Game.builds.store.add(Factory.options(use)[0], 900)
	for i in Game.builds.of_kind("factory"): Game.builds.list[i]["auto"] = Factory.recipes(Game.builds.list[i]["type"])[0]
	t = Time.get_ticks_usec()
	for i in 20: Game.builds.on_hour(i)
	print("hora con 37 edificios y fábricas en marcha: %.2f ms" % ((Time.get_ticks_usec() - t) / 20000.0))
	for i in 2000:
		var ft := FarmTile.new()
		ft.plant("trigo")
		Game.farm.tiles[Vector2i(i % 50 + 130, i / 50 + 150)] = ft
	Game.farm.lazy = true
	Game.farm.on_hour(1)
	t = Time.get_ticks_usec()
	Game.farm.work(FarmSystem.PER_FRAME)
	print("cultivos por fotograma: %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	Game.farm.lazy = false
	var w := WorldScene.new()
	add_child(w)
	var total := 0
	var worst := 0
	for i in 30:
		var c := Vector2i(i % 6 + 2, i / 6 + 9)
		w.view._unload_chunk(c) if w.view.chunks.has(c) else null
		t = Time.get_ticks_usec()
		w.view._begin_chunk(c)
		var done := false
		while not done:
			t = Time.get_ticks_usec()
			done = w.view._build_rows(c, WorldView.ROWS_PER_FRAME)
			var d := Time.get_ticks_usec() - t
			total += d
			worst = maxi(worst, d)
	print("cargar un sector: %.2f ms en total, peor fotograma %.2f ms" % [total / 30000.0, worst / 1000.0])
	t = Time.get_ticks_usec()
	Game.running = true
	Game.save_game()
	print("guardar: %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	print("memoria: %.1f MB, nodos: %d" % [OS.get_static_memory_usage() / 1048576.0, get_tree().get_node_count()])
	get_tree().quit()
