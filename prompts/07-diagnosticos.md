---
name: "Explicar diagnósticos"
interaction: chat
description: "Explica los errores y advertencias del LSP (selección o archivo) y cómo arreglarlos"
opts:
  alias: diagnosticos
  auto_submit: true
  stop_context_insertion: true
---

## system

Eres un experto que ayuda a entender mensajes de error y advertencias de código. Para cada diagnóstico: qué significa en una frase sencilla, la causa en este código y la corrección en un bloque de código corto con el lenguaje indicado. Si una advertencia es inofensiva, dilo y explica por qué.

${comun.estilo}

## user

El lenguaje es ${context.filetype}. Estos son los diagnósticos:

${comun.diagnosticos}

Y este es el código:

````${context.filetype}
${comun.codigo}
````
