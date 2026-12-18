-- HTML (2026-12-18). Lo demás ya viene de otros archivos:
--   LSP html (html-lsp) en mason.lua, formateo con prettierd en formatting.lua,
--   cierre y renombrado de etiquetas con nvim-ts-autotag (LazyVim) y XML en xml.lua.

-- Edición enlazada (linkedEditingRange): al cambiar el nombre de una etiqueta, cambia también
-- la de cierre. En XML es la única forma que funciona: nvim-ts-autotag cierra las etiquetas,
-- pero al renombrar deja la de cierre igual (probado con autotag solo, sin la configuración).
-- En HTML convive con autotag sin duplicar texto (probado en ventana real).
vim.api.nvim_create_autocmd("LspAttach", {
  group = vim.api.nvim_create_augroup("etiquetas_enlazadas", { clear = true }),
  callback = function(ev)
    local cliente = vim.lsp.get_client_by_id(ev.data.client_id)
    if
      cliente
      and vim.tbl_contains({ "html", "lemminx" }, cliente.name)
      and cliente:supports_method("textDocument/linkedEditingRange")
    then
      vim.lsp.linked_editing_range.enable(true, { client_id = cliente.id })
    end
  end,
})

return {
  -- Emmet: escribe «ul>li*3» o «div.lote» y elige la sugerencia de Emmet en el menú
  -- de autocompletado para expandirla en HTML completo.
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        emmet_language_server = {},
      },
    },
  },
  {
    "mason-org/mason.nvim",
    -- Función y no tabla: lazy.nvim reemplaza las listas de opts en vez de juntarlas
    opts = function(_, opts)
      opts.ensure_installed = opts.ensure_installed or {}
      table.insert(opts.ensure_installed, "emmet-language-server")
    end,
  },
}
