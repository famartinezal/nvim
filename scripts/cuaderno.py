# Cuadernos de Jupyter (.ipynb) para Neovim. Lo usa lua/config/cuadernos.lua.
#
#   abrir    cuaderno            muestra el cuaderno como texto con bloques, y sus salidas
#   guardar  cuaderno            recibe el texto y cambia solo las celdas modificadas
#   ejecutar cuaderno            ejecuta todo y guarda las salidas en el cuaderno
#   volcar   cuaderno ejecutado  pasa las salidas de otra copia (la que devuelve Colab)
#   html     cuaderno página     página con gráficos, tablas y mapas
#
# Los metadatos de Colab, los identificadores y las salidas se conservan: el texto que se
# edita solo contiene el contenido de las celdas.
import difflib
import hashlib
import json
import os
import re
import sys
import uuid
import warnings

warnings.filterwarnings("ignore")
for s in (sys.stdin, sys.stdout, sys.stderr):
    s.reconfigure(encoding="utf-8", newline="\n")

FORMATO = {"extension": ".Rmd", "format_name": "rmarkdown"}
OPCIONES = {"notebook_metadata_filter": "-all", "cell_metadata_filter": "-all", "comment_magics": False}


def terminar(mensaje, codigo=1):
    print(mensaje, file=sys.stderr)
    sys.exit(codigo)


def leer(ruta):
    with open(ruta, encoding="utf-8-sig", newline="") as f:
        texto = f.read()
    datos = json.loads(texto) if texto.strip() else nuevo()
    if datos.get("nbformat", 4) < 4 or "cells" not in datos:
        terminar("El cuaderno usa un formato antiguo. Ábrelo y guárdalo una vez en Colab o VS Code")
    return datos, texto


def nuevo():
    return {
        "cells": [],
        "metadata": {"kernelspec": {"display_name": "Python 3", "language": "python", "name": "python3"}},
        "nbformat": 4,
        "nbformat_minor": 5,
    }


def escribir(ruta, datos, original):
    """Guarda con la misma sangría y el mismo estilo del archivo, para no cambiar de más"""
    sangria = re.match(r"\s*\{\r?\n( +)", original)
    texto = json.dumps(
        datos,
        ensure_ascii=original.isascii() and "\\u" in original,
        indent=len(sangria.group(1)) if sangria else 1 if not original.strip() else None,
    )
    if original.endswith("\n") or not original:
        texto += "\n"
    if "\r\n" in original:
        texto = texto.replace("\n", "\r\n")
    temporal = ruta + ".nvim-tmp"
    with open(temporal, "w", encoding="utf-8", newline="") as f:
        f.write(texto)
    os.replace(temporal, ruta)


def fuente(celda):
    s = celda.get("source", "")
    return "".join(s) if isinstance(s, list) else s


def lenguaje(datos):
    m = datos.get("metadata", {})
    nombre = m.get("kernelspec", {}).get("language") or m.get("language_info", {}).get("name") or "python"
    return {"ir": "R", "r": "R"}.get(nombre.lower(), nombre)


# Mantener los recursos incrustados en el archivo, fuera de la vista editable.
RECURSO = re.compile(r"(data:([\w.+-]+/[\w.+-]+);base64,)([A-Za-z0-9+/=]{32,})", re.I)
MARCA = re.compile(r"nvim-recurso:[a-f0-9]{64}")


def compacto(texto, recursos):
    def sustituir(m):
        clave = "nvim-recurso:" + hashlib.sha256(m[0].encode()).hexdigest()
        recursos[clave] = m[0]
        return clave
    return RECURSO.sub(sustituir, texto)


def a_texto(datos):
    import jupytext
    from nbformat import v4

    celdas = []
    for c in datos["cells"]:
        crear = {"code": v4.new_code_cell, "markdown": v4.new_markdown_cell}.get(c["cell_type"], v4.new_raw_cell)
        celdas.append(crear(compacto(fuente(c), {})))
    lang = lenguaje(datos)
    nb = v4.new_notebook(
        cells=celdas,
        metadata={"kernelspec": {"language": lang, "name": lang, "display_name": lang}, "jupytext": dict(OPCIONES)},
    )
    return jupytext.writes(nb, FORMATO)


def de_texto(texto, datos):
    """Celdas (tipo, contenido) del texto editado"""
    import jupytext

    lang = lenguaje(datos)
    encabezado = (
        "---\njupyter:\n  jupytext:\n    comment_magics: false\n    cell_metadata_filter: -all\n"
        "    notebook_metadata_filter: -all\n"
        f"  kernelspec:\n    display_name: {lang}\n    language: {lang}\n    name: {lang}\n---\n\n"
    )
    # Un encabezado propio del cuaderno (Quarto) es su primera celda
    propio = re.match(r"---\n.*?\n---\n", texto, re.S)
    primera = []
    if propio and datos["cells"] and datos["cells"][0]["cell_type"] == "raw":
        primera = [("raw", propio.group(0).rstrip("\n"))]
        texto = texto[propio.end() :].lstrip("\n")
    nb = jupytext.reads(encabezado + texto, FORMATO)
    return primera + [(c.cell_type, c.source) for c in nb.cells]


def guardar(ruta):
    existe = os.path.exists(ruta) and os.path.getsize(ruta) > 0
    datos, original = leer(ruta) if existe else (nuevo(), "")
    viejas = datos["cells"]
    recursos = {}
    for celda in viejas:
        compacto(fuente(celda), recursos)
    def restaurar(m):
        if m[0] not in recursos:
            terminar("Falta el recurso incrustado original; se canceló el guardado")
        return recursos[m[0]]
    nuevas = [(tipo, MARCA.sub(restaurar, texto)) for tipo, texto in de_texto(sys.stdin.read(), datos)]
    # Se compara sin los espacios del final, que el texto no conserva
    a = [(c["cell_type"], fuente(c).strip()) for c in viejas]
    b = [(t, s.strip()) for t, s in nuevas]
    if a == b and existe:
        return
    resultado = []
    for caso, i1, i2, j1, j2 in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if caso == "equal":
            resultado += viejas[i1:i2]
            continue
        for k, (tipo, texto) in enumerate(nuevas[j1:j2]):
            anterior = viejas[i1 + k] if i1 + k < i2 and viejas[i1 + k]["cell_type"] == tipo else None
            celda = dict(anterior) if anterior else {"cell_type": tipo, "metadata": {}}
            if not anterior:
                if (datos["nbformat"], datos.get("nbformat_minor", 0)) >= (4, 5):
                    celda["id"] = uuid.uuid4().hex[:8]
                if tipo == "code":
                    celda.update(execution_count=None, outputs=[])
            celda["source"] = texto.splitlines(keepends=True)
            resultado.append(celda)
    datos["cells"] = resultado
    escribir(ruta, datos, original)


def unir(x):
    return "".join(x) if isinstance(x, list) else str(x)


def limpiar(texto):
    texto = re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", texto).replace("\r\n", "\n")
    # Las barras de avance reescriben su línea: queda lo último
    return [renglon.rstrip("\r").split("\r")[-1].expandtabs() for renglon in texto.rstrip("\n").split("\n")]


def resumen(celda, maximo=12):
    """Salidas de una celda como líneas de texto, para mostrarlas debajo de ella"""
    lineas = []
    for s in celda.get("outputs", []):
        datos = s.get("data", {})
        if s["output_type"] == "stream":
            lineas += limpiar(unir(s.get("text", "")))
        elif s["output_type"] == "error":
            lineas += limpiar(f"{s.get('ename', 'Error')}: {s.get('evalue', '')}")
        elif any(k.startswith("image/") for k in datos):
            lineas.append("[gráfico: F7 para verlo]")
        elif "text/plain" in datos:
            lineas += limpiar(unir(datos["text/plain"]))
        elif "text/html" in datos:
            lineas.append("[contenido web: F7 para verlo]")
    if len(lineas) > maximo:
        lineas = lineas[: maximo - 1] + [f"… {len(lineas) - maximo + 1} líneas más: F7 para verlas"]
    return [linea if len(linea) <= 220 else linea[:217] + "…" for linea in lineas]


def abrir(ruta):
    datos, _ = leer(ruta)
    codigo = [c for c in datos["cells"] if c["cell_type"] == "code"]
    print(
        json.dumps(
            {
                "texto": a_texto(datos),
                "lenguaje": lenguaje(datos),
                "salidas": [resumen(c) for c in codigo],
                "errores": [any(s["output_type"] == "error" for s in c.get("outputs", [])) for c in codigo],
            },
            ensure_ascii=False,
        )
    )


def poner_salidas(ruta, ejecutadas):
    """Pasa las salidas al cuaderno, si sus celdas siguen siendo las mismas"""
    datos, original = leer(ruta)
    codigo = [c for c in datos["cells"] if c["cell_type"] == "code"]
    if [fuente(c).strip() for c in codigo] != [fuente(c).strip() for c in ejecutadas]:
        terminar("El cuaderno cambió mientras se ejecutaba: las salidas no se guardaron", 4)
    for c, e in zip(codigo, ejecutadas):
        c["outputs"] = json.loads(json.dumps(e.get("outputs", [])))
        c["execution_count"] = e.get("execution_count")
    escribir(ruta, datos, original)


def ejecutar(ruta):
    import nbclient
    import nbformat
    from jupyter_client.kernelspec import KernelSpec, KernelSpecManager
    from jupyter_client.manager import AsyncKernelManager
    from nbclient.exceptions import CellExecutionError, DeadKernelError

    # "@python" es el Python temporal que armó uv (con_jupyter.py)
    orden = [os.environ["QUARTO_PYTHON"] if a == "@python" else a for a in json.loads(os.environ["NV_NUCLEO"])]

    class Elegido(KernelSpecManager):
        """Usa el entorno elegido con F9, sin importar el nombre del núcleo del cuaderno"""

        def get_kernel_spec(self, nombre):
            return KernelSpec(argv=orden, display_name=nombre, language="python")

    nb = nbformat.read(ruta, 4)
    codigo = [c for c in nb.cells if c.cell_type == "code"]
    orden_de = {id(c): i for i, c in enumerate(codigo, 1)}
    actual = [0]
    km = AsyncKernelManager(kernel_spec_manager=Elegido(), kernel_name="elegido")
    nucleos = set()

    def al_empezar(cell, cell_index):
        proceso = getattr(km.provisioner, "process", None)
        if proceso is not None:
            nucleos.add(proceso.pid)
        actual[0] = orden_de.get(id(cell), actual[0])
        print(f"celda {actual[0]}/{len(codigo)}", flush=True)

    for c in codigo:
        c.outputs, c.execution_count = [], None
    cliente = nbclient.NotebookClient(
        nb,
        km=km,
        timeout=None,
        startup_timeout=180,
        record_timing=False,
        resources={"metadata": {"path": os.path.dirname(os.path.abspath(ruta))}},
        on_cell_start=al_empezar,
    )
    fallo = None
    try:
        cliente.execute()
    except CellExecutionError as e:
        linea = re.findall(r"Cell.{0,12}In\s*\[\d+\].{0,12}, line (\d+)", re.sub(r"\x1b\[[0-9;]*m", "", str(e)))
        fallo = {"celda": actual[0], "linea": int(linea[0]) if linea else 1, "texto": f"{e.ename}: {e.evalue}"}
    except (DeadKernelError, RuntimeError) as e:
        fallo = {"celda": actual[0], "linea": 1, "texto": f"El núcleo se cerró: {e}"}
    finally:
        cerrar_nucleos(nucleos, os.path.basename(orden[0]))
    if actual[0]:
        poner_salidas(ruta, codigo)
    if fallo:
        print("FALLO " + json.dumps(fallo, ensure_ascii=False), flush=True)
        sys.exit(3)


def cerrar_nucleos(pids, programa):
    """En Windows, el núcleo de R (Rterm) sigue vivo después de que nbclient lo detiene"""
    if os.name != "nt":
        return
    import subprocess

    for pid in pids:
        r = subprocess.run(["tasklist", "/FI", f"PID eq {pid}", "/FO", "CSV", "/NH"], capture_output=True, text=True)
        # Solo si ese número sigue siendo el mismo programa
        if f'"{programa.lower()}"' in r.stdout.lower():
            subprocess.run(["taskkill", "/PID", str(pid), "/T", "/F"], capture_output=True)


RECARGAR = """<script>
setInterval(() => { const s = document.createElement("script"); s.src = "%s?" + Date.now();
  s.onload = () => { s.remove(); if (window.version && window.version !== "%s") location.reload(); };
  document.head.append(s); }, 1500);
</script>"""


def lineas_de_celdas(celdas, texto):
    """Relaciona cada celda del cuaderno con su primera línea en el búfer Jupytext."""
    lineas = texto.splitlines()
    cursor = 0
    resultado = []
    for celda in celdas:
        fuente_celda = fuente(celda).splitlines()
        while fuente_celda and not fuente_celda[0].strip():
            fuente_celda.pop(0)
        while fuente_celda and not fuente_celda[-1].strip():
            fuente_celda.pop()
        if not fuente_celda:
            resultado.append(min(cursor + 1, max(1, len(lineas))))
            continue

        inicio = None
        for i in range(cursor, len(lineas) - len(fuente_celda) + 1):
            if all(lineas[i + j].rstrip() == contenido.rstrip() for j, contenido in enumerate(fuente_celda)):
                inicio = i
                break
        if inicio is None:
            primera = fuente_celda[0].strip()
            inicio = next(
                (i for i in range(cursor, len(lineas)) if lineas[i].strip() == primera),
                None,
            )
        if inicio is None:
            resultado.append(min(cursor + 1, max(1, len(lineas))))
            continue
        resultado.append(inicio + 1)
        cursor = inicio + len(fuente_celda)
    return resultado


def agregar_marca_celda(html, celda_id, linea):
    """Añade el destino al contenedor que nbconvert genera para esa celda."""
    identificador = "cell-id=" + str(celda_id)
    patron = r'(<div\b[^>]*\bid="' + re.escape(identificador) + r'"[^>]*)(>)'
    return re.sub(
        patron,
        lambda coincidencia: coincidencia.group(1) + f' data-nvim-line="{linea}"' + coincidencia.group(2),
        html,
        count=1,
    )


def html(ruta, pagina, puerto, token, ruta_js):
    import nbformat
    from nbconvert import HTMLExporter

    cuaderno = nbformat.read(ruta, 4)
    mapa = lineas_de_celdas(cuaderno.cells, sys.stdin.read())
    exportador = HTMLExporter(embed_images=True)
    nombre = os.path.splitext(os.path.basename(ruta))[0]
    cuerpo, _ = exportador.from_notebook_node(
        cuaderno,
        {"metadata": {"name": nombre, "path": os.path.dirname(os.path.abspath(ruta))}},
    )
    for celda, linea in zip(cuaderno.cells, mapa):
        cuerpo = agregar_marca_celda(cuerpo, celda.get("id", ""), linea)

    with open(ruta_js, encoding="utf-8") as f:
        js = f.read()
    js = js.replace("__NVIM_PORT__", str(int(puerto))).replace("__NVIM_TOKEN__", token)

    # La página se actualiza sola en el navegador cuando se guarda o se ejecuta.
    version, aviso = uuid.uuid4().hex, pagina + ".js"
    recargar = RECARGAR % (os.path.basename(aviso), version)
    sincronizar = "<script>\n" + js + "\n</script>"
    cuerpo = cuerpo.replace("</body>", recargar + sincronizar + "</body>")
    with open(pagina, "w", encoding="utf-8") as f:
        f.write(cuerpo)
    with open(aviso, "w", encoding="utf-8") as f:
        f.write(f'window.version = "{version}";')

if __name__ == "__main__":
    accion, *args = sys.argv[1:]
    if accion == "volcar":
        ejecutado, _ = leer(args[1])
        poner_salidas(args[0], [c for c in ejecutado["cells"] if c["cell_type"] == "code"])
    else:
        {"abrir": abrir, "guardar": guardar, "ejecutar": ejecutar, "html": html}[accion](*args)
