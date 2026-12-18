-- leCalendarTimeZone: events in their day in the chosen zone (step 2 of the plan, ROADMAP.md).
--
-- Blizzard's calendar files each event under its realm day, and every one of its handlers finds
-- an event from the box it's in (the box's day, the button's index). So an event can't simply move
-- to another box. After Blizzard draws the month (CalendarFrame_Update), and only while the
-- calendar is converted, each box's own event buttons are hidden and ours are drawn in their place:
-- the same template and look, sorted into boxes by their date in the chosen zone, and each one
-- remembering where the calendar keeps its event (month offset, realm day, index) to open it,
-- select it or give it its right-click menu. "Today", the day's tooltip, the box's pictures and the
-- list for a day with more events than fit follow the chosen zone too. In server time, nothing here
-- draws and Blizzard's own buttons stay.
--
-- Holidays' ongoing days (the banner across a box, "Ongoing" in the tooltip) still follow the realm
-- day: that's step 4.
--
-- Nothing here writes to Blizzard's calendar state (its tables, its frames' fields, or functions of
-- its that set them): only widgets are shown, hidden and drawn on, and C_Calendar is asked. Creating
-- a guild event ends in C_Calendar.AddEvent, which is restricted to Blizzard's own code: a value an
-- addon wrote on the way there would taint it and the game would block it.
local _, ns = ...
local Time = ns.Time

local Days = {}
ns.Days = Days

local MAX_ROWS = 4           -- CALENDAR_DAYBUTTON_MAX_VISIBLE_EVENTS (local in Blizzard_Calendar.lua)
local MAX_BIG = 2            -- CALENDAR_DAYBUTTON_MAX_VISIBLE_BIGEVENTS: up to two, tall, with AM/PM
local ROW_HEIGHT, ROW_BIG = 12, 24
local MAX_TOOLTIP = 30       -- CALENDAR_DAYBUTTON_MAX_TOOLTIP_EVENTS
local NUM_BOXES = 42
local SHOW_EVENT = 0x02      -- CALENDAR_CONTEXTMENU_FLAG_SHOWEVENT: the event's actions, not the day's
local HOLIDAY_TCOORDS = { 0, 0.7109375, 0, 0.7109375 }

-- Blizzard's own tables for names and colours are local to its file; these match them.
local NAME_FORMAT = {
	RAID_LOCKOUT = "CALENDAR_EVENTNAME_FORMAT_RAID_LOCKOUT",
	RAID_RESET = "CALENDAR_EVENTNAME_FORMAT_RAID_RESET",
}
local TOOLTIP_HOLIDAY_FORMAT = { START = "CALENDAR_EVENTNAME_FORMAT_START", END = "CALENDAR_EVENTNAME_FORMAT_END" }
local MODERATOR_COLOR = { r = 0.54, g = 0.75, b = 1.0 }
local PLAYER_MADE = { PLAYER = true, GUILD_ANNOUNCEMENT = true, GUILD_EVENT = true, COMMUNITY_EVENT = true }
local NO_TIME = { HOLIDAY = true, RAID_LOCKOUT = true, RAID_RESET = true }

local buckets = {}   -- day number (Time.DaysFromCivil) in the chosen zone -> entries, by time
local selected       -- our button that shows the open event
local Pictures       -- a box's pictures (defined with the boxes)
local drawn = false  -- our buttons are on the calendar (not yet undone for server time)
local rowsByBox = {} -- box index -> our buttons
local moreByBox = {} -- box index -> our "more events" arrow
local list           -- the more-events list frame

local function Converting()
	return Time.Mode() ~= "server"
end

local function Format(name, ...)
	local f = name and _G[name]
	if type(f) ~= "string" then f = "%s" end
	return format(f, ...)
end

local function Title(event)
	local title = event.isCustomTitle and event.title or _G[event.title] or event.title or ""
	if event.calendarType == "RAID_LOCKOUT" or event.calendarType == "RAID_RESET" then
		title = ns.Calendar.RaidName(title, event.difficultyName)
	end
	return title
end

local function Color(event, tooltip)
	local t = event.calendarType
	if PLAYER_MADE[t] then
		if event.modStatus == "MODERATOR" or event.modStatus == "CREATOR" then return MODERATOR_COLOR end
		local info = event.inviteStatus and CALENDAR_INVITESTATUS_INFO and CALENDAR_INVITESTATUS_INFO[event.inviteStatus]
		if info and info.color then return info.color end
	elseif tooltip and t == "HOLIDAY" then
		return NORMAL_FONT_COLOR
	elseif t == "SYSTEM" then
		return YELLOW_FONT_COLOR
	elseif NO_TIME[t] then
		return HIGHLIGHT_FONT_COLOR
	end
	return NORMAL_FONT_COLOR
end

-- What a box shows: not a holiday's ongoing days, nor an end Blizzard is told not to show.
local function Shown(event)
	if not event or event.sequenceType == "ONGOING" then return false end
	return not (event.sequenceType == "END" and event.dontDisplayEnd)
end

local function EventTime(event)
	return event.sequenceType == "END" and event.endTime or event.startTime
end

local function ByTime(a, b)
	if a.t.hour ~= b.t.hour then return a.t.hour < b.t.hour end
	if a.t.minute ~= b.t.minute then return a.t.minute < b.t.minute end
	return a.order < b.order
end

-- Every shown event of the three months the calendar holds (the one on view and its neighbours),
-- filed under its date in the chosen zone.
local function Collect()
	wipe(buckets)
	local order = 0
	for offset = -1, 1 do
		local info = C_Calendar.GetMonthInfo(offset)
		for day = 1, info and info.numDays or 0 do
			for index = 1, C_Calendar.GetNumDayEvents(offset, day) do
				local event = C_Calendar.GetDayEvent(offset, day, index)
				if Shown(event) then
					local t = Time.Convert(EventTime(event))
					local key = Time.DaysFromCivil(t.year, t.month, t.monthDay)
					order = order + 1
					local entries = buckets[key]
					if not entries then
						entries = {}
						buckets[key] = entries
					end
					entries[#entries + 1] = { offset = offset, day = day, index = index, event = event, t = t, order = order }
				end
			end
		end
	end
	for _, entries in pairs(buckets) do table.sort(entries, ByTime) end
end

-- A box's date as a day number: the box shows that date in the chosen zone.
local function BoxKey(box)
	if not box.day or not box.monthOffset then return nil end
	local info = C_Calendar.GetMonthInfo(box.monthOffset)
	return info and Time.DaysFromCivil(info.year, info.month, box.day)
end

local function BoxDate(box)
	local key = BoxKey(box)
	if not key then return nil end
	local y, m, d = Time.CivilFromDays(key)
	return { year = y, month = m, monthDay = d, weekday = Time.Weekday(key) }
end

-- Our event buttons -----------------------------------------------------------------------------

local function Box(button)
	return button.box or button:GetParent()
end

-- The calendar's own place for the event: Blizzard's handlers read it from a day button.
local function Source(button)
	local box = Box(button)
	return {
		day = button.src.day,
		monthOffset = button.src.offset,
		LockHighlight = function() box:LockHighlight() end,
		UnlockHighlight = function() box:UnlockHighlight() end,
	}
end

-- Our selection: the button of the open event lit as Blizzard lights its own (the highlight held,
-- the dark band behind it). Blizzard's own selection stays on its hidden button.
local function Select(row)
	if selected and selected ~= row then
		selected:UnlockHighlight()
		if selected.black then selected.black:Hide() end
	end
	selected = row
	if row then
		row:LockHighlight()
		if row.black then row.black:Show() end
	end
end

-- After an event opens or closes, and after each redraw: light the button of the open one.
function Days.Highlight()
	local open = C_Calendar.GetEventIndex()
	local found
	if open and Converting() then
		local rows = {}
		for _, boxRows in pairs(rowsByBox) do
			for _, row in ipairs(boxRows) do rows[#rows + 1] = row end
		end
		for _, row in ipairs(list and list.rows or {}) do rows[#rows + 1] = row end
		for _, row in ipairs(rows) do
			local src = row:IsShown() and row.src
			if src and src.offset == open.offsetMonths and src.day == open.monthDay and src.index == open.eventIndex then
				found = found or row
			end
		end
	end
	Select(found)
end

-- Opens an event where the calendar keeps it. Blizzard shows its window when the game says it's
-- open (CALENDAR_OPEN_EVENT), as for its own buttons.
local function Open(src)
	C_Calendar.OpenEvent(src.offset, src.day, src.index)
end

local function OnClick(self, mouse)
	if not self.src then return end
	if mouse == "RightButton" then
		MenuUtil.CreateContextMenu(self, function(owner, rootDescription)
			GenerateDayContextMenu(owner, rootDescription, SHOW_EVENT, Source(self), self)
		end)
	else
		Select(self)
		Open(self.src)
	end
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
end

local function OnEnter(self)
	local box = Box(self)
	CalendarDayButton_OnEnter(box)
	box:LockHighlight()
end

local function OnLeave(self)
	local box = Box(self)
	GameTooltip:Hide()
	if CalendarFrame.selectedDayButton ~= box then box:UnlockHighlight() end
end

local function MakeRow(name, parent)
	local row = CreateFrame("Button", name, parent, "CalendarDayEventButtonTemplate")
	row.text1, row.text2 = _G[name .. "Text1"], _G[name .. "Text2"]
	row:SetScript("OnClick", OnClick)
	row:SetScript("OnEnter", OnEnter)
	row:SetScript("OnLeave", OnLeave)
	return row
end

-- One event on a row: its name and colour, its time (none for holidays and raids); tall rows put
-- the time under the name, short ones on the right.
local function Fill(row, entry, big)
	local event = entry.event
	row.src = entry
	row.eventIndex = entry.index -- GenerateDayContextMenu reads it
	row:SetHeight(big and ROW_BIG or ROW_HEIGHT)
	local text1, text2 = row.text1, row.text2
	text1:SetText(Format(NAME_FORMAT[event.calendarType], Title(event)))
	local c = Color(event)
	text1:SetTextColor(c.r, c.g, c.b)
	text1:ClearAllPoints()
	if NO_TIME[event.calendarType] then
		text2:Hide()
		text1:SetAllPoints(row)
	else
		text2:SetText(GameTime_GetFormattedTime(entry.t.hour, entry.t.minute, big))
		text2:ClearAllPoints()
		text2:SetPoint(big and "BOTTOMLEFT" or "RIGHT", row, big and "BOTTOMLEFT" or "RIGHT")
		text2:SetJustifyH(big and "LEFT" or "RIGHT")
		text2:Show()
		text1:SetPoint("TOPLEFT", row, "TOPLEFT")
		if not big then text1:SetPoint("BOTTOMRIGHT", text2, "BOTTOMLEFT") end
	end
	row:UnlockHighlight()
	row:Show()
end

-- The boxes ---------------------------------------------------------------------------------------

local function HideOurs(i)
	for _, row in ipairs(rowsByBox[i] or {}) do
		row.src = nil
		row:Hide()
	end
	if moreByBox[i] then moreByBox[i]:Hide() end
end

local function MoreButton(i, box)
	local b = moreByBox[i]
	if b then return b end
	b = CreateFrame("Button", nil, box)
	b:SetSize(15, 11)
	b:SetPoint("TOPRIGHT", -5, -7)
	b:SetNormalTexture("Interface\\Calendar\\MoreArrow")
	local tex = b:GetNormalTexture()
	if tex then tex:SetTexCoord(0, 0.9375, 0, 0.6875) end
	b:RegisterForClicks("LeftButtonUp")
	b:SetScript("OnClick", function() Days.ToggleList(box) end)
	b:SetScript("OnEnter", function()
		CalendarDayButton_OnEnter(box)
		box:LockHighlight()
	end)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
		if CalendarFrame.selectedDayButton ~= box then box:UnlockHighlight() end
	end)
	moreByBox[i] = b
	return b
end

-- One box: Blizzard's buttons hidden, ours drawn from the box's date in the chosen zone.
local function DrawBox(i)
	local box = _G["CalendarDayButton" .. i]
	if not box then return end
	local name = box:GetName()
	for j = 1, MAX_ROWS do
		local theirs = _G[name .. "EventButton" .. j]
		if theirs then theirs:Hide() end
	end
	local theirMore = _G[name .. "MoreEventsButton"]
	if theirMore then theirMore:Hide() end

	local entries = buckets[BoxKey(box) or false] or {}
	local n = #entries
	local big = n <= MAX_BIG
	local rows = rowsByBox[i]
	if not rows then
		rows = {}
		rowsByBox[i] = rows
	end
	local shown = math.min(n, MAX_ROWS)
	local previous
	for j = 1, MAX_ROWS do
		local row = rows[j]
		if j <= shown then
			if not row then
				row = MakeRow("leCalendarTimeZoneDay" .. i .. "Event" .. j, box)
				rows[j] = row
			end
			Fill(row, entries[j], big)
			-- As Blizzard's: the latest at the bottom of the box, each earlier one above it.
			row:ClearAllPoints()
			row:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 4, 3)
			if previous then previous:SetPoint("BOTTOMLEFT", row, "TOPLEFT", 0, 3) end
			previous = row
		elseif row then
			row.src = nil
			row:Hide()
		end
	end
	if n > MAX_ROWS then MoreButton(i, box):Show() elseif moreByBox[i] then moreByBox[i]:Hide() end

	Pictures(box, shown > 0 and rows[1] or nil, entries[1] and entries[1].event, entries)
	return rows, shown
end

-- Server time again: Blizzard's own buttons back as it drew them (it keeps their event index), and
-- its pictures and today.
local function Restore(i)
	HideOurs(i)
	local box = _G["CalendarDayButton" .. i]
	if not box then return end
	local name = box:GetName()
	for j = 1, MAX_ROWS do
		local theirs = _G[name .. "EventButton" .. j]
		if theirs then theirs:SetShown(theirs.eventIndex ~= nil) end
	end
	local theirMore = _G[name .. "MoreEventsButton"]
	if theirMore then theirMore:SetShown((box.numViewableEvents or 0) > MAX_ROWS) end
	local first = box.firstEventButton
	local event = first and first.eventIndex and box.day and C_Calendar.GetDayEvent(box.monthOffset, box.day, first.eventIndex)
	local entries = {}
	for index = 1, box.day and C_Calendar.GetNumDayEvents(box.monthOffset, box.day) or 0 do
		local e = C_Calendar.GetDayEvent(box.monthOffset, box.day, index)
		if Shown(e) then entries[#entries + 1] = { event = e } end
	end
	Pictures(box, first, event, entries)
end

-- A box's pictures: the event background behind its first button, that event's icon, and the
-- pending-invite mark.
function Pictures(box, first, event, entries)
	local name = box:GetName()
	local background = _G[name .. "EventBackgroundTexture"]
	local icon = _G[name .. "EventTexture"]
	if first and background then
		background:SetPoint("TOP", first, "TOP", 0, 40)
		background:SetPoint("BOTTOM", box, "BOTTOM")
		background:Show()
	elseif background then
		background:Hide()
	end
	if icon then
		if first and event and event.iconTexture then
			icon:SetTexture(event.iconTexture)
			if event.calendarType == "HOLIDAY" then
				icon:SetTexCoord(HOLIDAY_TCOORDS[1], HOLIDAY_TCOORDS[2], HOLIDAY_TCOORDS[3], HOLIDAY_TCOORDS[4])
			else
				icon:SetTexCoord(0, 1, 0, 1)
			end
			icon:Show()
		else
			icon:Hide()
		end
	end
	local pending = _G[name .. "PendingInviteTexture"]
	if pending then
		local any = false
		for _, e in ipairs(entries) do
			if e.event.inviteStatus == Enum.CalendarStatus.Invited then any = true end
		end
		pending:SetShown(any)
	end
end

-- The box showing a date (a day number), if the month on view has one.
local function BoxFor(key)
	for i = 1, NUM_BOXES do
		local box = _G["CalendarDayButton" .. i]
		if box and BoxKey(box) == key then return box end
	end
end

local function MoveToday(t)
	local box = BoxFor(Time.DaysFromCivil(t.year, t.month, t.monthDay))
	if CalendarTodayFrame then CalendarTodayFrame:Hide() end
	if box then CalendarFrame_SetToday(box) end -- moves and shows the today frame; sets nothing else
end

-- After Blizzard draws the month (and after a change of settings): every box from the chosen zone,
-- today in that zone, and the open event's button lit. In server time, Blizzard's drawing back.
function Days.Update()
	if not Converting() then
		-- Blizzard's own drawing stands; ours is undone once, after switching to server time.
		if drawn then
			for i = 1, NUM_BOXES do Restore(i) end
			if list then list:Hide() end
			Select(nil)
			MoveToday(C_DateAndTime.GetCurrentCalendarTime())
			drawn = false
		end
		return
	end
	drawn = true
	Collect()
	for i = 1, NUM_BOXES do DrawBox(i) end
	MoveToday(Time.FromUTC(GetServerTime()))
	if list and list:IsShown() then Days.FillList(list.box) end
	Days.Highlight()
end

-- A click on a box outside our buttons: Blizzard has selected the day and opened the first event
-- it filed under that realm day. When the box shows events of its own here, the first of those
-- opens instead.
local function BoxClicked(box, mouse)
	if mouse ~= "LeftButton" or not Converting() then return end
	for i = 1, NUM_BOXES do
		if _G["CalendarDayButton" .. i] == box then
			local first = rowsByBox[i] and rowsByBox[i][1]
			if first and first:IsShown() and first.src then
				Select(first)
				Open(first.src)
			end
			return
		end
	end
end

-- The day's tooltip ------------------------------------------------------------------------------

-- What Blizzard writes under a player-made event: who invited you, or your sign-up.
local function StatusLine(event)
	local t = event.calendarType
	if UnitIsUnit("player", event.invitedBy) then
		if t == "GUILD_ANNOUNCEMENT" then return CALENDAR_ANNOUNCEMENT_CREATEDBY_YOURSELF end
		if t == "GUILD_EVENT" then return CALENDAR_GUILDEVENT_INVITEDBY_YOURSELF end
		if t == "COMMUNITY_EVENT" then return CALENDAR_COMMUNITYEVENT_INVITEDBY_YOURSELF end
		return CALENDAR_EVENT_INVITEDBY_YOURSELF
	end
	if (t == "GUILD_EVENT" or t == "COMMUNITY_EVENT") and event.inviteType == Enum.CalendarInviteType.Signup then
		local info = CalendarUtil.GetCalendarInviteStatusInfo(event.inviteStatus)
		local status = info and info.name or ""
		if event.inviteStatus == Enum.CalendarStatus.NotSignedup or event.inviteStatus == Enum.CalendarStatus.Signedup then
			return status
		end
		return format(CALENDAR_SIGNEDUP_FOR_GUILDEVENT_WITH_STATUS, status)
	end
	if t == "GUILD_ANNOUNCEMENT" then return format(CALENDAR_ANNOUNCEMENT_CREATEDBY_PLAYER, event.invitedBy or "") end
	return format(CALENDAR_EVENT_INVITEDBY_PLAYER, event.invitedBy or "")
end

-- After Blizzard's tooltip over a box (of the realm day): written again for the box's date in the
-- chosen zone. Holidays' ongoing days still come from the realm day (step 4).
local function Tooltip(box)
	if not Converting() or not box.day then return end
	local date = BoxDate(box)
	local entries = buckets[BoxKey(box)] or {}
	local ongoing = {}
	for i = 1, C_Calendar.GetNumDayEvents(box.monthOffset, box.day) do
		local event = C_Calendar.GetDayEvent(box.monthOffset, box.day, i)
		if event and event.sequenceType == "ONGOING" then ongoing[#ongoing + 1] = event end
	end
	if #entries + #ongoing == 0 then
		if GameTooltip:IsOwned(box) then GameTooltip:Hide() end
		return
	end
	GameTooltip:SetOwner(box, "ANCHOR_RIGHT")
	GameTooltip:ClearLines()
	local hi = HIGHLIGHT_FONT_COLOR
	GameTooltip:AddLine(format(FULLDATE, CALENDAR_WEEKDAY_NAMES[date.weekday], CALENDAR_FULLDATE_MONTH_NAMES[date.month],
		date.monthDay, date.year, date.month), hi.r, hi.g, hi.b)
	local n = 0
	for _, entry in ipairs(entries) do
		if n >= MAX_TOOLTIP then break end
		n = n + 1
		local event = entry.event
		local name = Title(event)
		if event.calendarType == "HOLIDAY" then
			name = Format(TOOLTIP_HOLIDAY_FORMAT[event.sequenceType], name)
		else
			name = Format(NAME_FORMAT[event.calendarType], name)
		end
		local c = Color(event, true)
		GameTooltip:AddLine(" ")
		GameTooltip:AddDoubleLine(name, GameTime_GetFormattedTime(entry.t.hour, entry.t.minute, true), c.r, c.g, c.b, hi.r, hi.g, hi.b, 1)
		if PLAYER_MADE[event.calendarType] then
			local nc = NORMAL_FONT_COLOR
			GameTooltip:AddLine(StatusLine(event), nc.r, nc.g, nc.b)
		end
	end
	if #ongoing > 0 then
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(CALENDAR_TOOLTIP_ONGOING, hi.r, hi.g, hi.b)
		for _, event in ipairs(ongoing) do
			local s, e = Time.Convert(event.startTime), Time.Convert(event.endTime)
			local c = Color(event, true)
			GameTooltip:AddDoubleLine(Title(event), format(CALENDAR_TOOLTIP_DATE_RANGE, FormatShortDate(s.monthDay, s.month),
				FormatShortDate(e.monthDay, e.month)), c.r, c.g, c.b, hi.r, hi.g, hi.b, 1)
		end
	end
	GameTooltip:Show()
end

-- The more-events list ----------------------------------------------------------------------------

local function BuildList()
	list = CreateFrame("Frame", "leCalendarTimeZoneList", CalendarFrame, "BackdropTemplate")
	list:SetFrameStrata("DIALOG")
	list:SetWidth(200)
	list:SetBackdrop({
		bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true, tileSize = 16, edgeSize = 16,
		insets = { left = 4, right = 4, top = 4, bottom = 4 },
	})
	list:SetBackdropColor(0, 0, 0, 0.9)
	list:EnableMouse(true)
	list.title = list:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	list.title:SetPoint("TOPLEFT", 10, -10)
	list.title:SetPoint("TOPRIGHT", -28, -10)
	list.title:SetJustifyH("LEFT")
	local close = CreateFrame("Button", nil, list, "UIPanelCloseButton")
	close:SetPoint("TOPRIGHT", 0, 0)
	list.rows = {}
	list:Hide()
end

-- The list beside a box: every event of the box's date, a row each, as in the box.
function Days.FillList(box)
	if not list then BuildList() end
	list.box = box
	local date = BoxDate(box)
	list.title:SetText(date and FormatShortDate(date.monthDay, date.month) or "")
	local entries = buckets[BoxKey(box)] or {}
	for j, entry in ipairs(entries) do
		local row = list.rows[j]
		if not row then
			row = MakeRow("leCalendarTimeZoneListRow" .. j, list)
			row:SetWidth(176)
			list.rows[j] = row
		end
		row.box = box
		Fill(row, entry, true)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", 12, -30 - (j - 1) * (ROW_BIG + 4))
	end
	for j = #entries + 1, #list.rows do
		list.rows[j].src = nil
		list.rows[j]:Hide()
	end
	list:SetHeight(40 + #entries * (ROW_BIG + 4))
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", box, "TOPRIGHT", 0, 0)
end

function Days.ToggleList(box)
	if list and list:IsShown() and list.box == box then
		list:Hide()
		return
	end
	Days.FillList(box)
	list:Show()
end

-- Hooking -----------------------------------------------------------------------------------------

function Days.Hook()
	hooksecurefunc("CalendarFrame_Update", Days.Update)
	hooksecurefunc("CalendarDayButton_OnEnter", Tooltip)
	for i = 1, NUM_BOXES do
		local box = _G["CalendarDayButton" .. i]
		if box then box:HookScript("OnClick", BoxClicked) end
	end
	local events = CreateFrame("Frame")
	events:RegisterEvent("CALENDAR_OPEN_EVENT")
	events:RegisterEvent("CALENDAR_CLOSE_EVENT")
	events:SetScript("OnEvent", function() Days.Highlight() end)
end

-- For the tests: what a box shows (our buttons, in order) and the list frame.
function Days.Rows(i)
	local out = {}
	for _, row in ipairs(rowsByBox[i] or {}) do
		if row:IsShown() then out[#out + 1] = row end
	end
	return out
end

function Days.List()
	return list
end
