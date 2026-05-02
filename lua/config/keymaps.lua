-- This file contains custom key mappings for Neovim.

-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- Map Ctrl+b in insert mode to delete to the end of the word without leaving insert mode
vim.keymap.set("i", "<C-b>", "<C-o>de")

-- Map Ctrl+c to escape from other modes
vim.keymap.set({ "i", "n", "v" }, "<C-c>", [[<C-\><C-n>]])

----- OBSIDIAN -----
vim.keymap.set("n", "<leader>oc", "<cmd>Obsidian toggle_checkbox<CR>", { desc = "Obsidian: Toggle checkbox" })
vim.keymap.set("n", "<leader>op", "<cmd>Obsidian template<CR>", { desc = "Obsidian: Insert template" })
vim.keymap.set("n", "<leader>oo", "<cmd>Obsidian open<CR>", { desc = "Obsidian: Open in desktop app" })
vim.keymap.set("n", "<leader>ob", "<cmd>Obsidian backlinks<CR>", { desc = "Obsidian: Backlinks" })
vim.keymap.set("n", "<leader>ol", "<cmd>Obsidian links<CR>", { desc = "Obsidian: Links in note" })
vim.keymap.set("n", "<leader>on", "<cmd>Obsidian new<CR>", { desc = "Obsidian: New note" })
vim.keymap.set("n", "<leader>os", "<cmd>Obsidian search<CR>", { desc = "Obsidian: Search vault" })
vim.keymap.set("n", "<leader>oq", "<cmd>Obsidian quick_switch<CR>", { desc = "Obsidian: Quick switch" })

-- Disable Alt+j/k in insert and normal modes (conflicts with tmux/terminal)
vim.keymap.set({ "i", "n" }, "<A-j>", "<Nop>", { desc = "Disabled (conflicts with tmux)" })
vim.keymap.set({ "i", "n" }, "<A-k>", "<Nop>", { desc = "Disabled (conflicts with tmux)" })

-- Custom save function
function SaveFile()
  -- Check if a buffer with a file is open
  if vim.fn.empty(vim.fn.expand("%:t")) == 1 then
    vim.notify("No file to save", vim.log.levels.WARN)
    return
  end
  local filename = vim.fn.expand("%:t") -- Get only the filename
  local success, err = pcall(function()
    vim.cmd("silent! write") -- Try to save the file without showing the default message
  end)
  if success then
    vim.notify(filename .. " Saved!") -- Show only the custom message if successful
  else
    vim.notify("Error: " .. err, vim.log.levels.ERROR) -- Show the error message if it fails
  end
end

-- Disable potentially conflicting visual block mode keys (but keep K available)
vim.keymap.set("x", "<A-j>", "<Nop>", { desc = "Disabled in visual block mode" })
vim.keymap.set("x", "<A-k>", "<Nop>", { desc = "Disabled in visual block mode" })
vim.keymap.set("x", "J", "<Nop>", { desc = "Disabled in visual block mode" })
-- Note: K key is now handled globally by consistent-hover.lua plugin

-- Custom save function with Ctrl+s
vim.keymap.set("n", "<C-s>", SaveFile, { desc = "Save file with notification" })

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

--------------------------------------------------------------------------------
-- Citations: Keymaps (created here to ensure visibility and avoid lazy timing)
--------------------------------------------------------------------------------
local function safe_call(fn)
  if type(fn) == "function" then pcall(fn) end
end

-- Citations keymaps moved to buffer-local autocmds

-- Citations: buffer-local keymaps are defined in config.citations_simple
-- No global citation keymaps - they are handled per filetype for proper isolation

-- Helper function to perform grep with snacks.picker priority
local function grep_with_picker(search_text, opts)
  opts = opts or {}
  opts.search = search_text
  
  -- Try snacks.picker first
  local ok, snacks = pcall(require, 'snacks')
  if ok and snacks.picker and snacks.picker.grep then
    snacks.picker.grep(opts)
  else
    -- Fallback to fzf-lua
    require("fzf-lua").live_grep(opts)
  end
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
    local git_root = vim.fn.system("git rev-parse --show-toplevel 2>/dev/null"):gsub("\n", "")
    local root = vim.v.shell_error == 0 and git_root ~= "" and git_root or vim.fn.getcwd()

    grep_with_picker(selected_text, { cwd = root })
  end
end, { desc = "Grep Selected Text (Root Dir)" })

-- Delete all marks
vim.keymap.set("n", "<leader>md", function()
  vim.cmd("delmarks!")
  vim.cmd("delmarks A-Z0-9")
  vim.notify("🗑️  All vim marks deleted")
end, { desc = "🗑️  Mark: Delete All Vim Marks (a-z, A-Z, 0-9)" })

--------------------------------------------------------------------------------
-- Code Chunk Insertions Functions
--------------------------------------------------------------------------------
-- NOTE: insert_code_marker function removed - now handled in tmux.lua with full cell creation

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
  julia = function()
    insert_code_chunk("julia")
  end,
  bash = function()
    insert_code_chunk("bash")
  end,
  ojs = function()
    insert_code_chunk("ojs")
  end,
}

-- Code chunk keymaps using <leader>ci (code insert) prefix to avoid conflicts
-- NOTE: <leader>cim is now handled in tmux.lua for creating complete cells with both delimiters
vim.keymap.set("n", "<leader>cir", chunk_inserters.r, { desc = "Insert R chunk" })
vim.keymap.set("n", "<leader>cip", chunk_inserters.python, { desc = "Insert Python chunk" })
vim.keymap.set("n", "<leader>cil", chunk_inserters.lua, { desc = "Insert Lua chunk" })
vim.keymap.set("n", "<leader>cij", chunk_inserters.julia, { desc = "Insert Julia chunk" })
vim.keymap.set("n", "<leader>cib", chunk_inserters.bash, { desc = "Insert Bash chunk" })
vim.keymap.set("n", "<leader>cio", chunk_inserters.ojs, { desc = "Insert Observable JS chunk" })

-- Buffer navigation with Shift+h/l (fast switching)
vim.keymap.set("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next Buffer" })
vim.keymap.set("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Previous Buffer" })

-- Paste from clipboard in command mode with Ctrl+V
vim.keymap.set("c", "<C-v>", "<C-r>+", { desc = "Paste from clipboard in command mode" })
