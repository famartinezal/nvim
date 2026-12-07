-- Simple citations module using Snacks.picker with preview
-- Supports LaTeX (\cite{key}), Typst (#cite(<key>)), and Markdown ([@key])
-- Typst format follows: https://typst.app/docs/reference/model/cite/

local M = {}

local function get_bib()
  return require("config.rutas").bibliografia
end

local function insert_at_cursor(text)
  local row, col = unpack(vim.api.nvim_win_get_cursor(0))
  vim.api.nvim_buf_set_text(0, row - 1, col, row - 1, col, { text })
  vim.api.nvim_win_set_cursor(0, { row, col + #text })
end

local function make_citation(ft, key)
  if ft == "tex" or ft == "latex" then
    return "\\cite{" .. key .. "}"
  elseif ft == "typst" then
    return "#cite(<" .. key .. ">)"
  else
    return "[@" .. key .. "]"
  end
end

-- Lee la bibliografía: una entrada va desde "@tipo{clave," hasta la siguiente
local function leer_entradas(bib_file)
  local entradas, actual = {}, nil
  for linea in io.lines(bib_file) do
    linea = linea:gsub("\r$", "")
    local tipo, clave = linea:match("^%s*@(%w+)%s*{%s*([^,%s]+)")
    if clave then
      actual = { tipo = tipo, clave = clave, lineas = {} }
      entradas[#entradas + 1] = actual
    end
    if actual then actual.lineas[#actual.lineas + 1] = linea end
  end
  return entradas
end

local function insert_citation()
  local bib_file = get_bib()
  if vim.fn.filereadable(bib_file) == 0 then
    vim.notify("No encuentro la bibliografía: " .. bib_file, vim.log.levels.WARN)
    return
  end
  local ft = vim.bo.filetype
  local items = {}
  for i, e in ipairs(leer_entradas(bib_file)) do
    local entrada = table.concat(e.lineas, "\n")
    items[i] = {
      idx = i,
      text = entrada, -- permite buscar también por autor, título o año
      clave = e.clave,
      tipo = e.tipo,
      preview = { text = entrada, ft = "bib" },
    }
  end
  Snacks.picker.pick({
    title = "Citación",
    items = items,
    preview = "preview",
    format = function(item)
      return { { item.clave }, { "  " .. item.tipo, "Comment" } }
    end,
    confirm = function(picker, item)
      picker:close()
      if item then
        vim.schedule(function() insert_at_cursor(make_citation(ft, item.clave)) end)
      end
    end,
  })
end

local function open_bibliography()
  local bib_file = get_bib()
  if vim.fn.filereadable(bib_file) == 1 then vim.cmd("edit " .. bib_file) end
end

function M.setup()
  -- Commands
  pcall(vim.api.nvim_create_user_command, "InsertCitation", insert_citation, {})
  pcall(vim.api.nvim_create_user_command, "OpenBibliography", open_bibliography, {})

  -- Globals for direct calls if needed
  _G.InsertCitation = insert_citation
  _G.OpenBibliography = open_bibliography

  -- Buffer-local keymaps by filetype with proper isolation
  local grp = vim.api.nvim_create_augroup("CitationsKeymaps", { clear = true })

  -- Helper function to safely delete buffer-local keymaps
  local function safe_keymap_del(mode, lhs, opts)
    pcall(vim.keymap.del, mode, lhs, opts)
  end

  -- Helper function to clear all citation keymaps for a buffer
  local function clear_citation_keymaps(buf)
    local citation_keys = { "<leader>tb", "<leader>ty", "<leader>qc", "<leader>ic" }
    for _, key in ipairs(citation_keys) do
      safe_keymap_del("n", key, { buffer = buf })
    end
  end

  -- LaTeX/TeX files: only \cite{key} format
  vim.api.nvim_create_autocmd("FileType", {
    group = grp,
    pattern = { "tex", "latex" },
    callback = function()
      local buf = vim.api.nvim_get_current_buf()
      -- Clear any existing citation keymaps first
      clear_citation_keymaps(buf)
      -- Set only LaTeX-specific keymaps
      vim.keymap.set("n", "<leader>ic", insert_citation, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Insertar cita LaTeX (\\cite{clave})"
      })
      vim.keymap.set("n", "<leader>qb", open_bibliography, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Abrir bibliografía"
      })
    end,
  })

  -- Markdown/Quarto files: only [@key] format
  vim.api.nvim_create_autocmd("FileType", {
    group = grp,
    pattern = { "quarto", "markdown", "rmd" },
    callback = function()
      local buf = vim.api.nvim_get_current_buf()
      -- Clear any existing citation keymaps first
      clear_citation_keymaps(buf)
      -- Set only Quarto/Markdown-specific keymaps
      vim.keymap.set("n", "<leader>ic", insert_citation, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Insertar cita Quarto ([@clave])"
      })
      vim.keymap.set("n", "<leader>qb", open_bibliography, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Abrir bibliografía"
      })
    end,
  })

  -- Typst: formato #cite(<clave>)
  vim.api.nvim_create_autocmd("FileType", {
    group = grp,
    pattern = { "typst" },
    callback = function()
      local buf = vim.api.nvim_get_current_buf()
      vim.keymap.set("n", "<leader>ic", insert_citation, {
        buffer = buf,
        silent = true,
        desc = "Insertar cita Typst (#cite(<clave>))"
      })
      vim.keymap.set("n", "<leader>qb", open_bibliography, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Abrir bibliografía"
      })
    end,
  })
end

return M

