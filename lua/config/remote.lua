local M = {}

local endpoint = "http://127.0.0.1:" .. (vim.env.RV_PORT or "9400") .. "/upload"

-- Server-side push to the receiver on the local machine (see rv-recv). The port
-- is reachable because ~/.ssh/config forwards it back over the SSH connection.
local function upload(path)
	local host = vim.fn.hostname()

	if vim.fn.executable("curl") == 1 then
		local out = vim.fn.system({
			"curl",
			"-fsS",
			"-X",
			"PUT",
			"-H",
			"X-Remote-Host: " .. host,
			"-H",
			"X-Remote-Path: " .. path,
			"--data-binary",
			"@" .. path,
			endpoint,
		})
		return vim.v.shell_error == 0, vim.trim(out)
	end

	if vim.fn.executable("python3") == 1 then
		local script = table.concat({
			"import sys, urllib.request",
			"path, url, host = sys.argv[1], sys.argv[2], sys.argv[3]",
			"req = urllib.request.Request(url, data=open(path,'rb').read(), method='PUT',",
			"  headers={'X-Remote-Host': host, 'X-Remote-Path': path})",
			"print(urllib.request.urlopen(req).read().decode().strip())",
		}, "\n")
		local out = vim.fn.system({ "python3", "-c", script, path, endpoint, host })
		return vim.v.shell_error == 0, vim.trim(out)
	end

	return false, "neither curl nor python3 found on this host"
end

function M.send(path)
	if not path or path == "" then
		vim.notify("remote: no file to send", vim.log.levels.WARN)
		return
	end
	if vim.fn.isdirectory(path) == 1 then
		vim.notify("remote: " .. path .. " is a directory", vim.log.levels.WARN)
		return
	end
	if vim.fn.filereadable(path) == 0 then
		vim.notify("remote: cannot read " .. path, vim.log.levels.WARN)
		return
	end

	local ok, out = upload(path)
	if ok then
		vim.notify("remote: " .. out, vim.log.levels.INFO)
	else
		vim.notify("remote: upload failed: " .. out, vim.log.levels.ERROR)
	end
end

vim.api.nvim_create_user_command("RemoteOpen", function()
	M.send(vim.api.nvim_buf_get_name(0))
end, { desc = "Send the current file to the local machine" })

return M
