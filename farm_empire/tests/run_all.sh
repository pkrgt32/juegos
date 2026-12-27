#!/bin/bash
# Pruebas en paralelo. Sin argumentos corre todo; con argumentos, solo esas partes (sim, granja, menus...).
# Capturas en la carpeta user:// del proyecto (shots/). RES=ancho x alto cambia la pantalla.
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=$(mktemp -d); F='^$|^Godot|^OpenGL|godot-cpu-note|leaked|still in use|^ +at: (~Util|cleanup|clear)|V-Sync|set_use_vsync'
A=("$@"); [ $# = 0 ] && A=(sim granja menus mundo corral negocios pruebas recoger construir maquinas industria progreso animales historia pc)
R=0; P=()
for k in "${A[@]}"; do
  if [ $k = sim ]; then timeout 80 $G --headless res://tests/test_sim.tscn >$T/sim 2>&1 & P+=($!)
  else timeout 100 xvfb-run -a -s "-screen 0 2400x1200x24" $G --rendering-method gl_compatibility --fixed-fps 60 --resolution ${RES:-1280x720} --audio-driver Dummy res://tests/play.tscn -- $k >$T/$k 2>&1 & P+=($!); fi
done
for p in ${P[@]}; do wait $p || R=1; done
for f in "${A[@]}"; do echo "== $f"; grep -vE "$F" $T/$f; done
echo "Registros en $T"; exit $R
