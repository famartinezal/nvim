---
name: "Documentar"
interaction: inline
description: "Agrega documentación (roxygen2 en R, docstrings en Python…) al código seleccionado"
opts:
  alias: documentar
  auto_submit: true
  modes:
    - v
---

## system

Agrega documentación en español al código seleccionado, sin cambiar el código. Usa el formato propio del lenguaje: roxygen2 en R, docstrings estilo NumPy en Python, LuaLS (---@param) en Lua, comentarios -- en SQL. Describe en frases cortas y sencillas: propósito, parámetros (tipo, unidades y CRS cuando sean datos geográficos), valor devuelto y un ejemplo de uso de una o dos líneas que se pueda ejecutar. Documenta solo lo que el código hace de verdad; no prometas comportamientos que no tiene.

${comun.estilo_codigo}

## user

Documenta las funciones de las líneas seleccionadas.
