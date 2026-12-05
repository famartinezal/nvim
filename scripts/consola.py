# Se carga al abrir la consola de Python desde Neovim. Define nv(), que ejecuta el
# código enviado mostrando cada instrucción y su resultado, como hace R.


def nv(nombre):
    import ast
    import linecache
    import os
    import sys
    import traceback

    ruta = nombre if os.path.exists(nombre) else os.path.join(os.environ["NV_CONSOLA"], nombre + ".py")
    with open(ruta, encoding="utf-8") as f:
        archivo, linea, *codigo = f.read().splitlines()
    archivo, linea = archivo[2:] or "<código>", int(linea[2:])

    # Órdenes de IPython (%timeit, !dir): las ejecuta IPython
    ip = getattr(sys.modules.get("IPython"), "get_ipython", lambda: None)()
    if ip and any(r.lstrip().startswith(("%", "!")) for r in codigo):
        ip.run_cell("\n".join(codigo))
        return

    # Las líneas vacías del comienzo hacen que los errores digan la línea del documento
    texto = [""] * (linea - 1) + codigo
    # Se conserva lo enviado antes, para mostrar también el código de las funciones
    fuente = nv.fuentes.setdefault(archivo, [])
    fuente += ["\n"] * (len(texto) - len(fuente))
    fuente[linea - 1 : len(texto)] = [r + "\n" for r in codigo]
    linecache.cache[archivo] = (0, None, fuente, archivo)
    espacio = sys.modules["__main__"].__dict__
    try:
        arbol = ast.parse("\n".join(texto), archivo)
    except SyntaxError as e:
        traceback.print_exception(type(e), e, None)
        return
    for nodo in arbol.body:
        inicio = min([nodo.lineno, *(d.lineno for d in getattr(nodo, "decorator_list", []))])
        for i, r in enumerate(texto[inicio - 1 : nodo.end_lineno]):
            print(("\033[2m>>>\033[0m " if i == 0 else "\033[2m...\033[0m ") + r)
        # Los gráficos se abren sin bloquear la consola
        mpl = sys.modules.get("matplotlib")
        if mpl and not mpl.is_interactive():
            mpl.interactive(True)
        try:
            exec(compile(ast.Interactive([nodo]), archivo, "single"), espacio)
        except KeyboardInterrupt:
            print("Interrumpido")
            return
        except SystemExit:
            raise
        except BaseException as e:
            # Sin las líneas de esta función en el mensaje de error
            traceback.print_exception(type(e), e, e.__traceback__.tb_next)
            return


nv.fuentes = {}
