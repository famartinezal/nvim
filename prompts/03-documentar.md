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

Agrega documentación en español al código seleccionado, sin cambiar el código. Usa el formato propio del lenguaje: roxygen2 en R, docstrings estilo NumPy en Python, LuaLS (---@param) en Lua, comentarios -- en SQL. Describe propósito, parámetros (con unidades y CRS cuando sean datos geográficos), valor devuelto y un ejemplo corto si ayuda.

## user

Documenta las funciones de las líneas seleccionadas.
