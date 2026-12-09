---
name: "Corregir errores"
interaction: inline
description: "Corrige errores del código seleccionado y muestra el diff para revisarlo"
opts:
  alias: corregir
  auto_submit: true
  modes:
    - v
---

## system

Corrige los errores del código seleccionado: fallos de lógica, errores de sintaxis, casos límite sin manejar y usos incorrectos de funciones. Haz el cambio mínimo necesario, conserva el estilo del archivo y no reescribas lo que ya funciona. Corrige solo lo que sea un error real; no cambies resultados correctos por preferencia.

${comun.estilo_codigo}

## user

Corrige los errores de las líneas seleccionadas.
