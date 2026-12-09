return {
  -- Marksman LSP integration for enhanced Markdown editing
  -- Works seamlessly with obsidian.nvim for hybrid functionality
  {
    "neovim/nvim-lspconfig",
    ft = { "markdown", "md" }, -- Only load for markdown files
    -- Como opts y no como config, para sumarse a los demás servidores de lenguaje
    opts = {
      servers = {
      marksman = {
        offset_encoding = "utf-8",
        filetypes = { "markdown" },
        -- Carpeta del proyecto: la bóveda, la configuración de marksman o el repositorio
        root_markers = { ".obsidian", ".marksman.toml", ".git" },
        settings = {
          marksman = {
            completion = {
              wiki_links = true,
            },
            diagnostics = {
              unusedLinkReferences = "hint",
              referenceLinkWithoutDefinition = "warning",
            },
          },
        },
        on_attach = function(client, bufnr)
          -- Validate buffer before proceeding
          if not vim.api.nvim_buf_is_valid(bufnr) then
            return
          end
          
          -- Safety check for filetype
          local filetype = vim.api.nvim_buf_get_option(bufnr, "filetype")
          if not (filetype == "markdown" or filetype == "md") then
            return
          end
          
          -- Get buffer path safely
          local buf_path = vim.fs.normalize(vim.api.nvim_buf_get_name(bufnr))
          if buf_path == "" then
            return
          end
          
          -- Check if we're in Obsidian vault
          local obsidian_notes_path = require("config.rutas").boveda
          local is_obsidian_vault = buf_path:find(obsidian_notes_path, 1, true) ~= nil
          
          -- Base options for keymaps
          local opts = { buffer = bufnr, silent = true }
          
          if is_obsidian_vault then
            -- Obsidian vault specific keybindings with <leader>v prefix (View/Vim)
            -- Document diagnostics and health
            vim.keymap.set("n", "<leader>vd", vim.diagnostic.open_float, 
              vim.tbl_extend("force", opts, { desc = "📋 Ver diagnósticos" }))
            
            -- <leader>vD es "ir a la declaración" (más abajo); antes también se asignaba
            -- aquí a la lista de diagnósticos, pero esa asignación se perdía.
            vim.keymap.set("n", "<leader>ve", vim.diagnostic.goto_next, 
              vim.tbl_extend("force", opts, { desc = "⏭️ Diagnóstico siguiente" }))
            
            vim.keymap.set("n", "<leader>vE", vim.diagnostic.goto_prev, 
              vim.tbl_extend("force", opts, { desc = "⏮️ Diagnóstico anterior" }))
            
            -- Information and hover
            vim.keymap.set("n", "<leader>vh", vim.lsp.buf.hover, 
              vim.tbl_extend("force", opts, { desc = "📖 Información flotante" }))
            
            vim.keymap.set("n", "<leader>vi", vim.lsp.buf.signature_help, 
              vim.tbl_extend("force", opts, { desc = "📝 Ayuda de la firma" }))
            
            -- Navigation
            vim.keymap.set("n", "<leader>vg", vim.lsp.buf.definition, 
              vim.tbl_extend("force", opts, { desc = "🎯 Ir a la definición" }))
            
            vim.keymap.set("n", "<leader>vG", vim.lsp.buf.type_definition, 
              vim.tbl_extend("force", opts, { desc = "🏷️ Ir a la definición del tipo" }))
            
            vim.keymap.set("n", "<leader>vI", vim.lsp.buf.implementation, 
              vim.tbl_extend("force", opts, { desc = "🔨 Ir a la implementación" }))
            
            vim.keymap.set("n", "<leader>vD", vim.lsp.buf.declaration, 
              vim.tbl_extend("force", opts, { desc = "📜 Ir a la declaración" }))
            
            -- References and search with snacks.picker integration
            vim.keymap.set("n", "<leader>vr", function()
              -- Try to use snacks.picker if available, fallback to LSP default
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("lsp_references", {
                  winopts = {
                    title = "LSP References (Marksman)",
                    title_pos = "center",
                  },
                  include_declaration = true,
                })
              else
                vim.lsp.buf.references()
              end
            end, vim.tbl_extend("force", opts, { desc = "🔗 Buscar referencias" }))
            
            vim.keymap.set("n", "<leader>vs", function()
              -- Workspace symbols with snacks.picker
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("lsp_workspace_symbols", {
                  winopts = {
                    title = "Workspace Symbols (Marksman)",
                    title_pos = "center",
                  },
                })
              else
                vim.lsp.buf.workspace_symbol()
              end
            end, vim.tbl_extend("force", opts, { desc = "🔍 Workspace symbols (Snacks)" }))
            
            vim.keymap.set("n", "<leader>vS", function()
              -- Document symbols with snacks.picker
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("lsp_document_symbols", {
                  winopts = {
                    title = "Document Symbols (Marksman)",
                    title_pos = "center",
                  },
                })
              else
                vim.lsp.buf.document_symbol()
              end
            end, vim.tbl_extend("force", opts, { desc = "📑 Document symbols (Snacks)" }))
            
            -- Refactoring and actions
            vim.keymap.set("n", "<leader>vR", vim.lsp.buf.rename, 
              vim.tbl_extend("force", opts, { desc = "✏️ Renombrar símbolo" }))
            
            vim.keymap.set({ "n", "v" }, "<leader>va", vim.lsp.buf.code_action, 
              vim.tbl_extend("force", opts, { desc = "🔧 Acciones de código" }))
            
            vim.keymap.set("n", "<leader>vf", function()
              vim.lsp.buf.format({ async = true })
            end, vim.tbl_extend("force", opts, { desc = "📝 Formatear el documento" }))
            
            -- Workspace management
            vim.keymap.set("n", "<leader>vw", function()
              print(vim.inspect(vim.lsp.buf.list_workspace_folders()))
            end, vim.tbl_extend("force", opts, { desc = "🗂️ Ver las carpetas del espacio de trabajo" }))
            
            vim.keymap.set("n", "<leader>vW", vim.lsp.buf.add_workspace_folder, 
              vim.tbl_extend("force", opts, { desc = "➕ Agregar carpeta al espacio de trabajo" }))
            
            vim.keymap.set("n", "<leader>vX", vim.lsp.buf.remove_workspace_folder, 
              vim.tbl_extend("force", opts, { desc = "➖ Quitar carpeta del espacio de trabajo" }))
            
            -- Completion and assistance
            vim.keymap.set("i", "<C-Space>", function()
              vim.lsp.buf.completion()
            end, vim.tbl_extend("force", opts, { desc = "🔤 Trigger completion" }))
            
            -- Enhanced markdown navigation with snacks.picker
            vim.keymap.set("n", "<leader>vn", function()
              -- Find markdown files in vault with snacks.picker
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("files", {
                  cwd = obsidian_notes_path,
                  glob = { "*.md", "*.markdown" },
                  winopts = {
                    title = "Archivos Markdown (bóveda de Obsidian)",
                    title_pos = "center",
                  },
                })
              else
                vim.notify("El selector de Snacks no está disponible", vim.log.levels.WARN)
              end
            end, vim.tbl_extend("force", opts, { desc = "📝 Recorrer archivos Markdown" }))
            
            -- Search in markdown files with content
            vim.keymap.set("n", "<leader>vN", function()
              local ok, snacks = pcall(require, "snacks")
              if ok and snacks.picker then
                snacks.picker.pick("grep", {
                  cwd = obsidian_notes_path,
                  type_filter = "md",
                  winopts = {
                    title = "Buscar en el contenido Markdown",
                    title_pos = "center",
                  },
                })
              else
                vim.notify("El selector de Snacks no está disponible", vim.log.levels.WARN)
              end
            end, vim.tbl_extend("force", opts, { desc = "🔍 Buscar en el contenido Markdown" }))
            
            -- LSP info and debugging
            vim.keymap.set("n", "<leader>vl", function()
              vim.cmd("LspInfo")
            end, vim.tbl_extend("force", opts, { desc = "🔧 Información del LSP" }))
            
            vim.keymap.set("n", "<leader>vt", function()
              print("✅ Marksman activo en el búfer: " .. bufnr)
              print("📁 Ruta del archivo: " .. buf_path)
              print("🏠 Bóveda de Obsidian detectada")
            end, vim.tbl_extend("force", opts, { desc = "🧪 Probar los atajos de Marksman" }))
            
          else
            -- Standard LSP keybindings for non-Obsidian markdown files
            -- Note: K key is handled globally by consistent-hover.lua plugin
            vim.keymap.set("n", "gd", vim.lsp.buf.definition, opts)
            vim.keymap.set("n", "gr", vim.lsp.buf.references, opts)
            vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, opts)
            vim.keymap.set({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, opts)
          end
          
          -- Universal formatting (works everywhere)
          if not is_obsidian_vault then
            vim.keymap.set("n", "<leader>vf", function()
              vim.lsp.buf.format({ async = true })
            end, vim.tbl_extend("force", opts, { desc = "Formatear el documento" }))
          end
        end,
      },
      },
    },
  },
  
  -- Optional: Enhanced markdown rendering with tree-sitter support
  -- This ensures proper syntax highlighting for code blocks within markdown
  {
    "nvim-treesitter/nvim-treesitter",
    optional = true,
    opts = function(_, opts)
      if opts.ensure_installed ~= "all" then
        opts.ensure_installed = opts.ensure_installed or {}
        vim.list_extend(opts.ensure_installed, { "markdown", "markdown_inline" })
      end
    end,
  },
}