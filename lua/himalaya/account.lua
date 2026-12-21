local state = require("himalaya.state")
local picker = require("himalaya.ui.picker")
local folder = require("himalaya.folder")
local account_cli = require("himalaya.cli.account")

local M = {}

function M.select()
	picker.select_account(function(choice)
		M.switch_to(choice.name)
	end)
end

function M.switch_to(account_name)
	if not account_name or account_name == "" then
		vim.notify("Account name is required", vim.log.levels.WARN)
		return
	end

	local cache = require("himalaya.cache")
	cache.clear()

	if state.email_visible then
		pcall(function()
			require("himalaya.email").close()
		end)
	end

	state.current_account = account_name
	state.current_folder = nil
	state.current_page = 1
	state.selected_email_id = nil
	state.current_envelopes = {}
	state.folder_list = {}

	vim.notify("Switched to account: " .. account_name, vim.log.levels.INFO)

	if state.is_open then
		pcall(function()
			require("himalaya.ui.layout").update_titles()
		end)
		folder.reload()
	end
end

function M.cycle(step)
	step = step or 1
	account_cli.list({}, function(err, accounts)
		if err then
			vim.notify("Failed to list accounts: " .. tostring(err), vim.log.levels.ERROR)
			return
		end
		if not accounts or #accounts == 0 then
			vim.notify("No accounts found", vim.log.levels.WARN)
			return
		end
		if #accounts == 1 then
			vim.notify("Only one account configured: " .. accounts[1].name, vim.log.levels.INFO)
			return
		end

		local current = state.current_account
		if not current or current == "" then
			for _, acc in ipairs(accounts) do
				if acc.default then
					current = acc.name
					break
				end
			end
		end

		local current_idx = 0
		for i, acc in ipairs(accounts) do
			if acc.name == current then
				current_idx = i
				break
			end
		end

		local target_idx
		if current_idx == 0 then
			target_idx = step > 0 and 1 or #accounts
		else
			target_idx = ((current_idx - 1 + step) % #accounts) + 1
		end

		M.switch_to(accounts[target_idx].name)
	end)
end

function M.next()
	M.cycle(1)
end

function M.previous()
	M.cycle(-1)
end

return M
