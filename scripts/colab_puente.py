# Puente SSH a Colab que nunca crea máquinas. Se usa en ~/.ssh/config:
#
#   Host colab-*
#     ProxyCommand "C:/Users/<usuario>/entornos/documentos/.venv/Scripts/python.exe" "C:/Users/<usuario>/AppData/Local/nvim/scripts/colab_puente.py" %n
#
# "ssh colab-geo" se conecta a la sesión "geo" solo si ya existe (la abriste con
# "colab new -s geo"). "colab ssh --proxy-mode -s geo" sola crearía una máquina nueva si
# no la encuentra, y eso gasta unidades sin avisar.
import json
import os
import subprocess
import sys

VERSION = "0.8.1"
sys.stderr.reconfigure(encoding="utf-8")

if len(sys.argv) != 2 or not sys.argv[1].startswith("colab-"):
    sys.exit("Uso: colab_puente.py colab-<sesión>")
sesion = sys.argv[1][len("colab-") :]
archivo = os.path.expanduser("~/.config/colab-cli/sessions.json")
try:
    with open(archivo, encoding="utf-8") as f:
        sesiones = json.load(f)
except (OSError, ValueError):
    sesiones = {}
if sesion not in sesiones:
    sys.exit(
        f"[colab] No hay una sesión llamada '{sesion}'. Ábrela primero con: colab new -s {sesion}"
        " (este puente no crea máquinas)"
    )
orden = ["uvx", "--quiet", "--python", "3.12", "--from", f"google-colab-cli=={VERSION}", "colab"]
sys.exit(subprocess.call(orden + ["ssh", "--proxy-mode", "-s", sesion]))
