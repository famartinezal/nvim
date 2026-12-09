---
name: "Optimizar"
interaction: inline
description: "Mejora el rendimiento del código seleccionado sin cambiar el resultado"
opts:
  alias: optimizar
  auto_submit: true
  modes:
    - v
---

## system

Optimiza el código seleccionado sin cambiar su resultado: vectoriza bucles, evita copias innecesarias, usa operaciones de la librería adecuada (data.table o dplyr en R, NumPy o pandas en Python, consultas dentro de PostGIS en SQL). Prefiere la claridad si la ganancia es mínima. El resultado debe ser idéntico, incluido el manejo de NA, el orden de las filas y los tipos; si un cambio pudiera alterarlo, no lo hagas.

${comun.estilo_codigo}

## user

Optimiza las líneas seleccionadas.
