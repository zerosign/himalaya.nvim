local M = {}

-- Parse date string and return relative time
-- Parse an RFC 3339 instant, returning the epoch seconds and whether the
-- text carried an explicit offset (Z or +hh:mm). v3 emits date-time with an
-- offset; without the adjustment the wall-clock parts would be read as local
-- time and recent mail would show the wrong relative age.
local function parse_instant(date_str)
	local year, month, day, hour, min, sec =
		date_str:match("(%d+)-(%d+)-(%d+)[T ](%d+):(%d+):?(%d*)")
	if not year then
		return nil, false
	end

	local zone_neglect = function()
		-- os.time reads the table as local time: this is the amount by which
		-- it misreads a UTC wall clock (negative of the zone offset)
		local now = os.time()
		return os.difftime(os.time(os.date("!*t", now)), now)
	end

	local base = os.time({
		year = tonumber(year),
		month = tonumber(month),
		day = tonumber(day),
		hour = tonumber(hour),
		min = tonumber(min),
		sec = tonumber(sec) or 0,
	})

	-- explicit Z: the parts are UTC, undo the local-zone assumption
	if date_str:match("[Zz]$") then
		return base - zone_neglect(), true
	end

	-- explicit +hh[:]mm / -hh[:]mm offset
	local sign, off_h, off_m = date_str:match("([%+%-])(%d%d):?(%d%d)$")
	if sign then
		local offset = tonumber(off_h) * 3600 + tonumber(off_m or "0") * 60
		if sign == "+" then
			return base - offset - zone_neglect(), true
		else
			return base + offset - zone_neglect(), true
		end
	end

	-- no marker at all: fall back to reading it as local time
	return base, false
end

function M.relative_date(date_str)
	if not date_str or date_str == "" then
		return "unknown"
	end

	local email_time = parse_instant(date_str)

	if not email_time then
		return "unknown"
	end

	local now = os.time()
	local diff = os.difftime(now, email_time)
	if diff < 0 then
		diff = 0
	end

	local hours = math.floor(diff / 3600)
	local days = math.floor(diff / 86400)
	local weeks = math.floor(days / 7)
	local months = math.floor(days / 30)
	local years = math.floor(days / 365)

	if hours < 1 then
		return "just now"
	elseif hours < 24 then
		return hours == 1 and "1 hour ago" or hours .. " hours ago"
	elseif days < 14 then
		return days == 1 and "1 day ago" or days .. " days ago"
	elseif weeks < 4 then
		return weeks == 1 and "1 week ago" or weeks .. " weeks ago"
	elseif months < 12 then
		return months == 1 and "1 month ago" or months .. " months ago"
	else
		return years == 1 and "1 year ago" or years .. " years ago"
	end
end

-- Get maximum possible width for date display
function M.max_date_width()
	-- Longest possible: "11 months ago" = 13 chars
	return 13
end

return M
