-- leCalendarTimeZone: Blizzard's calendar, in the chosen zone. Blizzard_Calendar draws every time
-- with GameTime_GetFormattedTime from the realm's date and time. Each place that does is hooked
-- (hooksecurefunc: Blizzard's code runs first, untouched) and its text written again, converted.
-- GameTime_GetFormattedTime itself is left alone: the minimap clock shares it.
--
-- Step 1 of the plan (ROADMAP.md): events still sit in their server day. A time that falls on
-- another day in the chosen zone says so: "+1" in the day's box, the weekday elsewhere.
local _, ns = ...
local Time = ns.Time

local Calendar = {}
ns.Calendar = Calendar

local MAX_EVENT_BUTTONS = 4  -- CALENDAR_DAYBUTTON_MAX_VISIBLE_EVENTS (local in Blizzard_Calendar.lua)
local MAX_BIG_EVENTS = 2     -- CALENDAR_DAYBUTTON_MAX_VISIBLE_BIGEVENTS: up to two, they show AM/PM

-- Calendar types that show no time in a day's box or the event list.
local NO_TIME = { HOLIDAY = true, RAID_LOCKOUT = true, RAID_RESET = true }

local function Converting()
	return Time.Mode() ~= "server"
end

-- A realm time, converted, as the calendar writes times. When it lands on another day: with
-- `short`, "+1" or "-1" (a day's box has no room); else the weekday, "(Saturday)".
function Calendar.TimeText(ct, wantAMPM, short)
	local t, shift = Time.Convert(ct)
	local text = GameTime_GetFormattedTime(t.hour, t.minute, wantAMPM)
	if shift ~= 0 then
		if short then
			text = text .. (" %+d"):format(shift)
		else
			text = text .. " (" .. (CALENDAR_WEEKDAY_NAMES[t.weekday] or "?") .. ")"
		end
	end
	return text
end

-- A realm date, converted, as FULLDATE writes it: "Saturday, December 19, 2026".
local function FullDate(t)
	return format(FULLDATE, CALENDAR_WEEKDAY_NAMES[t.weekday], CALENDAR_FULLDATE_MONTH_NAMES[t.month], t.monthDay, t.year, t.month)
end

-- The time an event's entry shows: its end on the day it ends, else its start.
local function EventTime(event)
	return event.sequenceType == "END" and event.endTime or event.startTime
end

-- The day boxes ----------------------------------------------------------------------------------

-- After Blizzard fills a day's box: each event button's time, again. The buttons keep the index
-- of their event (eventIndex); holidays and raid lockouts show no time.
local function DayEvents(index, day, monthOffset)
	if not Converting() then return end
	local dayButton = _G["CalendarDayButton" .. index]
	if not dayButton then return end
	local big = (dayButton.numViewableEvents or 0) <= MAX_BIG_EVENTS
	for i = 1, MAX_EVENT_BUTTONS do
		local name = "CalendarDayButton" .. index .. "EventButton" .. i
		local button = _G[name]
		if button and button:IsShown() and button.eventIndex then
			local event = C_Calendar.GetDayEvent(monthOffset, day, button.eventIndex)
			local text2 = _G[name .. "Text2"]
			if event and text2 and not NO_TIME[event.calendarType] then
				text2:SetText(Calendar.TimeText(EventTime(event), big, true))
			end
		end
	end
end

-- The tooltip over a day: one line per event, its time on the right. Blizzard sorts the events by
-- time (ongoing ones last); the right-hand texts, in order, are theirs.
local function SortEvents(a, b)
	if (a.sequenceType == "ONGOING") ~= (b.sequenceType == "ONGOING") then
		return a.sequenceType ~= "ONGOING"
	elseif a.sequenceType == "ONGOING" and a.sequenceIndex ~= b.sequenceIndex then
		return a.sequenceIndex > b.sequenceIndex
	end
	if a.startTime.hour ~= b.startTime.hour then
		return a.startTime.hour < b.startTime.hour
	end
	return a.startTime.minute < b.startTime.minute
end

local function DayTooltip(self)
	if not Converting() or not self.day or not GameTooltip:IsOwned(self) then return end
	local events = {}
	for i = 1, C_Calendar.GetNumDayEvents(self.monthOffset, self.day) do
		local event = C_Calendar.GetDayEvent(self.monthOffset, self.day, i)
		if event then events[#events + 1] = event end
	end
	table.sort(events, SortEvents)
	local n = 0
	for line = 1, GameTooltip:NumLines() do
		local right = _G["GameTooltipTextRight" .. line]
		local text = right and right:IsShown() and right:GetText()
		if text and text ~= "" then
			n = n + 1
			local event = events[n]
			if not event then break end
			if event.sequenceType == "ONGOING" then
				local s, e = Time.Convert(event.startTime), Time.Convert(event.endTime)
				right:SetText(format(CALENDAR_TOOLTIP_DATE_RANGE, FormatShortDate(s.monthDay, s.month), FormatShortDate(e.monthDay, e.month)))
			else
				right:SetText(Calendar.TimeText(EventTime(event), true))
			end
		end
	end
	GameTooltip:Show() -- fits the tooltip to the new texts
end

-- The "more events" list for a day with more than its box can show.
local function PickerButton(button, elementData)
	if not Converting() then return end
	local dayButton = CalendarEventPickerFrame and CalendarEventPickerFrame.dayButton
	if not dayButton or not elementData then return end
	local event = C_Calendar.GetDayEvent(dayButton.monthOffset, dayButton.day, elementData.index)
	if event and button.Time and not NO_TIME[event.calendarType] then
		button.Time:SetText(Calendar.TimeText(EventTime(event), true))
	end
end

-- The event windows ------------------------------------------------------------------------------

-- A guild or player event: its date and time.
local function ViewEvent()
	if not Converting() then return end
	local info = C_Calendar.GetEventInfo()
	if not info or not info.time then return end
	local t = Time.Convert(info.time)
	CalendarViewEventDateLabel:SetText(FullDate(t))
	CalendarViewEventTimeLabel:SetText(GameTime_GetFormattedTime(t.hour, t.minute, true))
end

-- A holiday: "Begins: date time, Ends: date time" under its description.
local function ViewHoliday()
	if not Converting() then return end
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
local function RaidName(name, difficultyName)
	name = name or ""
	if difficultyName and difficultyName ~= "" then name = format(DUNGEON_NAME_WITH_DIFFICULTY, name, difficultyName) end
	return NORMAL_FONT_COLOR_CODE .. name .. FONT_COLOR_CODE_CLOSE
end

-- A raid lockout or reset: when it ends or resets.
local function ViewRaid()
	if not Converting() then return end
	local index = C_Calendar.GetEventIndex()
	local info = index and C_Calendar.GetRaidInfo(index.offsetMonths, index.monthDay, index.eventIndex)
	if not info or not info.time then return end
	local text = info.calendarType == "RAID_LOCKOUT" and CALENDAR_RAID_LOCKOUT_DESCRIPTION
		or info.calendarType == "RAID_RESET" and CALENDAR_RAID_RESET_DESCRIPTION
	if not text then return end
	local name = RaidName(info.name, info.difficultyName)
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

local label, createNote

-- "Times: London" by the calendar's filter button; a click opens the options.
local function BuildLabel()
	label = CreateFrame("Button", nil, CalendarFrame)
	label:SetSize(200, 20)
	local anchor = CalendarFrame.FilterButton
	if anchor then
		label:SetPoint("RIGHT", anchor, "LEFT", -8, 0)
	else
		label:SetPoint("TOPRIGHT", -130, -22)
	end
	label.text = label:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	label.text:SetPoint("RIGHT")
	label.text:SetJustifyH("RIGHT")
	label:SetScript("OnClick", function() ns.Window.Show() end)
	label:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("leCalendarTimeZone")
		GameTooltip:AddLine("The calendar's times are in " .. Time.ZoneName() .. ".", 1, 1, 1, true)
		if Converting() then
			GameTooltip:AddLine("Events still sit in their server day for now; a time on another day says so (+1, or the weekday).", 1, 1, 1, true)
			GameTooltip:AddLine("Creating or editing an event uses server time.", 1, 1, 1, true)
		end
		GameTooltip:AddLine("Click for the options.", 0.7, 0.7, 0.7)
		GameTooltip:Show()
	end)
	label:SetScript("OnLeave", GameTooltip_Hide)
	Calendar.label = label

	-- Creating or editing an event stays in server time (a later step): say so by its date.
	if CalendarCreateEventFrame and CalendarCreateEventDateLabel then
		createNote = CalendarCreateEventFrame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
		createNote:SetPoint("LEFT", CalendarCreateEventDateLabel, "RIGHT", 6, 0)
		createNote:SetText("(server time)")
	end
end

local function UpdateLabels()
	if label then
		label.text:SetText("Times: " .. Time.ShortName())
		label:SetWidth(math.max(60, (label.text:GetStringWidth() or 100) + 4))
		label:SetShown(ns.db.label)
	end
	if createNote then createNote:SetShown(Converting()) end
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
	hooksecurefunc("CalendarFrame_UpdateDayEvents", DayEvents)
	hooksecurefunc("CalendarDayButton_OnEnter", DayTooltip)
	hooksecurefunc("CalendarEventPickerFrame_InitButton", PickerButton)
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

-- After a change of settings: the open calendar drawn again, and the event window it shows.
function Calendar.Refresh()
	if not Calendar.hooked then return end
	UpdateLabels()
	if not CalendarFrame:IsShown() then return end
	CalendarFrame_Update()
	local frame = CalendarFrame.eventFrame
	if frame and frame ~= CalendarCreateEventFrame and frame:IsShown() and frame.update then frame.update() end
end
