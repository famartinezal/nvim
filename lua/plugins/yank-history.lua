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
  
  -- Cada fila muestra el texto copiado (no un número); el panel de la derecha muestra
  -- el texto completo, con todas sus líneas, para elegir bien antes de pegar.
  local function resumen(entry)
    local lineas = select(2, entry.content:gsub("\n", "")) + (entry.content:sub(-1) == "\n" and 0 or 1)
    local texto = entry.content:gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")
    if vim.fn.strchars(texto) > 70 then
      texto = vim.fn.strcharpart(texto, 0, 67) .. "…"
    end
    return lineas > 1 and ("%s  (%d líneas)"):format(texto, lineas) or texto
  end

  local prompt = paste_before and "📋 Historial de copiado · pegar antes del cursor" or "📋 Historial de copiado · pegar"
  local ok, ia = pcall(require, "config.ia")
  -- El menú, al cerrarse, sale del modo insertar y corre el cursor un carácter a la
  -- izquierda: se guarda dónde estaba para pegar ahí.
  local ventana, cursor = vim.api.nvim_get_current_win(), vim.api.nvim_win_get_cursor(0)
  vim.ui.select(yank_history, {
    prompt = prompt,
    format_item = resumen,
    snacks = ok and ia.select_largo(function(entry)
      return entry.content
    end) or nil,
  }, function(selected)
    if selected then
      -- Con clipboard=unnamedplus, «p» pega del portapapeles y no del registro «"»:
      -- se pegaba lo último copiado y no lo elegido. Se pega directo con nvim_put y
      -- lo elegido queda también en el portapapeles, para que el siguiente «p» lo repita.
      local rt = selected.regtype:sub(1, 1)
      local tipo = (rt == "V" and "l") or (rt == "\22" and "b") or "c"
      local lineas = vim.split(selected.content, "\n", { plain = true })
      if tipo == "l" and lineas[#lineas] == "" then
        table.remove(lineas)
      end
      vim.fn.setreg('"', selected.content, selected.regtype)
      if vim.o.clipboard:find("unnamed") then
        pcall(vim.fn.setreg, vim.o.clipboard:find("unnamedplus") and "+" or "*", selected.content, selected.regtype)
      end
      -- Esperar a que el menú se cierre y vuelva el modo normal antes de pegar.
      vim.schedule(function()
        if vim.api.nvim_win_is_valid(ventana) then
          vim.api.nvim_set_current_win(ventana)
          pcall(vim.api.nvim_win_set_cursor, ventana, cursor)
        end
        vim.api.nvim_put(lineas, tipo, not paste_before, true)
      end)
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
      
      -- Ver el historial y elegir qué pegar (antes solo mostraba cuántos había)
      vim.keymap.set("n", "<leader>yh", function()
        show_yank_history(false)
      end, { desc = "📋 Ver historial de copiado y pegar" })
  end,
})

return {}
