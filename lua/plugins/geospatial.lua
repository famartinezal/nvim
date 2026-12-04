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
        
        -- TOML Language Server for Python project files
        taplo = {
          filetypes = { "toml" },
        },
        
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

  -- Enhanced file type detection using native vim.filetype.add (avoiding conflicts)
  {
    "nvim-lua/plenary.nvim", -- Placeholder to ensure this section loads
    config = function()
      -- Use native Neovim filetype detection to avoid conflicts
      vim.filetype.add({
        extension = {
          -- Geospatial file formats
          geojson = "json",
          topojson = "json",
          kml = "xml",
          gpx = "xml",
          shp = "text", -- Shapefile (binary, but useful for basic viewing)
          -- Configuration files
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
          -- Conda environment files
          [".*%.conda%.ya?ml$"] = "yaml",
          ["environment%.ya?ml$"] = "yaml",
          -- Docker files
          ["[Dd]ockerfile.*"] = "dockerfile",
        },
      })
    end,
  },
}