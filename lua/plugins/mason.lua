return {
	"williamboman/mason.nvim",
	dependencies = {
		"williamboman/mason-lspconfig.nvim",
	},
	config = function()
		require("mason").setup()

		require("mason-lspconfig").setup({
			ensure_installed = {
				"clangd",
				"lua_ls",
				"pyrefly",
				"texlab",
				"vtsls",
				"rust_analyzer",
			},
			automatic_enable = {
				exclude = { "rust_analyzer", "stylua" },
			},
		})
	end,
}
