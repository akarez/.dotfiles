-- Autocompletion
return {
	"saghen/blink.cmp",
	event = "VimEnter",
	version = "1.*", -- use a release so the prebuilt fuzzy-matcher binary is downloaded
	dependencies = {
		-- Snippet engine
		{
			"L3MON4D3/LuaSnip",
			version = "2.*",
			build = (function()
				-- Needed for regex support in snippets; not supported on many Windows setups.
				if vim.fn.has("win32") == 1 or vim.fn.executable("make") == 0 then
					return
				end
				return "make install_jsregexp"
			end)(),
			dependencies = {
				{
					"rafamadriz/friendly-snippets",
					config = function()
						require("luasnip.loaders.from_vscode").lazy_load()
					end,
				},
			},
			opts = {},
		},

		-- Lua LSP for the Neovim config itself (runtime + plugin types)
		{
			"folke/lazydev.nvim",
			ft = "lua",
			opts = {
				library = {
					-- Load luv types when the `vim.uv` word is found
					{ path = "${3rd}/luv/library", words = { "vim%.uv" } },
				},
			},
		},
	},
	--- @module 'blink.cmp'
	--- @type blink.cmp.Config
	opts = {
		-- 'default' preset (matches the old nvim-cmp bindings):
		--   <c-y>     accept
		--   <c-n>/<c-p> or <up>/<down>  select next/prev
		--   <c-space> open menu / toggle docs
		--   <c-e>     hide menu
		--   <c-b>/<c-f> scroll docs
		--   <c-k>     toggle signature help
		-- See :h blink-cmp-config-keymap for 'super-tab' / 'enter' presets.
		keymap = {
			preset = "default",
			-- Snippet navigation, same keys as before
			["<C-l>"] = { "snippet_forward", "fallback" },
			["<C-h>"] = { "snippet_backward", "fallback" },
		},

		appearance = {
			nerd_font_variant = "mono",
		},

		completion = {
			-- Show docs automatically after a short delay (or press <c-space>)
			documentation = { auto_show = true, auto_show_delay_ms = 300 },
			menu = { border = "rounded" },
		},

		sources = {
			default = { "lsp", "path", "snippets", "lazydev" },
			providers = {
				lazydev = { module = "lazydev.integrations.blink", score_offset = 100 },
			},
		},

		snippets = { preset = "luasnip" },

		-- Rust fuzzy matcher (prebuilt binary via `version = "1.*"`); falls back to Lua
		-- if the binary is unavailable.
		fuzzy = { implementation = "prefer_rust_with_warning" },

		-- Show function signature help while typing arguments
		signature = { enabled = true },
	},
}
