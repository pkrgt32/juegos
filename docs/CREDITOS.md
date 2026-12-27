# Créditos de terceros

| Archivo | Origen | Autor | Licencia |
|---|---|---|---|
| `tools_dev/voces/vaca.ogg`, `assets/audio/vaca.wav` | "Cow mooing in south of France (Limousin)", freesound.org/people/felix.blume/sounds/163727 | felix.blume | CC0 |
| `tools_dev/voces/oveja.ogg`, `assets/audio/oveja.wav` | "sheep pasture.wav", freesound.org/people/odilonmarcenaro/sounds/121951 | odilonmarcenaro | CC0 |
| `assets/fonts/jersey_15.woff2` | Jersey 15 | ver `assets/fonts/OFL.txt` | SIL OFL 1.1 |
| Motor del juego | Godot Engine, godotengine.org | Godot Engine contributors | MIT |

Las dos grabaciones se tomaron de la colección ESC-50, cuyo archivo `LICENSE` indica la licencia de cada clip. CC0 permite el uso comercial sin condiciones.
Cambios: recorte a un solo llamado, filtro de graves y suavizado de los extremos (`tools_dev/audio.py`). Antes de la 0.11.0 estas voces venían de GCompris (GPL-3).
El resto de los sonidos y los gráficos se generan con los programas de `tools_dev/`.
