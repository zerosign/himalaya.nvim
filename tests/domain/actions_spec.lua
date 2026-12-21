local actions = require("himalaya.actions")
local state = require("himalaya.state")
local runner = require("himalaya.cli.runner")

describe("Domain Actions", function()
	after_each(function()
		runner.reset_mock()
	end)

	it("toggles flag on selected envelope", function()
		local executed_cmd = nil
		runner.set_mock(function(cmd, callback)
			executed_cmd = cmd
			callback(nil, "ok")
		end)

		state.current_folder = "INBOX"
		state.current_account = "gmail"
		local env = {
			id = "101",
			subject = "Test",
			flags = {},
		}

		actions.add_flag_to_envelope(env, "flagged", function(err)
			assert.is_nil(err)
		end)

		assert.truthy(executed_cmd)
		local cmd_str = table.concat(executed_cmd, " ")
		assert.contains(cmd_str, "flag add")
		assert.contains(cmd_str, "-f flagged")
		assert.contains(cmd_str, "101")
		assert.equals("flagged", env.flags[1].iana)
	end)

	it("reply_all fetches reply template with -A and populates composer", function()
		local seen_cmd = nil
		runner.set_mock(function(cmd, cb)
			seen_cmd = table.concat(cmd, " ")
			cb(nil, "To: alice@example.com\nCc: team@example.com\nSubject: Re: Status\n\n> previous body")
		end)

		local buf_main = vim.api.nvim_create_buf(false, true)
		vim.api.nvim_set_current_buf(buf_main)
		state.main = buf_main
		state.current_folder = "INBOX"
		state.current_account = "work"
		state.current_envelopes = { { id = "55", subject = "Status", from = { { email = "alice@example.com" } } } }

		actions.reply_all()

		assert.truthy(seen_cmd)
		assert.contains(seen_cmd, "message reply")
		assert.contains(seen_cmd, "-A")

		local composer = require("himalaya.ui.composer")
		assert.equals("alice@example.com", vim.api.nvim_buf_get_lines(composer.popups.to.bufnr, 0, -1, false)[1])
		assert.equals("team@example.com", vim.api.nvim_buf_get_lines(composer.popups.cc.bufnr, 0, -1, false)[1])
		assert.equals("Re: Status", vim.api.nvim_buf_get_lines(composer.popups.subject.bufnr, 0, -1, false)[1])
		assert.equals("> previous body", vim.api.nvim_buf_get_lines(composer.popups.body.bufnr, 0, -1, false)[1])

		composer.close()
		vim.api.nvim_buf_delete(buf_main, { force = true })
	end)
end)
