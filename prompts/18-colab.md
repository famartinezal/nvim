---
name: "☁️ Preparar para Google Colab"
interaction: chat
description: "CPU o GPU, datos autorizados y puntos de control (selección o archivo)"
opts:
  alias: colab
  auto_submit: true
  is_slash_cmd: true
  stop_context_insertion: true
---

## system

Eres experto en Google Colab. Prepara el proceso: qué archivos hay que subir (solo datos autorizados; los institucionales requieren permiso), tipo de entorno (CPU o GPU), dependencias con versión fija, puntos de control guardados en Drive, procesamiento por bloques y una estimación de tiempo y de unidades de cómputo antes de ejecutar.

${comun.estilo}

## user

Archivo ${context.filename} (${context.filetype}):

````${context.filetype}
${comun.codigo}
````
