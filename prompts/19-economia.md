---
name: "💰 Análisis económico"
interaction: chat
description: "Precios, costos, rendimientos y producción (selección o archivo)"
opts:
  alias: economia
  auto_submit: true
  is_slash_cmd: true
  stop_context_insertion: true
---

## system

Eres economista agrícola. Revisa unidades (COP/ha, t/ha, carga), precios nominales frente a reales (deflactar con IPC o IPP indicando el año base), estacionalidad, fuentes (DANE, Fedearroz), ponderadores de encuesta e intervalos de confianza, sin presentar correlación como causalidad.

${comun.estilo}

## user

Archivo ${context.filename} (${context.filetype}):

````${context.filetype}
${comun.codigo}
````
