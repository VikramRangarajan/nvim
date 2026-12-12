local M = {}

local base = "http://127.0.0.1:" .. (vim.env.RV_PORT or "9400")
local endpoint = base .. "/upload"

local function uploader()
	if vim.fn.executable("curl") == 1 then
		return "curl"
	elseif vim.fn.executable("python3") == 1 then
		return "python3"
	end
	return nil
end

local function curl(args)
	local out = vim.fn.system(vim.list_extend({ "curl", "-sS", "-m", "60" }, args))
	return vim.v.shell_error == 0, vim.trim(out)
end

local function python_put(path)
	local script = table.concat({
		"import sys, urllib.request",
		"path, url, host = sys.argv[1], sys.argv[2], sys.argv[3]",
		"req = urllib.request.Request(url, data=open(path,'rb').read(), method='PUT',",
		"  headers={'X-Remote-Host': host, 'X-Remote-Path': path})",
		"print(urllib.request.urlopen(req, timeout=60).read().decode().strip())",
	}, "\n")
	local out = vim.fn.system({ "python3", "-c", script, path, endpoint, vim.fn.hostname() })
	return vim.v.shell_error == 0, vim.trim(out)
end

function M.send(path)
	if not path or path == "" then
		vim.notify("remote: no file to send", vim.log.levels.WARN)
		return false
	end
	if vim.fn.isdirectory(path) == 1 then
		vim.notify("remote: " .. path .. " is a directory", vim.log.levels.WARN)
		return false
	end
	if vim.fn.filereadable(path) == 0 then
		vim.notify("remote: cannot read " .. path, vim.log.levels.WARN)
		return false
	end

	local how = uploader()
	if not how then
		vim.notify("remote: neither curl nor python3 on this host", vim.log.levels.ERROR)
		return false
	end

	local ok, out
	if how == "curl" then
		ok, out = curl({
			"-X",
			"PUT",
			"-H",
			"X-Remote-Host: " .. vim.fn.hostname(),
			"-H",
			"X-Remote-Path: " .. path,
			"--data-binary",
			"@" .. path,
			endpoint,
		})
	else
		ok, out = python_put(path)
	end

	if ok then
		vim.notify("remote: " .. out, vim.log.levels.INFO)
	else
		vim.notify(
			"remote: upload failed (" .. how .. "): " .. out .. "\nrun :RemoteDoctor",
			vim.log.levels.ERROR
		)
	end
	return ok
end

function M.ping()
	local how = uploader()
	if not how then
		return false, "neither curl nor python3 on this host"
	end
	if how == "curl" then
		local out = vim.fn.system({ "curl", "-sS", "-m", "2", base .. "/ping" })
		if vim.v.shell_error ~= 0 then
			return false, vim.trim(out)
		end
		return true, vim.trim(out)
	end
	local out = vim.fn.system({
		"python3",
		"-c",
		"import sys,urllib.request;print(urllib.request.urlopen(sys.argv[1],timeout=2).read().decode().strip())",
		base .. "/ping",
	})
	return vim.v.shell_error == 0, vim.trim(out)
end

function M.doctor()
	local lines = { "host: " .. vim.fn.hostname(), "transport: " .. tostring(uploader()) }
	local ok, out = M.ping()
	if ok then
		lines[#lines + 1] = "receiver at " .. base .. ": reachable (" .. out .. ")"
	else
		lines[#lines + 1] = "receiver at " .. base .. ": NOT reachable"
		lines[#lines + 1] = out
		lines[#lines + 1] = "check that your local machine runs `rv-recv --ensure` and that"
		lines[#lines + 1] = "~/.ssh/config has: RemoteForward 9400 127.0.0.1:9400"
		lines[#lines + 1] = "remote forwarding may be disabled on this host (see `ssh -v`)."
	end
	if vim.bo.filetype == "NvimTree" then
		local mapped = vim.fn.maparg("<leader>rd", "n", false, true)
		lines[#lines + 1] = "<leader>rd in this buffer: " .. (next(mapped) and "mapped" or "MISSING")
	end
	lines[#lines + 1] = "file under cursor: " .. vim.api.nvim_buf_get_name(0)
	vim.notify(table.concat(lines, "\n"), ok and vim.log.levels.INFO or vim.log.levels.WARN)
end

-- Works from anywhere: in the tree it uses the node under the cursor, otherwise
-- the current buffer's file. A tree-only mapping was invisible everywhere else,
-- where `<leader>r` silently fell through to Vim's replace-char command.
function M.send_current()
	if vim.bo.filetype == "NvimTree" then
		local ok, api = pcall(require, "nvim-tree.api")
		if ok then
			local node = api.tree.get_node_under_cursor()
			return M.send(node and node.absolute_path)
		end
	end
	return M.send(vim.api.nvim_buf_get_name(0))
end

vim.keymap.set({ "n", "x" }, "<leader>rd", M.send_current, { desc = "Send file to local machine" })

vim.api.nvim_create_user_command("RemoteOpen", function()
	M.send(vim.api.nvim_buf_get_name(0))
end, { desc = "Send the current file to the local machine" })

vim.api.nvim_create_user_command("RemoteDoctor", function()
	M.doctor()
end, { desc = "Diagnose :RemoteOpen / <leader>rd" })

return M
