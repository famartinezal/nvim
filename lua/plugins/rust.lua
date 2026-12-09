-- ~/.config/nvim/lua/plugins/rust.lua
-- Configuración actualizada para Rust con "rustaceanvim",
-- habilitando Clippy al guardar y mostrando errores/diagnósticos.

return {

  -- 1) Plugin para manejar crates en Cargo.toml
  {
    "Saecki/crates.nvim",
    event = { "BufRead Cargo.toml" },
    opts = {
      completion = {
        crates = {
          enabled = true,
        },
      },
      lsp = {
        enabled = true,
        actions = true,
        completion = true,
        hover = true,
      },
    },
  },

  -- 2) Rustaceanvim: integra rust-analyzer, debug con codelldb, etc.
  {
    "mrcjkb/rustaceanvim",
    -- Usa la versión ^4 si Neovim < 0.10.0, de lo contrario la última
    version = vim.fn.has("nvim-0.10.0") == 0 and "^4" or false,
    ft = { "rust" }, -- Se activa en archivos .rs
    event = { "BufReadPre *.rs", "BufNewFile *.rs" }, -- More aggressive lazy loading
    opts = {
      server = {
        on_attach = function(client, bufnr)
          -- Fix LSP position encoding issue
          client.offset_encoding = "utf-8"
          
          -- Ejemplo de atajo para Code Action de Rust
          vim.keymap.set("n", "<leader>cR", function()
            vim.cmd.RustLsp("codeAction")
          end, { desc = "Acción de código de Rust", buffer = bufnr })

          -- Ejemplo de atajo para ver "debuggables" (ejecutables) en Rust
          vim.keymap.set("n", "<leader>dr", function()
            vim.cmd.RustLsp("debuggables")
          end, { desc = "Rust Debuggables", buffer = bufnr })
        end,

        -- Configuración por defecto para rust-analyzer
        default_settings = {
          ["rust-analyzer"] = {
            -- Ajustes para cargo
            cargo = {
              allFeatures = true,
              loadOutDirsFromCheck = true,
              buildScripts = { enable = true },
            },
            -- Usar Clippy al guardar
            checkOnSave = true,
            check = {
              command = "clippy",
            },
            -- Habilitar diagnósticos
            diagnostics = {
              enable = true,
            },
            -- Permitir macros/proc-macros
            procMacro = {
              enable = true,
              ignored = {
                ["async-trait"]    = { "async_trait" },
                ["napi-derive"]    = { "napi" },
                ["async-recursion"] = { "async_recursion" },
              },
            },
            -- Excluir ciertas carpetas para que no recargue
            files = {
              excludeDirs = {
                ".direnv", ".git", ".github", ".gitlab",
                "bin", "node_modules", "target",
                "venv", ".venv",
              },
            },
          },
        },
      },
    },
    config = function(_, opts)
      -- Si existe mason, configuramos codelldb para DAP usando las nuevas rutas públicas
      if LazyVim.has("mason.nvim") then
        local ok, registry = pcall(require, "mason-registry")
        if ok and registry.is_installed("codelldb") then
          local mason_root = require("mason.settings").current.install_root_dir
          local package_root = vim.fs.joinpath(mason_root, "packages", "codelldb")

          local sysname = vim.loop.os_uname().sysname
          local codelldb = vim.fn.exepath("codelldb")
          if codelldb == "" then
            codelldb = vim.fs.joinpath(package_root, "extension", "adapter", "codelldb")
            if sysname:match("Windows") then
              codelldb = codelldb .. ".exe"
            end
          end
          local lib_ext = ".so"
          if sysname == "Darwin" then
            lib_ext = ".dylib"
          elseif sysname:match("Windows") then
            lib_ext = ".dll"
          end

          local library_path = vim.fs.joinpath(mason_root, "opt", "lldb", "lib", "liblldb" .. lib_ext)
          if not vim.loop.fs_stat(library_path) then
            library_path = vim.fs.joinpath(package_root, "extension", "lldb", "lib", "liblldb" .. lib_ext)
          end

          if codelldb ~= "" and vim.loop.fs_stat(codelldb) and vim.loop.fs_stat(library_path) then
            opts.dap = {
              adapter = require("rustaceanvim.config").get_codelldb_adapter(codelldb, library_path),
            }
          else
            vim.notify(
              "No se pudieron determinar las rutas de codelldb/lldb para rustaceanvim",
              vim.log.levels.WARN,
              { title = "rustaceanvim" }
            )
          end
        else
          vim.notify(
            "codelldb no está instalado en Mason. Ejecuta :Mason y añade el paquete",
            vim.log.levels.WARN,
            { title = "rustaceanvim" }
          )
        end
      end

      -- Extender la configuración global
      vim.g.rustaceanvim = vim.tbl_deep_extend("keep", vim.g.rustaceanvim or {}, opts or {})

      -- Verificar que rust-analyzer esté en el PATH
      if vim.fn.executable("rust-analyzer") == 0 then
        LazyVim.error(
          "**rust-analyzer** no se encontró en PATH. Por favor, instálalo.\nhttps://rust-analyzer.github.io/",
          { title = "rustaceanvim" }
        )
      end
    end,
  },

  -- 3) Treesitter: incluir rust y ron
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = { "rust", "ron" },
    },
  },

  -- 4) Extra LSP config: bacon_ls, rust_analyzer (si fuera requerido)
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- Ejemplo: habilitar bacon_ls si lo necesitas
        bacon_ls = {
          enabled = false, -- Cambia a true si deseas usar bacon-ls
        },
        -- rust_analyzer se maneja principalmente por rustaceanvim
        rust_analyzer = { enabled = false },
      },
    },
  },

  -- 5) Mason: asegurar codelldb y bacon (si lo requieres)
  -- Mason configuration moved to mason.lua

  -- 6) Neotest con rustaceanvim
  {
    "nvim-neotest/neotest",
    optional = true,
    opts = {
      adapters = {
        ["rustaceanvim.neotest"] = {},
      },
    },
  },
}
