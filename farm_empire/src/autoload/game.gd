extends Node
## Raíz de la simulación: crea los módulos, reparte el paso del tiempo y guarda la partida.
## No sabe nada de nodos visuales; el mundo y la interfaz leen de aquí.

const SAVE_PATH := "user://farm_empire.save"

var clock: GameClock
var weather: Weather
var world: WorldMap
var land: LandSystem
var farm: FarmSystem
var inventory: Inventory
var tools: ToolSystem
var market: Market
var quests: QuestSystem
var herd: HerdSystem
var deals: Deals
var auction: AuctionHouse
var builds: BuildSystem
var machines: MachineSystem
var progress: ProgressSystem
var story: StorySystem
var birds: BirdSystem
var modules: Dictionary[String, GameModule] = {}

var rng := RandomNumberGenerator.new()
var player_tile := Vector2.ZERO
var player_facing := 0
## El dinero real está en _cash; con el infinito activo no se gasta y vuelve intacto al apagarlo.
const PLENTY := 999999999
var _cash := 0
var money: int:
	get: return PLENTY if infinite() else _cash
	set(v): _cash = v
var running := false
## Cada panel abierto suma un motivo de pausa.
var pause_count := 0
var save_path := SAVE_PATH
## Aviso para mostrar al abrir la partida.
var notice := ""
var _autosave := 0.0

func _ready() -> void:
	clock = GameClock.new(); weather = Weather.new(); world = WorldMap.new(); land = LandSystem.new()
	farm = FarmSystem.new(); inventory = Inventory.new(); tools = ToolSystem.new(); market = Market.new(); quests = QuestSystem.new(); herd = HerdSystem.new()
	deals = Deals.new(); auction = AuctionHouse.new(); builds = BuildSystem.new(); machines = MachineSystem.new(); progress = ProgressSystem.new(); story = StorySystem.new(); birds = BirdSystem.new()
	modules = {"clock": clock, "weather": weather, "world": world, "land": land, "farm": farm,
		"inventory": inventory, "tools": tools, "market": market, "quests": quests, "herd": herd, "deals": deals, "auction": auction, "builds": builds, "machines": machines, "progress": progress, "story": story, "birds": birds}
	get_tree().auto_accept_quit = false

func new_game() -> void:
	rng.seed = int(Data.config["seed"])
	_reset()
	running = true
	Events.game_loaded.emit()

## Estado inicial sin correr el tiempo: es el fondo de la portada.
func preview() -> void:
	_reset()
	pause_count = 1

func _reset() -> void:
	money = int(Data.config["start_money"])
	player_tile = Vector2(Data.config["player_start"][0], Data.config["player_start"][1])
	player_facing = 0
	pause_count = 0
	_autosave = 0.0
	for m: GameModule in modules.values(): m.new_game()

func _process(delta: float) -> void:
	if not running or pause_count > 0: return
	farm.lazy = true
	run_hours(clock.advance(delta))
	farm.lazy = false
	farm.work(FarmSystem.PER_FRAME)
	_autosave += delta
	if _autosave >= float(Data.config["autosave_seconds"]):
		save_game(true)

func run_hours(hours: Array[int]) -> void:
	for h in hours:
		var new_day := h % 24 == 0
		for m: GameModule in modules.values():
			if new_day: m.on_day(h / 24)
			m.on_hour(h)
		if new_day:
			Events.day_passed.emit(h / 24)
			if (h / 24) % clock.days_per_season == 0: Events.season_changed.emit(clock.season())
		Events.hour_passed.emit(h)

## Dormir simula cada hora hasta la mañana, con sus consecuencias en cultivos, clima y mercado.
func sleep_until_morning() -> void:
	var wake := int(Data.config["wake_hour"])
	run_hours(clock.skip_hour())
	while clock.hour() != wake: run_hours(clock.skip_hour())
	save_game()

## Va en tractor o a caballo: se mueve pero no usa herramientas.
func mounted() -> bool: return machines.driving or herd.mount() != null

func infinite() -> bool: return Settings.dev and Settings.infinite

func earn(amount: int) -> void:
	_cash += amount
	Events.money_changed.emit(money)

func pay(amount: int) -> bool:
	if amount < 0 or money < amount: return false
	if not infinite(): _cash -= amount
	Events.money_changed.emit(money)
	return true

## Guardado automático en curso, o -1.
var _task := -1
func _wait_save() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1

## background: el disco se escribe en otro hilo para no trabar el juego. Al salir siempre se espera.
func save_game(background := false) -> bool:
	if not running: return false
	_autosave = 0.0
	var d := {"rng_seed": rng.seed, "rng_state": rng.state, "map": MapUpdate.VERSION, "money": _cash, "player": player_tile, "facing": player_facing}
	for k: String in modules: d[k] = modules[k].to_save()
	_wait_save()
	if background:
		_task = WorkerThreadPool.add_task(_write.bind(save_path, SaveFile.pack(d)))
		Events.saved.emit()
		return true
	var ok := SaveFile.write(save_path, d)
	if ok: Events.saved.emit()
	else: Events.toast.emit("No se pudo guardar la partida", "cerrar")
	return ok

func _write(path: String, bytes: PackedByteArray) -> void:
	if not SaveFile.write_bytes(path, bytes): Events.toast.emit.call_deferred("No se pudo guardar la partida", "cerrar")

func has_save() -> bool:
	_wait_save()
	return SaveFile.exists(save_path)

func load_game() -> bool:
	_wait_save()
	var d := SaveFile.read(save_path)
	if d.is_empty(): return false
	_reset()
	rng.seed = d["rng_seed"]
	rng.state = d["rng_state"]
	money = d["money"]
	player_tile = d["player"]
	player_facing = d.get("facing", 0)
	for k: String in modules: modules[k].from_save(d.get(k, {}))
	if int(d.get("map", 1)) < MapUpdate.VERSION: notice = MapUpdate.run(d)
	world.fix_bridges()
	running = true
	Events.game_loaded.emit()
	return true

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			save_game()
		NOTIFICATION_WM_CLOSE_REQUEST:
			save_game()
			get_tree().quit()
