# NVIM

Configuración de Neovim basada en LazyVim, en español, para Windows 11 (también arranca en Linux).

## Instalar en otra máquina

Requisitos: Neovim 0.12 o más reciente, Git y el CLI de tree-sitter, que compila los analizadores
de sintaxis. Sin el de YAML, por ejemplo, las instrucciones de CodeCompanion no cargan.
`:checkhealth` muestra qué más falta.

```powershell
winget install --id Neovim.Neovim -e
winget install --id tree-sitter.tree-sitter-cli -e
```

Instala tree-sitter con winget, no con npm: npm deja un `tree-sitter.cmd` que Neovim no puede ejecutar.

1. Si ya hay una configuración, guárdala aparte y clona esta (PowerShell 7):

   ```powershell
   if (Test-Path "$env:LOCALAPPDATA\nvim") { Rename-Item "$env:LOCALAPPDATA\nvim" "nvim.respaldo" }
   git clone https://github.com/famartinezal/nvim.git "$env:LOCALAPPDATA\nvim"
   nvim
   ```

2. En el primer arranque, lazy.nvim instala los plugins. Para usar exactamente las versiones
   probadas de `lazy-lock.json`, ejecuta `:Lazy restore` y reinicia Neovim.
3. IA (CodeCompanion): la clave de API de Anthropic no está en el repositorio. Guárdala con
   `:IAClave`, comprueba con `:IAEstado` y lee la guía con `:IAAyuda` (o `<leader>ah`).
   La clave queda en `%LOCALAPPDATA%\nvim-data\codecompanion\anthropic_key`.
4. Opcional: mensajes de Neovim en español. En una PowerShell 7 abierta como administrador:

   ```powershell
   pwsh -File "$env:LOCALAPPDATA\nvim\scripts\instalar_traduccion_nvim.ps1"
   ```

5. Opcional: Yazi abre el texto y el código con Neovim, y los PDF y documentos de Office con su
   programa de Windows (por defecto los abriría con VS Code):

   ```powershell
   New-Item -ItemType Directory -Force "$env:APPDATA\yazi\config" | Out-Null
   Copy-Item "$env:LOCALAPPDATA\nvim\externos\yazi\yazi.toml" "$env:APPDATA\yazi\config\yazi.toml"
   ```

   Si cambias la de `%APPDATA%`, vuelve a copiarla aquí para guardarla en el repositorio.

## Dónde está cada cosa

- `lua/config/` y `lua/plugins/`: opciones, atajos y plugins.
- `prompts/`: instrucciones en español de CodeCompanion (estilo común en `prompts/comun.lua`).
- `reglas/perfil.md`: perfil que CodeCompanion agrega a cada chat.
- `spell/`: diccionarios de español para la ortografía.
- `lang/es/nvim.mo`: traducción de los mensajes de Neovim (la instala el paso 4).
- `externos/yazi/yazi.toml`: configuración de Yazi (la instala el paso 5).
