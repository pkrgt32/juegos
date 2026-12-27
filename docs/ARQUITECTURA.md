# Arquitectura

La simulación no conoce la pantalla. Los módulos de `Game` son objetos puros que se prueban sin gráficos; el mundo y la interfaz los leen y reaccionan a señales de `Events`.

    data/*.json ─> Data ─> Game (módulos) ─> Events ─> mundo visible · interfaz · sonido

| Carpeta | Contenido |
|---|---|
| `src/autoload` | `Data`, `Events`, `Art` (atlas), `Settings`, `Game`, `Sfx` |
| `src/core` | Reloj, clima, guardado seguro, base `GameModule` |
| `src/world` | Mapa lógico, dibujo por sectores, personajes, clima visual |
| `src/farming`, `livestock`, `inventory`, `economy`, `land`, `quests` | Un sistema por carpeta |
| `src/ui` | HUD táctil y paneles |
| `data` | Contenido configurable |
| `tools_dev` | Generadores de sprites y audio (no van en el APK) |
| `tests` | Reglas, partida jugada con toques simulados y rendimiento |

## Decisiones
- **Tiempo:** `GameClock.advance(delta)` es la única vía. Nadie consulta la hora del sistema y un fotograma largo se limita a 0.25 s, así que cerrar o minimizar no adelanta nada.
- **Mapa:** el terreno se calcula desde la semilla y `terrain.json`; solo se guardan los cambios. Se dibuja por sectores de 16x16, tres filas por fotograma.
- **Colisión por casillas** en vez de motor físico: barata y predecible.
- **Profundidad:** Y-sort. Los edificios tienen huella cuadrada y se ordenan por su centro, lo que da el orden correcto por los cuatro lados.
- **Un solo atlas** y renderizador Compatibility, para agrupar dibujos en gama baja.
- **Guardado:** temporal, verificación, reemplazo y copia `.bak`. Automático cada 60 s, al dormir, al minimizar y al salir.

- **Computadora y teléfono comparten todo.** `Settings.touch` decide: sin él no hay palanca, los botones muestran su tecla (`TouchButton.key`) y `Settings.say()` cambia "toca" por "haz clic". `PadPointer` traduce el control de consola. Los exportadores de PC usan la etiqueta `escritorio`.

## Cómo ampliar
- **Cultivo, objeto, vecino, terreno o evento:** añadir la entrada en su JSON. Un cultivo necesita además sus 5 sprites (`tools_dev/art/plants.py`) y su icono.
- **Sistema nuevo:** clase que extiende `GameModule` y una línea en `Game._ready()`. Ya recibe horas, días, guardado y carga.
- **Regenerar arte y audio:** `python3 tools_dev/art/build.py` y `python3 tools_dev/audio.py` (Pillow, numpy, ffmpeg).
- **Forma de las tierras:** `LandSystem._shape()`; vecinas, precio, letrero y ventaja en `parcels.json` (`next`, `price`, `sign`, `gift`). `rect` es el centro donde se trazan bancales.
- **Ríos y puentes:** `rivers` y `bridges` en `terrain.json`. El primer río es también el límite entre tierras. `WorldMap.fixed` guarda los puentes arreglados.
- **Dos mapas:** comparten una cuadrícula; `WorldMap.area()` dice a cuál pertenece una casilla y `terrain.json` guarda el pueblo (`town`) y las llegadas (`travel`).
- **Cambiar el mapa otra vez:** subir `MapUpdate.VERSION` y ajustar `src/core/map_update.gd`, que muda las partidas viejas.
- **Atajo de prueba:** una función en `src/core/dev_tools.gd` y su botón en `dev_panel.gd`.
- **Edificio nuevo:** una entrada en `data/buildings.json` y su dibujo `b_<id>` en `tools_dev/art/buildings.py`. Si su `kind` ya existe (store, feed, water, shelter) no hace falta código.
- **Implemento de tractor:** entrada en `data/machines.json`, su caso en `MachineSystem._work_tile` y su modelo en `tools_dev/art/machines.py`.
- **Versión nueva:** `python3 tools_dev/version.py X.Y.Z` cambia el juego, el APK y el nombre bajo el icono.
- **Receta:** entrada en `data/recipes.json`. **Habilidad:** entrada en `data/skills.json` y leer `Game.progress.bonus("id")` donde aplique.
- **Animal:** entrada en `data/animals.json` (con `breeds`), dibujo en `tools_dev/art/animals.py`, voz en `tools_dev/audio.py` y refugio en `data/buildings.json`.
- **Piso:** entrada en `data/floors.json`, su casilla en `tiles.floor` y su fila en `WorldMap.T`.
- **Historia:** textos, láminas y capítulos en `data/story.json`; dibujos en `tools_dev/art/story.py`.
- **Carretera:** tramo recto en `highways` de `data/terrain.json`; debe ir de menor a mayor.
- **APK:** `godot --headless --export-release Android build/FarmEmpire-X.Y.Z.apk` con las variables `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/USER/PASSWORD`. La firma debe ser siempre la misma o Android no deja actualizar.
