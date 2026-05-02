-- TMUX Code Execution Plugin
-- Direct tmux communication with automatic REPL detection and proper shell escaping

return {
  -- TMUX Code Execution - Direct communication with tmux panes
  {
    "aserowy/tmux.nvim",
    lazy = false,
    cond = function()
      return vim.env.TMUX ~= nil
    end,
    opts = {
      copy_sync = { 
        enable = false,          -- DISABLED: Let our custom clipboard provider handle this
        redirect_to_clipboard = false,
        sync_clipboard = false,
        sync_registers = false,
        sync_unnamed = false,
        sync_deletes = false,
        ignore_buffers = { filetype = { "trouble", "nofile" } }
      },
      navigation = { enable_default_keybindings = false },
      resize = { enable_default_keybindings = false },
    },
    config = function(_, opts)
      require("tmux").setup(opts)
      
      -- DIRECT tmux text sending with robust pane targeting
      local function send_to_tmux(text, opts)
        if not text or text == "" then return end
        opts = opts or {}
        
        -- Find target pane with fallback options
        local function get_target_pane()
          -- Try different target strategies in order of preference
          local targets = {
            "{right-of}", -- Prefer pane to the right
            "{down-of}", -- Fallback to pane below
            "{last}", -- Fallback to last active pane
            "1", -- Fallback to pane 1 (if it exists and isn't current)
          }

          for _, target in ipairs(targets) do
            local check_cmd = string.format('tmux send-keys -t %s "" 2>/dev/null', target)
            if os.execute(check_cmd) == 0 then
              return target
            end
          end

          vim.notify("No suitable tmux pane found for code execution", vim.log.levels.WARN)
          return nil
        end
        
        local target = get_target_pane()
        if not target then return end
        
        -- Split text into lines for proper tmux sending
        local lines = vim.split(text, "\n", { trimempty = false })
        local ft = vim.bo and vim.bo.filetype or ""
        local is_sql = (opts.sql == true) or (type(ft) == "string" and ft:match("sql") ~= nil)
        
        -- Detect SQL chunks inside Quarto files
        if not is_sql and ft == "quarto" then
          local cursor = vim.api.nvim_win_get_cursor(0)
          local current_line = cursor[1]
          local buf_lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
          local opener_idx, opener_text
          for i = current_line, 1, -1 do
            local l = buf_lines[i]
            if l and l:match("^```%s*$") then
              -- Found closer before opener -> not inside a chunk
              break
            end
            local m = l and l:match("^```%{(.-)}%s*$")
            if m then
              opener_idx = i
              opener_text = m
              break
            end
          end
          if opener_idx then
            -- Confirm there is a closer after
            for i = current_line, #buf_lines do
              if buf_lines[i] and buf_lines[i]:match("^```%s*$") then
                -- Extract language token from opener_text
                local lang = opener_text:match("^%s*([%w_%-%./]+)") or ""
                lang = lang:lower()
                if lang == "sql" or lang:find("postgres") or lang:find("mysql") or lang:find("duckdb") or lang:find("sqlite") then
                  is_sql = true
                end
                break
              end
            end
          end
        end

        -- If SQL mode, ensure the last non-empty, non-comment line ends with ';'
        if is_sql then
          local function rtrim(s)
            return (s:gsub("%s+$", ""))
          end
          local function ltrim(s)
            return (s:gsub("^%s+", ""))
          end
          local function strip_inline_sql_comment(s)
            -- Remove trailing -- inline comments (common SQL style)
            return (s:gsub("%-%-.*$", ""))
          end
          local function should_append_semicolon(s)
            -- Do not append for psql/mysql backslash meta-commands
            if s:match("^%s*\\") then return false end
            local trimmed = rtrim(s)
            if trimmed == "" then return false end
            -- Respect vertical output tokens like \G / \g
            local tail2 = trimmed:sub(-2)
            if tail2 == "\\G" or tail2 == "\\g" then return false end
            return trimmed:sub(-1) ~= ";"
          end

          -- Find last meaningful line
          local last_idx = nil
          for i = #lines, 1, -1 do
            local raw = lines[i] or ""
            local trimmed = ltrim(rtrim(raw))
            if trimmed ~= "" and not trimmed:match("^%-%-") then
              -- Consider code portion without trailing inline comment
              local code_only = rtrim(strip_inline_sql_comment(trimmed))
              if code_only ~= "" then
                last_idx = i
                -- Insert semicolon before any inline comment if missing
                if should_append_semicolon(code_only) then
                  local before, comment = raw:match("^(.-)(%s*%-%-.*)$")
                  if before then
                    lines[i] = rtrim(before) .. ";" .. comment
                  else
                    lines[i] = rtrim(raw) .. ";"
                  end
                end
                break
              end
            end
          end
        end
        
        -- Prefer paste-buffer for SQL/multi-line to avoid stray CRs and keep formatting
        local use_paste = is_sql or (#lines > 1 and not opts.force_sendkeys)
        if use_paste then
          -- Build full text preserving newlines
          local tmp = vim.fn.tempname()
          -- Ensure we write lines as-is; writefile appends newline to each line
          vim.fn.writefile(lines, tmp)
          -- Load into a dedicated buffer and paste to target pane
          os.execute(string.format('tmux load-buffer -b nvim_send %s', vim.fn.shellescape(tmp)))
          -- Paste raw text (avoid bracketed paste) to prevent CR artifacts
          os.execute(string.format('tmux paste-buffer -t %s -b nvim_send', target))
          -- Cleanup temp file (best-effort)
          os.remove(tmp)
          -- Always send Enter to execute the pasted content (for REPLs and opencode)
          os.execute(string.format('tmux send-keys -t %s Enter', target))
        else
          for _, line in ipairs(lines) do
            if line ~= "" then
              -- Use tmux's literal flag (-l) and robust shell escaping
              local cmd = string.format("tmux send-keys -t %s -l %s", target, vim.fn.shellescape(line))
              os.execute(cmd)
              -- Send Enter to move to next line/execute
              os.execute(string.format('tmux send-keys -t %s Enter', target))
              vim.wait(50)
            else
              os.execute(string.format('tmux send-keys -t %s Enter', target))
            end
          end
        end
      end
      
      -- Text extraction functions
      local function get_line()
        return vim.api.nvim_get_current_line()
      end
      
      -- Get visual selection text reliably by yanking to a temp register
      local function get_selection()
        -- Only works when called from visual mode mappings
        local mode = vim.fn.mode()
        if not (mode:find("v") or mode:find("V") or mode:find("\022")) then
          -- Try to reselect the last visual selection
          pcall(vim.cmd, 'silent! normal! gv')
        end
        -- Save register z
        local save_reg = vim.fn.getreg('z')
        local save_regtype = vim.fn.getregtype('z')
        -- Yank visual selection into z without clobbering clipboard
        pcall(vim.cmd, 'silent! normal! "zy')
        local text = vim.fn.getreg('z')
        local rtype = vim.fn.getregtype('z')
        -- Restore register z
        vim.fn.setreg('z', save_reg, save_regtype)
        if not text or text == '' then
          vim.notify('No text selected', vim.log.levels.WARN)
          return nil
        end
        -- For linewise selections Neovim appends a trailing newline; trim once
        if rtype == 'V' then
          text = text:gsub('\n$', '')
        end
        return text
      end
      
      local function get_cell()
        local cursor = vim.api.nvim_win_get_cursor(0)
        local line_num = cursor[1]
        local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
        local ft = vim.bo.filetype
        
        -- Special handling for Quarto chunks
        if ft == "quarto" then
          local chunk_start, chunk_end = nil, nil
          
          -- Find chunk boundaries
          for i = line_num, 1, -1 do
            if lines[i] and lines[i]:match("^```{.*}") then
              chunk_start = i + 1
              break
            end
          end
          
          for i = line_num, #lines do
            if lines[i] and lines[i]:match("^```$") then
              chunk_end = i - 1
              break
            end
          end
          
          if chunk_start and chunk_end and chunk_start <= chunk_end then
            local chunk_lines = vim.api.nvim_buf_get_lines(0, chunk_start - 1, chunk_end, false)
            return table.concat(chunk_lines, "\n")
          end
          return nil
        end
        
        -- Regular cell boundaries using # %% delimiters
        local cell_start, cell_end = 1, #lines
        
        -- Find cell start (previous delimiter or file start)
        for i = line_num - 1, 1, -1 do
          if lines[i] and lines[i]:match("^%s*#%s*%%%%") then
            cell_start = i + 1
            break
          end
        end
        
        -- Find cell end (next delimiter or file end)
        for i = line_num + 1, #lines do
          if lines[i] and lines[i]:match("^%s*#%s*%%%%") then
            cell_end = i - 1
            break
          end
        end
        
        if cell_start <= cell_end then
          local cell_lines = vim.api.nvim_buf_get_lines(0, cell_start - 1, cell_end, false)
          return table.concat(cell_lines, "\n")
        end
        
        return nil
      end
      
      -- Simple keymaps
      vim.keymap.set("n", "<leader>cxl", function()
        send_to_tmux(get_line())
      end, { desc = "Execute Line" })
      
      vim.keymap.set("n", "<leader>cxc", function()
        local text = get_cell()
        if text then send_to_tmux(text) end
      end, { desc = "Execute Cell" })
      
      vim.keymap.set("v", "<leader>cxs", function()
        local text = get_selection()
        if text then send_to_tmux(text) end
      end, { desc = "Execute Selection" })
      
      vim.keymap.set("n", "<F5>", function()
        send_to_tmux(get_line())
      end, { desc = "Run Line" })
      
      vim.keymap.set("n", "<F6>", function()
        local text = get_cell()
        if text then send_to_tmux(text) end
      end, { desc = "Run Cell" })
      
      -- <leader>rr for quick line execution (terminal-compatible)
      vim.keymap.set({"n", "i"}, "<leader>rr", function()
        -- If in insert mode, go to normal mode first
        if vim.fn.mode() == "i" then
          vim.cmd("stopinsert")
        end
        send_to_tmux(get_line())
      end, { desc = "Execute Line (Quick)" })
      
      -- Load essential libraries (moved to <leader>cxb for "basic libraries")
      vim.keymap.set("n", "<leader>cxb", function()
        local ft = vim.bo.filetype
        if ft == "r" then
          local libs = { "dplyr", "ggplot2", "reshape2", "sf" }
          for _, lib in ipairs(libs) do
            send_to_tmux("library(" .. lib .. ")")
            vim.wait(300) -- Longer delay for R library loading
          end
          vim.notify("📚 R libraries loaded: " .. table.concat(libs, ", "), vim.log.levels.INFO)
        elseif ft == "python" then
          send_to_tmux("import numpy as np")
          send_to_tmux("import pandas as pd")  
          send_to_tmux("import matplotlib.pyplot as plt")
          vim.notify("📚 Python libraries loaded", vim.log.levels.INFO)
        elseif ft == "julia" then
          send_to_tmux("using DataFrames, Plots, StatsPlots")
          vim.notify("📚 Julia libraries loaded", vim.log.levels.INFO)
        end
      end, { desc = "Load Basic Libraries" })
      
      -- Initialize REPL
      vim.keymap.set("n", "<leader>cxi", function()
        local ft = vim.bo.filetype
        if ft == "python" then
          send_to_tmux("%load_ext autoreload")
          send_to_tmux("%autoreload 2")
          vim.notify("Python REPL initialized", vim.log.levels.INFO)
        elseif ft == "r" then
          send_to_tmux("options(width=120)")
          vim.notify("R REPL initialized", vim.log.levels.INFO)
        elseif ft == "julia" then
          send_to_tmux("using Revise")
          vim.notify("Julia REPL initialized", vim.log.levels.INFO)
        end
      end, { desc = "Initialize REPL" })
      
      -- Get paragraph text - RESPECTS # %% CELL DELIMITERS
      local function get_paragraph()
        local cursor = vim.api.nvim_win_get_cursor(0)
        local current_line = cursor[1]
        local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
        local ft = vim.bo.filetype
        
        if #lines == 0 then
          vim.notify("No lines in buffer", vim.log.levels.WARN)
          return nil
        end
        
        -- For Quarto files, respect blank lines as paragraph boundaries within chunks
        if ft == "quarto" then
          -- Check if we're inside a code chunk
          local in_chunk = false
          local chunk_start_line = nil
          local chunk_end_line = nil
          
          -- Find chunk boundaries
          for i = current_line, 1, -1 do
            if lines[i] and lines[i]:match("^```{.*}") then
              chunk_start_line = i + 1
              in_chunk = true
              break
            elseif lines[i] and lines[i]:match("^```$") then
              -- Found closing delimiter before opening, so we're not in a chunk
              break
            end
          end
          
          if in_chunk then
            for i = current_line, #lines do
              if lines[i] and lines[i]:match("^```$") then
                chunk_end_line = i - 1
                break
              end
            end
          end
          
          -- If we're in a chunk, find paragraph within chunk boundaries
          if in_chunk and chunk_start_line and chunk_end_line then
            local para_start = current_line
            local para_end = current_line
            
            -- Find paragraph start (stop at blank lines or chunk start)
            for i = current_line - 1, chunk_start_line, -1 do
              local line = lines[i]
              if not line or line == "" or line:match("^%s*$") then
                break
              end
              para_start = i
            end
            
            -- Find paragraph end (stop at blank lines or chunk end)
            for i = current_line, chunk_end_line do
              local line = lines[i]
              if not line or line == "" or line:match("^%s*$") then
                break
              end
              para_end = i
            end
            
            if para_start <= para_end then
              local para_lines = vim.api.nvim_buf_get_lines(0, para_start - 1, para_end, false)
              return table.concat(para_lines, "\n")
            end
          end
        end
        
        -- For other files, respect # %% cell delimiters
        local para_start = current_line
        local para_end = current_line
        
        -- Find paragraph start (go up until # %% delimiter, blank line, or start of file)
        for i = current_line - 1, 1, -1 do
          local line = lines[i]
          if not line or line == "" or line:match("^%s*$") or line:match("^%s*#%s*%%%%") then
            break
          end
          para_start = i
        end
        
        -- Find paragraph end (go down until # %% delimiter, blank line, or end of file)  
        for i = current_line, #lines do
          local line = lines[i]
          if not line or line == "" or line:match("^%s*$") or line:match("^%s*#%s*%%%%") then
            break
          end
          para_end = i
        end
        
        if para_start <= para_end then
          local para_lines = vim.api.nvim_buf_get_lines(0, para_start - 1, para_end, false)
          local result = table.concat(para_lines, "\n")
          
          -- Debug output
          vim.notify("Paragraph (" .. #para_lines .. " lines): " .. result:gsub("\n", " | "), vim.log.levels.INFO)
          
          return result
        end
        
        return nil
      end
      
      -- Execute paragraph
      vim.keymap.set("n", "<leader>cxp", function()
        local text = get_paragraph()
        if text then
          send_to_tmux(text)
          vim.notify("Executed paragraph (" .. vim.split(text, "\n", {plain=true, trimempty=true})[1]:sub(1,30) .. "...)", vim.log.levels.INFO)
        else
          vim.notify("No paragraph found", vim.log.levels.WARN)
        end
      end, { desc = "Execute Paragraph (lines until blank line)" })
      
      -- Create new cell with delimiters (REORGANIZED TO <leader>cim)
      vim.keymap.set("n", "<leader>cim", function()
        local cursor = vim.api.nvim_win_get_cursor(0)
        local line_num = cursor[1] -- Current line (1-based)
        
        -- Insert cell delimiters with proper structure
        local cell_lines = {
          "# %%",
          "",     -- Empty line for code
          "",     -- Another empty line 
          "# %%"  -- Closing delimiter
        }
        
        -- Insert BEFORE current line (so current line becomes after the cell)
        vim.api.nvim_buf_set_lines(0, line_num - 1, line_num - 1, false, cell_lines)
        
        -- Position cursor in the first empty line for coding (line_num + 1 is the first empty line)
        vim.api.nvim_win_set_cursor(0, {line_num + 1, 0}) 
        
        -- Enter insert mode for immediate coding
        vim.cmd("startinsert")
      end, { desc = "Create New Code Cell with opening/closing # %% delimiters" })




        -- SQL-specific keymaps (append ';' automatically on last statement)
        vim.api.nvim_create_autocmd("FileType", {
          pattern = "sql",
          callback = function(args)
            local buf = args.buf
            -- Send current line
            vim.keymap.set('n', '<leader>cql', function()
              send_to_tmux(get_line(), { sql = true })
            end, { desc = 'SQL: Send Line (; ensured)', buffer = buf })
            -- Send visual selection
            vim.keymap.set('v', '<leader>cqs', function()
              local text = get_selection()
              if text then send_to_tmux(text, { sql = true }) end
            end, { desc = 'SQL: Send Selection (; ensured)', buffer = buf })
            -- Send paragraph
            vim.keymap.set('n', '<leader>cqp', function()
              local text = get_paragraph()
              if text then send_to_tmux(text, { sql = true }) end
            end, { desc = 'SQL: Send Paragraph (; ensured)', buffer = buf })
            -- which-key menu (buffer-local)
            local ok, wk = pcall(require, 'which-key')
            if ok then
              wk.add({
                { '<leader>cq', group = 'SQL Send', buffer = buf },
                { '<leader>cql', desc = 'Send Line', buffer = buf },
                { '<leader>cqs', desc = 'Send Selection', buffer = buf },
                { '<leader>cqp', desc = 'Send Paragraph', buffer = buf },
              })
            end
          end,
        })

    end,
  },
}
