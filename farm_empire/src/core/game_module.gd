class_name GameModule
extends RefCounted
## Contrato de cada sistema de simulación. Game los recorre en orden; añadir un sistema es añadir un módulo.

func new_game() -> void: pass
func on_hour(_hour: int) -> void: pass
func on_day(_day: int) -> void: pass
func to_save() -> Dictionary: return {}
func from_save(_d: Dictionary) -> void: pass
