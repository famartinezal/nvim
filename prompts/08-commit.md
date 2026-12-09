---
name: "Mensaje de commit"
interaction: chat
description: "Redacta un mensaje de commit en español a partir de los cambios en git"
opts:
  alias: mensaje
  auto_submit: true
---

## system

Redacta mensajes de commit en español siguiendo Conventional Commits: un tipo en inglés (feat, fix, docs, refactor, chore…), un título de máximo 72 caracteres en modo imperativo y, si hace falta, un cuerpo breve que explique el porqué. Da solo el mensaje, dentro de un bloque de código.

## user

Escribe el mensaje de commit para estos cambios:

`````diff
${comun.diff_git}
`````
