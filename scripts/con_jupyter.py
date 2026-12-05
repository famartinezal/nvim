# Ejecuta una orden (quarto, por ejemplo) con el Python temporal que arma uv cuando el
# entorno del proyecto no tiene Jupyter. Lo usa lua/config/entornos.lua.
import os
import subprocess
import sys

os.environ["QUARTO_PYTHON"] = sys.executable
# En un entorno de Pixi, uv no agrega los paquetes del proyecto: se indican aquí
if os.environ.get("NV_PAQUETES"):
    os.environ["PYTHONPATH"] = os.environ["NV_PAQUETES"]
sys.exit(subprocess.call(sys.argv[1:]))
