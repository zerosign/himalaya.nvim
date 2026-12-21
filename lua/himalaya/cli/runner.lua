local M = {}

local mock_runner = nil

function M.set_mock(fn)
	mock_runner = fn
end

function M.reset_mock()
	mock_runner = nil
end

function M.run(cmd, callback, opts)
	opts = opts or {}

	if mock_runner then
		mock_runner(cmd, callback, opts)
		return
	end

	local stdout = {}
	local stderr = {}

	local on_exit = function(_, code)
		local output = table.concat(stdout, "\n")
		if code == 0 then
			callback(nil, output, code)
		elseif code == 3 and opts.json and output:match("%S") then
			-- v3 partial failure: the run is valid, per-item problems ride in
			-- the output's `errors` array; deliver it like a success
			callback(nil, output, code)
		else
			local err_msg = table.concat(stderr, "\n")
			if err_msg == "" and output:match("%S") then
				local ok, decoded = pcall(vim.json.decode, output)
				if ok and type(decoded) == "table" and type(decoded.error) == "string" and decoded.error ~= "" then
					err_msg = decoded.error
					if type(decoded.sources) == "table" and type(decoded.sources[1]) == "string" and decoded.sources[1] ~= "" then
						err_msg = err_msg .. ": " .. decoded.sources[1]
					end
				end
			end
			if err_msg == "" then
				if code == 3 then
					err_msg = "Some items failed (exit 3)"
				else
					err_msg = string.format("Process exited with code %d", code)
				end
			end
			callback(err_msg, nil, code)
		end
	end

	local job_opts = {
		stdout_buffered = true,
		stderr_buffered = true,
		on_stdout = function(_, data)
			if data then
				vim.list_extend(stdout, data)
			end
		end,
		on_stderr = function(_, data)
			if data then
				vim.list_extend(stderr, data)
			end
		end,
		on_exit = on_exit,
	}

	local job_id = vim.fn.jobstart(cmd, job_opts)
	if job_id <= 0 then
		callback("Failed to start job: " .. vim.inspect(cmd), nil)
		return
	end

	if opts.stdin then
		vim.fn.chansend(job_id, opts.stdin)
		vim.fn.chanclose(job_id, "stdin")
	end
end

return M
