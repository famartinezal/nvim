-- Simple citations module using fzf-lua with preview
-- Supports LaTeX (\cite{key}), Typst (#cite(<key>)), and Markdown ([@key])
-- Typst format follows: https://typst.app/docs/reference/model/cite/

local M = {}

local function get_bib()
  return vim.fn.expand("~/Dropbox/cy_colombia/code/biblio.bib")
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

local function insert_citation()
  local bib_file = get_bib()
  if vim.fn.filereadable(bib_file) == 0 then return end
  local ft = vim.bo.filetype

  local ok, fzf = pcall(require, "fzf-lua")
  if ok then
    fzf.fzf_exec(function(cb)
      local cmd = 'rg --no-heading "^@" ' .. vim.fn.shellescape(bib_file)
      local handle = io.popen(cmd)
      if handle then
        for line in handle:lines() do
          local key = line:match("^@%w+{([^,]+)")
          local type_info = line:match("^@(%w+)")
          if key and type_info then
            cb(string.format("%s (%s)", key, type_info))
          end
        end
        handle:close()
      end
      cb()
    end, {
      prompt = "📚 Citación ⟩ ",
      winopts = { height = 0.8, width = 0.9, preview = { border = "rounded", title = "Preview" } },
      preview = string.format([[key=$(echo {} | awk '{print $1}')
if [ -n "$key" ]; then
  awk -v key="$key" '
    $0 ~ "^@[^{]+{" key "," { found=1; print; next }
    found && /^}$/ { print; found=0; exit }
    found { print }
  ' %s
else
  echo "Select a citation to preview"
fi]], vim.fn.shellescape(bib_file)),
      fzf_opts = { ["--preview-window"] = "right:50%:nohidden:wrap" },
      actions = {
        ["default"] = function(selected)
          if not (selected and #selected > 0) then return end
          local key = selected[1]:match("^([^%s]+)")
          if not key then return end
          insert_at_cursor(make_citation(ft, key))
        end,
      },
    })
    return
  end

  -- Fallback: insert first match
  local output = vim.fn.system('rg --no-heading "^@" ' .. vim.fn.shellescape(bib_file))
  local lines = vim.split(output, "\n", { trimempty = true })
  if #lines == 0 then return end
  local first_key = lines[1]:match("^@%w+{([^,]+)")
  if not first_key then return end
  insert_at_cursor(make_citation(ft, first_key))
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
    local citation_keys = { "<leader>tb", "<leader>ty", "<leader>qc" }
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
      vim.keymap.set("n", "<leader>tb", insert_citation, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Insert LaTeX Citation (\\cite{key})"
      })
      vim.keymap.set("n", "<leader>qb", open_bibliography, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Open Bibliography"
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
      vim.keymap.set("n", "<leader>qc", insert_citation, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Insert Quarto Citation ([@key])"
      })
      vim.keymap.set("n", "<leader>qb", open_bibliography, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Open Bibliography"
      })
    end,
  })

  -- Typst files: keymap managed in plugins/typst.lua to avoid timing issues
  -- The <leader>ty keymap is registered directly in typst.lua after FileType detection
  -- This ensures proper loading order after which-key initialization
  vim.api.nvim_create_autocmd("FileType", {
    group = grp,
    pattern = { "typst" },
    callback = function()
      local buf = vim.api.nvim_get_current_buf()
      -- Only set the bibliography keymap here; <leader>ty is handled in typst.lua
      vim.keymap.set("n", "<leader>qb", open_bibliography, {
        buffer = buf,
        silent = true,
        noremap = true,
        desc = "Open Bibliography"
      })
    end,
  })
end

return M

