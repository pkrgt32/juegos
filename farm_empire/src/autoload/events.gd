@warning_ignore_start("unused_signal")
extends Node
## Bus de eventos: los sistemas avisan aquí y la interfaz, el mundo o el sonido reaccionan.

signal hour_passed(hour: int)
signal day_passed(day: int)
signal season_changed(season: int)
signal weather_changed(weather: String)
signal tile_changed(tile: Vector2i)
signal object_changed(tile: Vector2i)
signal land_changed(parcel_id: String)
signal path_changed(tile: Vector2i)
signal corral_changed(area: Rect2i)
signal herd_changed
## Pide a la interfaz mover un corral o su puerta.
signal edit_corral(index: int)
## Edificios: el área que cambió, y pedidos a la interfaz para colocar uno nuevo o mover el que ya está.
signal builds_changed(area: Rect2i)
signal start_building(type: String)
signal edit_building(index: int)
signal fence_changed(tile: Vector2i)
## Tractor: algo cambió (compra, enganche, subir o bajar) o trabajó una franja.
signal machine_changed
## Experiencia, nivel o habilidades.
signal progress_changed
signal level_up(level: int)
## Historia: cambió la casa o el capítulo, y el final.
signal story_changed
signal story_ending
## Un edificio que produce avanzó, terminó algo o se vació.
signal factory_changed(index: int)
## Pájaros: cambió la parvada, o un espantapájaros no la dejó bajar.
signal birds_changed
signal birds_repelled(tile: Vector2i)
signal machine_worked(tile: Vector2i)
signal inventory_changed
signal money_changed(money: int)
signal market_changed
signal deals_changed
signal tool_changed(id: String)
signal quest_changed
signal region_entered(id: String)
## Algo que el jugador logró: lo usan las misiones y, más adelante, la experiencia.
signal deed(kind: String, amount: int)
signal toast(text: String, icon: String)
signal item_popup(tile: Vector2i, icon: String, text: String)
signal game_loaded
signal saved
