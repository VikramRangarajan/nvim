return {
	"nvim-tree/nvim-tree.lua",
	dependencies = "nvim-tree/nvim-web-devicons",
	config = function()
		local nvimtree = require("nvim-tree")
		local api = require("nvim-tree.api")

		vim.g.loaded_netrw = 1
		vim.g.loaded_netrwPlugin = 1

		nvimtree.setup({
			view = {
				width = 35,
				relativenumber = true,
			},
			renderer = {
				indent_markers = {
					enable = true,
				},
				icons = {
					glyphs = {
						folder = {
							arrow_closed = "►",
							arrow_open = "▼",
						},
					},
				},
			},
			actions = {
				open_file = {
					window_picker = {
						enable = false,
					},
				},
			},
			filters = {
				custom = { ".DS_Store" },
			},
			git = {
				ignore = false,
			},
			on_attach = function(bufnr)
				api.config.mappings.default_on_attach(bufnr)

				local function send_node()
					local node = api.tree.get_node_under_cursor()
					if not node then
						require("config.remote").send(nil)
						return
					end
					require("config.remote").send(node.absolute_path)
				end

				vim.keymap.set("n", "<leader>rd", send_node, {
					buffer = bufnr,
					noremap = true,
					silent = true,
					nowait = true,
					desc = "nvim-tree: send file to local machine",
				})
			end,
		})

		vim.keymap.set("n", "<leader>e", ":NvimTreeToggle<CR>", { desc = "Toggle file explorer" })
	end,
}
