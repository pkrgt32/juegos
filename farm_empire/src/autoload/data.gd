extends Node
## Carga los datos configurables de res://data. Ningún sistema lleva números de contenido en el código.

var config: Dictionary
var crops: Dictionary
var items: Dictionary
var tools: Dictionary
var upgrades: Array
var objects: Dictionary
var regions: Dictionary
var terrain: Dictionary
var parcels: Dictionary
var soils: Dictionary
var structure_types: Dictionary
var structures: Array
var npcs: Dictionary
var market_events: Dictionary
var quests: Array
var animals: Dictionary
var genes: Dictionary
var coats: Array
var deals: Dictionary
var buildings: Dictionary
var machines: Dictionary
var recipes: Dictionary
var skills: Dictionary
var floors: Dictionary
var story: Dictionary

func _init() -> void:
	config = _load("config")
	crops = _load("crops")
	items = _load("items")
	tools = _load("tools")
	upgrades = tools["_upgrades"]
	tools.erase("_upgrades")
	objects = _load("objects")
	regions = _load("regions")
	terrain = _load("terrain")
	parcels = _load("parcels")
	soils = _load("soils")
	var s: Dictionary = _load("structures")
	structure_types = s["types"]
	structures = s["placed"]
	npcs = _load("npcs")
	market_events = _load("market_events")
	quests = _load("quests")
	deals = _load("deals")
	buildings = _load("buildings")
	machines = _load("machines")
	recipes = _load("recipes")
	skills = _load("skills")
	floors = _load("floors")
	story = _load("story")
	animals = _load("animals")
	genes = animals["_genes"]
	coats = animals["_coats"]
	animals.erase("_genes")
	animals.erase("_coats")

func item_name(id: String) -> String:
	return items[id]["name"] if items.has(id) else id

func usable_name(id: String) -> String:
	return tools[id]["name"] if tools.has(id) else item_name(id)

func _load(file: String) -> Variant:
	var path := "res://data/%s.json" % file
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert(parsed != null, "JSON inválido: " + path)
	return parsed
