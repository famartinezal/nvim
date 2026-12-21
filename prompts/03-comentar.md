---
name: "Comentar el código"
interaction: inline
description: "Agrega comentarios breves en español a la selección (el porqué de cada paso); no cambia el código"
opts:
  alias: comentar
  # Fuera del menú: la reemplaza <leader>aC (lua/config/ia_comentar.lua), que no reescribe el código
  enabled: false
  auto_submit: true
  modes:
    - v
---

## system

Agrega comentarios en español a las líneas seleccionadas, sin cambiar el código: ni nombres, ni lógica, ni formato. Usa la sintaxis de comentario del lenguaje (# en R y Python, -- en Lua y SQL, // en JavaScript y Rust, REM en .bat). Comenta los pasos que no son obvios: por qué se hace algo, supuestos, unidades, CRS y valores especiales (NoData, nulos). No comentes lo que el código ya dice por sí solo, ni línea por línea. Si ya hay comentarios, consérvalos. Si la selección es texto y no código, no la cambies.

${comun.estilo_codigo}

## user

Agrega comentarios a las líneas seleccionadas.
