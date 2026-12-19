-- Highlight, edit, and navigate code (main branch, needs the tree-sitter CLI)
return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	lazy = false,
	build = ":TSUpdate",
	config = function()
		local ts = require("nvim-treesitter")

		ts.install({
			"bash",
			"c",
			"html",
			"lua",
			"markdown",
			"markdown_inline",
			"vim",
			"vimdoc",
			"templ",
			"javascript",
			"typescript",
		})

		vim.api.nvim_create_autocmd("FileType", {
			group = vim.api.nvim_create_augroup("nils-treesitter", { clear = true }),
			callback = function(args)
				local buf = args.buf
				local lang = vim.treesitter.language.get_lang(args.match)
				if not lang then
					return
				end
				local function start()
					if vim.api.nvim_buf_is_valid(buf) and pcall(vim.treesitter.start, buf, lang) then
						vim.bo[buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
					end
				end
				if vim.tbl_contains(ts.get_installed(), lang) then
					start()
				elseif vim.tbl_contains(ts.get_available(), lang) then
					-- Replaces the old auto_install: fetch missing parsers on first use
					ts.install(lang):await(vim.schedule_wrap(start))
				end
			end,
		})
	end,
}
