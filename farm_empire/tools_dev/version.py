"""Cambia la versión en todas partes. Uso: python3 tools_dev/version.py 0.5.0   (el código de Android sube solo)"""
import re, sys, os
v = sys.argv[1]; os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
def sub(path, *rules):
    s = open(path).read()
    for a, b in rules: s, n = re.subn(a, b, s); assert n == 1, (path, a, n)
    open(path, 'w').write(s)
sub('project.godot', (r'config/version="[^"]*"', f'config/version="{v}"'))
sub('export_presets.cfg', (r'version/code=(\d+)', lambda m: f'version/code={int(m[1]) + 1}'), (r'version/name="[^"]*"', f'version/name="{v}"'),
    (r'package/name="[^"]*"', f'package/name="Farm Empire {v}"'), (r'export_path="[^"]*\.apk"', f'export_path="build/FarmEmpire-{v}.apk"'),
    (r'export_path="[^"]*\.exe"', f'export_path="build/windows/FarmEmpire.exe"'), (r'application/file_version="[^"]*"', f'application/file_version="{v}.0"'), (r'application/product_version="[^"]*"', f'application/product_version="{v}.0"'))
