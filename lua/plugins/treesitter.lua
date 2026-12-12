local parsers = {
	"lua",
	"vim",
	"vimdoc",
	"c",
	"query",
	"python",
	"javascript",
}

local no_treesitter_indent = { python = true, c = true }

return {
	"nvim-treesitter/nvim-treesitter",
	branch = "main",
	build = ":TSUpdate",

	config = function()
		require("nvim-treesitter").setup()

		if vim.fn.executable("tree-sitter") == 1 then
			require("nvim-treesitter").install(parsers)
		end

		vim.api.nvim_create_autocmd("FileType", {
			callback = function(args)
				local ok = pcall(vim.treesitter.start, args.buf)
				if not ok then return end

				vim.wo.foldmethod = "expr"
				vim.wo.foldexpr = "v:lua.vim.treesitter.foldexpr()"

				local ft = vim.bo[args.buf].filetype
				if not no_treesitter_indent[ft] then
					vim.bo[args.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
				end
			end,
		})

		vim.opt.foldlevelstart = 99

		vim.api.nvim_create_autocmd("FileType", {
			pattern = "python",
			callback = function()
				vim.opt_local.foldmethod = "indent"
			end,
		})
	end,
}
