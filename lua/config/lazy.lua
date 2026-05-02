-- Configuración de lazy.nvim (gestor de plugins) con foco en legibilidad y rendimiento

-- Ortografía: habilitada en español e inglés
vim.opt.spell = true
vim.opt.spelllang = { "en", "es" }

-- Ruta de instalación de lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
local uv = vim.uv or vim.loop

-- Bootstrap de lazy.nvim si no está presente
if not uv.fs_stat(lazypath) then
  -- stylua: ignore
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end

-- Añadir lazy.nvim al runtime path
vim.opt.rtp:prepend(vim.env.LAZY or lazypath)

-- Configuración principal
require("lazy").setup({
  spec = {
    -- Núcleo de LazyVim + plugins base
    { "LazyVim/LazyVim", import = "lazyvim.plugins" },
    -- Editor - Enable snacks_picker to override fzf-lua defaults  
    { import = "lazyvim.plugins.extras.editor.snacks_picker" },
    -- Lenguajes
    { import = "lazyvim.plugins.extras.lang.json" },
    { import = "lazyvim.plugins.extras.lang.toml" },
    -- Coding
    { import = "lazyvim.plugins.extras.coding.mini-surround" },
    -- Utilidades
    -- IA
    -- Tus plugins/overrides
    { import = "plugins" },
  },
  defaults = {
    -- Carga diferida por defecto para mejor arranque
    lazy = true,
    -- Usar siempre el último commit (evita versiones antiguas rotas)
    version = false,
  },
  -- Paletas a instalar por si un esquema falla
  install = { colorscheme = { "kanagawa-wave", "tokyonight", "habamax", "catppuccin" } },
  -- Comprobación de actualizaciones en segundo plano
  checker = { enabled = false },
  performance = {
    cache = {
      enabled = true,
    },
    -- Resetear rutas para arranque más rápido
    reset_packpath = true,
    rtp = {
      reset = true,
      -- Deshabilitar plugins del runtime por rendimiento
      disabled_plugins = {
        "gzip",
        "matchit",
        "matchparen",
        "netrwPlugin",
        "tarPlugin",
        "tohtml",
        "tutor",
        "zipPlugin",
        "spellfile_plugin",
        "vimball",
        "vimballPlugin",
        "2html_plugin",
        "getscript",
        "getscriptPlugin",
        "logipat",
        "rrhelper",
        "man",
      },
    },
  },
})
