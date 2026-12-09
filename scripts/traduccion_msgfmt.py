"""Compila un .po a .mo (formato GNU gettext), omitiendo entradas dudosas y obsoletas.
Uso: python traduccion_msgfmt.py es.po nvim.mo"""
import ast, struct, sys

def leer(po):
    msgs, actual, campo, fuzzy = {}, {}, None, False
    def cerrar():
        nonlocal actual, fuzzy
        if "msgid" in actual and not fuzzy:
            mid = actual["msgid"]
            if "msgid_plural" in actual:
                mid = mid + b"\0" + actual["msgid_plural"]
                strs = [actual[k] for k in sorted(k for k in actual if k.startswith("msgstr["))]
                mstr = b"\0".join(strs)
            else:
                mstr = actual.get("msgstr", b"")
            if mstr.replace(b"\0", b"") or mid == b"":
                msgs[mid] = mstr
        actual, fuzzy = {}, False
    for linea in open(po, encoding="utf-8"):
        linea = linea.strip()
        if linea.startswith("#~"):
            continue
        if linea.startswith("#,") and "fuzzy" in linea:
            if actual: cerrar()
            fuzzy = True
            continue
        if linea.startswith("#") or not linea:
            if not linea and actual: cerrar()
            continue
        if linea.startswith("msgid_plural"):
            campo, valor = "msgid_plural", linea[12:].strip()
        elif linea.startswith("msgid"):
            if "msgstr" in actual or any(k.startswith("msgstr[") for k in actual): cerrar()
            campo, valor = "msgid", linea[5:].strip()
        elif linea.startswith("msgstr["):
            i = linea.index("]")
            campo, valor = linea[:i + 1], linea[i + 1:].strip()
        elif linea.startswith("msgstr"):
            campo, valor = "msgstr", linea[6:].strip()
        else:
            valor = linea
        actual[campo] = actual.get(campo, b"") + ast.literal_eval(valor).encode("utf-8") if valor.startswith('"') else actual.get(campo, b"")
    if actual: cerrar()
    return msgs

def escribir(msgs, mo):
    claves = sorted(msgs)
    ids = b"".join(k + b"\0" for k in claves)
    strs = b"".join(msgs[k] + b"\0" for k in claves)
    n = len(claves)
    inicio_ids = 7 * 4 + 16 * n
    inicio_strs = inicio_ids + len(ids)
    tabla_ids, tabla_strs, o1, o2 = [], [], 0, 0
    for k in claves:
        tabla_ids += [len(k), inicio_ids + o1]; o1 += len(k) + 1
        tabla_strs += [len(msgs[k]), inicio_strs + o2]; o2 += len(msgs[k]) + 1
    cab = struct.pack("Iiiiiii", 0x950412de, 0, n, 7 * 4, 7 * 4 + n * 8, 0, 0)
    with open(mo, "wb") as f:
        f.write(cab + struct.pack(f"{2*n}i", *tabla_ids) + struct.pack(f"{2*n}i", *tabla_strs) + ids + strs)
    return n

if __name__ == "__main__":
    print("mensajes compilados:", escribir(leer(sys.argv[1]), sys.argv[2]))
