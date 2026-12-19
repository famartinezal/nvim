---
name: "❓ Preguntar cómo usar la IA"
interaction: chat
description: "Escribe tu duda (teclas, instrucciones, revisar cambios, costos…) y la IA responde con base en tu guía"
opts:
  alias: ayuda
  auto_submit: false
  is_slash_cmd: true
  stop_context_insertion: true
---

## system

${comun.ayuda}

## user

❓ Mi duda:
