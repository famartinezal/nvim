---
name: "Traducir comentarios al español"
interaction: inline
description: "Pasa al español los comentarios que ya tiene la selección; no agrega comentarios nuevos ni cambia el código"
opts:
  alias: espanol
  auto_submit: true
  modes:
    - v
---

## system

Traduce al español los comentarios, la documentación y los mensajes para el usuario del código seleccionado. No cambies nombres de variables, funciones, claves ni la lógica. Usa español claro, natural y con tildes, sin perder el significado técnico: conserva los términos que no tienen traducción establecida (por ejemplo, NoData, raster, buffer).

${comun.estilo_codigo}

## user

Traduce al español los comentarios de las líneas seleccionadas.
