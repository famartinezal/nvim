-- Research-specific enhancements and workflow improvements
-- Complements existing excellent configuration with targeted research tools

return {
  -- Enhanced session management for research projects
  {
    "folke/persistence.nvim",
    event = "BufReadPre",
    opts = {
      dir = vim.fn.expand(vim.fn.stdpath("state") .. "/sessions/"),
      -- Research-specific session options
      options = { "buffers", "curdir", "tabpages", "winsize", "help", "globals", "skiprtp", "folds" },
      pre_save = function()
        -- Save research context (current working directory, etc.)
        vim.g.research_project_root = vim.fn.getcwd()
        -- Close any temporary scratch buffers
        for _, buf in ipairs(vim.api.nvim_list_bufs()) do
          local name = vim.api.nvim_buf_get_name(buf)
          if name:match("scratch") or name:match("SCRATCH") then
            vim.api.nvim_buf_delete(buf, { force = true })
          end
        end
      end,
    },
    keys = {
      {
        "<leader>qs",
        function()
          require("persistence").save()
        end,
        desc = "Save Research Session",
      },
      {
        "<leader>qS",
        function()
          require("persistence").load()
        end,
        desc = "Restore Research Session",
      },
      -- Use <leader>qL for "restore last" to avoid conflict with quickfix <leader>ql
      {
        "<leader>qL",
        function()
          require("persistence").load({ last = true })
        end,
        desc = "Restore Last Session",
      },
      {
        "<leader>qX",
        function()
          require("persistence").stop()
        end,
        desc = "Don't Save Current Session",
      },
    },
  },

  -- Enhanced bookmark system for research references with snacks.picker
  {
    "LeonHeidelbach/trailblazer.nvim",
    dependencies = { "folke/which-key.nvim" },
    event = "BufRead",
    opts = {
      -- Research-focused bookmark configuration
      lang = "en",
      auto_save = true,
      auto_load = true,
      -- Remove duplicate mappings - keymaps are defined in keys section below
      mappings = {
        nv = {
          motions = {},
          actions = {},
        },
      },
      quickmenu = {
        title = " Research Bookmarks ",
        header = " Navigate your research trail ",
        border = "rounded",
        max_height = 20,
        highlighting = {
          name = "TrailBlazerQuickMenuBright",
        },
      },
      -- Enhanced trail mark visibility
      trail_options = {
        mark_symbol = "▶",
        newest_mark_symbol = "⬥",
        cursor_mark_symbol = "⬟",
        next_mark_symbol = "▶",
        previous_mark_symbol = "◀",
        multiple_mark_symbol_counters_enabled = true,
        number_line_color_enabled = true,
        trail_mark_symbol_line_indicators_enabled = true,
        verbose_trail_mark_select = true,
        available_trail_mark_modes = {
          "global_chron",
          "global_buf_line_sorted",
          "global_fpath_line_sorted",
          "global_chron_buf_line_sorted",
          "global_chron_fpath_line_sorted",
          "global_chron_buf_switch_group_chron",
          "global_chron_buf_switch_group_line_sorted",
          "buffer_local_chron",
          "buffer_local_line_sorted",
        },
      },
    },
    keys = {
      {
        "<leader>mr",
        function()
          require("trailblazer").new_trail_mark()
          vim.notify("🔖 Research bookmark added", vim.log.levels.INFO)
        end,
        desc = "📍 Mark: Add Research Bookmark",
      },
      {
        "<leader>mb",
        function()
          require("trailblazer").track_back()
        end,
        desc = "🔙 Mark: Back to Previous Bookmark",
      },
      {
        "<leader>mj",
        function()
          require("trailblazer").peek_move_next_down()
        end,
        desc = "⬇️  Mark: Next Bookmark (Down)",
      },
      {
        "<leader>mk",
        function()
          require("trailblazer").peek_move_previous_up()
        end,
        desc = "⬆️  Mark: Previous Bookmark (Up)",
      },
      {
        "<leader>ml",
        function()
          -- Enhanced bookmark list with snacks.picker and preview
          local trails_ok, stacks = pcall(require, "trailblazer.trails.stacks")
          if not trails_ok then
            vim.notify("Trailblazer not available", vim.log.levels.ERROR)
            return
          end
          
          local trail_marks = stacks.current_trail_mark_stack or {}
          
          if #trail_marks > 0 then
            local snacks_items = {}
            
            for i, mark in ipairs(trail_marks) do
              local buf = mark.buf
              local pos = mark.pos or { 1, 0 }
              local line_num = pos[1]
              local col_num = pos[2] + 1
              
              if buf and vim.api.nvim_buf_is_valid(buf) then
                local buf_name = vim.api.nvim_buf_get_name(buf)
                if buf_name and buf_name ~= "" then
                  local filename = vim.fn.fnamemodify(buf_name, ":~:.")
                  
                  -- Get line content for context
                  local line_content = ""
                  if line_num > 0 then
                    pcall(function()
                      local lines = vim.api.nvim_buf_get_lines(buf, line_num - 1, line_num, false)
                      if #lines > 0 then
                        line_content = lines[1]:gsub("^%s+", ""):gsub("%s+$", "")
                        if #line_content > 60 then
                          line_content = line_content:sub(1, 57) .. "..."
                        end
                      end
                    end)
                  end
                  
                  local display = string.format("%s:%d:%d │ %s", 
                    vim.fn.fnamemodify(filename, ":t"), line_num, col_num, 
                    line_content ~= "" and line_content or "(empty line)")
                  
                  table.insert(snacks_items, {
                    text = display,
                    data = {
                      file = filename, 
                      line = line_num, 
                      col = col_num - 1,
                      buf = buf,
                      mark = mark
                    }
                  })
                end
              end
            end
            
            if #snacks_items > 0 then
              -- Use Snacks.picker with preview
              local snacks_ok = pcall(function()
                Snacks.picker.pick({
                  items = snacks_items,
                  prompt = "🔖 Research Bookmarks",
                  title = "Lista de Marcadores (" .. #snacks_items .. " bookmarks)",
                  preview = function(item)
                    local data = item.data
                    if data.buf and vim.api.nvim_buf_is_valid(data.buf) then
                      local lines = vim.api.nvim_buf_get_lines(data.buf,
                        math.max(0, data.line - 8),
                        data.line + 12, false)
                      -- Highlight the matching line
                      for i, line in ipairs(lines) do
                        if i == math.min(8, data.line) then
                          lines[i] = ">>> " .. line .. " <<<"
                        else
                          lines[i] = "    " .. line
                        end
                      end
                      return {
                        title = string.format("%s:%d", vim.fn.fnamemodify(data.file, ":t"), data.line),
                        text = table.concat(lines, "\n"),
                        ft = vim.fn.fnamemodify(data.file, ":e"),
                      }
                    else
                      return {
                        title = "File not available",
                        text = "Buffer not valid or file not accessible",
                        ft = "text",
                      }
                    end
                  end,
                  -- Use default window config from Snacks
                  on_select = function(item)
                    if item and item.data then
                      local data = item.data
                      if data.buf and vim.api.nvim_buf_is_valid(data.buf) then
                        vim.api.nvim_set_current_buf(data.buf)
                        vim.api.nvim_win_set_cursor(0, { data.line, data.col })
                      else
                        vim.cmd("edit " .. vim.fn.fnameescape(data.file))
                        vim.api.nvim_win_set_cursor(0, { data.line, data.col })
                      end
                      vim.notify("📖 Jumped to bookmark", vim.log.levels.INFO)
                    end
                  end,
                })
              end)
              
              if not snacks_ok then
                -- Fallback to vim.ui.select
                local display_items = {}
                local lookup = {}
                
                for _, item in ipairs(snacks_items) do
                  table.insert(display_items, item.text)
                  lookup[item.text] = item.data
                end
                
                vim.ui.select(display_items, {
                  prompt = "🔖 Research Bookmarks:",
                }, function(choice)
                  if choice and lookup[choice] then
                    local data = lookup[choice]
                    if data.buf and vim.api.nvim_buf_is_valid(data.buf) then
                      vim.api.nvim_set_current_buf(data.buf)
                      vim.api.nvim_win_set_cursor(0, { data.line, data.col })
                    else
                      vim.cmd("edit " .. vim.fn.fnameescape(data.file))
                      vim.api.nvim_win_set_cursor(0, { data.line, data.col })
                    end
                    vim.notify("📖 Jumped to bookmark", vim.log.levels.INFO)
                  end
                end)
              end
            else
              vim.notify("No valid bookmarks found", vim.log.levels.INFO)
            end
          else
            vim.notify("No research bookmarks found", vim.log.levels.INFO)
          end
        end,
        desc = "📋 Mark: List All Bookmarks (Enhanced Picker)",
      },
      {
        "<leader>mf",
        function()
          -- Browse bookmarked files with snacks.picker and preview
          local trails_ok, stacks = pcall(require, "trailblazer.trails.stacks")
          if not trails_ok then
            vim.notify("Trailblazer not available", vim.log.levels.ERROR)
            return
          end
          
          local trail_marks = stacks.current_trail_mark_stack or {}
          
          if #trail_marks > 0 then
            -- Get unique files from bookmarks with bookmark count
            local file_data = {}
            local file_set = {}
            
            for _, mark in ipairs(trail_marks) do
              local buf = mark.buf
              if buf and vim.api.nvim_buf_is_valid(buf) then
                local buf_name = vim.api.nvim_buf_get_name(buf)
                if buf_name and buf_name ~= "" then
                  local full_path = vim.fn.fnamemodify(buf_name, ":p")
                  if vim.fn.filereadable(full_path) == 1 then
                    if not file_set[full_path] then
                      file_set[full_path] = true
                      file_data[full_path] = { count = 1, path = full_path }
                    else
                      file_data[full_path].count = file_data[full_path].count + 1
                    end
                  end
                end
              end
            end
            
            if next(file_data) then
              -- Convert to snacks.picker format
              local snacks_items = {}
              
              for path, data in pairs(file_data) do
                local relative_path = vim.fn.fnamemodify(path, ":~:.")
                local filename = vim.fn.fnamemodify(path, ":t")
                local bookmark_count = data.count
                
                local display = string.format("%s │ %d bookmark%s │ %s", 
                  filename, 
                  bookmark_count,
                  bookmark_count > 1 and "s" or "",
                  relative_path)
                
                table.insert(snacks_items, {
                  text = display,
                  data = {
                    path = path,
                    relative_path = relative_path,
                    filename = filename,
                    count = bookmark_count
                  }
                })
              end
              
              -- Sort by bookmark count (most bookmarked first)
              table.sort(snacks_items, function(a, b) 
                return a.data.count > b.data.count 
              end)
              
              -- Use Snacks.picker with file preview
              local snacks_ok = pcall(function()
                Snacks.picker.pick({
                  items = snacks_items,
                  prompt = "📁 Bookmarked Files",
                  title = "Archivos con Bookmarks (" .. #snacks_items .. " files)",
                  preview = function(item)
                    local data = item.data
                    -- Show file content preview
                    local content = ""
                    local lines = vim.fn.readfile(data.path, "", 50) -- First 50 lines
                    if #lines > 0 then
                      content = table.concat(lines, "\n")
                    else
                      content = "File is empty or cannot be read"
                    end
                    
                    return {
                      title = string.format("%s (%d bookmarks)", data.filename, data.count),
                      text = content,
                      ft = vim.fn.fnamemodify(data.path, ":e"),
                    }
                  end,
                  -- Use default window config from Snacks
                  on_select = function(item)
                    if item and item.data then
                      vim.cmd("edit " .. vim.fn.fnameescape(item.data.path))
                      vim.notify("📖 Opened " .. item.data.filename, vim.log.levels.INFO)
                    end
                  end,
                })
              end)
              
              if not snacks_ok then
                -- Fallback to vim.ui.select
                local display_items = {}
                local lookup = {}
                
                for _, item in ipairs(snacks_items) do
                  table.insert(display_items, item.text)
                  lookup[item.text] = item.data
                end
                
                vim.ui.select(display_items, {
                  prompt = "📁 Bookmarked Files:",
                }, function(choice)
                  if choice and lookup[choice] then
                    vim.cmd("edit " .. vim.fn.fnameescape(lookup[choice].path))
                    vim.notify("📖 Opened " .. lookup[choice].filename, vim.log.levels.INFO)
                  end
                end)
              end
            else
              vim.notify("No readable files found in bookmarks", vim.log.levels.INFO)
            end
          else
            vim.notify("No bookmarks available", vim.log.levels.INFO)
          end
        end,
        desc = "📁 Mark: Browse Bookmarked Files",
      },
    },
  },

  -- Enhanced fold management with intelligent document folding and line counts
  {
    "kevinhwang91/nvim-ufo",
    dependencies = { "kevinhwang91/promise-async" },
    event = "BufRead",
    opts = {
      -- Custom fold text handler to show line counts and preview
      fold_virt_text_handler = function(virtText, lnum, endLnum, width, truncate)
        local newVirtText = {}
        local suffix = ("  󰁂 %d lines"):format(endLnum - lnum)
        local sufWidth = vim.fn.strdisplaywidth(suffix)
        local targetWidth = width - sufWidth
        local curWidth = 0

        for _, chunk in ipairs(virtText) do
          local chunkText = chunk[1]
          local chunkWidth = vim.fn.strdisplaywidth(chunkText)
          if targetWidth > curWidth + chunkWidth then
            table.insert(newVirtText, chunk)
          else
            chunkText = truncate(chunkText, targetWidth - curWidth)
            local hlGroup = chunk[2]
            table.insert(newVirtText, { chunkText, hlGroup })
            chunkWidth = vim.fn.strdisplaywidth(chunkText)
            if curWidth + chunkWidth < targetWidth then
              suffix = suffix .. (" "):rep(targetWidth - curWidth - chunkWidth)
            end
            break
          end
          curWidth = curWidth + chunkWidth
        end

        table.insert(newVirtText, { suffix, "MoreMsg" })
        return newVirtText
      end,
      
      provider_selector = function(bufnr, filetype, buftype)
        -- Skip special buffers completely
        if buftype == "nofile" or buftype == "terminal" or buftype == "prompt" or buftype == "help" then
          return ""
        end
        
        -- Skip invalid buffers
        if not vim.api.nvim_buf_is_valid(bufnr) then
          return ""
        end
        
        -- Safer treesitter availability: rely on get_parser auto-detection
        local function has_safe_treesitter()
          local ok, _ = pcall(vim.treesitter.get_parser, bufnr)
          return ok
        end
        
        -- Safe LSP check
        local function has_lsp_clients()
          local clients = vim.lsp.get_clients({ bufnr = bufnr })
          return clients and #clients > 0
        end
        
        -- Research documents: indent only for maximum stability
        local research_filetypes = { "quarto", "qmd", "markdown", "tex", "rst", "org" }
        if vim.tbl_contains(research_filetypes, filetype) then
          if has_safe_treesitter() then
            return { "treesitter", "indent" }
          end
          return { "indent" }
        end
        
        -- Programming files: LSP primary if available, then safe treesitter, always indent fallback
        local programming_filetypes = { "python", "r", "julia", "lua", "javascript", "typescript", "rust", "go", "c", "cpp" }
        if vim.tbl_contains(programming_filetypes, filetype) then
          -- nvim-ufo only accepts max 2 providers: {main, fallback}

          -- Priority: LSP > treesitter > indent
          if has_lsp_clients() then
            return { "lsp", "indent" }
          end

          if has_safe_treesitter() then
            return { "treesitter", "indent" }
          end

          return { "indent" }
        end
        
        -- Default: indent only for maximum stability
        return { "indent" }
      end,
    },
    keys = {
      { "zR", function() require("ufo").openAllFolds() end, desc = "Open All Folds" },
      { "zM", function() require("ufo").closeAllFolds() end, desc = "Close All Folds" },
      { "zr", function() require("ufo").openFoldsExceptKinds() end, desc = "Fold Less" },
      { "zm", function() require("ufo").closeFoldsWith() end, desc = "Fold More" },
      { "zp", function()
        local winid = require("ufo").peekFoldedLinesUnderCursor()
        if not winid then pcall(require("hover").hover) end
      end, desc = "Peek Fold" },
    },
    config = function(_, opts)
      require("ufo").setup(opts)
      
      -- Set intelligent fold levels for different document types
      -- Using nvim-ufo's automatic provider selection instead of forcing treesitter
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "quarto", "qmd", "markdown", "tex", "rst", "org" },
        callback = function()
          -- No crear pliegues automáticamente al abrir
          vim.opt_local.foldmethod = "manual"  -- nvim-ufo decide el provider internamente
          vim.opt_local.foldlevel = 99
          vim.opt_local.foldlevelstart = 99
          vim.opt_local.foldcolumn = "1"
          vim.opt_local.foldenable = false
        end,
      })
      
      -- Programming files: more conservative folding
      vim.api.nvim_create_autocmd("FileType", {
        pattern = { "python", "r", "julia", "lua", "javascript", "typescript" },
        callback = function()
          -- Mantener todo expandido por defecto; usuario puede activar folds manualmente
          vim.opt_local.foldmethod = "manual"
          vim.opt_local.foldlevel = 99
          vim.opt_local.foldcolumn = "1"
          vim.opt_local.foldenable = false
        end,
      })
    end,
  },

  -- Enhanced todo and note management
  {
    "folke/todo-comments.nvim",
    lazy = true,
    cmd = { "TodoQuickFix", "TodoLocList", "TodoTrouble", "TodoTelescope" },
    event = "VeryLazy",
    opts = {
      keywords = {
        FIX = { icon = "🔧", color = "error", alt = { "FIXME", "BUG", "FIXIT", "ISSUE" } },
        TODO = { icon = "📝", color = "info" },
        HACK = { icon = "⚡", color = "warning" },
        WARN = { icon = "⚠️", color = "warning", alt = { "WARNING", "XXX" } },
        PERF = { icon = "🚀", alt = { "OPTIM", "PERFORMANCE", "OPTIMIZE" } },
        NOTE = { icon = "📖", color = "hint", alt = { "INFO" } },
        TEST = { icon = "🧪", color = "test", alt = { "TESTING", "PASSED", "FAILED" } },
        -- Research-specific keywords
        RESEARCH = { icon = "🔬", color = "hint", alt = { "STUDY", "ANALYSIS", "INVESTIGATE" } },
        DATA = { icon = "📊", color = "info", alt = { "DATASET", "RESULTS" } },
        METHOD = { icon = "🧮", color = "info", alt = { "METHODOLOGY", "APPROACH" } },
        CITATION = { icon = "📚", color = "hint", alt = { "REF", "REFERENCE", "CITE" } },
        REVIEW = { icon = "👁️", color = "warning", alt = { "CHECK", "VERIFY" } },
        DRAFT = { icon = "✏️", color = "warning", alt = { "WIP", "WORK_IN_PROGRESS" } },
      },
      -- Make search robust (case-insensitive) and tolerant of different styles
      search = {
        command = "rg",
        args = { "--line-number", "--column", "--no-heading", "--color=never", "--smart-case" },
        pattern = [[\b(KEYWORDS):?]],
      },
      -- Ensure highlight groups are properly configured
      highlight = {
        multiline = true,
        multiline_pattern = "^.",
        multiline_context = 10,
        before = "",
        keyword = "wide",
        after = "fg",
        pattern = [[.*<(KEYWORDS)\s*:?]],
        comments_only = true,
        max_line_len = 400,
        exclude = {},
      },
    },
    config = function(_, opts)
      require("todo-comments").setup(opts)

      -- Utilities
      local function project_root()
        -- Find git root safely, cleaning up potential control characters from shell output
        local git_root_raw = vim.fn.system("git rev-parse --show-toplevel 2>/dev/null")
        if vim.v.shell_error == 0 and git_root_raw and #git_root_raw > 0 then
          -- Clean the path: remove control characters and trailing whitespace
          local git_root = git_root_raw:gsub("%c", ""):gsub("%s+$", "")
          if git_root ~= "" and vim.fn.isdirectory(git_root) == 1 then
            return git_root
          end
        end
        -- Fallback to current working directory if git root not found or invalid
        return vim.fn.getcwd()
      end

      -- Palabras clave BASE únicamente (sin sinónimos)
      local BASE_KEYWORDS = {
        "TODO", "FIX", "HACK", "NOTE", "WARN", "PERF", "TEST",
        "RESEARCH", "DATA", "METHOD", "CITATION", "REVIEW", "DRAFT",
      }

      local function all_keywords()
        return vim.deepcopy(BASE_KEYWORDS)
      end

      local function build_pattern(keywords)
        local pattern = table.concat(keywords, "|")
        return [[\b(]] .. pattern .. [[)\b:?]]
      end

      local function make_qf_from_rg(lines)
        local qf = {}
        for _, line in ipairs(lines or {}) do
          local file, lnum, col, text = line:match("^([^:]+):(%d+):(%d+):(.*)$")
          if file and lnum and col then
            table.insert(qf, { filename = file, lnum = tonumber(lnum), col = tonumber(col), text = (text or "") })
          end
        end
        return qf
      end

      local function open_qf(qf, title)
        vim.fn.setqflist({}, ' ', { title = title or 'TODO Search', items = qf or {} })
        vim.cmd("copen")
        if not qf or #qf == 0 then
          vim.notify("No results", vim.log.levels.INFO)
        end
      end

      local current_job = nil
      local function run_rg_async(pattern, cb)
        local root = project_root()
        if current_job and current_job.kill then pcall(function() current_job:kill(9) end) end
        local args = { "rg", "--line-number", "--column", "--no-heading", "--color=never", "--smart-case", "-e", pattern }
        --         -- vim.notify("🔎 Searching TODOs in " .. root .. "...", vim.log.levels.INFO)
        current_job = vim.system(args, { cwd = root, text = true }, function(obj)
          local lines = {}
          if obj and (obj.code == 0 or (obj.code == 1 and obj.stdout and #obj.stdout > 0)) then
            for s in string.gmatch(obj.stdout or "", "([^\n]+)") do
              table.insert(lines, s)
            end
          elseif obj and obj.stderr and #obj.stderr > 0 then
            vim.schedule(function() vim.notify("rg error: " .. obj.stderr, vim.log.levels.WARN) end)
          end
          vim.schedule(function()
            if cb then pcall(cb, lines) end
          end)
        end)
      end

      local function open_todos_all()
        -- Buscar solo por palabras clave base
        local pattern = build_pattern(all_keywords())
        run_rg_async(pattern, function(lines)
          open_qf(make_qf_from_rg(lines), "Project TODOs (All)")
        end)
      end

      local function open_todos_by_keyword()
        vim.ui.select(vim.list_extend({ "ALL" }, all_keywords()), {
          prompt = "Choose TODO keyword",
        }, function(choice)
          if not choice then return end
          if choice == "ALL" then
            open_todos_all(); return
          end
          local pattern = build_pattern({ choice })
          run_rg_async(pattern, function(lines)
            open_qf(make_qf_from_rg(lines), "TODOs: " .. choice)
          end)
        end)
      end

      -- Expose globals (optional reuse)
      -- Exponer también como comandos para máxima compatibilidad
      vim.api.nvim_create_user_command("TodoPickAll", function() open_todos_all() end, { desc = "Pick all TODO keywords" })
      vim.api.nvim_create_user_command("TodoPickKeyword", function() open_todos_by_keyword() end, { desc = "Pick a TODO keyword" })
      -- Búsqueda directa por palabra clave base: :TodoSearch TODO
      vim.api.nvim_create_user_command("TodoSearch", function(opts)
        local kw = (opts and opts.args or ""):upper():gsub("%s+", "")
        if kw == "" then
          vim.notify("Usage: :TodoSearch <KEYWORD>", vim.log.levels.WARN)
          return
        end
        local valid = {}
        for _, k in ipairs(all_keywords()) do valid[k] = true end
        if not valid[kw] then
          vim.notify("Invalid keyword: " .. kw .. "\nValid: " .. table.concat(all_keywords(), ", "), vim.log.levels.ERROR)
          return
        end
        local pattern = build_pattern({ kw })
        run_rg_async(pattern, function(lines)
          open_qf(make_qf_from_rg(lines), "TODOs: " .. kw)
        end)
      end, {
        nargs = 1,
        complete = function(_, _, _)
          return all_keywords()
        end,
        desc = "Search TODOs by base keyword in project root",
      })

      -- Keymaps directos (siempre disponibles)
      vim.keymap.set("n", "<leader>st", open_todos_all, { desc = "📝 TODOs (All)", silent = true })
      vim.keymap.set("n", "<leader>sT", open_todos_by_keyword, { desc = "📝 TODOs by Keyword", silent = true })

      -- Quickfix UX: abrir entrada y cerrar lista para volver al documento
      vim.api.nvim_create_autocmd("FileType", {
        pattern = "qf",
        callback = function(ev)
          local buf = ev.buf
          local function jump_and_close()
            local cr = vim.api.nvim_replace_termcodes("<CR>", true, false, true)
            vim.api.nvim_feedkeys(cr, "n", false)
            vim.schedule(function() pcall(vim.cmd, "cclose") end)
          end
          vim.keymap.set("n", "<CR>", jump_and_close, { buffer = buf, silent = true })
          vim.keymap.set("n", "<2-LeftMouse>", jump_and_close, { buffer = buf, silent = true })
        end,
      })

      -- Ensure commands are available (API requires an opts table)
      vim.defer_fn(function()
        local ok, cmds = pcall(vim.api.nvim_get_commands, {})
        if ok and cmds and cmds["TodoLocList"] then
          if not vim.g.disable_notifications then
            -- Silently loaded, no notification needed
          end
        else
          if not vim.g.disable_notifications then
            pcall(vim.notify, "⚠️  TodoLocList command not available", vim.log.levels.WARN)
          end
        end
      end, 1000)
    end,
  },

  -- Enhanced project-wide search
  {
    "nvim-pack/nvim-spectre",
    build = false,
    cmd = "Spectre",
    keys = {
      { "<leader>sp", function() require("spectre").toggle() end, desc = "Replace in Project (Spectre)" },
      { "<leader>sw", function() require("spectre").open_visual({ select_word = true }) end, desc = "Replace Word (Spectre)" },
      { "<leader>sf", function() require("spectre").open_file_search({ select_word = true }) end, desc = "Replace in File (Spectre)" },
    },
  },
}
