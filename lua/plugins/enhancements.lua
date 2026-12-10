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
        desc = "Guardar sesión actual",
      },
      {
        "<leader>qS",
        function()
          require("persistence").load()
        end,
        desc = "Restaurar sesión del directorio",
      },
      {
        "<leader>ql",
        function()
          require("persistence").load({ last = true })
        end,
        desc = "Restaurar última sesión",
      },
      {
        "<leader>qd",
        function()
          require("persistence").stop()
        end,
        desc = "No guardar la sesión actual",
      },
      -- Use <leader>qL for "restore last" to avoid conflict with quickfix <leader>ql
      {
        "<leader>qL",
        function()
          require("persistence").load({ last = true })
        end,
        desc = "Restaurar última sesión",
      },
      {
        "<leader>qX",
        function()
          require("persistence").stop()
        end,
        desc = "No guardar la sesión actual",
      },
    },
  },

  -- Enhanced bookmark system for research references with snacks.picker
  {
    "LeonHeidelbach/trailblazer.nvim",
    dependencies = { "folke/which-key.nvim", "folke/snacks.nvim" },
    event = "BufRead",
    opts = {
      -- Research-focused bookmark configuration
      lang = "en",
      auto_save_trailblazer_state_on_exit = false,
      auto_load_trailblazer_state_on_enter = true,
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
    config = function(_, opts)
      require("trailblazer").setup(opts)
      require("config.marcadores").persistencia()
    end,
    keys = {
      {
        "<leader>mr",
        function()
          local mark = require("trailblazer").new_trail_mark()
          vim.notify(mark and "Marcador creado." or "Marcador eliminado.", vim.log.levels.INFO)
        end,
        desc = "📍 Crear o quitar marcador",
      },
      {
        "<leader>mb",
        function()
          require("trailblazer.trails.common").update_all_trail_mark_positions()
          if not require("trailblazer").track_back() then
            vim.notify("No hay marcadores para volver.", vim.log.levels.INFO)
          end
        end,
        desc = "🔙 Volver al último marcador y quitarlo",
      },
      {
        "<leader>mj",
        function()
          if not require("trailblazer").peek_move_next_down() then
            vim.notify("No hay marcadores disponibles.", vim.log.levels.INFO)
          end
        end,
        desc = "⬇️  Ir al siguiente marcador",
      },
      {
        "<leader>mk",
        function()
          if not require("trailblazer").peek_move_previous_up() then
            vim.notify("No hay marcadores disponibles.", vim.log.levels.INFO)
          end
        end,
        desc = "⬆️  Ir al marcador anterior",
      },
      {
        "<leader>ml",
        function()
          require("config.marcadores").listar()
        end,
        desc = "📋 Listar marcadores",
      },
      {
        "<leader>mf",
        function()
          require("config.marcadores").archivos()
        end,
        desc = "📁 Archivos con marcadores",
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
      { "zR", function() require("ufo").openAllFolds() end, desc = "Abrir todos los pliegues" },
      { "zM", function() require("ufo").closeAllFolds() end, desc = "Cerrar todos los pliegues" },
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
        -- "wide" pinta una columna más allá de la palabra: si la línea termina en ella
        -- (p. ej. «# TODO») falla con «Invalid 'end_col': out of range» y bloquea Neovim
        keyword = "bg",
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
        return vim.fs.root(0, ".git") or vim.fn.getcwd()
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
          vim.notify("Sin resultados", vim.log.levels.INFO)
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
            vim.schedule(function() vim.notify("Error de rg: " .. obj.stderr, vim.log.levels.WARN) end)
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
          prompt = "Elegir la palabra clave TODO",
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
      vim.api.nvim_create_user_command("TodoPickAll", function() open_todos_all() end, { desc = "Todas las palabras clave TODO" })
      vim.api.nvim_create_user_command("TodoPickKeyword", function() open_todos_by_keyword() end, { desc = "Pick a TODO keyword" })
      -- Búsqueda directa por palabra clave base: :TodoSearch TODO
      vim.api.nvim_create_user_command("TodoSearch", function(opts)
        local kw = (opts and opts.args or ""):upper():gsub("%s+", "")
        if kw == "" then
          vim.notify("Uso: :TodoSearch <PALABRA>", vim.log.levels.WARN)
          return
        end
        local valid = {}
        for _, k in ipairs(all_keywords()) do valid[k] = true end
        if not valid[kw] then
          vim.notify("Palabra clave no válida: " .. kw .. "\nVálidas: " .. table.concat(all_keywords(), ", "), vim.log.levels.ERROR)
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
        desc = "Buscar TODO por palabra clave en el proyecto",
      })

      -- Keymaps directos (siempre disponibles)
      vim.keymap.set("n", "<leader>st", open_todos_all, { desc = "📝 TODO (todos)", silent = true })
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

}
