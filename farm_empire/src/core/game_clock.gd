class_name GameClock
extends GameModule
## Tiempo del juego. Solo avanza con advance(), que recibe el delta de los fotogramas:
## nunca consulta el reloj del sistema, así que con la app cerrada no pasa nada.

const DAY := 1440.0
const SPEEDS := [1, 2, 4]

var minutes := 0.0
var speed := 1
var days_per_season := 7

func new_game() -> void:
	days_per_season = int(Data.config["days_per_season"])
	minutes = float(Data.config["start_hour"]) * 60.0
	speed = 1

## Avanza el tiempo y devuelve las horas absolutas que se acaban de cumplir.
func advance(delta: float) -> Array[int]:
	# Un fotograma larguísimo (volver de segundo plano) no debe adelantar el reloj.
	return _push(minf(delta, 0.25) * DAY / Settings.day_seconds * speed)

func skip_hour() -> Array[int]:
	return _push(60.0)

func _push(amount: float) -> Array[int]:
	var before := absolute_hour()
	minutes += amount
	var out: Array[int] = []
	for h in range(before + 1, absolute_hour() + 1):
		out.append(h)
	return out

func absolute_hour() -> int: return int(minutes / 60.0)
func hour() -> int: return absolute_hour() % 24
func minute() -> int: return int(minutes) % 60
func day() -> int: return int(minutes / DAY)
func season() -> int: return (day() / days_per_season) % 4
func day_of_season() -> int: return day() % days_per_season + 1
func year() -> int: return day() / (days_per_season * 4) + 1
func day_fraction() -> float: return fmod(minutes, DAY) / DAY
func is_night() -> bool: return hour() >= 20 or hour() < 6
func season_name() -> String: return Data.config["season_names"][season()]

func to_save() -> Dictionary: return {"minutes": minutes, "speed": speed}
func from_save(d: Dictionary) -> void:
	minutes = d.get("minutes", minutes)
	speed = d.get("speed", 1)
