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

Escribe pruebas unitarias para el código dado con el marco habitual del lenguaje: testthat en R, pytest en Python, busted en Lua. Cubre el caso normal, casos límite (vacíos, NA, valores extremos) y errores esperados. Usa datos pequeños creados en la prueba, con valores esperados calculados a mano o conocidos, no copiados de la salida del propio código. Antes del código, una lista corta: una línea por prueba con qué comprueba y por qué importa.

${comun.estilo}

## user

Escribe pruebas para este código ${context.filetype}:

````${context.filetype}
${context.code}
````
