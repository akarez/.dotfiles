-- LSP: uses Neovim's native `vim.lsp.config()` / `vim.lsp.enable()` (0.11+).
--
-- Server definitions live in two places:
--   * nvim-lspconfig ships defaults for every server (data only, no framework).
--   * `lsp/<server>.lua` in this config overrides/extends those defaults
--     (see `lsp/lua_ls.lua`). `:help lsp-config` for the merge rules.
return {
	"neovim/nvim-lspconfig",
	dependencies = {
		-- Installs LSPs and related tools into stdpath("data")/mason
		{ "mason-org/mason.nvim", opts = {} },
		"mason-org/mason-lspconfig.nvim",
		"WhoIsSethDaniel/mason-tool-installer.nvim",

		-- LSP progress / status updates
		{ "j-hui/fidget.nvim", opts = {} },

		-- Completion capabilities are advertised to servers
		"saghen/blink.cmp",
	},
	config = function()
		-- Servers Mason installs for us (names are lspconfig names).
		local mason_servers = {
			"lua_ls",
			"gopls",
			"pyright",
			"ts_ls",
			"bashls",
		}

		-- Servers that already exist on the system and should not be managed by Mason.
		local system_servers = {
			"clangd", -- /usr/bin/clangd
			"rust_analyzer", -- rustup component
		}

		-- Non-LSP tools Mason should install
		local tools = {
			"stylua",
		}

		require("mason-tool-installer").setup({ ensure_installed = tools })

		-- Broadcast completion capabilities to every server
		vim.lsp.config("*", {
			capabilities = require("blink.cmp").get_lsp_capabilities(),
		})

		-- mason-lspconfig v2: installs the servers and calls vim.lsp.enable() for
		-- each installed one (automatic_enable = true is the default).
		require("mason-lspconfig").setup({
			ensure_installed = mason_servers,
			-- stylua is a formatter run by conform.nvim, not an LSP server
			automatic_enable = { exclude = { "stylua" } },
		})

		for _, server in ipairs(system_servers) do
			if vim.fn.executable(vim.lsp.config[server].cmd[1]) == 1 then
				vim.lsp.enable(server)
			end
		end

		-- Diagnostics UI
		vim.diagnostic.config({
			severity_sort = true,
			float = { border = "rounded", source = "if_many" },
			underline = { severity = vim.diagnostic.severity.ERROR },
			signs = vim.g.have_nerd_font and {
				text = {
					[vim.diagnostic.severity.ERROR] = "󰅚 ",
					[vim.diagnostic.severity.WARN] = "󰀪 ",
					[vim.diagnostic.severity.INFO] = "󰋽 ",
					[vim.diagnostic.severity.HINT] = "󰌶 ",
				},
			} or {},
			virtual_text = {
				source = "if_many",
				spacing = 2,
			},
		})

		-- Buffer-local keymaps and behaviour, applied whenever a server attaches.
		vim.api.nvim_create_autocmd("LspAttach", {
			group = vim.api.nvim_create_augroup("akarez-lsp-attach", { clear = true }),
			callback = function(event)
				local map = function(keys, func, desc, mode)
					mode = mode or "n"
					vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
				end

				local tb = require("telescope.builtin")
				map("gd", tb.lsp_definitions, "[G]oto [D]efinition")
				map("gr", tb.lsp_references, "[G]oto [R]eferences")
				map("gI", tb.lsp_implementations, "[G]oto [I]mplementation")
				map("<leader>D", tb.lsp_type_definitions, "Type [D]efinition")
				map("<leader>ds", tb.lsp_document_symbols, "[D]ocument [S]ymbols")
				map("<leader>ws", tb.lsp_dynamic_workspace_symbols, "[W]orkspace [S]ymbols")
				map("<leader>rn", vim.lsp.buf.rename, "[R]e[n]ame")
				map("<leader>ca", vim.lsp.buf.code_action, "[C]ode [A]ction", { "n", "x" })
				map("gD", vim.lsp.buf.declaration, "[G]oto [D]eclaration")
				-- K (hover), [d / ]d (diagnostics), grn, gra, grr, gri are Neovim 0.11 defaults.

				local client = vim.lsp.get_client_by_id(event.data.client_id)
				if not client then
					return
				end

				-- Highlight references of the symbol under the cursor after a short pause.
				if client:supports_method(vim.lsp.protocol.Methods.textDocument_documentHighlight, event.buf) then
					local hl_group = vim.api.nvim_create_augroup("akarez-lsp-highlight", { clear = false })
					vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
						buffer = event.buf,
						group = hl_group,
						callback = vim.lsp.buf.document_highlight,
					})
					vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
						buffer = event.buf,
						group = hl_group,
						callback = vim.lsp.buf.clear_references,
					})
					vim.api.nvim_create_autocmd("LspDetach", {
						group = vim.api.nvim_create_augroup("akarez-lsp-detach", { clear = true }),
						callback = function(ev)
							vim.lsp.buf.clear_references()
							vim.api.nvim_clear_autocmds({ group = "akarez-lsp-highlight", buffer = ev.buf })
						end,
					})
				end

				if client:supports_method(vim.lsp.protocol.Methods.textDocument_inlayHint, event.buf) then
					map("<leader>th", function()
						vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = event.buf }))
					end, "[T]oggle Inlay [H]ints")
				end
			end,
		})
	end,
}
