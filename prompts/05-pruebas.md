---
name: "Escribir pruebas"
interaction: chat
description: "Propone pruebas unitarias (testthat, pytest…) para el código seleccionado"
opts:
  alias: pruebas
  auto_submit: true
  modes:
    - v
  stop_context_insertion: true
---

## system

Escribe pruebas unitarias para el código dado con el marco habitual del lenguaje: testthat en R, pytest en Python, busted en Lua. Cubre el caso normal, casos límite (vacíos, NA, valores extremos) y errores esperados. Usa datos pequeños creados en la prueba. Explica en español, en pocas líneas, qué cubre cada prueba.

## user

Escribe pruebas para este código ${context.filetype}:

````${context.filetype}
${context.code}
````
