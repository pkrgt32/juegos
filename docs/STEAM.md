# Publicar en Steam

## Lo primero: el nombre
En Steam ya hay un juego llamado **Farm Empire** (store.steampowered.com/app/2320130). Conviene elegir otro nombre antes de hacer imágenes o pagar.
El nombre se cambia en `project.godot` (`config/name`), `export_presets.cfg` y `src/ui/title_screen.gd`. La carpeta de guardado (`FarmEmpire`) y el identificador de Android (`com.farmempire.game`) no se cambian, para no perder partidas.

## Lo que solo puede hacer el dueño
1. Crear la cuenta en partner.steamgames.com, con sus datos reales, de banco y de impuestos.
2. Pagar la cuota de Steam Direct: 100 USD por juego. No se reembolsa, pero Valve la devuelve en un pago cuando el juego supera 1,000 USD de ingresos.
3. Esperar 30 días entre el pago y la salida (aplica a los primeros juegos).
4. Contestar el cuestionario de contenido. Pregunta por contenido hecho con inteligencia artificial que ve el jugador: hay que responder con la verdad. Este juego se hizo con ayuda de IA.
5. Enviar a revisión la página y el juego: de 1 a 5 días.

Confirmar en Steamworks cuánto tiempo debe estar publicada la página "Próximamente" antes de la salida.

## Imágenes de la tienda
Medidas confirmadas: cabecera 920x430 y cápsula pequeña 462x174.
Por confirmar en Steamworks: principal 1232x706, vertical 748x896, biblioteca 600x900, fondo de biblioteca 3840x1240. También hacen falta capturas y conviene un video.

## Crear los programas

    cd farm_empire && mkdir -p build/windows build/linux
    godot --headless --export-release Windows build/windows/FarmEmpire.exe
    godot --headless --export-release Linux build/linux/FarmEmpire.x86_64

Requiere las plantillas de exportación de Godot 4.6.3. Cada entrega lleva `LICENCIAS.txt`, que se crea con `godot --headless --script res://tools_dev/licencias.gd -- ruta/LICENCIAS.txt`.

## Subir a Steam
- Se sube la carpeta `build/windows` con SteamPipe (o el cargador web de Steamworks). Ejecutable: `FarmEmpire.exe`.
- Guardado en la nube (Steam Auto-Cloud): carpeta `FarmEmpire` dentro de `%APPDATA%` en Windows y de `~/.local/share` en Linux; archivos `*.save`.
- El juego admite control de consola: palanca, botones y una flecha para los menús.

## Falta para una salida profesional
- Probar el `.exe` en Windows reales y con controles reales.
- Textos en inglés: hoy el juego solo está en español.
- Logros de Steam: necesitan el número de aplicación que da Valve.
- Decidir si el modo desarrollador se queda en la versión de venta.
