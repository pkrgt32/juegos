#!/bin/bash
# Ejecuta todas las pruebas en paralelo. Capturas en la carpeta user:// del proyecto (shots/).
cd "$(dirname "$0")/.."; G=${GODOT:-godot}; T=$(mktemp -d); F='^$|^Godot|^OpenGL|godot-cpu-note|leaked|still in use|^ +at: (~Util|cleanup|clear)|V-Sync|set_use_vsync'
timeout 60 $G --headless res://tests/test_sim.tscn >$T/sim 2>&1 & P=($!)
for k in granja menus mundo corral negocios pruebas recoger construir maquinas industria progreso; do
  timeout 90 xvfb-run -a -s "-screen 0 1600x720x24" $G --rendering-method gl_compatibility --fixed-fps 60 --resolution ${RES:-1280x720} --audio-driver Dummy res://tests/play.tscn -- $k >$T/$k 2>&1 & P+=($!)
done
R=0; for p in ${P[@]}; do wait $p || R=1; done
for f in sim granja menus mundo corral negocios pruebas recoger construir maquinas industria progreso; do echo "== $f"; grep -vE "$F" $T/$f; done
echo "Registros en $T"; exit $R
