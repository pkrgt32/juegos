# juegos

## Farm Empire
Simulador agrícola isométrico 2D en pixel art para Android, sin conexión. Hecho con Godot 4.6 y GDScript en [`farm_empire/`](farm_empire/).

- [Diseño del juego (GDD)](docs/GDD.md)
- [Arquitectura y cómo ampliarlo](docs/ARQUITECTURA.md)
- [Progreso por fases](docs/PROGRESO.md)

### Probarlo en la computadora
1. Instala Godot 4.6 (versión estándar) desde godotengine.org.
2. Ábrelo, pulsa **Importar** y elige `farm_empire/project.godot`.
3. Pulsa **F5**.

Teclado: WASD caminar, espacio usar herramienta, E interactuar, 1 a 9 herramientas y semillas, I mochila, M mapa, Esc pausa. El ratón hace de dedo.

### Crear el APK
Configura el SDK de Android y Java en *Editor > Ajustes del editor > Exportar > Android*, y después:

    cd farm_empire && mkdir -p build && godot --headless --export-debug Android build/farm_empire.apk

### Pruebas

    farm_empire/tests/run_all.sh

Requiere Linux con `xvfb-run`.
