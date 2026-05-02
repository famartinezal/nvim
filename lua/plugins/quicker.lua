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
          desc = "Expand quickfix context",
        },
        {
          "<",
          function()
            require("quicker").collapse()
          end,
          desc = "Collapse quickfix context",
        },
        {
          "H",
          function()
            require("quicker").older()
          end,
          desc = "Older quickfix list",
        },
        {
          "L",
          function()
            require("quicker").newer()
          end,
          desc = "Newer quickfix list",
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
          desc = "Export quickfix list",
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
        vim.notify("No quickfix entries to export", vim.log.levels.WARN)
        return
      end

      -- Export format selection using snacks picker
      local formats = {
        { name = "Markdown", ext = "md", desc = "Rich markdown format with metadata" },
        { name = "JSON", ext = "json", desc = "Structured JSON for programmatic use" },
        { name = "CSV", ext = "csv", desc = "Comma-separated values for spreadsheets" },
        { name = "Plain Text", ext = "txt", desc = "Simple text format" },
      }
      
      local format_items = {}
      local format_lookup = {}
      for i, fmt in ipairs(formats) do
        local display = string.format("%s (.%s) - %s", fmt.name, fmt.ext, fmt.desc)
        table.insert(format_items, display)
        format_lookup[display] = fmt
      end
      
      vim.ui.select(format_items, {
        prompt = "Select export format:",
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
          vim.notify("Failed to export quickfix list", vim.log.levels.ERROR)
        end
      end)
    end

    -- Register the enhanced export function globally
    _G.export_quickfix_enhanced = export_quickfix_enhanced
    
    -- Create custom commands for better visibility
    vim.api.nvim_create_user_command("QuickerToggle", function()
      require("quicker").toggle()
    end, { desc = "Toggle quickfix with quicker.nvim" })
    
    vim.api.nvim_create_user_command("QuickerOpen", function()
      vim.cmd("copen")
    end, { desc = "Open quickfix list" })
    
    vim.api.nvim_create_user_command("QuickerClose", function()
      vim.cmd("cclose")
    end, { desc = "Close quickfix list" })
    
    vim.api.nvim_create_user_command("QuickerExport", function()
      _G.export_quickfix_enhanced()
    end, { desc = "Export quickfix list (enhanced formats)" })
    
    vim.api.nvim_create_user_command("QuickerHelp", function()
      local help_text = [[
🚀 Quicker.nvim Commands Available:

📋 Basic Operations:
  :QuickerToggle  - Toggle quickfix list
  :QuickerOpen    - Open quickfix list  
  :QuickerClose   - Close quickfix list
  :QuickerExport  - Export quickfix (research format)

⌨️  Keymaps (Global):
  <leader>qq - Toggle quickfix list
  <leader>qc - Close quickfix list
  <leader>qo - Open quickfix list
  <leader>qn/qp - Next/Previous entry
  <leader>qf/ql - First/Last entry
  <leader>qE - Export quickfix (research format)
  <leader>qg - Grep current word to quickfix

⌨️  Inside Quickfix Window:
  > - Expand context around entries
  < - Collapse context  
  H - Older quickfix list
  L - Newer quickfix list
  gd - Go to definition from entry
  yy - Copy current entry

💡 Usage: Open quickfix with :copen or <leader>qq, then use > and < to expand/collapse context around entries.
      ]]
      
      vim.notify(help_text, vim.log.levels.INFO)
    end, { desc = "Show quicker.nvim help" })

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
        end, vim.tbl_extend("force", opts, { desc = "Go to definition from quickfix" }))
        
        -- Copy current quickfix entry info
        vim.keymap.set("n", "yy", function()
          local line = vim.api.nvim_get_current_line()
          vim.fn.setreg("+", line)
          vim.notify("Copied quickfix entry", vim.log.levels.INFO)
        end, vim.tbl_extend("force", opts, { desc = "Copy quickfix entry" }))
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
      desc = "Toggle quickfix list",
    },
    {
      "<leader>qQ",
      function()
        require("quicker").toggle({ loclist = true })
      end,
      desc = "Toggle location list",
    },
    {
      "<leader>qc",
      function()
        vim.cmd("cclose")
        vim.notify("Closed quickfix list", vim.log.levels.INFO)
      end,
      desc = "Close quickfix list",
    },
    {
      "<leader>qo",
      function()
        vim.cmd("copen")
      end,
      desc = "Open quickfix list",
    },
    {
      "<leader>qn",
      function()
        local ok, err = pcall(vim.cmd, "cnext")
        if not ok then
          vim.notify("No next quickfix entry", vim.log.levels.WARN)
        end
      end,
      desc = "Next quickfix entry",
    },
    {
      "<leader>qp",
      function()
        local ok, err = pcall(vim.cmd, "cprev")
        if not ok then
          vim.notify("No previous quickfix entry", vim.log.levels.WARN)
        end
      end,
      desc = "Previous quickfix entry",
    },
    {
      "<leader>qf",
      function()
        local ok, err = pcall(vim.cmd, "cfirst")
        if not ok then
          vim.notify("No first quickfix entry", vim.log.levels.WARN)
        end
      end,
      desc = "First quickfix entry",
    },
    {
      "<leader>ql",
      function()
        local ok, err = pcall(vim.cmd, "clast")
        if not ok then
          vim.notify("No last quickfix entry", vim.log.levels.WARN)
        end
      end,
      desc = "Last quickfix entry",
    },
    -- Export functionality with multiple formats
    {
      "<leader>qE",
      function()
        _G.export_quickfix_enhanced()
      end,
      desc = "Export quickfix (enhanced formats)",
    },
    -- Enhanced quickfix integration with project-scoped search
    {
      "<leader>qg",
      function()
        -- Project-scoped grep to quickfix with enhanced snacks.picker integration
        local word = vim.fn.expand("<cword>")
        if word == "" then
          vim.notify("No word under cursor", vim.log.levels.WARN)
          return
        end
        
        -- Determine search scope - prefer git root, fallback to cwd
        local git_root = vim.fn.system("git rev-parse --show-toplevel 2>/dev/null"):gsub("\n", "")
        local search_root = vim.v.shell_error == 0 and git_root ~= "" and git_root or vim.fn.getcwd()
        
        -- Use ripgrep for fast, project-scoped search
        local cmd = string.format(
          "rg --vimgrep --smart-case --max-count=100 --type-add 'config:*.{lua,json,yaml,yml,toml}' --type-add 'docs:*.{md,rst,txt}' %s %s",
          vim.fn.shellescape(word),
          vim.fn.shellescape(search_root)
        )
        
        local output = vim.fn.system(cmd)
        if vim.v.shell_error == 0 and output ~= "" then
          local qf_entries = {}
          for line in output:gmatch("[^\n]+") do
            local file, lnum, col, text = line:match("^([^:]+):(%d+):(%d+):(.*)$")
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
            local scope_name = search_root == git_root and "git project" or "directory"
            vim.notify(string.format("Found %d matches for '%s' in %s", #qf_entries, word, scope_name), vim.log.levels.INFO)
          else
            vim.notify("No matches found for: " .. word, vim.log.levels.INFO)
          end
        else
          vim.notify("No matches found for: " .. word, vim.log.levels.INFO)
        end
      end,
      desc = "Grep word to quickfix (project-scoped)",
    },
    -- Enhanced quickfix picker with snacks.picker integration
    {
      "<leader>qP",
      function()
        -- Enhanced quickfix picker using snacks or fzf-lua
        local qf_list = vim.fn.getqflist()
        if #qf_list == 0 then
          vim.notify("No quickfix entries available", vim.log.levels.WARN)
          return
        end
        
        -- Prepare picker items with letter-based navigation
        local picker_items = {}
        local item_lookup = {}
        local letters = "abcdefghijklmnopqrstuvwxyz"
        
        for i, entry in ipairs(qf_list) do
          if entry.valid == 1 and i <= 26 then -- Limit to 26 for letter navigation
            local bufname = entry.bufnr > 0 and vim.api.nvim_buf_get_name(entry.bufnr) or "Unknown"
            local filename = vim.fn.fnamemodify(bufname, ":t")
            local text = entry.text or "No description"
            local letter = letters:sub(i, i)
            
            -- Create display with letter prefix
            local display = string.format("%s) %s:%d │ %s", 
              letter, filename, entry.lnum, text:gsub("^%s+", ""))
            
            table.insert(picker_items, display)
            item_lookup[display] = {
              entry = entry,
              letter = letter,
              filename = bufname,
            }
          end
        end
        
        -- Try fzf-lua first for better UI
        local fzf_ok, fzf = pcall(require, "fzf-lua")
        if fzf_ok then
          fzf.fzf_exec(picker_items, {
            prompt = "⚙️ Quickfix ⟩ ",
            winopts = {
              title = "Enhanced Quickfix (" .. #picker_items .. " entries) - Press letter to jump",
              title_pos = "center",
              height = 0.8,
              width = 0.95,
              preview = {
                type = "cmd",
                fn = function(items)
                  local item = items[1]
                  if item and item_lookup[item] then
                    local data = item_lookup[item]
                    local entry = data.entry
                    if entry.bufnr > 0 and vim.api.nvim_buf_is_valid(entry.bufnr) then
                      local lines = vim.api.nvim_buf_get_lines(entry.bufnr,
                        math.max(0, entry.lnum - 5),
                        entry.lnum + 10, false)
                      -- Highlight the matching line
                      for i, line in ipairs(lines) do
                        if i == math.min(5, entry.lnum) then
                          lines[i] = "> " .. line
                        else
                          lines[i] = "  " .. line
                        end
                      end
                      return table.concat(lines, "\n")
                    end
                  end
                  return "No preview available"
                end,
              },
            },
            actions = {
              ["default"] = function(selected)
                if selected and #selected > 0 then
                  local choice = selected[1]
                  if item_lookup[choice] then
                    local data = item_lookup[choice]
                    local entry = data.entry
                    
                    -- Jump to the quickfix entry
                    if entry.bufnr > 0 and vim.api.nvim_buf_is_valid(entry.bufnr) then
                      vim.api.nvim_set_current_buf(entry.bufnr)
                    else
                      vim.cmd("edit " .. vim.fn.fnameescape(data.filename))
                    end
                    
                    vim.api.nvim_win_set_cursor(0, { entry.lnum, entry.col > 0 and entry.col - 1 or 0 })
                    vim.notify("⚙️ Jumped to quickfix entry", vim.log.levels.INFO)
                  end
                end
              end,
              ["ctrl-v"] = function(selected)
                if selected and #selected > 0 then
                  local choice = selected[1]
                  if item_lookup[choice] then
                    local data = item_lookup[choice]
                    local entry = data.entry
                    vim.cmd("vsplit")
                    if entry.bufnr > 0 and vim.api.nvim_buf_is_valid(entry.bufnr) then
                      vim.api.nvim_set_current_buf(entry.bufnr)
                    else
                      vim.cmd("edit " .. vim.fn.fnameescape(data.filename))
                    end
                    vim.api.nvim_win_set_cursor(0, { entry.lnum, entry.col > 0 and entry.col - 1 or 0 })
                  end
                end
                return false
              end,
              ["ctrl-x"] = function(selected)
                if selected and #selected > 0 then
                  local choice = selected[1]
                  if item_lookup[choice] then
                    local data = item_lookup[choice]
                    local entry = data.entry
                    vim.cmd("split")
                    if entry.bufnr > 0 and vim.api.nvim_buf_is_valid(entry.bufnr) then
                      vim.api.nvim_set_current_buf(entry.bufnr)
                    else
                      vim.cmd("edit " .. vim.fn.fnameescape(data.filename))
                    end
                    vim.api.nvim_win_set_cursor(0, { entry.lnum, entry.col > 0 and entry.col - 1 or 0 })
                  end
                end
                return false
              end,
            },
            -- Add letter-based keymaps
            fzf_opts = {
              ["--expect"] = table.concat(vim.split(letters:sub(1, #picker_items), ""), ","),
            },
          })
        else
          -- Fallback to vim.ui.select
          vim.ui.select(picker_items, {
            prompt = "Enhanced Quickfix:",
            format_item = function(item) return item end,
          }, function(choice)
            if choice and item_lookup[choice] then
              local data = item_lookup[choice]
              local entry = data.entry
              
              if entry.bufnr > 0 and vim.api.nvim_buf_is_valid(entry.bufnr) then
                vim.api.nvim_set_current_buf(entry.bufnr)
              else
                vim.cmd("edit " .. vim.fn.fnameescape(data.filename))
              end
              
              vim.api.nvim_win_set_cursor(0, { entry.lnum, entry.col > 0 and entry.col - 1 or 0 })
            end
          end)
        end
      end,
      desc = "Enhanced quickfix picker (letter navigation)",
    },
    {
      "<leader>qH",
      function()
        vim.cmd("QuickerHelp")
      end,
      desc = "Show quicker help",
    },
    {
      "<leader>qP",
      function()
        -- Enhanced quickfix picker with snacks.picker
        local qf_list = vim.fn.getqflist()
        if #qf_list == 0 then
          vim.notify("No quickfix entries available", vim.log.levels.WARN)
          return
        end
        
        local ok, snacks = pcall(require, "snacks")
        if not (ok and snacks.picker) then
          vim.notify("Snacks.picker not available", vim.log.levels.ERROR)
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
            vim.notify("📍 Jumped to quickfix entry " .. data.index, vim.log.levels.INFO)
          end
        end)
      end,
      desc = "Enhanced quickfix picker",
    },
  },
}
