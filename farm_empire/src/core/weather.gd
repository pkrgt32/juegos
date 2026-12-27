class_name Weather
extends GameModule
## Clima diario según la estación. El de mañana se sortea hoy, para poder pronosticarlo.

var today := "sol"
var tomorrow := "sol"

func new_game() -> void:
	today = "sol"
	tomorrow = "sol"

func on_day(day: int) -> void:
	today = tomorrow
	var next_season: int = ((day + 1) / Game.clock.days_per_season) % 4
	tomorrow = _roll(next_season)
	Events.weather_changed.emit(today)

func is_raining() -> bool: return today in ["lluvia", "tormenta"]
func display_name() -> String: return Data.config["weather"]["names"][today]

func _roll(season: int) -> String:
	var odds: Dictionary = Data.config["weather"]["odds"][season]
	var total := 0.0
	for k: String in odds: total += odds[k]
	var r := Game.rng.randf() * total
	for k: String in odds:
		r -= odds[k]
		if r <= 0.0: return k
	return "sol"

func to_save() -> Dictionary: return {"today": today, "tomorrow": tomorrow}
func from_save(d: Dictionary) -> void:
	today = d.get("today", "sol")
	tomorrow = d.get("tomorrow", "sol")
