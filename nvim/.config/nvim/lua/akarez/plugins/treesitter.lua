-- Highlight, edit, and navigate code
-- nvim-treesitter `main` branch: it only installs parsers/queries now.
-- Highlighting, folding and indentation are enabled per buffer via a FileType autocmd below.
return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false,
	build = ":TSUpdate",
	config = function()
		local ts = require("nvim-treesitter")
		ts.setup({}) -- parsers go to stdpath("data") .. "/site"

		local ensure_installed = {
			"bash",
			"c",
			"cpp",
			"diff",
			"go",
			"gomod",
			"gosum",
			"html",
			"css",
			"javascript",
			"typescript",
			"tsx",
			"json",
			"yaml",
			"toml",
			"lua",
			"luadoc",
			"markdown",
			"markdown_inline",
			"python",
			"rust",
			"query",
			"regex",
			"vim",
			"vimdoc",
			"hyprlang",
			"ini",
		}

		-- The `main` branch compiles parsers with the `tree-sitter` CLI
		-- (Arch: `pacman -S tree-sitter-cli`). Neovim ships its own parsers for
		-- c, lua, vim, vimdoc, query and markdown, so those work regardless.
		local has_cli = vim.fn.executable("tree-sitter") == 1
		if not has_cli then
			vim.schedule(function()
				vim.notify(
					"nvim-treesitter: `tree-sitter` CLI not found; parsers cannot be installed.\n"
						.. "Install it with `pacman -S tree-sitter-cli` and run :TSUpdate.",
					vim.log.levels.WARN
				)
			end)
		end

		-- Async; a no-op for parsers that are already installed.
		local installed = ts.get_installed()
		local missing = vim.tbl_filter(function(lang)
			return not vim.list_contains(installed, lang)
		end, ensure_installed)
		if has_cli and #missing > 0 then
			ts.install(missing)
		end

		local function enable(buf, lang)
			if not pcall(vim.treesitter.start, buf, lang) then
				return
			end
			vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
			vim.wo[0][0].foldmethod = "expr"
			vim.wo[0][0].foldexpr = "v:lua.vim.treesitter.foldexpr()"
			vim.wo[0][0].foldlevel = 99
		end

		vim.api.nvim_create_autocmd("FileType", {
			group = vim.api.nvim_create_augroup("akarez-treesitter", { clear = true }),
			callback = function(ev)
				local lang = vim.treesitter.language.get_lang(ev.match) or ev.match

				if vim.treesitter.language.add(lang) then
					enable(ev.buf, lang)
					return
				end

				-- Auto-install missing parsers (equivalent of the old `auto_install = true`).
				if has_cli and vim.list_contains(ts.get_available(), lang) then
					ts.install({ lang }):await(function()
						if vim.api.nvim_buf_is_valid(ev.buf) then
							enable(ev.buf, lang)
						end
					end)
				end
			end,
		})
	end,
}
