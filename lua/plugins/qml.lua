-- QML de Qt: resaltado con treesitter (qmljs) y servidor de lenguaje qmlls.
-- No hay Qt instalado aparte: qmlls viene con el Qt6 de QGIS 4 (apps\qt6\bin\qmlls.exe).
-- Se usa el de la versión más nueva de QGIS; si algún día qmlls está en el PATH, gana ese.
-- Los estilos de capa de QGIS (.qml en XML) se abren como xml: ver plugins/geospatial.lua.

-- Comando de qmlls, o nil si no hay. Se busca al cargar lspconfig, no en cada arranque.
local function buscar_qmlls()
  if vim.fn.executable("qmlls") == 1 then
    return { "qmlls" }
  end
  local mejor, version_mejor
  -- true: sin 'wildignore', que en esta configuración excluye *.exe
  for _, ruta in ipairs(vim.fn.glob("C:/Program Files/QGIS */apps/qt6/bin/qmlls.exe", true, true)) do
    local version = vim.version.parse(ruta:match("QGIS ([%d%.]+)") or "", { strict = false })
    if version and (not version_mejor or vim.version.gt(version, version_mejor)) then
      mejor, version_mejor = ruta, version
    end
  end
  if not mejor then
    return nil
  end
  -- El Qt de QGIS no sabe dónde están sus módulos (QtQuick…): sin -I no reconoce
  -- Rectangle, Text ni sus propiedades. Están en apps\qt6\qml.
  local modulos = vim.fs.joinpath(vim.fs.dirname(vim.fs.dirname(mejor)), "qml")
  return { mejor, "-I", modulos }
end

return {
  {
    "nvim-treesitter/nvim-treesitter",
    -- En función para sumar a la lista de los demás archivos, no reemplazarla
    opts = function(_, opts)
      opts.ensure_installed = opts.ensure_installed or {}
      if not vim.tbl_contains(opts.ensure_installed, "qmljs") then
        table.insert(opts.ensure_installed, "qmljs")
      end
    end,
  },
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      local qmlls = buscar_qmlls()
      opts.servers = opts.servers or {}
      opts.servers.qmlls = {
        enabled = qmlls ~= nil,
        mason = false, -- no está en Mason: viene con Qt
        cmd = qmlls,
      }
    end,
  },
}
