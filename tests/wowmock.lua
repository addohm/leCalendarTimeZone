-- A small fake WoW client for leCalendarTimeZone's tests, as leStats' (frames that accept any
-- method call, events, chat), plus a fake Blizzard_Calendar: its functions draw times as the real
-- ones do (GameTime_GetFormattedTime on the realm's times), so the tests can see the addon's hooks
-- write them again. Clocks are fixed: WM.now (UTC), WM.realmOffset and WM.localOffset (seconds).
local M = { printed = {}, frames = {}, version = "0.0.0" }

-- The events the addon may register: each is in Forever's generated API documentation
-- (Gethe/wow-ui-source, branch forever, 1.60.1 build 71427).
local KNOWN_EVENTS = { ADDON_LOADED = true, PLAYER_LOGIN = true, CALENDAR_OPEN_EVENT = true, CALENDAR_CLOSE_EVENT = true }

local function Permissive(t)
	return setmetatable(t, { __index = function(_, k)
		if type(k) == "string" and k:match("^%u") then return function() return nil end end
	end })
end

-- Font strings and textures: they keep what they're given, so tests can look.
local function Region(kind)
	local r = Permissive({ kind = kind, shown = true, points = {} })
	function r:Show() self.shown = true end
	function r:Hide() self.shown = false end
	function r:SetShown(v) self.shown = v and true or false end
	function r:IsShown() return self.shown end
	function r:SetText(t) self.text = t end
	function r:SetFormattedText(f, ...) self.text = f:format(...) end
	function r:GetText() return self.text end
	function r:SetPoint(...) table.insert(self.points, { ... }) end
	function r:ClearAllPoints() self.points = {} end
	function r:GetStringWidth() return #(self.text or "") * 6 end
	return r
end
M.Region = Region

local function NewFrame(kind, name, parent)
	local f = { kind = kind, name = name, parent = parent, shown = true, scripts = {}, events = {}, points = {}, w = 0, h = 0 }
	function f:SetSize(w, h) self.w, self.h = w, h end
	function f:SetWidth(w) self.w = w end
	function f:SetHeight(h) self.h = h end
	function f:GetWidth() return self.w end
	function f:GetHeight() return self.h end
	function f:SetPoint(...) table.insert(self.points, { ... }) end
	function f:ClearAllPoints() self.points = {} end
	function f:GetPoint(i) local p = self.points[i or 1] or {} return p[1], p[2], p[3], p[4], p[5] end
	function f:GetCenter() return 0, 0 end
	function f:GetEffectiveScale() return 1 end
	function f:SetShown(v) if v then self:Show() else self:Hide() end end
	function f:SetChecked(v) self.checked = v and true or false end
	function f:GetChecked() return self.checked end
	function f:SetText(t) self.text = t end
	function f:GetText() return self.text end
	function f:GetName() return self.name end
	function f:LockHighlight() self.locked = true end
	function f:UnlockHighlight() self.locked = false end
	function f:GetParent() return self.parent end
	function f:SetParent(p) self.parent = p end
	function f:CreateFontString() return Region("FontString") end
	function f:CreateTexture() return Region("Texture") end
	function f:SetScript(event, fn) self.scripts[event] = fn end
	function f:GetScript(event) return self.scripts[event] end
	function f:HookScript(event, fn)
		local old = self.scripts[event]
		self.scripts[event] = function(...)
			if old then old(...) end
			fn(...)
		end
	end
	function f:RegisterEvent(e)
		if not KNOWN_EVENTS[e] then error("Attempt to register unknown event \"" .. tostring(e) .. "\"") end
		self.events[e] = true
	end
	function f:Show()
		local was = self.shown
		self.shown = true
		if not was and self.scripts.OnShow then self.scripts.OnShow(self) end
	end
	function f:Hide()
		local was = self.shown
		self.shown = false
		if was and self.scripts.OnHide then self.scripts.OnHide(self) end
	end
	function f:IsShown() return self.shown end
	-- Dropdowns keep their menu's generator: WM.Menu(dropdown) lists its radios.
	function f:SetupMenu(fn) self.menu = fn end
	function f:GenerateMenu() self.generated = (self.generated or 0) + 1 end
	table.insert(M.frames, f)
	if name then _G[name] = f end
	return Permissive(f)
end
M.NewFrame = NewFrame

-- Frames from Blizzard_Calendar's event button template get its named parts, as in the game.
function CreateFrame(kind, name, parent, template)
	local f = NewFrame(kind, name, parent)
	if template == "CalendarDayEventButtonTemplate" then
		assert(name, "the event button template needs a name ($parentText1...)")
		_G[name .. "Black"], _G[name .. "Text1"], _G[name .. "Text2"] = Region("Texture"), Region("FontString"), Region("FontString")
		f.black = _G[name .. "Black"]
		f.shown = false
	end
	return f
end
UIParent = NewFrame("Frame", "UIParent")
Minimap = NewFrame("Frame", "Minimap")
Minimap:SetSize(140, 140)
SettingsPanel = NewFrame("Frame", "SettingsPanel")
GameMenuFrame = NewFrame("Frame", "GameMenuFrame")
UISpecialFrames = {}
tinsert = table.insert
format = string.format
function GetCursorPosition() return 0, 0 end
function GetMinimapShape() return "ROUND" end
function HideUIPanel(f) f:Hide() end
function GameTooltip_Hide() GameTooltip:Hide() end
function UnitClass() return "Warrior", "WARRIOR" end
RAID_CLASS_COLORS = { WARRIOR = { r = 0.78, g = 0.61, b = 0.43 } }
C_ClassColor = { GetClassColor = function(class) return RAID_CLASS_COLORS[class] end }
Settings = {
	RegisterCanvasLayoutCategory = function(panel, name) M.settingsPanel = panel return { name = name } end,
	RegisterAddOnCategory = function(category) M.settingsCategory = category end,
}
SlashCmdList = {}
StaticPopupDialogs = {}
function StaticPopup_Show(name) M.popup = name end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- The tooltip, with its lines as font strings (GameTooltipTextLeftN, GameTooltipTextRightN), so the
-- addon can read and rewrite them as in the game.
GameTooltip = NewFrame("GameTooltip", "GameTooltip")
local tipLines = 0
for i = 1, 30 do
	_G["GameTooltipTextLeft" .. i], _G["GameTooltipTextRight" .. i] = Region("FontString"), Region("FontString")
end
local function TipLine(i)
	return _G["GameTooltipTextLeft" .. i], _G["GameTooltipTextRight" .. i]
end
function GameTooltip:SetOwner(owner)
	self.owner = owner
	tipLines = 0
	for i = 1, 30 do
		local l, r = TipLine(i)
		l.text, r.text, l.shown, r.shown = nil, nil, false, false
	end
end
function GameTooltip:ClearLines() tipLines = 0 end
function GameTooltip:AddLine(text)
	tipLines = tipLines + 1
	local l, r = TipLine(tipLines)
	l.text, l.shown, r.text, r.shown = text, true, nil, false
end
function GameTooltip:AddDoubleLine(left, right)
	tipLines = tipLines + 1
	local l, r = TipLine(tipLines)
	l.text, l.shown, r.text, r.shown = left, true, right, true
end
function GameTooltip:NumLines() return tipLines end
function GameTooltip:IsOwned(f) return self.owner == f and self.shown end
function GameTooltip:Show() self.shown = true end
function GameTooltip:Hide() self.shown = false end
-- The tooltip's lines as { left, right } pairs.
function M.TipLines()
	local out = {}
	for i = 1, tipLines do out[i] = { _G["GameTooltipTextLeft" .. i].text, _G["GameTooltipTextRight" .. i].text } end
	return out
end

-- Fires an event at every frame that registered it.
function M.Fire(event, ...)
	for _, f in ipairs(M.frames) do
		if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
	end
end

print = function(...)
	local parts = {}
	for i = 1, select("#", ...) do parts[#parts + 1] = tostring(select(i, ...)) end
	table.insert(M.printed, table.concat(parts, " "))
end
-- True if a line printed since the last WM.ClearPrinted matches the Lua pattern.
function M.Printed(pattern)
	for _, line in ipairs(M.printed) do
		if line:find(pattern) then return true end
	end
	return false
end
function M.ClearPrinted() M.printed = {} end

-- hooksecurefunc: by global name, or a table's field. The hook runs after the original.
function hooksecurefunc(a, b, c)
	local t, key, fn = _G, a, b
	if type(a) == "table" then t, key, fn = a, b, c end
	local old = t[key]
	assert(type(old) == "function", "hooksecurefunc: no function " .. tostring(key))
	t[key] = function(...)
		local r1, r2 = old(...)
		fn(...)
		return r1, r2
	end
end

-- Clocks ----------------------------------------------------------------------------------------

-- Thursday 17 December 2026, 18:30 UTC; the realm on Pacific time (PST, UTC-8); the PC in London.
M.now = 1797532200
M.realmOffset = -8 * 3600
M.localOffset = 0
M.region = 1
function GetServerTime() return M.now end
function GetCurrentRegion() return M.region end
C_DateAndTime = {
	GetServerTimeLocal = function() return M.now + M.realmOffset end,
	GetCurrentCalendarTime = function()
		local t = os.date("!*t", M.now + M.realmOffset)
		return { year = t.year, month = t.month, monthDay = t.day, weekday = t.wday, hour = t.hour, minute = t.min }
	end,
}
-- The PC's clock: date("*t", t) in the PC's zone (a fixed offset here); other formats as UTC.
function date(fmt, t)
	t = t or M.now
	if fmt == "*t" then return os.date("!*t", t + M.localOffset) end
	return os.date("!" .. fmt, t + M.localOffset)
end

-- Blizzard's strings and time formatting (Blizzard_FrameXMLUtil/GameTimeUtil.lua) ------------------

TIME_TWELVEHOURAM, TIME_TWELVEHOURPM = "%d:%02d AM", "%d:%02d PM"
TIMEMANAGER_TICKER_12HOUR, TIMEMANAGER_TICKER_24HOUR = "%d:%02d", "%02d:%02d"
M.military = false
function GetCVarBool(name) return name == "timeMgrUseMilitaryTime" and M.military end
function GameTime_ComputeMilitaryTime(hour, am)
	if am and hour == 12 then return 0 elseif not am and hour < 12 then return hour + 12 end
	return hour
end
function GameTime_ComputeStandardTime(hour)
	if hour > 12 then return hour - 12, false elseif hour == 0 then return 12, true end
	return hour, true
end
TIMEMANAGER_24HOUR, TIMEMANAGER_MINUTE, TIMEMANAGER_AM, TIMEMANAGER_PM = "%02d", "%02d", "AM", "PM"
-- time(): now, or a date and time on the PC's clock (a fixed offset here) as a moment.
function time(t)
	if not t then return M.now end
	local y, m = t.year, t.month
	if m <= 2 then y = y - 1 end
	local era = math.floor(y / 400)
	local yoe = y - era * 400
	local doy = math.floor((153 * ((m + 9) % 12) + 2) / 5) + t.day - 1
	local days = era * 146097 + yoe * 365 + math.floor(yoe / 4) - math.floor(yoe / 100) + doy - 719468
	return days * 86400 + (t.hour or 12) * 3600 + (t.min or 0) * 60 + (t.sec or 0) - M.localOffset
end
function GameTime_GetFormattedTime(hour, minute, wantAMPM)
	if GetCVarBool("timeMgrUseMilitaryTime") then return format(TIMEMANAGER_TICKER_24HOUR, hour, minute) end
	if wantAMPM then
		local fmt = TIME_TWELVEHOURAM
		if hour == 0 then hour = 12
		elseif hour == 12 then fmt = TIME_TWELVEHOURPM
		elseif hour > 12 then fmt, hour = TIME_TWELVEHOURPM, hour - 12 end
		return format(fmt, hour, minute)
	end
	if hour == 0 then hour = 12 elseif hour > 12 then hour = hour - 12 end
	return format(TIMEMANAGER_TICKER_12HOUR, hour, minute)
end
CALENDAR_WEEKDAY_NAMES = { "Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday" }
CALENDAR_FULLDATE_MONTH_NAMES = { "January", "February", "March", "April", "May", "June", "July", "August",
	"September", "October", "November", "December" }
FULLDATE = "%s, %s %d, %d" -- the game's is positional (%1$s...); plain Lua's format isn't
CALENDAR_TOOLTIP_DATE_RANGE = "%s - %s"
CALENDAR_HOLIDAYFRAME_BEGINSENDS = "%s\n\nBegins: %s %s\nEnds: %s %s"
CALENDAR_RAID_LOCKOUT_DESCRIPTION = "Your %s lockout expires at %s."
CALENDAR_RAID_RESET_DESCRIPTION = "Your %s instance unlocks at %s."
function FormatShortDate(day, month) return month .. "/" .. day end
NORMAL_FONT_COLOR_CODE, FONT_COLOR_CODE_CLOSE = "|cffffd100", "|r"
DUNGEON_NAME_WITH_DIFFICULTY = "%s (%s)"
-- Blizzard_Calendar.lua's GetDungeonNameWithDifficulty is local there: the fake calendar keeps it
-- local too, so the addon can't lean on it.
local function GetDungeonNameWithDifficulty(name, difficultyName)
	if difficultyName == "" then return NORMAL_FONT_COLOR_CODE .. name .. FONT_COLOR_CODE_CLOSE end
	return NORMAL_FONT_COLOR_CODE .. format(DUNGEON_NAME_WITH_DIFFICULTY, name, difficultyName) .. FONT_COLOR_CODE_CLOSE
end

C_AddOns = {
	GetAddOnMetadata = function(_, key) return key == "Version" and M.version or nil end,
	IsAddOnLoaded = function(name) return name == "Blizzard_Calendar" and M.calendarLoaded == true end,
}

-- A fake Blizzard_Calendar ------------------------------------------------------------------------

-- The months the calendar holds around the one on view (December 2026): offset -1, 0, 1.
M.months = {
	[-1] = { year = 2026, month = 11, numDays = 30, firstWeekday = 1 },
	[0] = { year = 2026, month = 12, numDays = 31, firstWeekday = 3 },
	[1] = { year = 2027, month = 1, numDays = 31, firstWeekday = 6 },
}
-- The events on each realm day: WM.events[offset][day] = { CalendarDayEvent }; WM.days is December's.
M.events = { [-1] = {}, [0] = {}, [1] = {} }
M.days = M.events[0]
M.eventInfo = nil   -- C_Calendar.GetEventInfo: the open event
M.eventIndex = nil  -- C_Calendar.GetEventIndex: { offsetMonths, monthDay, eventIndex }
M.holiday = nil     -- C_Calendar.GetHolidayInfo
M.raid = nil        -- C_Calendar.GetRaidInfo
M.response = nil    -- C_Calendar.EventGetInviteResponseTime
local function DayEvents(offset, day) return (M.events[offset] or {})[day] or {} end
C_Calendar = {
	GetMonthInfo = function(offset) return M.months[offset or 0] end,
	GetNumDayEvents = function(offset, day) return #DayEvents(offset, day) end,
	GetDayEvent = function(offset, day, i) return DayEvents(offset, day)[i] end,
	GetEventInfo = function() return M.eventInfo end,
	GetEventIndex = function() return M.eventIndex end,
	GetHolidayInfo = function() return M.holiday end,
	GetRaidInfo = function() return M.raid end,
	EventGetInviteResponseTime = function() return M.response end,
	EventSetDate = function(month, day, year) M.stored = M.stored or {} M.stored.year, M.stored.month, M.stored.day = year, month, day end,
	EventSetTime = function(hour, minute) M.stored = M.stored or {} M.stored.hour, M.stored.minute = hour, minute end,
	OpenEvent = function(offset, day, i)
		M.opened = { offset, day, i }
		M.eventIndex = { offsetMonths = offset, monthDay = day, eventIndex = i }
		M.Fire("CALENDAR_OPEN_EVENT", DayEvents(offset, day)[i].calendarType)
	end,
}
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function PlaySound() end
SOUNDKIT = { IG_MAINMENU_OPTION_CHECKBOX_ON = 1 }
function StaticPopup_Hide() end
function UnitIsUnit(a, b) return a == "player" and b == "Me" end
Enum = {
	CalendarStatus = { Invited = 0, Available = 1, Declined = 2, Confirmed = 3, Out = 4, Standby = 5, Signedup = 6,
		NotSignedup = 7, Tentative = 8 },
	CalendarInviteType = { Normal = 0, Signup = 1 },
}
NORMAL_FONT_COLOR = { r = 1, g = 0.82, b = 0 }
HIGHLIGHT_FONT_COLOR = { r = 1, g = 1, b = 1 }
YELLOW_FONT_COLOR = { r = 1, g = 1, b = 0 }
CALENDAR_INVITESTATUS_INFO = {}
for name, n in pairs(Enum.CalendarStatus) do CALENDAR_INVITESTATUS_INFO[n] = { name = name, color = { r = 0, g = 1, b = n / 10 } } end
CalendarUtil = { GetCalendarInviteStatusInfo = function(s) return CALENDAR_INVITESTATUS_INFO[s] end }
CALENDAR_EVENTNAME_FORMAT_START, CALENDAR_EVENTNAME_FORMAT_END = "%s Begins", "%s Ends"
CALENDAR_EVENTNAME_FORMAT_RAID_LOCKOUT, CALENDAR_EVENTNAME_FORMAT_RAID_RESET = "%s Unlocks", "%s Resets"
CALENDAR_TOOLTIP_ONGOING = "Ongoing"
CALENDAR_EVENT_INVITEDBY_PLAYER = "Invited by %s"
CALENDAR_EVENT_INVITEDBY_YOURSELF = "Created by you"
CALENDAR_GUILDEVENT_INVITEDBY_YOURSELF = "Guild event by you"
CALENDAR_COMMUNITYEVENT_INVITEDBY_YOURSELF = "Community event by you"
CALENDAR_ANNOUNCEMENT_CREATEDBY_YOURSELF = "Announced by you"
CALENDAR_ANNOUNCEMENT_CREATEDBY_PLAYER = "Announced by %s"
CALENDAR_SIGNEDUP_FOR_GUILDEVENT_WITH_STATUS = "Signed up (%s)"
MenuUtil = { CreateContextMenu = function(owner, fn) fn(owner, {}) end }

-- Loads the fake calendar: frames and functions named as Blizzard's, drawing realm times.
function M.LoadCalendar()
	CalendarFrame = NewFrame("Frame", "CalendarFrame")
	CalendarFrame.shown = false
	CalendarFrame.FilterButton = NewFrame("Button", nil, CalendarFrame)
	CalendarWeekday1Background = Region("Texture")
	CalendarTodayFrame = NewFrame("Frame", "CalendarTodayFrame")
	for i = 1, 42 do
		local box = NewFrame("Button", "CalendarDayButton" .. i, CalendarFrame)
		for _, part in ipairs({ "EventBackgroundTexture", "EventTexture", "PendingInviteTexture" }) do
			_G["CalendarDayButton" .. i .. part] = Region("Texture")
		end
		NewFrame("Button", "CalendarDayButton" .. i .. "MoreEventsButton", box):Hide()
		-- As Blizzard's: a left click on a box opens the first event it drew there.
		box:SetScript("OnClick", function(self, mouse)
			if mouse == "LeftButton" and self.firstEventButton then
				C_Calendar.OpenEvent(self.monthOffset, self.day, self.firstEventButton.eventIndex)
			end
		end)
		for j = 1, 4 do
			local name = "CalendarDayButton" .. i .. "EventButton" .. j
			NewFrame("Button", name, box)
			_G[name .. "Text1"], _G[name .. "Text2"] = Region("FontString"), Region("FontString")
		end
	end
	-- One day's box: as Blizzard's, without the layout: the realm day's events, in order.
	function CalendarFrame_UpdateDayEvents(index, day, monthOffset)
		local box = _G["CalendarDayButton" .. index]
		local events = DayEvents(monthOffset, day)
		box.numViewableEvents = #events
		box.firstEventButton = nil
		local big = #events <= 2
		for j = 1, 4 do
			local b = _G["CalendarDayButton" .. index .. "EventButton" .. j]
			local e = events[j]
			if e then
				b.eventIndex = j
				b:Show()
				box.firstEventButton = box.firstEventButton or b
				local t = e.sequenceType == "END" and e.endTime or e.startTime
				_G[b.name .. "Text1"]:SetText(e.title)
				_G[b.name .. "Text2"]:SetText(e.calendarType ~= "HOLIDAY" and GameTime_GetFormattedTime(t.hour, t.minute, big) or nil)
			else
				b.eventIndex = nil
				b:Hide()
			end
		end
		_G["CalendarDayButton" .. index .. "MoreEventsButton"]:SetShown(#events > 4)
	end
	-- The month on view: 42 boxes from the Sunday before the 1st (29 November 2026: boxes 1-2 are
	-- November's, 3-33 December's, 34-42 January's); today is the realm's date.
	function CalendarFrame_Update()
		M.updates = (M.updates or 0) + 1
		CalendarTodayFrame:Hide()
		CalendarFrame_SetSelectedEvent()
		local realmToday = C_DateAndTime.GetCurrentCalendarTime()
		local boxes = {}
		for d = 29, 30 do boxes[#boxes + 1] = { -1, d } end
		for d = 1, 31 do boxes[#boxes + 1] = { 0, d } end
		for d = 1, 9 do boxes[#boxes + 1] = { 1, d } end
		for i, b in ipairs(boxes) do
			local box = _G["CalendarDayButton" .. i]
			box.monthOffset, box.day = b[1], b[2]
			local info = M.months[b[1]]
			if info.month == realmToday.month and b[2] == realmToday.monthDay then CalendarFrame_SetToday(box) end
			CalendarFrame_UpdateDayEvents(i, b[2], b[1])
		end
	end
	function CalendarFrame_SetToday(box)
		CalendarTodayFrame.box = box
		CalendarTodayFrame:Show()
	end
	function CalendarFrame_SetSelectedEvent(button) M.selectedEvent = button end
	function CalendarDayButton_Click(box) M.clickedDay = box end
	function GenerateDayContextMenu(owner, root, flags, dayButton, eventButton)
		M.menu = { flags = flags, day = dayButton.day, offset = dayButton.monthOffset, index = eventButton and eventButton.eventIndex }
	end
	-- The day's tooltip: as Blizzard's, of the realm day.
	function CalendarDayButton_OnEnter(self)
		local events = DayEvents(self.monthOffset, self.day)
		if #events == 0 then return end
		GameTooltip:SetOwner(self)
		GameTooltip:AddLine("the realm date")
		for _, e in ipairs(events) do
			GameTooltip:AddDoubleLine(e.title, GameTime_GetFormattedTime(e.startTime.hour, e.startTime.minute, true))
		end
		GameTooltip:Show()
	end
	CalendarEventPickerFrame = NewFrame("Frame", "CalendarEventPickerFrame")
	CalendarEventPickerFrame:Hide()
	function CalendarEventPickerFrame_Hide() CalendarEventPickerFrame:Hide() end
	function CalendarEventInviteListButton_OnEnter(self)
		local r = M.response
		GameTooltip:SetOwner(self)
		GameTooltip:AddLine("Responded:")
		GameTooltip:AddLine(format(FULLDATE, CALENDAR_WEEKDAY_NAMES[r.weekday], CALENDAR_FULLDATE_MONTH_NAMES[r.month], r.monthDay, r.year))
		GameTooltip:AddLine(GameTime_GetFormattedTime(r.hour, r.minute, true))
		GameTooltip:Show()
	end
	CalendarViewEventFrame = NewFrame("Frame", "CalendarViewEventFrame")
	CalendarViewEventDateLabel, CalendarViewEventTimeLabel = Region("FontString"), Region("FontString")
	function CalendarViewEventFrame_Update()
		local t = M.eventInfo.time
		CalendarViewEventDateLabel:SetText(format(FULLDATE, CALENDAR_WEEKDAY_NAMES[t.weekday], CALENDAR_FULLDATE_MONTH_NAMES[t.month], t.monthDay, t.year))
		CalendarViewEventTimeLabel:SetText(GameTime_GetFormattedTime(t.hour, t.minute, true))
	end
	CalendarViewEventFrame.update = CalendarViewEventFrame_Update -- kept from OnLoad, as Blizzard's
	CalendarViewHolidayFrame = NewFrame("Frame", "CalendarViewHolidayFrame")
	CalendarViewHolidayFrame.ScrollingFont = Region("FontString")
	function CalendarViewHolidayFrame_Update()
		CalendarViewHolidayFrame.ScrollingFont:SetText(M.holiday.description .. " (server times)")
	end
	CalendarViewHolidayFrame.update = CalendarViewHolidayFrame_Update
	CalendarViewRaidFrame = NewFrame("Frame", "CalendarViewRaidFrame")
	CalendarViewRaidFrame.ScrollingFont = Region("FontString")
	function CalendarViewRaidFrame_Update()
		local r = M.raid
		local text = r.calendarType == "RAID_LOCKOUT" and CALENDAR_RAID_LOCKOUT_DESCRIPTION or CALENDAR_RAID_RESET_DESCRIPTION
		CalendarViewRaidFrame.ScrollingFont:SetText(format(text, GetDungeonNameWithDifficulty(r.name, r.difficultyName),
			GameTime_GetFormattedTime(r.time.hour, r.time.minute, true)))
	end
	CalendarViewRaidFrame.update = CalendarViewRaidFrame_Update
	-- The create/edit window, as Blizzard's: it stores the date and time in the game's event as
	-- they're picked (WM.stored), in realm time; its button only saves (WM.saved).
	CalendarFrame.militaryTime = false
	local cef = NewFrame("Frame", "CalendarCreateEventFrame")
	CalendarCreateEventFrame = cef
	cef.shown = false
	cef.HourDropdown, cef.MinuteDropdown, cef.AMPMDropdown = NewFrame("DropdownButton", nil, cef),
		NewFrame("DropdownButton", nil, cef), NewFrame("DropdownButton", nil, cef)
	CalendarCreateEventDateLabel = Region("FontString")
	function CalendarCreateEvent_SetEventTime()
		local hour = cef.selectedHour
		if not CalendarFrame.militaryTime then hour = GameTime_ComputeMilitaryTime(hour, cef.selectedAM) end
		C_Calendar.EventSetTime(hour, cef.selectedMinute)
	end
	function CalendarCreateEvent_UpdateEventTime()
		cef.AMPMDropdown:SetShown(not CalendarFrame.militaryTime)
	end
	function CalendarCreateEvent_UpdateTimeFormat() CalendarCreateEvent_UpdateEventTime() end
	function CalendarCreateEventCreateButton_Update() M.buttonUpdates = (M.buttonUpdates or 0) + 1 end
	function CalendarCreateEventFrame_Update()
		if cef.mode == "create" then
			local box = cef.dayButton
			local info = M.months[box.monthOffset]
			CalendarCreateEventDateLabel:SetText("realm date")
			C_Calendar.EventSetDate(info.month, box.day, info.year)
			cef.selectedMinute, cef.selectedAM, cef.selectedHour = 0, true, 12
			CalendarCreateEvent_UpdateEventTime()
			CalendarCreateEvent_SetEventTime()
		elseif cef.mode == "edit" then
			local t = M.eventInfo.time
			CalendarCreateEventDateLabel:SetText("realm date")
			cef.selectedHour, cef.selectedAM = GameTime_ComputeStandardTime(t.hour)
			cef.selectedMinute = t.minute
			CalendarCreateEvent_UpdateEventTime()
		end
	end
	cef.update = CalendarCreateEventFrame_Update
	cef:SetScript("OnShow", function() CalendarCreateEventFrame_Update() end)
	-- Right-click a box, Create Event: as CalendarDayContextMenu_CreateEvent.
	function M.CreateOn(box)
		cef.mode, cef.dayButton = "create", box
		if cef:IsShown() then cef.update() else cef:Show() end
	end
	function M.EditOpen(info)
		M.eventInfo = info
		cef.mode = "edit"
		if cef:IsShown() then cef.update() else cef:Show() end
	end
	M.calendarLoaded = true
	M.Fire("ADDON_LOADED", "Blizzard_Calendar")
end

-- A dropdown's menu: { { text, selected(), pick() } }, in order.
function M.Menu(dropdown)
	local items = {}
	local root = {}
	function root:CreateRadio(text, isSelected, setSelected, data)
		items[#items + 1] = { text = text, selected = function() return isSelected(data) end, pick = function() setSelected(data) end }
	end
	dropdown.menu(dropdown, root)
	return items
end
function M.Picked(dropdown)
	for _, item in ipairs(M.Menu(dropdown)) do
		if item.selected() then return item.text end
	end
end

-- A guild event on the realm's calendar.
function M.Event(title, ct, extra)
	local e = { title = title, isCustomTitle = true, calendarType = "GUILD_EVENT", sequenceType = "", startTime = ct,
		endTime = ct, modStatus = "", inviteStatus = 6, invitedBy = "Darken", inviteType = 0 }
	for k, v in pairs(extra or {}) do e[k] = v end
	return e
end

-- A realm time, as the calendar hands them out.
function M.CT(year, month, day, hour, minute)
	local t = os.time({ year = year, month = month, day = day, hour = 12 })
	local wday = os.date("*t", t).wday
	return { year = year, month = month, monthDay = day, weekday = wday, hour = hour, minute = minute or 0 }
end

return M
