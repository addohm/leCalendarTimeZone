-- leCalendarTimeZone: Blizzard's calendar, in the chosen zone. Blizzard_Calendar draws every time
-- with GameTime_GetFormattedTime from the realm's date and time. Each place that does is hooked
-- (hooksecurefunc: Blizzard's code runs first, untouched) and its text written again, converted.
-- GameTime_GetFormattedTime itself is left alone: the minimap clock shares it.
--
-- Here: the event, holiday and raid windows and the invite list. The day boxes and their tooltip
-- are Days.lua's (events move to their day in the chosen zone). A time in a window that falls on
-- another day than the event's date says so with the weekday, "(Saturday)".
local _, ns = ...
local Time = ns.Time

local Calendar = {}
ns.Calendar = Calendar

local function Converting()
	return Time.Mode() ~= "server"
end

-- A realm time, converted, as the calendar writes times; when it lands on another day, the
-- weekday after it: "3:00 AM (Saturday)".
function Calendar.TimeText(ct, wantAMPM)
	local t, shift = Time.Convert(ct)
	local text = GameTime_GetFormattedTime(t.hour, t.minute, wantAMPM)
	if shift ~= 0 then
		text = text .. " (" .. (CALENDAR_WEEKDAY_NAMES[t.weekday] or "?") .. ")"
	end
	return text
end

-- A realm date, converted, as FULLDATE writes it: "Saturday, December 19, 2026".
local function FullDate(t)
	return format(FULLDATE, CALENDAR_WEEKDAY_NAMES[t.weekday], CALENDAR_FULLDATE_MONTH_NAMES[t.month], t.monthDay, t.year, t.month)
end

-- The event windows ------------------------------------------------------------------------------

-- The windows below are written after Blizzard's own update (in server time they're left as
-- Blizzard wrote them), and with `force` after a change of settings, in whichever zone.

-- A guild or player event: its date and time.
local function ViewEvent(force)
	if not Converting() and not force then return end
	local info = C_Calendar.GetEventInfo()
	if not info or not info.time then return end
	local t = Time.Convert(info.time)
	CalendarViewEventDateLabel:SetText(FullDate(t))
	CalendarViewEventTimeLabel:SetText(GameTime_GetFormattedTime(t.hour, t.minute, true))
end

-- A holiday: "Begins: date time, Ends: date time" under its description.
local function ViewHoliday(force)
	if not Converting() and not force then return end
	local index = C_Calendar.GetEventIndex()
	local info = index and C_Calendar.GetHolidayInfo(index.offsetMonths, index.monthDay, index.eventIndex)
	if not info or not info.startTime or not info.endTime then return end
	local s, e = Time.Convert(info.startTime), Time.Convert(info.endTime)
	CalendarViewHolidayFrame.ScrollingFont:SetText(format(CALENDAR_HOLIDAYFRAME_BEGINSENDS, info.description,
		FormatShortDate(s.monthDay, s.month), GameTime_GetFormattedTime(s.hour, s.minute, true),
		FormatShortDate(e.monthDay, e.month), GameTime_GetFormattedTime(e.hour, e.minute, true)))
end

-- A raid's name as the raid window titles it: "Hyjal Summit (20 Player)", in gold. Blizzard's own
-- helper for this (GetDungeonNameWithDifficulty) is local to Blizzard_Calendar.lua, so it's made
-- here the same way, from the game's shared strings.
function Calendar.RaidName(name, difficultyName)
	name = name or ""
	if difficultyName and difficultyName ~= "" then name = format(DUNGEON_NAME_WITH_DIFFICULTY, name, difficultyName) end
	return NORMAL_FONT_COLOR_CODE .. name .. FONT_COLOR_CODE_CLOSE
end

-- A raid lockout or reset: when it ends or resets.
local function ViewRaid(force)
	if not Converting() and not force then return end
	local index = C_Calendar.GetEventIndex()
	local info = index and C_Calendar.GetRaidInfo(index.offsetMonths, index.monthDay, index.eventIndex)
	if not info or not info.time then return end
	local text = info.calendarType == "RAID_LOCKOUT" and CALENDAR_RAID_LOCKOUT_DESCRIPTION
		or info.calendarType == "RAID_RESET" and CALENDAR_RAID_RESET_DESCRIPTION
	if not text then return end
	local name = Calendar.RaidName(info.name, info.difficultyName)
	CalendarViewRaidFrame.ScrollingFont:SetText(format(text, name, Calendar.TimeText(info.time, true)))
end

-- The tooltip over someone in an event's invite list: when they answered (date, then time).
local function InviteTooltip(self)
	if not Converting() or not self.inviteIndex or not GameTooltip:IsOwned(self) then return end
	local response = C_Calendar.EventGetInviteResponseTime(self.inviteIndex)
	if not response or response.weekday == 0 then return end
	local t = Time.Convert(response)
	local dateLine, timeLine = _G.GameTooltipTextLeft2, _G.GameTooltipTextLeft3
	if dateLine and timeLine then
		dateLine:SetText(FullDate(t))
		timeLine:SetText(GameTime_GetFormattedTime(t.hour, t.minute, true))
		GameTooltip:Show()
	end
end

-- Labels -----------------------------------------------------------------------------------------

local label, prevArrow, nextArrow, createNote

-- A small page arrow, as the spellbook's: dir -1 points left, 1 right. A click steps the zone
-- through Server, Local and Other.
local function Arrow(dir)
	local b = CreateFrame("Button", nil, CalendarFrame)
	b:SetSize(20, 20)
	local base = dir < 0 and "Interface\\Buttons\\UI-SpellbookIcon-PrevPage-" or "Interface\\Buttons\\UI-SpellbookIcon-NextPage-"
	b:SetNormalTexture(base .. "Up")
	b:SetPushedTexture(base .. "Down")
	b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	b:SetScript("OnClick", function() ns.StepMode(dir) end)
	b:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine((dir < 0 and "Previous" or "Next") .. ": " .. ns.ModeName(ns.NextMode(dir)))
		GameTooltip:AddLine("Server time, your PC's time zone, or the other zone picked in the options.", 1, 1, 1, true)
		GameTooltip:Show()
	end)
	b:SetScript("OnLeave", GameTooltip_Hide)
	return b
end

-- "Times: London" between two arrows at the calendar's top left, above the first weekday (the top
-- right is the filter's): the label opens the options, the arrows switch the zone.
local function BuildLabel()
	prevArrow = Arrow(-1)
	if CalendarWeekday1Background then
		prevArrow:SetPoint("BOTTOMLEFT", CalendarWeekday1Background, "TOPLEFT", -2, 2)
	else
		prevArrow:SetPoint("TOPLEFT", 22, -22)
	end
	label = CreateFrame("Button", nil, CalendarFrame)
	label:SetSize(200, 20)
	label:SetPoint("LEFT", prevArrow, "RIGHT", 0, 0)
	nextArrow = Arrow(1)
	nextArrow:SetPoint("LEFT", label, "RIGHT", 0, 0)
	Calendar.prevArrow, Calendar.nextArrow = prevArrow, nextArrow
	label.text = label:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label.text:SetPoint("LEFT")
	label.text:SetJustifyH("LEFT")
	label:SetScript("OnClick", function() ns.Window.Show() end)
	label:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("leCalendarTimeZone")
		GameTooltip:AddLine("The calendar's times are in " .. Time.ZoneName() .. ".", 1, 1, 1, true)
		if Converting() then
			GameTooltip:AddLine("Events sit in their day in this zone, and today follows it too.", 1, 1, 1, true)
			GameTooltip:AddLine("Creating or editing an event uses this zone too.", 1, 1, 1, true)
		end
		GameTooltip:AddLine("Click for the options; the arrows beside it switch the zone.", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	label:SetScript("OnLeave", GameTooltip_Hide)
	Calendar.label = label

	-- By the create/edit window's date: the zone its times are in (Create.lua sets it).
	if CalendarCreateEventFrame and CalendarCreateEventDateLabel then
		createNote = CalendarCreateEventFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		createNote:SetPoint("LEFT", CalendarCreateEventDateLabel, "RIGHT", 6, 0)
		createNote:SetText("(server time)")
	end
	Calendar.createNote = createNote
end

local function UpdateLabels()
	if label then
		label.text:SetText("Times: " .. Time.ShortName())
		label:SetWidth(math.max(60, (label.text:GetStringWidth() or 100) + 4))
		label:SetShown(ns.db.label)
		prevArrow:SetShown(ns.db.label)
		nextArrow:SetShown(ns.db.label)
	end
end

-- The create/edit window's note: "(Local time)", "(London time)" while its pickers are ours,
-- "(server time)" while they're Blizzard's.
function Calendar.UpdateCreateNote(ours)
	if not createNote then return end
	createNote:SetText(ours and ("(" .. Time.ShortName() .. " time)") or "(server time)")
end

-- Hooking ----------------------------------------------------------------------------------------

-- Frames that keep their update function in a field (frame.update) are called through it as well
-- as by name: both get the hook.
local function HookBoth(name, frame, fn)
	hooksecurefunc(name, fn)
	if frame and type(frame.update) == "function" then hooksecurefunc(frame, "update", fn) end
end

-- Once Blizzard_Calendar is loaded (Core.lua calls this).
function Calendar.Hook()
	if Calendar.hooked or not CalendarFrame then return end
	Calendar.hooked = true
	ns.Days.Hook()
	ns.Create.Hook()
	hooksecurefunc("CalendarEventInviteListButton_OnEnter", InviteTooltip)
	HookBoth("CalendarViewEventFrame_Update", CalendarViewEventFrame, ViewEvent)
	HookBoth("CalendarViewHolidayFrame_Update", CalendarViewHolidayFrame, ViewHoliday)
	HookBoth("CalendarViewRaidFrame_Update", CalendarViewRaidFrame, ViewRaid)
	BuildLabel()
	-- Each time it opens, the realm's zone is looked at again (it may have changed offset).
	CalendarFrame:HookScript("OnShow", function()
		Time.Forget()
		UpdateLabels()
	end)
	UpdateLabels()
end

-- After a change of settings: the open calendar drawn again in the new zone, by our own code only
-- (Blizzard's functions are never called from here: what they'd set would carry the addon's taint).
function Calendar.Refresh()
	if not Calendar.hooked then return end
	UpdateLabels()
	if not CalendarFrame:IsShown() then return end
	ns.Days.Update()
	if CalendarViewEventFrame:IsShown() then ViewEvent(true) end
	if CalendarViewHolidayFrame:IsShown() then ViewHoliday(true) end
	if CalendarViewRaidFrame:IsShown() then ViewRaid(true) end
end
