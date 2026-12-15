local mode = {
  "mode",
  fmt = function(s)
    local mode_map = {
      ["NORMAL"] = "N",
      ["O-PENDING"] = "N?",
      ["INSERT"] = "I",
      ["VISUAL"] = "V",
      ["V-BLOCK"] = "VB",
      ["V-LINE"] = "VL",
      ["V-REPLACE"] = "VR",
      ["REPLACE"] = "R",
      ["COMMAND"] = "!",
      ["SHELL"] = "SH",
      ["TERMINAL"] = "T",
      ["EX"] = "X",
      ["S-BLOCK"] = "SB",
      ["S-LINE"] = "SL",
      ["SELECT"] = "S",
      ["CONFIRM"] = "Y?",
      ["MORE"] = "M",
    }
    return mode_map[s] or s
  end,
}

local function open_lazygit(cwd)
  if vim.fn.executable("lazygit") ~= 1 then
    return vim.notify(
      "LazyGit no está disponible en PATH. Revisa su instalación y el PATH de Windows.",
      vim.log.levels.ERROR,
      { title = "LazyGit" }
    )
  end

  Snacks.lazygit({ cwd = cwd })
end

-- Copia texto al portapapeles de Windows (y al registro sin nombre, para pegarlo con p).
-- Si el portapapeles de Neovim falla (win32yank dio «OS error 5»), se usa Set-Clipboard.
local function copiar(texto, que)
  vim.fn.setreg('"', texto)
  local ok = pcall(vim.fn.setreg, "+", texto)
  if not ok then
    ok = pcall(vim.system, { "pwsh", "-NoProfile", "-Command", "[Console]::In.ReadToEnd() | Set-Clipboard" },
      { stdin = texto })
  end
  -- history = false: el aviso no entra al historial, así <leader>ny no se copia a sí mismo
  Snacks.notifier.notify(ok and ("Copiado: " .. que) or ("No se pudo copiar " .. que .. "; quedó en el registro \"."),
    ok and vim.log.levels.INFO or vim.log.levels.WARN, { title = "Copiar", history = false })
end

-- Ancho de las notificaciones según la pantalla. Con { min = 40, max = 0.4 } fijo, en un
-- panel de 43 columnas el máximo (17) ganaba y el título y el texto quedaban cortados
-- (2026-12-12). Ahora: al menos 40 columnas (o casi todo el ancho si no caben) y hasta el
-- 40 % en pantallas anchas. Snacks no expone su instancia; se toma del cierre de notify.
local function ancho_de_avisos()
  local instancia
  for i = 1, 30 do
    local nombre, valor = debug.getupvalue(Snacks.notifier.notify, i)
    if not nombre then break end
    if nombre == "notifier" then instancia = valor break end
  end
  local ancho = instancia and instancia.opts and instancia.opts.width
  if type(ancho) ~= "table" then return end
  local minimo = math.max(10, math.min(40, vim.o.columns - 6)) -- 6: bordes, margen y holgura
  ancho.min = minimo
  ancho.max = math.max(minimo, math.floor(vim.o.columns * 0.4))
end

-- Una notificación como texto: título y mensaje
local function texto_de(n)
  return ((n.title and n.title ~= "") and ("[" .. n.title .. "] ") or "") .. (n.msg or "")
end

-- Opciones del historial de notificaciones: y (o Ctrl+y al escribir) copia la elegida o
-- las marcadas con Tab. v (o Ctrl+v al escribir) pasa a la vista previa, que tiene el
-- mensaje tal cual, y empieza a seleccionar: se amplía con w, e, $, j… e y copia solo eso.
-- Antes v seleccionaba dentro de la línea de búsqueda y solo salía el menú de which-key.
-- Abre con el cursor en la lista, no en la búsqueda: antes la búsqueda estaba en modo de
-- inserción y la y se escribía ahí sin copiar (comprobado 2026-12-15). / o i vuelven a buscar.
local function historial(opts)
  return vim.tbl_deep_extend("force", opts, {
    focus = "list",
    actions = {
      copiar_notificacion = function(picker)
        local partes = {}
        for _, item in ipairs(picker:selected({ fallback = true })) do
          partes[#partes + 1] = texto_de(item.item or {})
        end
        if #partes > 0 then
          copiar(table.concat(partes, "\n\n"), #partes == 1 and "la notificación" or (#partes .. " notificaciones"))
        end
      end,
      seleccionar_texto = function(picker)
        if not picker:current() then return end
        picker:focus("preview", { show = true })
        vim.schedule(function()
          local win = picker.preview and picker.preview.win and picker.preview.win.win
          if not (win and vim.api.nvim_win_is_valid(win)) then return end
          vim.api.nvim_set_current_win(win)
          vim.cmd.stopinsert()
          vim.api.nvim_win_set_cursor(win, { 1, 0 })
          vim.api.nvim_feedkeys("v", "n", false)
          Snacks.notifier.notify("Amplía con w e $ j · y copia la selección · Y copia la línea · i vuelve a la lista",
            vim.log.levels.INFO, { title = "Seleccionar texto", history = false, timeout = 4000 })
        end)
      end,
      copiar_seleccion = function()
        local modo = vim.fn.mode()
        if not modo:match("^[vV\22]") then return end
        local lineas = vim.fn.getregion(vim.fn.getpos("v"), vim.fn.getpos("."), { type = modo })
        vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
        copiar(table.concat(lineas, "\n"), "la selección")
      end,
      copiar_linea = function()
        copiar(vim.api.nvim_get_current_line(), "la línea")
      end,
    },
    win = {
      input = {
        keys = {
          ["<c-y>"] = { "copiar_notificacion", mode = { "n", "i" } },
          ["<c-v>"] = { "seleccionar_texto", mode = { "n", "i" } },
          ["v"] = { "seleccionar_texto", mode = "n" },
          ["y"] = { "copiar_notificacion", mode = "n" },
        },
      },
      list = { keys = { ["y"] = "copiar_notificacion", ["v"] = "seleccionar_texto" } },
      preview = {
        keys = {
          ["y"] = { "copiar_seleccion", mode = "x" },
          ["Y"] = { "copiar_linea", mode = "n" },
        },
      },
    },
  })
end

-- This file contains the configuration for various UI-related plugins in Neovim.
return {
  -- Plugin: folke/todo-comments.nvim (configured in enhancements.lua)


  -- Plugin: lualine.nvim
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    opts = {
      options = {
        theme = "auto", -- Automatically detect theme from colorscheme
        icons_enabled = true,
        globalstatus = true, -- Single statusline across all windows (performance)
      },
      sections = {
        lualine_a = {
          {
            "mode",
            icon = "🗺️",
          },
        },
      },
      extensions = {
        "quickfix",
        {
          filetypes = { "oil" },
          sections = {
            lualine_a = { mode },
            lualine_b = {
              function()
                local ok, oil = pcall(require, "oil")
                if not ok then
                  return ""
                end
                ---@diagnostic disable-next-line: param-type-mismatch
                local path = vim.fn.fnamemodify(oil.get_current_dir(), ":~")
                return path .. " %m"
              end,
            },
          },
        },
      },
    },
  },

  -- Plugin: incline.nvim
  {
    "b0o/incline.nvim",
    event = "BufReadPre",
    priority = 1200,
    config = function()
      require("incline").setup({
        window = { margin = { vertical = 0, horizontal = 1 } },
        hide = { cursorline = true },
        render = function(props)
          local filename = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(props.buf), ":t")
          if vim.bo[props.buf].modified then
            filename = "[+] " .. filename
          end
          -- Antes: nvim-web-devicons.get_icon_color, que mini.icons simula pidiendo el color
          -- del grupo MiniIcons*. En sesiones solo con archivos de R, require("mini.icons")
          -- toma la copia de mini.nvim sin configurar, esos grupos no existen y cada
          -- repintado avisaba «Invalid highlight name: 'MiniIconsBlue'» (2026-12-12).
          -- Ahora se configura si hace falta y se usa el grupo directamente.
          if not _G.MiniIcons then
            local ok, iconos = pcall(require, "mini.icons")
            if ok then
              iconos.setup(LazyVim and LazyVim.opts("mini.icons") or {})
            end
          end
          local icon, grupo = "", nil
          if _G.MiniIcons then
            icon, grupo = MiniIcons.get("file", filename)
          end
          return { { icon, group = grupo }, { " " }, { filename } }
        end,
      })
    end,
  },

  -- dressing.nvim removed - snacks.nvim handles UI replacements

  -- Plugin: snacks.nvim - Complete UI replacement for dressing.nvim
  {
    "folke/snacks.nvim",
    priority = 1000,
    lazy = false,
    opts = {
      -- Enhanced input UI - replaces dressing.nvim input
      input = {
        enabled = true,
        prompt = "⟩ ",
        win = {
          relative = "cursor",
          row = -3,
          col = 0,
          border = "rounded",
          title_pos = "left",
          style = "minimal",
        },
        expand = true,
        -- Enhanced input with history support
        keys = {
          ["<C-c>"] = { "cancel", mode = { "i", "n" } },
          ["<Esc>"] = { "cancel", mode = { "i", "n" } },
          ["<CR>"] = { "confirm", mode = { "i", "n" } },
          ["<C-p>"] = { "history_prev", mode = "i" },
          ["<C-n>"] = { "history_next", mode = "i" },
          ["<Up>"] = { "history_prev", mode = "i" },
          ["<Down>"] = { "history_next", mode = "i" },
        },
      },
      -- Enhanced picker/select UI - replaces dressing.nvim select  
      picker = {
        enabled = true,
        win = {
          input = {
            keys = {
              ["<C-c>"] = { "close", mode = { "n", "i" } },
              -- <Esc> handled by main input keys below
            },
          },
        },
        exclude = { ".git", "node_modules", ".venv", "target", "__pycache__" },
        matcher = {
          fuzzy = true,
          smartcase = true,
          ignorecase = true,
          filename_bonus = true,
        },
        sources = {
          -- Enhanced file picker
          files = {
            hidden = true,
            follow = true,
            max_results = 1000,
          },
          -- Enhanced grep functionality
          grep = {
            hidden = true,
            follow = true,
            max_results = 500,
          },
        },
      },
      -- Enhanced notifications
      notifier = {
        enabled = true,
        timeout = 3000,
        width = { min = 40, max = 0.4 },
        height = { min = 1, max = 0.6 },
        margin = { top = 0, right = 1, bottom = 0 },
        padding = true,
        sort = { "level", "added" },
        icons = {
          error = " ",
          warn = " ",
          info = " ",
          debug = " ",
          trace = " ",
        },
      },
      -- Los avisos largos se parten en varias líneas (antes se cortaban con «…»)
      styles = {
        -- signcolumn = "no": heredaban la columna de signos (2 celdas) que snacks no cuenta
        -- al medir, y la última palabra pasaba a una fila que no se veía (2026-12-12)
        notification = { wo = { wrap = true, showbreak = "NONE", signcolumn = "no" } },
      },
      -- Image support
      image = {
        enabled = true,
        convert = {
          mermaid = false,
        },
      },
      -- Enhanced dashboard
      dashboard = {
        enabled = true,
        preset = {
          header = [[
╭─────────────────────────────────────╮
│                                     │
│    ░▒▓ NVIM Fredy Martinez ▓▒░      │
│                                     │
╰─────────────────────────────────────╯
]],
          keys = {
            { icon = " ", key = "f", desc = "Buscar archivos", action = ":lua Snacks.picker.files()" },
            { icon = " ", key = "n", desc = "Nuevo archivo", action = ":ene | startinsert" },
            { icon = " ", key = "g", desc = "Buscar texto", action = ":lua Snacks.picker.grep()" },
            { icon = " ", key = "r", desc = "Archivos recientes", action = ":lua Snacks.picker.recent()" },
            {
              icon = " ",
              key = "c",
              desc = "Configuración de Neovim",
              action = ":lua Snacks.picker.files({cwd = vim.fn.stdpath('config')})",
            },
            { icon = " ", key = "s", desc = "Restaurar sesión", section = "session" },
            { icon = " ", key = "x", desc = "Extras de LazyVim", action = ":LazyExtras" },
            { icon = "󰒲 ", key = "l", desc = "Administrar complementos", action = ":Lazy" },
            { icon = " ", key = "q", desc = "Salir de Neovim", action = ":qa" },
          },
        },
        sections = {
          { section = "header" },
          { icon = " ", title = "Atajos de teclado", section = "keys", indent = 2, padding = 1 },
          { icon = " ", title = "Archivos recientes", section = "recent_files", indent = 2, padding = 1 },
          {
            icon = " ",
            title = "Proyectos",
            section = "projects",
            indent = 2,
            padding = 1,
            -- Snacks cierra el dashboard (es flotante), cambia de carpeta y luego intenta
            -- restaurar la sesión con esa ventana ya cerrada: falla con «Invalid 'win'» y no
            -- se ve nada. Aquí se hace directo: se entra a la carpeta y se restaura su sesión
            -- si existe; si no, se abre el buscador de archivos.
            action = function(dir)
              vim.fn.chdir(dir)
              local ok, persistence = pcall(require, "persistence")
              if ok and (vim.fn.filereadable(persistence.current()) == 1
                  or vim.fn.filereadable(persistence.current({ branch = false })) == 1) then
                persistence.load()
              else
                Snacks.picker.files({ cwd = dir })
              end
            end,
          },
          { section = "startup" },
        },
      },
      -- Enhanced bigfile handling for research data
      bigfile = { 
        enabled = true, 
        size = 1.5 * 1024 * 1024, -- 1.5MB
        -- Research-specific optimizations for large datasets
        setup = function(ctx)
          vim.b.minianimate_disable = true
          vim.opt_local.foldmethod = "manual"
          vim.opt_local.spell = false
          vim.opt_local.wrap = false
          vim.opt_local.colorcolumn = ""
          vim.opt_local.statuscolumn = ""
          vim.opt_local.signcolumn = "no"
          -- Disable heavy plugins for large files (CSV, parquet, etc.)
          vim.b.copilot_enabled = false
          vim.g.loaded_matchparen = 1
        end,
        -- Notify when bigfile mode is triggered
        notify = true,
      },
      quickfile = { enabled = false },
      -- Enhanced word navigation and highlighting for research workflows
      words = { 
        enabled = true,
        -- Scope: Highlights occurrences of the word under cursor throughout the buffer
        -- Usage: Automatically highlights matching words when cursor is over a word
        -- Navigation: Use ]]p and [[p keybindings (defined below) to jump between references
        -- Benefits: Improved code reading and research document navigation
        debounce = 200, -- Milliseconds to wait before highlighting (performance optimization)
        modes = { "n", "i", "c" }, -- Active in normal, insert, and command modes
      },
      -- Advanced snacks modules
      scratch = {
        enabled = true,
        name = "scratch",
        ft = "markdown",
        icon = "📝",
        win = {
          width = 80,
          height = 24,
          border = "rounded",
        },
      },
      toggle = {
        enabled = true,
      },
      scope = {
        enabled = true,
      },
      zen = {
        enabled = true,
        toggles = {
          dim = true,
          git_signs = false,
          mini_diff = false,
          diagnostics = false,
        },
        win = {
          backdrop = { transparent = true, blend = 60 },
        },
        zoom = {
          toggles = {
            dim = false,
            git_signs = false,
            mini_diff = false,
            diagnostics = false,
            indent = false,
          },
        },
      },
      gitbrowse = {
        enabled = true,
        url_patterns = {
          ["github.com"] = {
            branch = "/tree/{branch}",
            file = "/blob/{branch}/{file}#L{line}",
          },
        },
      },
      lazygit = {
        enabled = true,
        configure = true,
        config = {
          theme = {
            activeBorderColor = { "#89b4fa", bold = true },
            inactiveBorderColor = { "#a6adc8" },
          },
        },
      },
      terminal = {
        enabled = true,
        bo = {
          filetype = "snacks_terminal",
        },
        wo = {},
        keys = {
          q = "hide",
          gf = function(self)
            local f = vim.fn.findfile(vim.fn.expand("<cfile>"), "**")
            if f == "" then
              Snacks.notify.warn("No file under cursor")
            else
              self:hide()
              vim.cmd("e " .. f)
            end
          end,
        },
      },
      bufdelete = {
        enabled = true,
      },
      rename = {
        enabled = true,
      },
      -- Enhanced research workflow features
      animate = {
        enabled = true,
        duration = {
          step = 15, -- Faster animations for productivity
          total = 300,
        },
        fps = 60,
        easing = "outQuart",
      },
      indent = {
        enabled = true,
        animate = {
          enabled = true,
          style = "out",
          easing = "linear",
          duration = {
            step = 20,
            total = 300,
          },
        },
        scope = {
          enabled = true,
          hl = "SnacksIndentScope", -- Highlight active scope
          char = "│",
        },
        chunk = {
          enabled = true,
          hl = "SnacksIndentChunk",
          char = {
            corner_top = "┌",
            corner_bottom = "└", 
            horizontal = "─",
            vertical = "│",
            arrow = ">",
          },
        },
      },
      scroll = {
        enabled = true,
        animate = {
          duration = { step = 15, total = 250 },
          easing = "linear",
        },
        spamming = 10, -- Reduce spam scrolling for large files (research docs)
        filter = function(buf)
          -- Skip invalid buffers
          if not buf or not vim.api.nvim_buf_is_valid(buf) then
            return false
          end
          
          -- Skip terminal and special buffers to avoid mode conflicts
          local buftype = vim.api.nvim_get_option_value("buftype", { buf = buf })
          if buftype == "terminal" or buftype == "prompt" or buftype == "nofile" then
            return false
          end
          
          -- Skip floating windows
          local wins = vim.fn.win_findbuf(buf)
          for _, win in ipairs(wins) do
            local config = vim.api.nvim_win_get_config(win)
            if config.relative ~= "" then -- floating window
              return false
            end
          end
          
          -- Disable scroll animation for very large files (research datasets)
          local size = vim.api.nvim_buf_line_count(buf)
          return size < 10000
        end,
      },
      -- Enhanced status column for research and coding workflows
      statuscolumn = {
        enabled = true,
        -- Left side: marks for annotations and signs for diagnostics/breakpoints
        left = { "mark", "sign" }, -- Useful for research annotations and LSP diagnostics
        -- Right side: fold indicators and git change markers  
        right = { "fold", "git" },
        folds = {
          enabled = true,
          git_hl = true, -- Highlight folds with git colors for better visibility
        },
        git = {
          -- Support both GitSigns and MiniDiff for version control indicators
          patterns = { "GitSign", "MiniDiffSign" },
        },
      },
      -- Enhanced profiler for research code performance - DISABLED to resolve nvim-ufo conflicts
      profiler = {
        enabled = false, -- Disabled due to conflicts with nvim-ufo and cache errors
        -- Research-specific profiling for data processing scripts
        runtime = vim.fn.stdpath("cache") .. "/snacks_profiler",
      },
      -- NEW: Window management for research workspace
      win = {
        enabled = true,
        keys = {
          ["q"] = "close",
        },
        -- Research-optimized window settings
        wo = {
          winblend = 0,
          signcolumn = "yes",
          statuscolumn = " ",
        },
        bo = {
          bufhidden = "wipe",
        },
      },
      -- NEW: Dimension/layout management for research windows
      dim = {
        enabled = true,
        animate = {
          enabled = true,
          duration = { step = 15, total = 300 },
          easing = "outQuart",
        },
        -- Research workspace dimming
        scope = {
          min_size = 5,
          max_size = 20,
        },
      },
    },
    config = function(_, opts)
      local Snacks = require("snacks")
      Snacks.setup(opts)
      ancho_de_avisos()
      vim.api.nvim_create_autocmd({ "VimEnter", "UIEnter", "VimResized" }, {
        group = vim.api.nvim_create_augroup("ancho_de_avisos", { clear = true }),
        callback = ancho_de_avisos,
      })

      -- Los controles de la interfaz están en <leader>u (ul, uL, us, uw, uD…); el grupo
      -- <leader>t los repetía y se quitó.

      local image = Snacks.image
      if not (image and image.health) then
        return
      end

      local original_health = image.health

      local function health_without_mermaid()
        local health = require("snacks.health")
        health.have_tool({ "kitty", "wezterm", "ghostty" })
        local is_win = (jit and jit.os or ""):find("Windows")
        if not health.have_tool({ "magick", not is_win and "convert" or nil }) then
          health.error("`magick` is required to convert images. Only PNG files will be displayed.")
        end

        local env = image.terminal.env()
        for _, e in ipairs(image.terminal.envs()) do
          if e.detected then
            if e.supported == false then
              health.error("`" .. e.name .. "` is not supported")
            else
              health.ok("`" .. e.name .. "` detected and supported")
              if e.placeholders == false then
                health.warn("`" .. e.name .. "` does not support placeholders. Fallback rendering will be used")
                health.warn("Inline images are disabled")
              elseif e.placeholders == true then
                health.ok("`" .. e.name .. "` supports unicode placeholders")
                health.ok("Inline images are available")
              end
            end
          end
        end

        local size = image.terminal.size()
        health.ok(
          ("Terminal Dimensions:\n- {size}: `%d` x `%d` pixels\n- {scale}: `%.2f`\n- {cell}: `%d` x `%d` pixels"):format(
            size.width,
            size.height,
            size.scale,
            size.cell_width,
            size.cell_height
          )
        )

        local langs, _, missing = health.has_lang(image.langs())
        if missing > 0 then
          health.warn("Image rendering in docs with missing treesitter parsers won't work")
        end

        if health.have_tool("gs") then
          health.ok("PDF files are supported")
        else
          health.warn("`gs` is required to render PDF files")
        end

        if health.have_tool({ "tectonic", "pdflatex" }) then
          if langs.latex then
            health.ok("LaTeX math equations are supported")
          else
            health.warn("The `latex` treesitter parser is required to render LaTeX math expressions")
          end
        else
          health.warn("`tectonic` or `pdflatex` is required to render LaTeX math expressions")
        end

        health.info("Mermaid diagram rendering disabled (Snacks.image.convert.mermaid = false)")

        if env.supported then
          health.ok("your terminal supports the kitty graphics protocol")
        elseif image.config.force then
          health.warn("image viewer is enabled with `opts.force = true`. Use at your own risk")
        else
          health.error("your terminal does not support the kitty graphics protocol")
          health.info("supported terminals: `kitty`, `wezterm`, `ghostty`")
        end
      end

      image.health = function(...)
        if image.config and image.config.convert and image.config.convert.mermaid == false then
          return health_without_mermaid()
        end
        return original_health(...)
      end
    end,
    -- Initialize UI replacements
    init = function()
      -- Replace vim.ui.input with snacks (replaces dressing.nvim)
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.ui.input = function(...)
        return Snacks.input(...)
      end
      -- Do NOT override vim.ui.select; keep default semantics to avoid breaking callers

      -- Replace vim.notify with snacks (replaces noice.nvim notifications)
      ---@diagnostic disable-next-line: duplicate-set-field
      vim.notify = function(...)
        return Snacks.notifier.notify(...)
      end

      -- Fast Neovim config file picker (async fd/rg + Snacks.picker)
      vim.api.nvim_create_user_command("NvimConfigFiles", function()
        local cfg = vim.fn.stdpath("config")
        local ok, Snacks = pcall(require, "snacks")
        if not (ok and Snacks and Snacks.picker and Snacks.picker.pick) then
          return vim.notify("No hay selector disponible (Snacks)", vim.log.levels.ERROR)
        end

        local args
        if vim.fn.executable("fd") == 1 then
          args = {
            "fd", "--type", "f", "--hidden", "--follow",
            "-e", "lua", "-e", "vim", "-e", "json", "-e", "toml",
            "--exclude", ".git", "--exclude", "lazy", "--exclude", "pack",
            "--exclude", "site", "--exclude", "node_modules", "--exclude", "__pycache__",
            "--exclude", ".cache", "--exclude", ".ruff_cache", "--exclude", "build",
            "--exclude", "dist", "--exclude", "target", "--exclude", "venv", "--exclude", ".venv",
          }
        else
          args = {
            "rg", "--files", "--hidden",
            "-g", "*.lua", "-g", "*.vim", "-g", "*.json", "-g", "*.toml",
            "-g", "!.git/**", "-g", "!lazy/**", "-g", "!pack/**", "-g", "!site/**",
            "-g", "!node_modules/**", "-g", "!__pycache__/**", "-g", "!.cache/**",
            "-g", "!.ruff_cache/**", "-g", "!build/**", "-g", "!dist/**", "-g", "!target/**",
            "-g", "!venv/**", "-g", "!.venv/**",
          }
        end

        vim.system(args, { cwd = cfg, text = true }, function(obj)
          local files = {}
          if obj and obj.stdout and #obj.stdout > 0 then
            for s in string.gmatch(obj.stdout, "([^\n]+)") do
              table.insert(files, s)
            end
          end
          vim.schedule(function()
            if #files == 0 then
              Snacks.notifier.notify("No se encontraron archivos de configuración", { title = "Neovim Config" })
              return
            end
            local items = {}
            for _, f in ipairs(files) do
              local rel = vim.fn.fnamemodify(f, ":.")
              table.insert(items, { text = rel, data = f })
            end
            Snacks.picker.pick({
              title = "Archivos de configuración de Neovim",
              items = items,
              preview = function(item)
                local f = item and item.data
                if not f or vim.fn.filereadable(f) ~= 1 then
                  return { title = "Sin vista previa", text = "", ft = "text" }
                end
                local lines = {}
                local okh, h = pcall(io.open, f, "r")
                if okh and h then
                  local n = 0
                  for line in h:lines() do
                    n = n + 1
                    table.insert(lines, line)
                    if n >= 120 then break end
                  end
                  pcall(function() h:close() end)
                end
                local title_path = vim.fn.fnamemodify(f, ":.")
                return { title = title_path, text = table.concat(lines, "\n"), ft = vim.fn.fnamemodify(f, ":e") }
              end,
              confirm = function(item)
                local f = item and item.data
                if f then vim.cmd("edit " .. vim.fn.fnameescape(f)) end
              end,
            })
          end)
        end)
      end, { desc = "Archivos de configuración de Neovim" })
    end,
    keys = {
      -- Notifications
      { "<leader>un", function() Snacks.notifier.hide() end, desc = "Descartar todas las notificaciones" },
      -- <leader>n solo es grupo (nh, nf, nc): como atajo directo repetía nh y hacía esperar al pulsarlo
      { "<leader>n", false },
      {
        "<leader>nh",
        function()
          Snacks.picker.notifications(historial({ title = "Notificaciones · y copia · v selecciona" }))
        end,
        desc = "Historial de notificaciones (y copia, v selecciona)",
      },
      {
        "<leader>ny",
        function()
          local h = Snacks.notifier.get_history({ reverse = true })
          if not h[1] then
            return Snacks.notifier.notify("No hay notificaciones", vim.log.levels.INFO, { title = "Copiar", history = false })
          end
          copiar(texto_de(h[1]), "la última notificación")
        end,
        desc = "Copiar la última notificación",
      },
      {
        "<leader>nm",
        function()
          -- Los errores que Neovim escribe abajo (como los de Incline) quedan aquí, no en el historial
          local m = vim.trim(vim.api.nvim_exec2("messages", { output = true }).output)
          if m == "" then
            return Snacks.notifier.notify("No hay mensajes", vim.log.levels.INFO, { title = "Copiar", history = false })
          end
          copiar(m, "los mensajes de Neovim (:messages)")
        end,
        desc = "Copiar los mensajes de Neovim (:messages)",
      },
      
      -- Buffer management
      { "<leader>bd", function() Snacks.bufdelete() end, desc = "Cerrar búfer actual" },
      
      -- Git integration
      { "<leader>gg", function() open_lazygit(LazyVim.root.git() or vim.fn.getcwd()) end, desc = "Lazygit (Root Dir)" },
      { "<leader>gG", function() open_lazygit(vim.fn.getcwd()) end, desc = "Lazygit (cwd)" },
      {
        "<leader>gb",
        function()
          local file = vim.api.nvim_buf_get_name(0)
          if file == "" then
            return vim.notify("No hay archivo asociado al buffer actual", vim.log.levels.WARN, { title = "Git Blame" })
          end

          local root = vim.fn.finddir(".git", vim.fn.fnamemodify(file, ":p:h") .. ";")
          if root == "" then
            return vim.notify("Este archivo no pertenece a un repositorio Git", vim.log.levels.WARN, { title = "Git Blame" })
          end

          local ok_gs, gitsigns = pcall(require, "gitsigns")
          if ok_gs and gitsigns.blame_line then
            return gitsigns.blame_line({ full = true })
          end

          local ok_snacks, Snacks = pcall(require, "snacks")
          if ok_snacks and Snacks.git and Snacks.git.blame_line then
            return Snacks.git.blame_line()
          end

          vim.notify("No hay backend disponible para Git blame", vim.log.levels.ERROR, { title = "Git Blame" })
        end,
        desc = "Autor de la línea (Git)",
      },
      { "<leader>gB", function() Snacks.gitbrowse() end, desc = "Git Browse" },
      { "<leader>gf", function() Snacks.lazygit.log_file() end, desc = "Historial del archivo en Lazygit" },
      { "<leader>gl", function() Snacks.lazygit.log() end, desc = "Lazygit Log (cwd)" },
      
      -- File operations
      { "<leader>cR", function() Snacks.rename.rename_file() end, desc = "Renombrar archivo" },
      
      -- Terminal
      { "<c-/>", function() Snacks.terminal() end, desc = "Mostrar u ocultar la terminal" },
      { "<c-_>", function() Snacks.terminal() end, desc = "which_key_ignore" },
      
      -- Word navigation
      { "]]p", function() Snacks.words.jump(vim.v.count1) end, desc = "Referencia siguiente", mode = { "n", "t" } },
      { "[[p", function() Snacks.words.jump(-vim.v.count1) end, desc = "Referencia anterior", mode = { "n", "t" } },
      
      -- Scratch buffer
      -- <leader>S es solo grupo: el búfer temporal rápido es <leader>. (LazyVim). Como atajo
      -- directo hacía esperar al pulsarlo, porque también tiene Ss, Sp, Sc y Sr.
      { "<leader>S", false },
      { "<leader>Ss", function() Snacks.scratch.select() end, desc = "Elegir búfer temporal" },
      
      -- Modo Zen: <leader>uz y <leader>uZ (los <leader>zz y zZ los repetían)

      -- Spell checking utility
      { "<leader>cS", function()
        vim.cmd("setlocal spelllang=es,en_us")
        Snacks.notifier.notify("Corrector en español e inglés", { title = "Ortografía" })
      end, desc = "Corrector en español e inglés" },
      
      
      -- Enhanced document navigation for research
      {
        "<leader>nf",
        function()
          Snacks.picker.notifications(historial({ title = "Errores · y copia · v selecciona", filter = "error" }))
        end,
        desc = "Ver solo errores",
      },
      { "<leader>nc", function() Snacks.notifier.clear() end, desc = "Borrar todas las notificaciones" },
      
      -- Research document management
      { "<leader>Sp", function()
        Snacks.scratch({
          name = "research-notes",
          ft = "markdown", 
          icon = "📝",
          win = { width = 100, height = 30 }
        })
      end, desc = "Notas de investigación (borrador)" },
      
      { "<leader>Sc", function()
        Snacks.scratch({
          name = "code-draft", 
          ft = vim.bo.filetype or "python",
          icon = "💻",
          win = { width = 120, height = 35 }
        })
      end, desc = "Borrador de código" },
      
      -- Quick research reference
      { "<leader>Sr", function()
        Snacks.scratch({
          name = "references",
          ft = "bib",
          icon = "📚", 
          win = { width = 90, height = 25 }
        })
      end, desc = "Referencias (borrador)" },

      -- NEW snacks modules keybindings
      
      
      -- Profiler keybindings removed - profiler disabled due to nvim-ufo conflicts
      
      
      -- Atenuación: <leader>uD (el <leader>td la repetía)

      -- Neovim news
      {
        "<leader>N",
        desc = "Novedades de Neovim",
        function()
          Snacks.win({
            file = vim.api.nvim_get_runtime_file("doc/news.txt", false)[1],
            width = 0.6,
            height = 0.6,
            wo = {
              spell = false,
              wrap = false,
              signcolumn = "yes",
              statuscolumn = " ",
              conceallevel = 3,
            },
          })
        end,
      },
    },
  },

}
