-- leCalendarTimeZone: creating and editing events in the chosen zone (step 3 of the plan).
--
-- Blizzard's create/edit window picks an hour and minute (and AM/PM) in realm time, and stores the
-- date and time in the game's event as they're picked (C_Calendar.EventSetDate, EventSetTime). Its
-- Create or Update button only saves what's stored (C_Calendar.AddEvent, UpdateEvent: restricted
-- to Blizzard's code). So while the window is ours, Blizzard's time pickers are hidden and ours sit
-- in their place, in the chosen zone, and each pick stores the realm date and time it comes to.
-- The button is left alone and saves it, untainted: nothing here writes Blizzard's state.
--
-- The window is ours when it opens while the calendar is converted, and stays ours until it closes
-- (a zone switched while it's open converts what's picked, even to server time). Opened in server
-- time, it's Blizzard's own.
local _, ns = ...
local Time = ns.Time

local Create = {}
ns.Create = Create

local form      -- what's picked, in the chosen zone: { year, month, monthDay, hour, minute }; nil: Blizzard's
local pickers   -- our hour, minute and AM/PM dropdowns

local function Military()
	return GetCVarBool("timeMgrUseMilitaryTime")
end

-- Stores the picked date and time in the game's event, as the realm's.
local function Store()
	if not form then return end
	local r = Time.ToRealm(form)
	C_Calendar.EventSetDate(r.month, r.monthDay, r.year)
	C_Calendar.EventSetTime(r.hour, r.minute)
end

-- The window's date line, in the chosen zone, and the note naming the zone.
local function ShowDate()
	if not form then return end
	local days = Time.DaysFromCivil(form.year, form.month, form.monthDay)
	CalendarCreateEventDateLabel:SetText(format(FULLDATE, CALENDAR_WEEKDAY_NAMES[Time.Weekday(days)],
		CALENDAR_FULLDATE_MONTH_NAMES[form.month], form.monthDay, form.year, form.month))
end

local function Pick(hour, minute)
	form.hour, form.minute = hour, minute
	Store()
	CalendarCreateEventCreateButton_Update() -- enables Update when the event changed; sets nothing
end

local function BuildPickers()
	local frame = CalendarCreateEventFrame
	pickers = {}
	local function Dropdown(anchor, width)
		local d = CreateFrame("DropdownButton", nil, frame, "WowStyle1DropdownTemplate")
		d:SetWidth(width)
		d:SetPoint("TOPLEFT", anchor, "TOPLEFT")
		return d
	end
	pickers.hour = Dropdown(frame.HourDropdown, 52)
	pickers.minute = Dropdown(frame.MinuteDropdown, 52)
	pickers.ampm = Dropdown(frame.AMPMDropdown, 57)
	pickers.hour:SetupMenu(function(_, root)
		if Military() then
			for h = 0, 23 do
				root:CreateRadio(format(TIMEMANAGER_24HOUR or "%02d", h), function() return form and form.hour == h end,
					function() Pick(h, form.minute) end, h)
			end
		else
			for h = 1, 12 do
				root:CreateRadio(tostring(h), function() return form and (form.hour % 12 == h % 12) end,
					function() Pick(h % 12 + (form.hour >= 12 and 12 or 0), form.minute) end, h)
			end
		end
	end)
	pickers.minute:SetupMenu(function(_, root)
		for m = 0, 55, 5 do
			root:CreateRadio(format(TIMEMANAGER_MINUTE or "%02d", m), function() return form and form.minute == m end,
				function() Pick(form.hour, m) end, m)
		end
	end)
	pickers.ampm:SetupMenu(function(_, root)
		root:CreateRadio(TIMEMANAGER_AM or "AM", function() return form and form.hour < 12 end,
			function() Pick(form.hour % 12, form.minute) end, true)
		root:CreateRadio(TIMEMANAGER_PM or "PM", function() return form and form.hour >= 12 end,
			function() Pick(form.hour % 12 + 12, form.minute) end, false)
	end)
end

-- Whose pickers show: ours (with what's picked) while the window is ours, else Blizzard's.
local function ShowPickers()
	local frame = CalendarCreateEventFrame
	local ours = form ~= nil
	if ours and not pickers then BuildPickers() end
	frame.HourDropdown:SetShown(not ours)
	frame.MinuteDropdown:SetShown(not ours)
	frame.AMPMDropdown:SetShown(not ours and not Military())
	if pickers then
		pickers.hour:SetShown(ours)
		pickers.minute:SetShown(ours)
		pickers.ampm:SetShown(ours and not Military())
		if ours then
			pickers.hour:GenerateMenu()
			pickers.minute:GenerateMenu()
			pickers.ampm:GenerateMenu()
		end
	end
	ns.Calendar.UpdateCreateNote(ours)
end

-- After Blizzard fills the window (opening it, or the event changing): what's picked, from the
-- day clicked (creating: the box's date is the chosen zone's date) or the event (editing).
local function Filled()
	local frame = CalendarCreateEventFrame
	if not form and Time.Mode() == "server" then
		ShowPickers()
		return
	end
	if frame.mode == "create" then
		local box = frame.dayButton
		local info = box and C_Calendar.GetMonthInfo(box.monthOffset)
		if not info then return end
		-- Blizzard's own default time (12:00 AM), in the chosen zone.
		local hour = frame.selectedHour or 0
		if not CalendarFrame.militaryTime then hour = GameTime_ComputeMilitaryTime(hour, frame.selectedAM) end
		form = { year = info.year, month = info.month, monthDay = box.day, hour = hour, minute = frame.selectedMinute or 0 }
		Store()
	elseif frame.mode == "edit" then
		local event = C_Calendar.GetEventInfo()
		if not event or not event.time then return end
		local t = Time.Convert(event.time)
		form = { year = t.year, month = t.month, monthDay = t.monthDay, hour = t.hour, minute = t.minute }
	else
		return
	end
	ShowDate()
	ShowPickers()
end

-- Blizzard stores its own (realm) time when it fills the window: ours is stored again after it.
local function BlizzardStored()
	if form and CalendarCreateEventFrame:IsShown() then Store() end
end

-- Blizzard shows its pickers when the clock's format changes: ours stay instead.
local function PickersShown()
	if form then ShowPickers() end
end

-- A zone switched while the window is open: what's picked keeps its moment, shown in the new zone.
function Create.Refresh(oldUTC)
	if not form or not CalendarCreateEventFrame:IsShown() then return end
	if oldUTC then
		local t = Time.FromUTC(oldUTC)
		form = { year = t.year, month = t.month, monthDay = t.monthDay, hour = t.hour, minute = t.minute }
	end
	Store()
	ShowDate()
	ShowPickers()
end

-- The moment picked now (kept across a zone switch: ns.Set asks before the change).
function Create.Moment()
	if form and CalendarCreateEventFrame:IsShown() then return Time.ToUTC(form) end
end

function Create.Hook()
	local frame = CalendarCreateEventFrame
	hooksecurefunc("CalendarCreateEventFrame_Update", Filled)
	if type(frame.update) == "function" then hooksecurefunc(frame, "update", Filled) end
	hooksecurefunc("CalendarCreateEvent_SetEventTime", BlizzardStored)
	hooksecurefunc("CalendarCreateEvent_UpdateEventTime", PickersShown)
	hooksecurefunc("CalendarCreateEvent_UpdateTimeFormat", PickersShown)
	frame:HookScript("OnHide", function()
		form = nil
		ShowPickers()
	end)
end

-- For the tests.
function Create.Form()
	return form
end

function Create.Pickers()
	return pickers
end
