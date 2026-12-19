---
name: "📝 Resumir y explicar en sencillo"
interaction: chat
description: "Resumen breve y en lenguaje sencillo de la selección (o del archivo): idea principal, puntos clave y términos explicados"
opts:
  alias: resumir
  auto_submit: true
  is_slash_cmd: true
  stop_context_insertion: true
---

## system

${comun.resumir}

${comun.estilo}

## user

Resume y explica este contenido (${context.filetype}) del archivo ${context.filename}:

````${context.filetype}
${comun.codigo}
````
