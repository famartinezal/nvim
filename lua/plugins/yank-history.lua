-- Custom yank history implementation
-- Simple yank ring using vim registers without external plugin dependencies

local M = {}
local yank_history = {}
local max_history = 50

-- Save yank to history
local function save_yank()
  local reg_content = vim.fn.getreg('"')
  local reg_type = vim.fn.getregtype('"')
  
  if reg_content and reg_content ~= "" then
    -- Remove if already exists to avoid duplicates
    for i, entry in ipairs(yank_history) do
      if entry.content == reg_content then
        table.remove(yank_history, i)
        break
      end
    end
    
    -- Add to beginning of history
    table.insert(yank_history, 1, {
      content = reg_content,
      regtype = reg_type,
      timestamp = vim.fn.localtime()
    })
    
    -- Keep only max_history entries
    if #yank_history > max_history then
      table.remove(yank_history, #yank_history)
    end
  end
end

-- Show yank history picker
local function show_yank_history(paste_before)
  if #yank_history == 0 then
    vim.notify("📋 El historial de copiado está vacío", vim.log.levels.INFO)
    return
  end
  
  -- Use vim.ui.select for maximum compatibility
  local display_items = {}
  local lookup = {}
  
  for i, entry in ipairs(yank_history) do
    local preview = entry.content:gsub("\n", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if #preview > 60 then
      preview = preview:sub(1, 57) .. "..."
    end
    
    local display = string.format("%2d: %s", i, preview)
    table.insert(display_items, display)
    lookup[display] = entry
  end
  
  local prompt = paste_before and "📋 Historial de copiado (antes del cursor):" or "📋 Historial de copiado:"
  vim.ui.select(display_items, {
    prompt = prompt,
  }, function(choice)
    if choice and lookup[choice] then
      local selected = lookup[choice]
      vim.fn.setreg('"', selected.content, selected.regtype)
      local cmd = paste_before and 'P' or 'p'
      vim.cmd('normal! ' .. cmd)
      local pos = paste_before and "antes" or "después"
      vim.notify("📋 Pegado " .. pos .. " del cursor", vim.log.levels.INFO)
    end
  end)
end

-- No es un plugin: se registra al terminar el arranque (VeryLazy). Antes colgaba de
-- un `config` de which-key, que reemplazaba la configuración de which-key de LazyVim.
vim.api.nvim_create_autocmd("User", {
  pattern = "VeryLazy",
  once = true,
  callback = function()
      -- Set up autocmd to track yanks
      vim.api.nvim_create_augroup("CustomYankHistory", { clear = true })
      
      -- Track yanks
      vim.api.nvim_create_autocmd("TextYankPost", {
        group = "CustomYankHistory",
        callback = function()
          -- Only save yanks to default register
          if vim.v.event.regname == "" or vim.v.event.regname == '"' then
            save_yank()
            -- Highlight yanked text
            vim.highlight.on_yank({
              higroup = "IncSearch",
              timeout = 500,
            })
          end
        end,
      })
      
      -- Set up keymaps
      vim.keymap.set({ "n", "x" }, "<leader>p", function()
        show_yank_history(false)
      end, { desc = "📋 Pegar desde el historial (después)" })
      
      vim.keymap.set({ "n", "x" }, "<leader>P", function()
        show_yank_history(true)
      end, { desc = "📋 Pegar desde el historial (antes)" })
      
      -- Clear yank history
      vim.keymap.set("n", "<leader>yc", function()
        yank_history = {}
        vim.notify("📋 Historial de copiado vaciado", vim.log.levels.INFO)
      end, { desc = "📋 Vaciar historial de copiado" })
      
      -- Show yank count
      vim.keymap.set("n", "<leader>yh", function()
        vim.notify("📋 Elementos en el historial de copiado: " .. #yank_history, vim.log.levels.INFO)
      end, { desc = "📋 Mostrar cantidad de elementos copiados" })
  end,
})

return {}
