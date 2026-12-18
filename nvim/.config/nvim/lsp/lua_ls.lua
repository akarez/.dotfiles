-- Overrides merged on top of nvim-lspconfig's lua_ls defaults.
-- lazydev.nvim handles the Neovim runtime / plugin library paths.
---@type vim.lsp.Config
return {
	settings = {
		Lua = {
			completion = {
				callSnippet = "Replace",
			},
			-- Uncomment to silence the noisy `missing-fields` warnings
			-- diagnostics = { disable = { "missing-fields" } },
		},
	},
}
