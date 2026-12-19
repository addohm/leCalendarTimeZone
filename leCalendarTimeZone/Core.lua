-- leCalendarTimeZone: settings, events and slash commands. Settings are for the whole account
-- (leCalendarTimeZoneDB, ns.db): you live in one place, whichever character you play.
local ADDON, ns = ...

-- The icon for the window, the minimap button and the AddOns list (the game's pocket watch until
-- the addon has its own, with the release kit).
ns.ICON = "Interface\\Icons\\INV_Misc_PocketWatch_01"

-- The saved settings' layout. Bump it when a later version moves or renames a setting, and carry
-- the old one over in Migrate.
local SCHEMA = 1

local DEFAULTS = {
	version = SCHEMA,
	mode = "local",      -- the calendar's times in: "server" (as the game shows them), "local" (the
	                     -- PC's zone) or "other" (zone)
	zone = "uk",         -- the zone for "other": a key from Data/Zones.lua
	serverZone = "auto", -- the zone the realm keeps (for daylight saving on other dates): "auto"
	                     -- guesses it from the region and the realm's offset now; else a zone's key
	label = true,        -- the zone in use, named on the calendar
	loginMessage = true, -- the one line in chat at login: the version and build
	classColour = false, -- the options window's edge and selection in the class colour, not gold
	minimap = { angle = 200, hide = false }, -- where the button sits round the minimap
	window = { tab = "general" },            -- the window's tab, and its size and place once moved
}
ns.DEFAULTS = DEFAULTS

local function CopyDefaults(dst, src)
	for k, v in pairs(src) do
		if dst[k] == nil then
			dst[k] = type(v) == "table" and CopyDefaults({}, v) or v
		elseif type(v) == "table" and type(dst[k]) == "table" then
			CopyDefaults(dst[k], v)
		end
	end
	return dst
end
ns.CopyDefaults = CopyDefaults

-- Settings saved by an older version: move them to where this one keeps them.
local function Migrate(db)
	if type(db.version) ~= "number" then db.version = 0 end
	-- Each change goes here as: if db.version < N then ... end
	db.version = SCHEMA
end
ns.Migrate = Migrate

-- Calls fn safely and returns everything it returns; nil if it's missing or errors.
local function Pass(ok, ...)
	if ok then return ... end
	return nil
end
function ns.Try(fn, ...)
	if not fn then return nil end
	return Pass(pcall(fn, ...))
end

function ns.Print(msg)
	print("|cffffd100leCalendarTimeZone|r: " .. msg)
end

-- The version, and with withBuild the build too. The build is for chat only (the login line and
-- /lecal help); any window shows the version alone.
function ns.Version(withBuild)
	local v = C_AddOns.GetAddOnMetadata(ADDON, "Version") or "?"
	return "v" .. v .. (withBuild and ns.build and (" build " .. ns.build) or "")
end

-- Applies the settings everywhere: the calendar, the minimap button, the window.
function ns.Refresh()
	ns.Time.Forget()
	ns.Calendar.Refresh()
	ns.Minimap.Apply()
	ns.Theme.Apply()
	ns.Window.Refresh()
end

-- A change of settings: made, then applied everywhere. Nothing here is protected, so it never
-- waits for combat.
function ns.Set(fn)
	-- A create/edit window open in our zone keeps the moment picked across a zone switch.
	local moment = ns.Create and ns.Create.Moment()
	fn()
	ns.Refresh()
	if ns.Create then ns.Create.Refresh(moment) end
end

-- The zones the calendar's arrows step through, in order.
local MODES = { "server", "local", "other" }

-- The mode `dir` steps (-1 back, 1 on) from the one in use.
function ns.NextMode(dir)
	local cur = 1
	for i, m in ipairs(MODES) do
		if m == ns.Time.Mode() then cur = i end
	end
	return MODES[(cur - 1 + dir) % #MODES + 1]
end

-- A mode's name: "Server time", "Local time", or the other zone's.
function ns.ModeName(mode)
	if mode == "other" then
		local zone = ns.Time.Zone(ns.db.zone)
		return zone and zone.label or "Another zone"
	end
	return mode == "local" and "Local time" or "Server time"
end

-- The calendar's arrows: the next or previous mode, applied at once.
function ns.StepMode(dir)
	local mode = ns.NextMode(dir)
	if mode == "other" and not ns.Time.Zone(ns.db.zone) then ns.db.zone = ns.DEFAULTS.zone end
	ns.Set(function() ns.db.mode = mode end)
end

-- Events ----------------------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(_, event, arg)
	if event == "ADDON_LOADED" then
		if arg == ADDON then
			leCalendarTimeZoneDB = CopyDefaults(type(leCalendarTimeZoneDB) == "table" and leCalendarTimeZoneDB or {}, DEFAULTS)
			Migrate(leCalendarTimeZoneDB)
			ns.db = leCalendarTimeZoneDB
		end
		-- Blizzard's calendar loads when it's first opened (or with us, if another addon loaded it).
		if arg == "Blizzard_Calendar" or (arg == ADDON and C_AddOns.IsAddOnLoaded("Blizzard_Calendar")) then
			ns.Calendar.Hook()
		end
	elseif event == "PLAYER_LOGIN" then
		if ns.db.loginMessage then
			ns.Print(ns.Version(true) .. " loaded: the calendar shows " .. ns.Time.ZoneName():lower()
				.. ". /lecal for the options, /lecal help for the commands.")
		end
		ns.Minimap.Init()
		ns.Window.Register()
	end
end)

-- Slash commands -------------------------------------------------------------------------------

local function Help()
	ns.Print(ns.Version(true))
	ns.Print("/lecal - open or close the options window")
	ns.Print("/lecal help - this list")
	ns.Print("/lecal server, local - show the calendar in server time, or your PC's time")
	ns.Print("/lecal zone <name> - show it in another zone (part of its name: london, sydney...); /lecal zones lists them")
	ns.Print("/lecal minimap - show or hide the minimap button")
	ns.Print("/lecal status - the zones and offsets leCalendarTimeZone is using")
end

-- The zones whose key or name contains the text (any case).
local function FindZones(text)
	text = text:lower()
	local found = {}
	for _, z in ipairs(ns.ZONES) do
		if z.key == text then return { z } end
		if z.key:find(text, 1, true) or z.label:lower():find(text, 1, true) then found[#found + 1] = z end
	end
	return found
end
ns.FindZones = FindZones

local function ZoneCommand(rest)
	if rest == "" then
		ns.Print("which zone? /lecal zone london, for example; /lecal zones lists them.")
		return
	end
	local found = FindZones(rest)
	if #found == 1 then
		ns.Set(function()
			ns.db.mode, ns.db.zone = "other", found[1].key
		end)
		ns.Print("the calendar shows " .. found[1].label .. ".")
	elseif #found == 0 then
		ns.Print("no zone matches '" .. rest .. "'. /lecal zones lists them.")
	else
		local names = {}
		for _, z in ipairs(found) do names[#names + 1] = z.label end
		ns.Print("'" .. rest .. "' matches " .. table.concat(names, "; ") .. ". Say a little more.")
	end
end

local function Zones()
	ns.Print("the zones (/lecal zone <part of a name>):")
	local now = GetServerTime()
	for _, z in ipairs(ns.ZONES) do
		print("  " .. z.label .. ", " .. ns.Time.FormatOffset(ns.Time.ZoneOffset(z, now)) .. " now")
	end
end

local function Status()
	ns.Print(ns.Version(true))
	local T = ns.Time
	local realm = T.RealmZone()
	ns.Print("Server: " .. T.FormatOffset(T.RealmOffsetNow()) .. " now, keeping "
		.. (realm and realm.label or "no zone I know (its offset now is used for every date)")
		.. (ns.db.serverZone == "auto" and " (guessed)" or " (set in the options)"))
	ns.Print("Your PC: " .. T.FormatOffset(T.LocalOffsetNow()) .. " now")
	ns.Print("The calendar shows: " .. T.ZoneName()
		.. (T.Mode() == "other" and (", " .. T.FormatOffset(T.ZoneOffset(T.Zone(ns.db.zone), GetServerTime())) .. " now") or ""))
	ns.Print("Blizzard's calendar " .. (ns.Calendar.hooked and "is loaded and converted." or "isn't loaded yet (it loads when you open it)."))
end

SLASH_LECALENDARTIMEZONE1 = "/lecal"
SLASH_LECALENDARTIMEZONE2 = "/lecalendartimezone"
SlashCmdList.LECALENDARTIMEZONE = function(msg)
	local cmd, rest = strtrim(msg or ""):match("^(%S*)%s*(.-)$")
	cmd = cmd:lower()
	if cmd == "" then
		ns.Window.Toggle()
	elseif cmd == "help" then
		Help()
	elseif cmd == "server" or cmd == "local" then
		ns.Set(function() ns.db.mode = cmd end)
		ns.Print("the calendar shows " .. ns.Time.ZoneName():lower() .. ".")
	elseif cmd == "zone" then
		ZoneCommand(rest)
	elseif cmd == "zones" then
		Zones()
	elseif cmd == "minimap" then
		ns.Set(function() ns.db.minimap.hide = not ns.db.minimap.hide end)
	elseif cmd == "status" then
		Status()
	else
		ns.Print("unknown command '" .. cmd .. "'. /lecal help lists the commands.")
	end
end
