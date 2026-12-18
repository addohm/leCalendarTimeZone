-- leCalendarTimeZone: the options window's one tab, General: which zone the calendar's times are
-- in, the server's zone, the label on the calendar, the minimap button, and the commands.
local _, ns = ...
local UI = ns.UI
local Time = ns.Time

local GOLD = "|cffffd100"

-- A setting's change: store it, then apply it everywhere.
local function Setter(fn)
	return function(v) ns.Set(function() fn(v) end) end
end

local MODES = {
	{ "server", "Server time" },
	{ "local", "My PC's time zone" },
	{ "other", "Another zone" },
}

local function ZoneChoices()
	local out = {}
	for _, z in ipairs(ns.ZONES) do out[#out + 1] = { z.key, z.label } end
	return out
end

local function ServerChoices()
	local guess = Time.GuessRealmZone()
	local out = { { "auto", "Automatic: " .. (guess and guess.label or "its offset now") } }
	for _, z in ipairs(ns.ZONES) do out[#out + 1] = { z.key, z.label } end
	return out
end

-- "Now, 10:15 AM Friday on the server is 6:15 PM Friday in London."
local function Preview()
	local utc = GetServerTime()
	local server = Time.Fields(utc + Time.RealmOffset(utc))
	local shown = Time.FromUTC(utc)
	local function Say(t)
		return GameTime_GetFormattedTime(t.hour, t.minute, true) .. " " .. (CALENDAR_WEEKDAY_NAMES[t.weekday] or "")
	end
	local where = Time.Mode() == "local" and "on your PC" or Time.Mode() == "other" and ("in " .. Time.ShortName()) or nil
	local text = "Now: " .. Say(server) .. " on the server (" .. Time.FormatOffset(Time.RealmOffsetNow()) .. ")"
	if where then
		text = text .. " is " .. GOLD .. Say(shown) .. "|r " .. where
	end
	return text .. "."
end

local WIDE = { controlX = 230, boxWidth = 250 }

ns.Window.Page({
	id = "general",
	label = "General",
	order = 1,
	fill = function(stack)
		stack:Add(UI.OptionText(stack.inner,
			"The calendar shows every time in the server's time. leCalendarTimeZone shows them in the zone "
			.. "you pick instead, so an event at 7 PM Pacific reads 3 AM in London with no maths.", 40))

		stack:Add(UI.OptionHeading(stack.inner, "Time zone"))
		stack:Add(UI.OptionSelect(stack.inner, "Show the calendar's times in", MODES,
			function() return Time.Mode() end, Setter(function(v) ns.db.mode = v end),
			{ controlX = WIDE.controlX, boxWidth = WIDE.boxWidth, tooltip = { "Time zone",
				"Server time: as the game shows them. Your PC's time zone: wherever your computer's clock is set. Another zone: one you pick below." } }))
		stack:Add(UI.OptionSelect(stack.inner, "Another zone", ZoneChoices,
			function() return ns.db.zone end, Setter(function(v) ns.db.zone, ns.db.mode = v, "other" end),
			{ controlX = WIDE.controlX, boxWidth = WIDE.boxWidth, tooltip = { "Another zone",
				"Picking one here switches the calendar to it. Daylight saving is followed on every date." } }))
		stack:Add(UI.OptionText(stack.inner, Preview, 28))

		stack:Add(UI.OptionHeading(stack.inner, "The server"))
		stack:Add(UI.OptionSelect(stack.inner, "The server's time zone", ServerChoices,
			function() return ns.db.serverZone end, Setter(function(v) ns.db.serverZone = v end),
			{ controlX = WIDE.controlX, boxWidth = WIDE.boxWidth, tooltip = { "The server's time zone",
				"Worked out from the server's clock and your region. It matters for dates after the server's next daylight-saving change. Pick it yourself only if the guess is wrong." } }))

		stack:Add(UI.OptionHeading(stack.inner, "General"))
		stack:Add(UI.OptionCheck(stack.inner, "Show the zone and its arrows on the calendar",
			function() return ns.db.label end, Setter(function(v) ns.db.label = v end),
			{ "The label", "\"Times: London\" between two arrows at the top of the calendar, by the filter. The arrows switch between server time, your PC's zone and the other zone; click the name for these options." }))
		stack:Add(UI.OptionCheck(stack.inner, "Show the minimap button",
			function() return not ns.db.minimap.hide end, Setter(function(v) ns.db.minimap.hide = not v end)))
		stack:Add(UI.OptionCheck(stack.inner, "Say the version in chat when you log in",
			function() return ns.db.loginMessage end, Setter(function(v) ns.db.loginMessage = v end)))
		stack:Add(UI.OptionCheck(stack.inner, "Use my class colour for this window",
			function() return ns.db.classColour end, Setter(function(v) ns.db.classColour = v end),
			{ "Class colour", "The window's edge, its rules and the selected tab take your class colour instead of gold." }))

		stack:Add(UI.OptionHeading(stack.inner, "Chat commands"))
		stack:Add(UI.OptionText(stack.inner,
			GOLD .. "/lecal|r opens or closes this window. " .. GOLD .. "/lecal server|r, " .. GOLD .. "local|r, "
			.. GOLD .. "zone london|r switch the zone; " .. GOLD .. "/lecal zones|r lists them.\n"
			.. GOLD .. "/lecal status|r says which zones and offsets are in use; " .. GOLD .. "/lecal help|r lists them all.", 52))

		stack:Add(UI.OptionHeading(stack.inner, "About"))
		stack:Add(UI.OptionText(stack.inner, function()
			return "leCalendarTimeZone " .. ns.Version() .. ". By addohm, for WoW: Forever."
		end, 28))
	end,
	defaults = function()
		local d = ns.DEFAULTS
		for _, k in ipairs({ "mode", "zone", "serverZone", "label", "loginMessage", "classColour" }) do ns.db[k] = d[k] end
		ns.db.minimap.hide = d.minimap.hide
	end,
})
