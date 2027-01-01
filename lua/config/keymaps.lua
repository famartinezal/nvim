-- This file contains custom key mappings for Neovim.

-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Map Ctrl+b in insert mode to delete to the end of the word without leaving insert mode
vim.keymap.set("i", "<C-b>", "<C-o>de")

-- Map Ctrl+c to escape from other modes
vim.keymap.set({ "i", "n", "v" }, "<C-c>", [[<C-\><C-n>]])

----- OBSIDIAN -----
vim.keymap.set("n", "<leader>oc", "<cmd>Obsidian toggle_checkbox<CR>", { desc = "Obsidian: Marcar o desmarcar casilla" })
vim.keymap.set("n", "<leader>op", "<cmd>Obsidian template<CR>", { desc = "Insertar plantilla de nota" })
vim.keymap.set("n", "<leader>oo", "<cmd>Obsidian open<CR>", { desc = "Obsidian: Abrir en la aplicación de escritorio" })
vim.keymap.set("n", "<leader>ob", "<cmd>Obsidian backlinks<CR>", { desc = "Obsidian: Ver enlaces entrantes" })
vim.keymap.set("n", "<leader>ol", "<cmd>Obsidian links<CR>", { desc = "Obsidian: Ver enlaces de la nota" })
vim.keymap.set("n", "<leader>on", "<cmd>Obsidian new<CR>", { desc = "Obsidian: Crear nota" })
vim.keymap.set("n", "<leader>os", "<cmd>Obsidian search<CR>", { desc = "Obsidian: Buscar en la bóveda" })
vim.keymap.set("n", "<leader>oq", "<cmd>Obsidian quick_switch<CR>", { desc = "Obsidian: Abrir nota rápidamente" })
vim.keymap.set("n", "<leader>od", "<cmd>Obsidian today<CR>", { desc = "Obsidian: Nota de hoy (diario)" })
vim.keymap.set("n", "<leader>oy", "<cmd>Obsidian yesterday<CR>", { desc = "Obsidian: Nota de ayer" })
vim.keymap.set("n", "<leader>og", "<cmd>Obsidian tags<CR>", { desc = "Obsidian: Buscar por etiquetas" })
vim.keymap.set("n", "<leader>oP", "<cmd>Obsidian properties<CR>", { desc = "Obsidian: Buscar por propiedades (tipo, estado…)" })

-- <leader>qq de LazyVim cierra Neovim («Quit All»). Antes ese atajo abría Quickfix (ahora
-- <leader>xq): se quita para no cerrar el editor por costumbre. Para salir: :qa
pcall(vim.keymap.del, "n", "<leader>qq")

-- Alt+j/k desactivados en inserción y normal (LazyVim los usa para mover líneas)
vim.keymap.set({ "i", "n" }, "<A-j>", "<Nop>", { desc = "Desactivado" })
vim.keymap.set({ "i", "n" }, "<A-k>", "<Nop>", { desc = "Desactivado" })

-- Custom save function
function SaveFile()
  -- Check if a buffer with a file is open
  if vim.fn.empty(vim.fn.expand("%:t")) == 1 then
    vim.notify("No hay archivo para guardar", vim.log.levels.WARN)
    return
  end
  local filename = vim.fn.expand("%:t") -- Get only the filename
  local success, err = pcall(function()
    vim.cmd("silent write") -- Try to save the file without showing the default message
  end)
  if not success then
    vim.notify("Error: " .. err, vim.log.levels.ERROR) -- Show the error message if it fails
  elseif vim.bo.modified then
    -- Si se rechaza la confirmación de escritura, `write` termina sin error y sin guardar
    vim.notify(filename .. " NO se guardó", vim.log.levels.ERROR)
  else
    vim.notify(filename .. " Saved!") -- Show only the custom message if successful
  end
end

-- Disable potentially conflicting visual block mode keys (but keep K available)
vim.keymap.set("x", "<A-j>", "<Nop>", { desc = "Desactivado en modo bloque visual" })
vim.keymap.set("x", "<A-k>", "<Nop>", { desc = "Desactivado en modo bloque visual" })
vim.keymap.set("x", "J", "<Nop>", { desc = "Desactivado en modo bloque visual" })
-- Note: K key is now handled globally by consistent-hover.lua plugin

-- Custom save function with Ctrl+s
vim.keymap.set("n", "<C-s>", SaveFile, { desc = "Guardar archivo (con aviso)" })

-- Helper function to get selected text from visual mode
local function get_selected_text()
  local start_pos = vim.fn.getpos("'<")
  local end_pos = vim.fn.getpos("'>")
  local lines = vim.fn.getline(start_pos[2], end_pos[2])

  if #lines == 0 then
    return nil
  end

  -- Handle single line selection
  if #lines == 1 then
    lines[1] = string.sub(lines[1], start_pos[3], end_pos[3])
  else
    -- Handle multi-line selection
    lines[1] = string.sub(lines[1], start_pos[3])
    lines[#lines] = string.sub(lines[#lines], 1, end_pos[3])
  end

local selected_text = table.concat(lines, "\n")
  -- Escape special characters for grep
  return vim.fn.escape(selected_text, "\\.*[]^$()+?{}")
end

-- Los atajos de citas están en config/citations_simple.lua (locales a cada búfer)

-- Citations: buffer-local keymaps are defined in config.citations_simple
-- No global citation keymaps - they are handled per filetype for proper isolation

-- Ctrl+h/j/k/l: moverse entre ventanas de Neovim y, en el borde, entre paneles de Herdr
for tecla, direccion in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  vim.keymap.set("n", "<C-" .. tecla .. ">", function()
    require("config.herdr").mover(tecla, direccion)
  end, { desc = "Ir a la ventana o panel vecino (" .. tecla .. ")" })
end

local function grep_with_picker(search_text, opts)
  opts = opts or {}
  opts.search = search_text
  Snacks.picker.grep(opts)
end

-- Grep keybinding for visual mode - search selected text
vim.keymap.set("v", "<leader>sg", function()
  local selected_text = get_selected_text()
  if selected_text then
    grep_with_picker(selected_text)
  end
end, { desc = "Grep Selected Text" })

-- Grep keybinding for visual mode with G - search selected text at root level
vim.keymap.set("v", "<leader>sG", function()
  local selected_text = get_selected_text()
  if selected_text then
    -- Get git root or fallback to cwd
    local root = vim.fs.root(0, ".git") or vim.fn.getcwd()

    grep_with_picker(selected_text, { cwd = root })
  end
end, { desc = "Grep Selected Text (Root Dir)" })

-- Delete all marks
vim.keymap.set("n", "<leader>md", function()
  vim.cmd("delmarks!")
  vim.cmd("delmarks A-Z0-9")
  vim.notify("🧹 Marcas de Vim borradas")
end, { desc = "🧹 Borrar las marcas de Vim (a-z, A-Z, 0-9)" })

--------------------------------------------------------------------------------
-- Code Chunk Insertions Functions
--------------------------------------------------------------------------------
-- NOTE: insert_code_marker function removed - now handled in herdr.lua with full cell creation

local function insert_code_chunk(lang)
  local is_in_chunk = require("otter.keeper").get_current_language_context()
  local template = is_in_chunk and [[o```<cr><cr>```{%s}<esc>o]] or [[o```{%s}<cr>```<esc>O]]
  local keys = string.format(template, lang)
  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(keys, true, false, true), "n", false)
end

local chunk_inserters = {
  r = function()
    insert_code_chunk("r")
  end,
  python = function()
    insert_code_chunk("python")
  end,
  lua = function()
    insert_code_chunk("lua")
  end,
  bash = function()
    insert_code_chunk("bash")
  end,
  ojs = function()
    insert_code_chunk("ojs")
  end,
}

-- Bloques de código: todas las inserciones se agrupan bajo <leader>i.

vim.keymap.set("n", "<leader>ir", chunk_inserters.r, { desc = "Insertar bloque de R" })
vim.keymap.set("n", "<leader>ip", chunk_inserters.python, { desc = "Insertar bloque de Python" })
vim.keymap.set("n", "<leader>il", chunk_inserters.lua, { desc = "Insertar bloque de Lua" })
vim.keymap.set("n", "<leader>ib", chunk_inserters.bash, { desc = "Insertar bloque de Bash" })
vim.keymap.set("n", "<leader>io", chunk_inserters.ojs, { desc = "Insertar bloque de Observable JS" })

-- Buffer navigation with Shift+h/l (fast switching)
vim.keymap.set("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Búfer siguiente" })
vim.keymap.set("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Búfer anterior" })

-- Paste from clipboard in command mode with Ctrl+V
vim.keymap.set("c", "<C-v>", "<C-r>+", { desc = "Pegar del portapapeles en la línea de comandos" })
