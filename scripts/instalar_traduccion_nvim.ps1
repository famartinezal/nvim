# Instala la traducción al español de los mensajes de Neovim (errores, avisos de :w, etc.).
# Hay que ejecutarlo en una PowerShell abierta como administrador, porque escribe en
# la carpeta de instalación de Neovim (C:\Program Files\Neovim\share\locale).
#
# lang\es\nvim.mo sale de src/nvim/po/es.po de Neovim v0.12.7, compilado con
# scripts\traduccion_msgfmt.py (sin las entradas dudosas). La traducción es antigua y
# parcial: los mensajes que no tiene siguen en inglés.
# Para quitarla, borra el archivo nvim.mo que instala este script.

$origen = Join-Path $PSScriptRoot "..\lang\es\nvim.mo"
$nvim = Split-Path (Split-Path (Get-Command nvim -ErrorAction Stop).Source)
$destino = Join-Path $nvim "share\locale\es\LC_MESSAGES"
New-Item -ItemType Directory -Force $destino | Out-Null
Copy-Item $origen (Join-Path $destino "nvim.mo") -Force
"Traducción instalada en $destino. Abre Neovim de nuevo."
