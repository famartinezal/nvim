-- Buscador único: Snacks.picker. Aquí van las teclas propias bajo <leader>f;
-- el resto las pone el extra "snacks_picker" de LazyVim.
local function buscar(titulo, extensiones, opciones)
  return function()
    Snacks.picker.files(vim.tbl_extend("force", { title = titulo, ft = extensiones }, opciones or {}))
  end
end

-- PDF, Word, Excel…: Neovim no los puede editar, así que se abren con el programa
-- predeterminado de Windows (vim.ui.open). Con <Tab> se pueden elegir varios.
local function abrir_con_programa(picker)
  local elegidos = picker:selected({ fallback = true })
  picker:close()
  for _, item in ipairs(elegidos) do
    local ruta = Snacks.picker.util.path(item)
    if ruta then
      local _, err = vim.ui.open(ruta)
      if err then
        vim.notify("No se pudo abrir " .. ruta .. ": " .. err, vim.log.levels.ERROR)
      end
    end
  end
end

-- Cambia la carpeta de trabajo a una de las visitadas con zoxide
local function carpetas_zoxide()
  Snacks.picker.zoxide({
    confirm = function(picker, item)
      picker:close()
      if item then
        vim.cmd.cd(vim.fn.fnameescape(item.file))
        vim.notify("Carpeta actual: " .. item.file)
      end
    end,
  })
end

return {
  "folke/snacks.nvim",
  -- stylua: ignore
  keys = {
    { "<leader>,", function() Snacks.picker.buffers() end, desc = "Archivos abiertos" },
    { "<leader>:", function() Snacks.picker.commands() end, desc = "Comandos" },
    { "<leader>ff", function() Snacks.picker.files() end, desc = "Buscar archivo" },
    { "<leader>fg", function() Snacks.picker.grep() end, desc = "Buscar texto" },
    { "<leader>fr", function() Snacks.picker.recent() end, desc = "Archivos recientes" },
    { "<leader>fc", function() Snacks.picker.commands() end, desc = "Comandos" },
    { "<leader>fh", function() Snacks.picker.help() end, desc = "Ayuda de Neovim" },
    { "<leader>fo", function() Snacks.picker.smart() end, desc = "Búsqueda inteligente" },
    { "<leader>fz", carpetas_zoxide, desc = "Carpetas (zoxide)" },
    { "<leader>fG", buscar("Datos geográficos", { "gpkg", "shp", "geojson", "kml", "gpx", "nc", "tif", "tiff" }), desc = "Datos geográficos" },
    { "<leader>fd", buscar("Datos", { "csv", "json", "parquet", "h5", "nc", "zarr", "rda" }), desc = "Archivos de datos" },
    { "<leader>fD", buscar("Documentos", { "pdf", "docx", "doc", "rtf", "odt", "epub", "pptx", "ppt", "xlsx", "xls", "ods" }, { confirm = abrir_con_programa }), desc = "Documentos (se abren con su programa)" },
    { "<leader>fC", buscar("Código", { "ipynb", "R", "py", "rs", "qmd", "Rmd", "jl", "lua", "sql", "js", "ts", "go", "cpp", "c", "java", "h" }), desc = "Archivos de código" },
    { "<leader>fX", buscar("Configuración de Neovim", { "lua", "json", "yaml", "yml", "toml", "ini", "cfg", "conf" }, { cwd = vim.fn.stdpath("config") }), desc = "Configuración de Neovim" },
  },
}
