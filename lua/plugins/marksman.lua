-- Marksman: servidor de lenguaje para markdown FUERA de la bóveda (README, documentos sueltos).
-- En la bóveda de Obsidian no arranca: ahí trabaja obsidian-ls (de obsidian.nvim), que entiende
-- alias, plantillas y enlaces [[...]]. Con los dos, el completado y las referencias salían
-- repetidos y renombrar un enlace lo intentaban ambos.
-- Los atajos son los de LazyVim: gd, gr, K, <leader>ca, <leader>cr, <leader>cf, ]d, <leader>ss.
return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        marksman = {
          filetypes = { "markdown" },
          -- No llamar a on_dir hace que el servidor no se conecte a ese archivo
          root_dir = function(bufnr, on_dir)
            local archivo = vim.api.nvim_buf_get_name(bufnr)
            if archivo == "" or require("config.rutas").en_boveda(archivo) then
              return
            end
            on_dir(vim.fs.root(bufnr, { ".marksman.toml", ".git" }) or vim.fs.dirname(archivo))
          end,
        },
      },
    },
  },
}
