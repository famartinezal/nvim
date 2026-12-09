-- Tipos de archivo geoespaciales y de configuración. Antes colgaban del `config` de
-- plenary.nvim y solo se aplicaban cuando algún plugin cargaba plenary.
vim.filetype.add({
  extension = {
    geojson = "json",
    topojson = "json",
    kml = "xml",
    gpx = "xml",
    shp = "text", -- Shapefile (binario, pero útil para una vista básica)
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

  -- LSP configuration for geospatial tools
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        -- SQL Language Server for spatial databases (using sqls from mason)
        -- sqls necesita Go para instalarse. La alternativa, sqlls, no arranca (2026-12)
        sqls = {
          enabled = vim.fn.executable("go") == 1,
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