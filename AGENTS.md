# AGENTS.md - Neovim Configuration Repository

## Build, Test & Development Commands
- Sync plugins: `nvim --headless "+Lazy! sync" +qa`
- Format code: `stylua .` (2-space indent, 120 column width)
- Health check: `nvim --headless "+checkhealth" +qa`
- Test single plugin: `nvim --headless "+lua require('lazy').load('PLUGIN_NAME')" +qa`
- Search codebase: `rg PATTERN`

## Code Style & Structure
- **Language**: Lua only. Each plugin spec in `lua/plugins/<feature>.lua` returns table/list
- **Imports**: Use `require()` with pcall for optional modules: `pcall(function() require("module").setup() end)`
- **Formatting**: Stylua enforced (2 spaces, trailing commas in tables)
- **Naming**: descriptive filenames (`rust.lua`, `copilot.lua`), snake_case for variables
- **Error handling**: Use pcall for optional features, validate configs with conditional checks
- **Types**: No formal typing, but clear variable names and consistent table structures

## Project Structure
- `init.lua`: entry point, sets leaders early, loads config modules
- `lua/config/`: core settings (lazy.nvim, options, keymaps, autocmds)  
- `lua/plugins/`: one feature per file, focused and minimal
- `lazy-lock.json`: commit when plugins change intentionally

## Testing & Validation
- No formal tests. Validate by opening files (Lua, Python, Rust, Markdown, TeX) and ensuring LSP works
- Check plugin stats: `nvim --headless '+lua print(vim.inspect(require("lazy").stats()))' +qa`

## Commit Guidelines  
- Conventional Commits: `feat(nvim):`, `fix(plugins):`, `chore(lazy):`, `docs:`
- Run sync and commit `lazy-lock.json` when plugin specs change
- Keep diffs focused, avoid unrelated formatting changes
