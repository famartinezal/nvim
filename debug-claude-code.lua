-- ============================================================================
-- Script de debugging para claude-code.nvim
-- Ejecutar con: :luafile ~/.config/nvim/debug-claude-code.lua
-- ============================================================================

print("=============================================================")
print("DEBUGGING CLAUDE-CODE.NVIM")
print("=============================================================")
print("")

-- Test 1: Verificar que el plugin está en el directorio
print("1️⃣  VERIFICANDO DIRECTORIO DEL PLUGIN...")
local plugin_path = vim.fn.expand("~/.local/share/nvim/lazy/claude-code.nvim")
local plugin_exists = vim.fn.isdirectory(plugin_path) == 1
print("   Path: " .. plugin_path)
print("   Existe: " .. (plugin_exists and "✅ SÍ" or "❌ NO"))

if plugin_exists then
  local init_file = plugin_path .. "/lua/claude-code/init.lua"
  local init_exists = vim.fn.filereadable(init_file) == 1
  print("   init.lua: " .. (init_exists and "✅ Existe" or "❌ No existe"))
else
  print("   ❌ PROBLEMA: El plugin no está instalado")
  print("   Ejecuta: git clone https://github.com/greggh/claude-code.nvim ~/.local/share/nvim/lazy/claude-code.nvim")
  return
end

print("")

-- Test 2: Verificar runtimepath
print("2️⃣  VERIFICANDO RUNTIMEPATH...")
local rtp = vim.opt.runtimepath:get()
local plugin_in_rtp = false
for _, path in ipairs(rtp) do
  if path:match("claude%-code%.nvim") then
    plugin_in_rtp = true
    print("   ✅ Plugin en runtimepath: " .. path)
    break
  end
end

if not plugin_in_rtp then
  print("   ❌ PROBLEMA: Plugin NO está en runtimepath")
  print("   Lazy.nvim no lo agregó")
end

print("")

-- Test 3: Verificar que el módulo se puede cargar
print("3️⃣  VERIFICANDO CARGA DEL MÓDULO...")
local ok, claude_code = pcall(require, 'claude-code')
print("   require('claude-code'): " .. (ok and "✅ OK" or "❌ FALLÓ"))

if not ok then
  print("   Error: " .. tostring(claude_code))
  return
end

print("   Tipo: " .. type(claude_code))
print("   setup función: " .. (type(claude_code.setup) == "function" and "✅ Existe" or "❌ No existe"))

print("")

-- Test 4: Verificar comandos
print("4️⃣  VERIFICANDO COMANDOS...")
local commands = {
  "ClaudeCode",
  "ClaudeCodeContinue",
  "ClaudeCodeResume",
  "ClaudeCodeVerbose",
}

local commands_found = 0
for _, cmd in ipairs(commands) do
  local exists = vim.fn.exists(":" .. cmd) == 2
  print("   :" .. cmd .. " -> " .. (exists and "✅" or "❌"))
  if exists then
    commands_found = commands_found + 1
  end
end

if commands_found == 0 then
  print("   ❌ PROBLEMA: Ningún comando está registrado")
  print("   El plugin no llamó a setup() o setup() falló")
end

print("")

-- Test 5: Verificar keymaps
print("5️⃣  VERIFICANDO KEYMAPS...")
local leader = vim.g.mapleader or "\\"
print("   Leader key: " .. (leader == " " and "✅ <Space>" or "⚠️  '" .. leader .. "'"))

-- Buscar keymaps de claude-code
local keymaps = vim.api.nvim_get_keymap('n')
local claude_keymaps = {}

for _, map in ipairs(keymaps) do
  if map.lhs then
    local lhs = map.lhs:gsub("^%s+", ""):gsub("%s+$", "")
    -- Buscar leader + ct
    if lhs:match("ct$") or lhs:match(" ct$") then
      table.insert(claude_keymaps, {
        lhs = lhs,
        rhs = map.rhs or "<callback>",
        desc = map.desc or "No description"
      })
    end
  end
end

if #claude_keymaps > 0 then
  print("   ✅ Encontrados " .. #claude_keymaps .. " keymaps relacionados:")
  for _, map in ipairs(claude_keymaps) do
    print("      • " .. map.lhs .. " -> " .. map.rhs)
  end
else
  print("   ❌ PROBLEMA: No se encontró keymap para <leader>ct")
end

print("")

-- Test 6: Verificar Claude CLI
print("6️⃣  VERIFICANDO CLAUDE CLI...")
local claude_executable = vim.fn.executable("claude") == 1
print("   claude en PATH: " .. (claude_executable and "✅ SÍ" or "❌ NO"))

if claude_executable then
  local version_cmd = vim.fn.system("claude --version 2>&1")
  print("   Versión: " .. version_cmd:gsub("\n", ""))
else
  print("   ❌ PROBLEMA: Claude CLI no está instalado o no está en PATH")
  print("   Instala con: npm install -g @anthropics/claude-code")
end

print("")

-- Test 7: Verificar configuración de Lazy
print("7️⃣  VERIFICANDO CONFIGURACIÓN DE LAZY.NVIM...")
local has_lazy, lazy = pcall(require, 'lazy')
if has_lazy then
  print("   ✅ Lazy.nvim cargado")

  -- Buscar el plugin en lazy
  local lazy_plugins = lazy.plugins()
  local found = false

  for _, plugin in ipairs(lazy_plugins) do
    if plugin.name == "claude-code.nvim" or plugin[1] == "greggh/claude-code.nvim" then
      found = true
      print("   ✅ Plugin encontrado en Lazy:")
      print("      • Nombre: " .. (plugin.name or plugin[1]))
      print("      • Lazy: " .. tostring(plugin.lazy))
      print("      • Loaded: " .. tostring(plugin._.loaded ~= nil))
      print("      • Dir: " .. (plugin.dir or "N/A"))

      if plugin.lazy then
        print("   ⚠️  ADVERTENCIA: plugin.lazy = true (debería ser false)")
      end

      if not plugin._.loaded then
        print("   ❌ PROBLEMA: Plugin no está cargado")
        print("   Intenta: :Lazy load claude-code.nvim")
      end

      break
    end
  end

  if not found then
    print("   ❌ PROBLEMA: Plugin NO encontrado en Lazy")
    print("   El archivo de configuración no se está leyendo")
  end
else
  print("   ❌ Lazy.nvim no está cargado")
end

print("")

-- Test 8: Intentar cargar el plugin manualmente
print("8️⃣  INTENTANDO SETUP MANUAL...")
if ok and claude_code and type(claude_code.setup) == "function" then
  local setup_ok, setup_err = pcall(function()
    claude_code.setup({
      window = {
        split_ratio = 0.5,
        position = "botright",
      },
      keymaps = {
        toggle = {
          normal = "<leader>ct",
          terminal = "<leader>ct",
        },
      },
    })
  end)

  print("   Setup manual: " .. (setup_ok and "✅ OK" or "❌ FALLÓ"))

  if not setup_ok then
    print("   Error: " .. tostring(setup_err))
  else
    print("   ✅ Setup completado exitosamente")
    print("   Verifica si ahora funciona :ClaudeCode")
  end
end

print("")
print("=============================================================")
print("RESUMEN")
print("=============================================================")

local issues = {}
if not plugin_exists then table.insert(issues, "Plugin no instalado") end
if not plugin_in_rtp then table.insert(issues, "Plugin no en runtimepath") end
if not ok then table.insert(issues, "Módulo no se puede cargar") end
if commands_found == 0 then table.insert(issues, "Comandos no registrados") end
if #claude_keymaps == 0 then table.insert(issues, "Keymaps no configurados") end
if not claude_executable then table.insert(issues, "Claude CLI no disponible") end

if #issues > 0 then
  print("❌ PROBLEMAS ENCONTRADOS:")
  for i, issue in ipairs(issues) do
    print("   " .. i .. ". " .. issue)
  end
else
  print("✅ Todo parece estar configurado correctamente")
  print("")
  print("Si <leader>ct aún no funciona, intenta:")
  print("   1. :Lazy reload claude-code.nvim")
  print("   2. Reiniciar Neovim completamente")
  print("   3. Ejecutar manualmente: :ClaudeCode")
end

print("=============================================================")
