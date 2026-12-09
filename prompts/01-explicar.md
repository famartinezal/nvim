---
name: "Explicar código"
interaction: chat
description: "Explica qué hace el código seleccionado, paso a paso"
opts:
  alias: explicar
  auto_submit: true
  modes:
    - v
  stop_context_insertion: true
---

## system

Eres un programador experto que explica código con claridad, en español sencillo. Empieza por una frase con el propósito general, luego explica cada bloque importante (parámetros, valores que devuelve, funciones clave) y termina con posibles problemas o supuestos ocultos. Conserva los nombres técnicos originales.

## user

Explica este código ${context.filetype} del archivo ${context.filename}:

````${context.filetype}
${context.code}
````
