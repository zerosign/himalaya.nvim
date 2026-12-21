local account = require("himalaya.account")
local state = require("himalaya.state")
local cache = require("himalaya.cache")
local page = require("himalaya.page")
local runner = require("himalaya.cli.runner")
local fixtures = require("fixtures.v2_fixtures")

describe("Domain Account", function()
	before_each(function()
		state.reset_ui()
		state.current_account = "gmail"
		state.current_folder = "Sent"
		state.current_page = 3
		cache.clear()
		runner.reset_mock()
	end)

	after_each(function()
		runner.reset_mock()
		state.reset_ui()
		cache.clear()
	end)

	it("clears cache, discovers new account folders first, and loads envelopes with account", function()
		local seen_cmds = {}
		runner.set_mock(function(cmd, cb)
			table.insert(seen_cmds, table.concat(cmd, " "))
			local joined = table.concat(cmd, " ")
			if joined:find("mailbox list", 1, true) then
				cb(nil, fixtures.mailboxes_json)
			else
				cb(nil, fixtures.envelopes_json)
			end
		end)

		local buf_main = vim.api.nvim_create_buf(false, true)
		local buf_side = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(buf_main)
		state.main = buf_main
		state.sidebar = buf_side
		state.is_open = true
		cache.set_folders({ { name = "OldFolder" } })
		cache.set_envelopes("Sent", 3, { { id = "999" } })

		account.switch_to("work")

		assert.equals("work", state.current_account)
		assert.equals("INBOX", state.current_folder)
		assert.equals(1, state.current_page)
		assert.is_nil(cache.get_envelopes("Sent", 3))
		assert.equals(2, #seen_cmds)
		assert.contains(seen_cmds[1], "--account work")
		assert.contains(seen_cmds[1], "mailbox list")
		assert.contains(seen_cmds[2], "--account work")
		assert.contains(seen_cmds[2], "envelope list")
		assert.contains(seen_cmds[2], "-m INBOX")

		vim.api.nvim_buf_delete(buf_main, { force = true })
		vim.api.nvim_buf_delete(buf_side, { force = true })
	end)

	it("cycles next and previous accounts with wrap-around", function()
		runner.set_mock(function(cmd, cb)
			local joined = table.concat(cmd, " ")
			if joined:find("account list", 1, true) then
				cb(nil, fixtures.accounts_json)
			else
				cb(nil, "{}")
			end
		end)

		account.next()
		assert.equals("work", state.current_account)

		account.next()
		assert.equals("gmail", state.current_account)

		account.previous()
		assert.equals("work", state.current_account)
	end)

	it("passes current_account when reloading a page", function()
		local seen_cmd = nil
		runner.set_mock(function(cmd, cb)
			seen_cmd = table.concat(cmd, " ")
			cb(nil, fixtures.envelopes_json)
		end)

		local buf_main = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(buf_main)
		state.main = buf_main
		state.current_account = "work"
		state.current_folder = "INBOX"
		state.current_page = 2

		page.reload()

		assert.truthy(seen_cmd)
		assert.contains(seen_cmd, "--account work")
		assert.contains(seen_cmd, "-p 2")

		vim.api.nvim_buf_delete(buf_main, { force = true })
	end)
end)
