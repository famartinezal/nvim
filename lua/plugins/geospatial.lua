-- Tipos de archivo geoespaciales y de configuración. Antes colgaban del `config` de
-- plenary.nvim y solo se aplicaban cuando algún plugin cargaba plenary.
vim.filetype.add({
  extension = {
    geojson = "json",
    topojson = "json",
    kml = "xml",
    gpx = "xml",
    shp = "text", -- Shapefile (binario, pero útil para una vista básica)
    -- .qml son dos formatos: estilo de capa de QGIS (XML) o interfaz de Qt (QML).
    -- Se decide por el contenido: si empieza con «<» es XML. Archivo vacío: QML.
    qml = function(_, buf)
      for _, linea in ipairs(vim.api.nvim_buf_get_lines(buf, 0, 20, false)) do
        local texto = vim.trim(linea:gsub("^\239\187\191", "")) -- sin BOM
        if texto ~= "" then
          return texto:sub(1, 1) == "<" and "xml" or "qml"
        end
      end
      return "qml"
    end,
    env = "sh",
  },
  filename = {
    [".env"] = "sh",
    [".env.local"] = "sh",
    [".env.development"] = "sh",
    [".env.production"] = "sh",
    ["docker-compose.yml"] = "yaml",
    ["docker-compose.yaml"] = "yaml",
    ["Dockerfile"] = "dockerfile",
  },
  pattern = {
    [".*%.conda%.ya?ml$"] = "yaml",
    ["environment%.ya?ml$"] = "yaml",
    ["[Dd]ockerfile.*"] = "dockerfile",
  },
})

return {
  -- Treesitter support for geospatial workflows
  {
    "nvim-treesitter/nvim-treesitter",
    opts = {
      ensure_installed = {
        "sql",        -- SQL queries for PostGIS/SpatiaLite
        "dockerfile", -- Docker containers for GDAL/PostGIS
        "yaml",       -- Docker Compose, CI/CD configs
        "toml",       -- Python project configs
        "json",       -- GeoJSON, configuration files
      },
    },
  },

  -- sqls solo si Go está instalado. Va en una función para que la búsqueda en el PATH
  -- (unos 12 ms) ocurra al cargar lspconfig y no en cada arranque.
  {
    "neovim/nvim-lspconfig",
    opts = function(_, opts)
      opts.servers = opts.servers or {}
      opts.servers.sqls = opts.servers.sqls or {}
      opts.servers.sqls.enabled = vim.fn.executable("go") == 1
    end,
  },

  -- LSP configuration for geospatial tools
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- SQL Language Server for spatial databases (using sqls from mason)
        -- sqls necesita Go para instalarse. La alternativa, sqlls, no arranca (2026-12)
        -- Si Go está instalado se decide al cargar lspconfig (ver abajo), no al arrancar
        sqls = {
          filetypes = { "sql", "mysql", "pgsql" },
          settings = {
            sql = {
              database = "postgresql", -- Default to PostgreSQL/PostGIS
            },
          },
        },
        
        -- taplo (TOML) lo configura el extra lang.toml de LazyVim

        -- YAML Language Server for config files
        yamlls = {
          filetypes = { "yaml", "yml" },
          settings = {
            yaml = {
              schemaStore = {
                enable = true,
                url = "",
              },
              schemas = {
                ["https://json.schemastore.org/docker-compose.json"] = "docker-compose*.yml",
                ["https://json.schemastore.org/github-workflow.json"] = ".github/workflows/*.yml",
              },
            },
          },
        },
        
        -- Docker Language Server
        dockerls = {
          filetypes = { "dockerfile" },
        },
      },
    },
  },

}