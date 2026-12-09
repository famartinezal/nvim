-- Quicker.nvim - Enhanced quickfix window experience
-- https://github.com/stevearc/quicker.nvim
-- 
-- Features:
-- - Enhanced quickfix and location list UI
-- - Export quicklists to various formats
-- - Better navigation and filtering
-- - Integration with existing workflow

return {
  "stevearc/quicker.nvim",
  event = { "FileType qf", "VeryLazy" }, -- Load on quickfix or after startup
  cmd = { "QuickerToggle", "QuickerOpen", "QuickerClose" }, -- Add commands for direct access
  config = function()
    local quicker = require("quicker")
    
    quicker.setup({
      keys = {
        {
          ">",
          function()
            require("quicker").expand({ before = 2, after = 2, add_to_existing = true })
          end,
          desc = "Ampliar contexto de Quickfix",
        },
        {
          "<",
          function()
            require("quicker").collapse()
          end,
          desc = "Reducir contexto de Quickfix",
        },
        {
          "H",
          function()
            require("quicker").older()
          end,
          desc = "Lista Quickfix anterior",
        },
        {
          "L",
          function()
            require("quicker").newer()
          end,
          desc = "Lista Quickfix siguiente",
        },
        -- Export functionality - avoid conflicts with existing keybindings
        {
          "<leader>qe",
          function()
            local opts = {
              -- Export to various formats
              format = "markdown", -- Can be "json", "csv", "markdown", etc.
              filename = "quickfix_export_" .. os.date("%Y%m%d_%H%M%S") .. ".md",
            }
            require("quicker").export(opts)
          end,
          desc = "Exportar lista Quickfix",
        },
      },
      -- Highlight configuration for better visibility
      highlight = {
        lsp = true,
        load_buffers = false, -- Evitar bufload para prevenir E325 ATTENTION
        treesitter = false,   -- Evitar parseo extra en fondos
      },
      -- Enhanced appearance
      borders = {
        vert = "│",
        top_left = "┌",
        top_right = "┐",
        bot_left = "└", 
        bot_right = "┘",
        horizontal = "─",
      },
      -- Performance optimizations
      max_filename_width = function()
        return math.floor(vim.o.columns * 0.3)
      end,
      -- Close quickfix when selecting entry (can be disabled)
      close_on_select = true, -- Cerrar quickfix al seleccionar entrada
      -- Type-specific options
      type_icons = {
        E = "󰅙", -- Error
        W = "󰀦", -- Warning  
        I = "󰋼", -- Info
        N = "󰎚", -- Note
        H = "󰌵", -- Hint
      },
      -- Header configuration
      header = {
        enabled = true,
        format = function(info)
          if info.title then
            return string.format(" %s (%d of %d) ", info.title, info.idx, info.size)
          else
            return string.format(" Quickfix (%d of %d) ", info.idx, info.size)
          end
        end,
      },
    })

    -- Enhanced export function with multiple formats and better snacks integration
    local function export_quickfix_enhanced()
      local qf_list = vim.fn.getqflist()
      if #qf_list == 0 then
        vim.notify("No hay entradas de Quickfix para exportar", vim.log.levels.WARN)
        return
      end

      -- Export format selection using snacks picker
      local formats = {
        { name = "Markdown", ext = "md", desc = "Markdown con metadatos" },
        { name = "JSON", ext = "json", desc = "JSON estructurado para programas" },
        { name = "CSV", ext = "csv", desc = "Valores separados por comas para hojas de cálculo" },
        { name = "Plain Text", ext = "txt", desc = "Texto simple" },
      }
      
      local format_items = {}
      local format_lookup = {}
      for i, fmt in ipairs(formats) do
        local display = string.format("%s (.%s) - %s", fmt.name, fmt.ext, fmt.desc)
        table.insert(format_items, display)
        format_lookup[display] = fmt
      end
      
      vim.ui.select(format_items, {
        prompt = "Elige el formato de exportación:",
        format_item = function(item) return item end,
      }, function(choice)
        if not choice or not format_lookup[choice] then
          return
        end
        
        local format = format_lookup[choice]
        local timestamp = os.date("%Y%m%d_%H%M%S")
        local export_file = "quickfix_export_" .. timestamp .. "." .. format.ext
        local export_path = vim.fn.expand("~/Downloads/" .. export_file)
        
        -- Ensure directory exists
        vim.fn.mkdir(vim.fn.fnamemodify(export_path, ":h"), "p")
        
        local content = ""
        
        if format.ext == "md" then
          -- Enhanced markdown export
          local lines = {
            "# Quickfix Export Report",
            "",
            "**Generated:** " .. os.date("%Y-%m-%d %H:%M:%S"),
            "**Total Entries:** " .. #qf_list,
            "**Working Directory:** " .. vim.fn.getcwd(),
            "",
            "## Entries",
            "",
          }
          
          for i, entry in ipairs(qf_list) do
            if entry.valid == 1 then
              local bufname = entry.bufnr > 0 and vim.api.nvim_buf_get_name(entry.bufnr) or "Unknown"
              local filename = vim.fn.fnamemodify(bufname, ":t")
              local text = entry.text or "No description"
              
              table.insert(lines, string.format("### %d. %s:%d", i, filename, entry.lnum))
              table.insert(lines, "")
              table.insert(lines, string.format("- **File:** `%s`", bufname))
              table.insert(lines, string.format("- **Location:** Line %d" .. (entry.col > 0 and ", Column %d" or ""), entry.lnum, entry.col))
              table.insert(lines, string.format("- **Type:** %s", entry.type ~= "" and entry.type or "Info"))
              table.insert(lines, "- **Description:**")
              table.insert(lines, "  ```")
              table.insert(lines, "  " .. text)
              table.insert(lines, "  ```")
              table.insert(lines, "")
            end
          end
          content = table.concat(lines, "\n")
          
        elseif format.ext == "json" then
          -- JSON export
          local data = {
            metadata = {
              generated = os.date("%Y-%m-%d %H:%M:%S"),
              total_entries = #qf_list,
              working_directory = vim.fn.getcwd(),
            },
            entries = {},
          }
          
          for i, entry in ipairs(qf_list) do
            if entry.valid == 1 then
              local bufname = entry.bufnr > 0 and vim.api.nvim_buf_get_name(entry.bufnr) or "Unknown"
              table.insert(data.entries, {
                id = i,
                file = bufname,
                filename = vim.fn.fnamemodify(bufname, ":t"),
                line = entry.lnum,
                column = entry.col,
                type = entry.type ~= "" and entry.type or "Info",
                text = entry.text or "No description",
                buffer = entry.bufnr,
              })
            end
          end
          content = vim.fn.json_encode(data)
          
        elseif format.ext == "csv" then
          -- CSV export
          local lines = { "ID,File,Filename,Line,Column,Type,Description" }
          
          for i, entry in ipairs(qf_list) do
            if entry.valid == 1 then
              local bufname = entry.bufnr > 0 and vim.api.nvim_buf_get_name(entry.bufnr) or "Unknown"
              local filename = vim.fn.fnamemodify(bufname, ":t")
              local text = (entry.text or "No description"):gsub('"', '""') -- Escape quotes
              
              table.insert(lines, string.format('%d,"%s","%s",%d,%d,"%s","%s"',
                i, bufname, filename, entry.lnum, entry.col,
                entry.type ~= "" and entry.type or "Info", text))
            end
          end
          content = table.concat(lines, "\n")
          
        else -- Plain text
          local lines = {
            "QUICKFIX EXPORT REPORT",
            "=======================",
            "",
            "Generated: " .. os.date("%Y-%m-%d %H:%M:%S"),
            "Total Entries: " .. #qf_list,
            "Working Directory: " .. vim.fn.getcwd(),
            "",
            "ENTRIES:",
            "--------",
            "",
          }
          
          for i, entry in ipairs(qf_list) do
            if entry.valid == 1 then
              local bufname = entry.bufnr > 0 and vim.api.nvim_buf_get_name(entry.bufnr) or "Unknown"
              local filename = vim.fn.fnamemodify(bufname, ":t")
              local text = entry.text or "No description"
              
              table.insert(lines, string.format("%d. %s:%d:%d", i, filename, entry.lnum, entry.col))
              table.insert(lines, "   Type: " .. (entry.type ~= "" and entry.type or "Info"))
              table.insert(lines, "   File: " .. bufname)
              table.insert(lines, "   Description: " .. text)
              table.insert(lines, "")
            end
          end
          content = table.concat(lines, "\n")
        end
        
        -- Write file
        local file = io.open(export_path, "w")
        if file then
          file:write(content)
          file:close()
          vim.notify(string.format("Exported %d entries to: %s", #qf_list, export_path), vim.log.levels.INFO)
          
          -- Ask if user wants to open the file
          vim.ui.input({ prompt = "Open exported file? (y/N): " }, function(input)
            if input and input:lower() == "y" then
              vim.cmd("edit " .. vim.fn.fnameescape(export_path))
            end
          end)
        else
          vim.notify("No se pudo exportar la lista de Quickfix", vim.log.levels.ERROR)
        end
      end)
    end

    -- Register the enhanced export function globally
    _G.export_quickfix_enhanced = export_quickfix_enhanced
    
    -- Create custom commands for better visibility
    vim.api.nvim_create_user_command("QuickerToggle", function()
      require("quicker").toggle()
    end, { desc = "Mostrar u ocultar Quickfix" })
    
    vim.api.nvim_create_user_command("QuickerOpen", function()
      vim.cmd("copen")
    end, { desc = "Abrir lista Quickfix" })
    
    vim.api.nvim_create_user_command("QuickerClose", function()
      vim.cmd("cclose")
    end, { desc = "Cerrar lista Quickfix" })
    
    vim.api.nvim_create_user_command("QuickerExport", function()
      _G.export_quickfix_enhanced()
    end, { desc = "Exportar lista Quickfix" })
    
    vim.api.nvim_create_user_command("QuickerHelp", function()
      local help_text = [[
🚀 Comandos de Quicker:

📋 Operaciones:
  :QuickerToggle  - Mostrar u ocultar Quickfix
  :QuickerOpen    - Abrir Quickfix
  :QuickerClose   - Cerrar Quickfix
  :QuickerExport  - Exportar Quickfix

⌨️  Atajos globales:
  <leader>qq - Mostrar u ocultar Quickfix
  <leader>qQ - Mostrar u ocultar la lista de ubicaciones
  <leader>qc - Cerrar Quickfix
  <leader>qo - Abrir Quickfix
  <leader>qn/qp - Entrada siguiente/anterior
  <leader>qf - Primera entrada
  <leader>qE - Exportar Quickfix
  <leader>qg - Buscar la palabra bajo el cursor en el proyecto

⌨️  En la ventana Quickfix:
  > - Ampliar contexto de las entradas
  < - Reducir contexto
  H - Lista Quickfix anterior
  L - Lista Quickfix siguiente
  gd - Ir a la definición
  yy - Copiar la entrada actual

💡 Abre Quickfix con :copen o <leader>qq y usa > y < para ajustar el contexto.
      ]]
      
      vim.notify(help_text, vim.log.levels.INFO)
    end, { desc = "Mostrar ayuda de Quicker" })

    -- Setup autocmds for quickfix enhancements
    local quicker_group = vim.api.nvim_create_augroup("QuickerEnhancements", { clear = true })
    
    -- Auto-highlight quickfix entries
    vim.api.nvim_create_autocmd("FileType", {
      group = quicker_group,
      pattern = "qf",
      callback = function()
        -- Enable syntax highlighting in quickfix
        vim.opt_local.syntax = "on"
        
        -- Set useful options
        vim.opt_local.wrap = false
        vim.opt_local.colorcolumn = ""
        vim.opt_local.signcolumn = "no"
        
        -- Add quickfix-specific keymaps that don't conflict
        local opts = { buffer = true, silent = true }
        
        -- Quick navigation (safe keys that don't conflict)
        vim.keymap.set("n", "gd", function()
          -- Jump to definition from quickfix entry
          vim.cmd("normal! <CR>")
          vim.cmd("normal! gd")
        end, vim.tbl_extend("force", opts, { desc = "Ir a la definición desde Quickfix" }))
        
        -- Copy current quickfix entry info
        vim.keymap.set("n", "yy", function()
          local line = vim.api.nvim_get_current_line()
          vim.fn.setreg("+", line)
          vim.notify("Entrada de Quickfix copiada", vim.log.levels.INFO)
        end, vim.tbl_extend("force", opts, { desc = "Copiar la entrada de Quickfix" }))
      end,
    })
  end,

  -- Global keymaps for quickfix management (outside of quickfix window)
  keys = {
    {
      "<leader>qq",
      function()
        require("quicker").toggle()
      end,
      desc = "Mostrar u ocultar Quickfix",
    },
    {
      "<leader>qQ",
      function()
        require("quicker").toggle({ loclist = true })
      end,
      desc = "Mostrar u ocultar lista de ubicaciones",
    },
    {
      "<leader>qc",
      function()
        vim.cmd("cclose")
        vim.notify("Lista de Quickfix cerrada", vim.log.levels.INFO)
      end,
      desc = "Cerrar Quickfix",
    },
    {
      "<leader>qo",
      function()
        vim.cmd("copen")
      end,
      desc = "Abrir Quickfix",
    },
    {
      "<leader>qn",
      function()
        local ok, err = pcall(vim.cmd, "cnext")
        if not ok then
          vim.notify("No hay entrada siguiente en Quickfix", vim.log.levels.WARN)
        end
      end,
      desc = "Siguiente entrada de Quickfix",
    },
    {
      "<leader>qp",
      function()
        local ok, err = pcall(vim.cmd, "cprev")
        if not ok then
          vim.notify("No hay entrada anterior en Quickfix", vim.log.levels.WARN)
        end
      end,
      desc = "Entrada anterior de Quickfix",
    },
    {
      "<leader>qf",
      function()
        local ok, err = pcall(vim.cmd, "cfirst")
        if not ok then
          vim.notify("No hay primera entrada en Quickfix", vim.log.levels.WARN)
        end
      end,
      desc = "Primera entrada de Quickfix",
    },
    -- Export functionality with multiple formats
    {
      "<leader>qE",
      function()
        _G.export_quickfix_enhanced()
      end,
      desc = "Exportar Quickfix a varios formatos",
    },
    -- Enhanced quickfix integration with project-scoped search
    {
      "<leader>qg",
      function()
        local word = vim.fn.expand("<cword>")
        if word == "" then
          vim.notify("No hay una palabra bajo el cursor.", vim.log.levels.WARN)
          return
        end

        local git_root = vim.fs.root(0, ".git")
        local search_root = git_root or vim.fn.getcwd()

        local ok, result = pcall(function()
          local args = { "rg", "--vimgrep", "--smart-case", "--max-count=100", "--", word, search_root }
          return vim.system(args, { text = true }):wait()
        end)
        if not ok then
          vim.notify("No se pudo iniciar ripgrep: " .. tostring(result), vim.log.levels.ERROR)
          return
        end
        if result.code ~= 0 and result.code ~= 1 then
          local detalle = vim.trim(result.stderr or "")
          vim.notify(
            "La búsqueda falló: " .. (detalle ~= "" and detalle or "error " .. result.code),
            vim.log.levels.ERROR
          )
          return
        end

        local qf_entries = {}
        for line in (result.stdout or ""):gmatch("[^\n]+") do
          local file, lnum, col, text = line:match("^(.-):(%d+):(%d+):(.*)$")
          if file and lnum and col and text then
            table.insert(qf_entries, {
              filename = file,
              lnum = tonumber(lnum),
              col = tonumber(col),
              text = text:gsub("^%s+", ""),
              type = "I",
            })
          end
        end

        if #qf_entries > 0 then
          vim.fn.setqflist(qf_entries, "r")
          vim.cmd("copen")
          local alcance = git_root and "el proyecto" or "la carpeta actual"
          vim.notify(
            string.format("%d coincidencias para «%s» en %s.", #qf_entries, word, alcance),
            vim.log.levels.INFO
          )
        else
          vim.notify("No se encontraron coincidencias para «" .. word .. "».", vim.log.levels.INFO)
        end
      end,
      desc = "Buscar palabra en el proyecto",
    },
    {
      "<leader>qH",
      function()
        vim.cmd("QuickerHelp")
      end,
      desc = "Mostrar ayuda de Quicker",
    },
    {
      "<leader>qP",
      function()
        -- Enhanced quickfix picker with snacks.picker
        local qf_list = vim.fn.getqflist()
        if #qf_list == 0 then
          vim.notify("No hay entradas en Quickfix", vim.log.levels.WARN)
          return
        end
        
        local ok, snacks = pcall(require, "snacks")
        if not (ok and snacks.picker) then
          vim.notify("El selector de Snacks no está disponible", vim.log.levels.ERROR)
          return
        end
        
        -- Create picker items from quickfix list
        local picker_items = {}
        for i, entry in ipairs(qf_list) do
          if entry.valid == 1 then
            local bufname = entry.bufnr > 0 and vim.api.nvim_buf_get_name(entry.bufnr) or "Unknown"
            local filename = vim.fn.fnamemodify(bufname, ":t")
            local text = entry.text or "No description"
            
            local display = string.format("[%d] %s:%d │ %s", 
              i, filename, entry.lnum, text:gsub("^%s+", ""):sub(1, 60))
            
            table.insert(picker_items, {
              text = display,
              data = {
                bufnr = entry.bufnr,
                filename = bufname,
                lnum = entry.lnum,
                col = entry.col,
                text = text,
                type = entry.type,
                index = i
              }
            })
          end
        end
        
        -- Use vim.ui.select for reliable quickfix browsing
        local display_items = {}
        local item_lookup = {}
        
        for _, item in ipairs(picker_items) do
          table.insert(display_items, item.text)
          item_lookup[item.text] = item.data
        end
        
        vim.ui.select(display_items, {
          prompt = "📋 Enhanced Quickfix Browser:",
        }, function(choice)
          if choice and item_lookup[choice] then
            local data = item_lookup[choice]
            if data.bufnr > 0 and vim.api.nvim_buf_is_valid(data.bufnr) then
              vim.api.nvim_set_current_buf(data.bufnr)
              vim.api.nvim_win_set_cursor(0, { data.lnum, math.max(0, data.col - 1) })
            else
              vim.cmd("edit " .. vim.fn.fnameescape(data.filename))
              vim.api.nvim_win_set_cursor(0, { data.lnum, math.max(0, data.col - 1) })
            end
            vim.notify("📍 Entrada de Quickfix " .. data.index, vim.log.levels.INFO)
          end
        end)
      end,
      desc = "Explorar entradas de Quickfix",
    },
  },
}
