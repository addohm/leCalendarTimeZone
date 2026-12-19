-- leCalendarTimeZone's scenarios, run by run_tests.py after the addon has loaded and ADDON_LOADED
-- and PLAYER_LOGIN have fired. ns is the addon's namespace, WM the fake client (wowmock.lua): now
-- is Thursday 17 December 2026, 18:30 UTC; the realm keeps Pacific time (PST, UTC-8).
local function check(cond, msg) if not cond then error(msg, 2) end end
local function eq(got, want, what)
	if got ~= want then error(what .. ": got " .. tostring(got) .. ", want " .. tostring(want), 2) end
end
local T = ns.Time
local CT = WM.CT

-- Settings: account-wide, every default filled in.
check(ns.db == leCalendarTimeZoneDB, "ns.db is leCalendarTimeZoneDB")
eq(ns.db.mode, "local", "the default mode")
eq(ns.db.version, ns.DEFAULTS.version, "the settings carry the layout version")
local kept = ns.CopyDefaults({ mode = "server" }, ns.DEFAULTS)
eq(kept.mode, "server", "filling in defaults keeps what the player set")
check(WM.Printed("leCalendarTimeZone.*v" .. WM.version:gsub("%-", "%%-") .. " loaded"), "the login line shows the version")
ns.build = "abc1234"
check(ns.Version(true):find("build abc1234"), "the version for chat carries the build")
check(not ns.Version():find("build"), "the version for a window doesn't")

-- Dates as day numbers.
eq(T.DaysFromCivil(1970, 1, 1), 0, "day 0")
eq(T.DaysFromCivil(2026, 12, 17), 20804, "17 December 2026")
for _, d in ipairs({ { 2024, 2, 29 }, { 2026, 12, 31 }, { 2027, 1, 1 }, { 2000, 3, 1 }, { 2040, 12, 31 } }) do
	local y, m, day = T.CivilFromDays(T.DaysFromCivil(d[1], d[2], d[3]))
	check(y == d[1] and m == d[2] and day == d[3], "a date there and back: " .. table.concat(d, "-"))
end
eq(T.Weekday(T.DaysFromCivil(2026, 12, 17)), 5, "17 December 2026 is a Thursday")
eq(T.Weekday(T.DaysFromCivil(2026, 12, 19)), 7, "19 December 2026 is a Saturday")

-- Zones and their daylight saving.
local summer = T.Seconds(2026, 7, 1, 12, 0)
eq(T.ZoneOffset(T.Zone("pacific"), summer), -7 * 3600, "Pacific in July: PDT")
eq(T.ZoneOffset(T.Zone("pacific"), WM.now), -8 * 3600, "Pacific in December: PST")
eq(T.ZoneOffset(T.Zone("uk"), summer), 3600, "London in July: BST")
eq(T.ZoneOffset(T.Zone("sydney"), WM.now), 11 * 3600, "Sydney in December: AEDT")
eq(T.ZoneOffset(T.Zone("china"), summer), 8 * 3600, "China: no daylight saving")
eq(T.FormatOffset(-8 * 3600), "UTC-8", "an offset written out")
eq(T.FormatOffset(5.5 * 3600), "UTC+5:30", "a half-hour offset")

-- The realm: its offset now, and the zone it keeps, guessed from the region.
eq(T.RealmOffsetNow(), -8 * 3600, "the realm's offset now")
eq(T.RealmZone().key, "pacific", "a US realm at UTC-8 in December keeps Pacific time")
WM.region, WM.realmOffset = 3, 0
T.Forget()
eq(T.RealmZone().key, "uk", "a European realm at UTC+0 keeps London's")
WM.region, WM.realmOffset = 3, -8 * 3600
T.Forget()
eq(T.RealmZone().key, "pacific", "no zone of its region fits: any zone that does")
WM.region = 1
T.Forget()
ns.db.serverZone = "eastern"
eq(T.RealmZone().key, "eastern", "the server's zone picked in the options wins")
ns.db.serverZone = "auto"

-- Converting: Friday 18 December, 7 PM on the server (03:00 UTC on Saturday).
local friday = CT(2026, 12, 18, 19, 0)
eq(friday.weekday, 6, "the mock's weekday")
ns.db.mode = "server"
local t, shift = T.Convert(friday)
check(t == friday and shift == 0, "server time: unchanged")
ns.db.mode, ns.db.zone = "other", "uk"
t, shift = T.Convert(friday)
check(t.year == 2026 and t.month == 12 and t.monthDay == 19 and t.hour == 3 and t.minute == 0, "London: 3 AM")
eq(t.weekday, 7, "London: Saturday")
eq(shift, 1, "London: the day after")
ns.db.zone = "eastern"
t, shift = T.Convert(friday)
check(t.monthDay == 18 and t.hour == 22 and shift == 0, "Florida: 10 PM the same day")
ns.db.zone = "sydney"
t, shift = T.Convert(CT(2026, 12, 18, 9, 30))
check(t.monthDay == 19 and t.hour == 4 and t.minute == 30 and shift == 1, "Sydney: 4:30 AM the day after")
ns.db.mode = "local"
WM.localOffset = 8 * 3600 -- a PC in Chengdu
t, shift = T.Convert(friday)
check(t.monthDay == 19 and t.hour == 11 and shift == 1, "the PC's zone (Chengdu): 11 AM Saturday")
WM.localOffset = 0
-- A date after the US's spring change (14 March 2027) and before the UK's (28 March): the realm is
-- on PDT (UTC-7) then, though it's on PST now. 7 PM PDT is 02:00 UTC, still GMT in London.
ns.db.mode, ns.db.zone = "other", "uk"
t, shift = T.Convert(CT(2027, 3, 20, 19, 0))
check(t.monthDay == 21 and t.hour == 2 and shift == 1, "across the US change: 2 AM in London, not 3")
-- The other way: 1 AM on the server early in the day lands on the day before in Hawaii.
ns.db.zone = "hawaii"
t, shift = T.Convert(CT(2026, 12, 18, 1, 0))
check(t.monthDay == 17 and t.hour == 23 and shift == -1, "Hawaii: 11 PM the day before")
eq(T.ShortName(), "Honolulu", "the short name of a zone")
ns.db.zone = "utc"
eq(T.ShortName(), "UTC", "a zone's short name without a city")
ns.db.zone = "nowhere"
eq(T.Mode(), "server", "an unknown zone falls back to server time")
ns.db.mode, ns.db.zone = "other", "uk"

-- Blizzard's calendar: loaded later (when first opened), then hooked. December 2026 is on view;
-- box n shows December n-2 (boxes 1-2 are 29-30 November, 34-42 January). Realm on Pacific time.
check(not ns.Calendar.hooked, "nothing hooked before the calendar loads")
local HOLIDAY_ONGOING = { title = "Winter Veil", isCustomTitle = true, calendarType = "HOLIDAY", sequenceType = "ONGOING",
	startTime = CT(2026, 12, 15, 6, 0), endTime = CT(2027, 1, 2, 6, 0), modStatus = "", inviteStatus = 0 }
WM.days[18] = { WM.Event("Raid", friday, { iconTexture = 7 }) }                       -- 7 PM Friday: 3 AM Saturday in London
WM.days[19] = { HOLIDAY_ONGOING }
WM.days[20] = {
	{ title = "Feast", isCustomTitle = true, calendarType = "HOLIDAY", sequenceType = "START", startTime = CT(2026, 12, 20, 10, 0),
		endTime = CT(2026, 12, 27, 10, 0), modStatus = "", inviteStatus = 0, iconTexture = 42 },
	WM.Event("Dungeon", CT(2026, 12, 20, 8, 15), { calendarType = "PLAYER", invitedBy = "Me" }),
}
WM.days[21] = { WM.Event("Prev", CT(2026, 12, 21, 22, 0)) }      -- 6 AM on the 22nd in London
WM.days[22] = { WM.Event("Early", CT(2026, 12, 22, 0, 30)) }     -- 8:30 AM on the 22nd
WM.days[23] = {}
for h = 1, 5 do WM.days[23][h] = WM.Event("Busy " .. h, CT(2026, 12, 23, h, 0)) end
WM.days[31] = { WM.Event("New Year", CT(2026, 12, 31, 20, 0)) } -- 4 AM on 1 January
WM.events[-1][30] = { WM.Event("Late", CT(2026, 11, 30, 23, 0)) } -- 7 AM on 1 December
WM.LoadCalendar()
check(ns.Calendar.hooked, "hooked once Blizzard_Calendar loads")
CalendarFrame:Show()
eq(ns.Calendar.label.text:GetText(), "Times: London", "the label on the calendar")
CalendarFrame_Update()

local function Texts(box)
	local out = {}
	for _, row in ipairs(ns.Days.Rows(box)) do
		out[#out + 1] = row.text1:GetText() .. (row.text2:IsShown() and (" " .. row.text2:GetText()) or "")
	end
	return table.concat(out, ", ")
end
eq(Texts(21), "Raid 3:00 AM", "an event moves to its day in London (Saturday 19th)")
eq(Texts(20), "", "and leaves its realm day")
check(not CalendarDayButton20EventButton1:IsShown(), "Blizzard's own button for it is hidden")
eq(Texts(22), "Dungeon 4:15 PM, Feast", "a day's events in time order; a holiday shows no time")
eq(Texts(24), "Prev 6:00 AM, Early 8:30 AM", "events from two realm days on one day, in time order")
eq(Texts(3), "Late 7:00 AM", "from the month before onto the 1st")
eq(Texts(34), "New Year 4:00 AM", "from the 31st onto the next month")
eq(#ns.Days.Rows(25), 4, "a busy day shows four")
check(CalendarDayButton21EventTexture:IsShown() and CalendarDayButton21EventBackgroundTexture:IsShown(), "the first event's picture on its new box")
check(not CalendarDayButton22EventTexture:IsShown(), "no picture when the first event has none")
check(CalendarTodayFrame.box == CalendarDayButton19, "today: the 17th in London")

-- Clicking our button opens the event where the calendar keeps it.
local raidRow = ns.Days.Rows(21)[1]
raidRow:GetScript("OnClick")(raidRow, "LeftButton")
check(WM.opened[1] == 0 and WM.opened[2] == 18 and WM.opened[3] == 1, "a click opens the event of the 18th (realm)")
check(raidRow.locked and raidRow.black:IsShown(), "and lights its button")
raidRow:GetScript("OnClick")(raidRow, "RightButton")
check(WM.menu.day == 18 and WM.menu.offset == 0 and WM.menu.index == 1 and WM.menu.flags == 2, "right-click: the event's own menu")
CalendarFrame_Update()
check(ns.Days.Rows(21)[1].locked, "the open event stays lit after a redraw")
-- Nothing of Blizzard's calendar state is set by the addon (it would taint creating events).
check(WM.selectedEvent == nil and WM.clickedDay == nil, "Blizzard's selection is never set by the addon")
-- A click on a box: Blizzard opens the first event it filed under that realm day; when the box
-- shows its own events here, the first of those opens instead.
CalendarDayButton22:GetScript("OnClick")(CalendarDayButton22, "LeftButton")
check(WM.opened[2] == 20 and WM.opened[3] == 2, "a box click opens its first event here (the Dungeon)")
check(ns.Days.Rows(22)[1].locked and not ns.Days.Rows(21)[1].locked, "and lights it instead")

-- The day's tooltip: the box's date in London, its events, and the realm day's ongoing holidays.
CalendarDayButton_OnEnter(CalendarDayButton21)
local lines = WM.TipLines()
eq(lines[1][1], "Saturday, December 19, 2026", "the tooltip's date")
check(lines[3][1] == "Raid" and lines[3][2] == "3:00 AM", "the tooltip's event and time")
eq(lines[4][1], "Invited by Darken", "who invited you")
eq(lines[6][1], "Ongoing", "ongoing holidays")
check(lines[7][1] == "Winter Veil" and lines[7][2] == "12/15 - 1/2", "an ongoing holiday's dates")
check(GameTooltip:IsOwned(CalendarDayButton21), "shown over the box")
CalendarDayButton_OnEnter(CalendarDayButton22)
lines = WM.TipLines()
eq(lines[4][1], "Created by you", "your own event")
eq(lines[6][1], "Feast Begins", "a holiday's start in the tooltip")
CalendarDayButton_OnEnter(CalendarDayButton20)
check(not GameTooltip:IsOwned(CalendarDayButton20), "a realm day whose events all moved: no tooltip")

-- The more-events list: every event of the day.
ns.Days.ToggleList(CalendarDayButton25)
local shownRows = 0
for _, row in ipairs(ns.Days.List().rows) do if row:IsShown() then shownRows = shownRows + 1 end end
eq(shownRows, 5, "the list has all five")
local busy = ns.Days.List().rows[5]
busy:GetScript("OnClick")(busy, "LeftButton")
check(WM.opened[2] == 23 and WM.opened[3] == 5, "a list row opens its event")
ns.Days.ToggleList(CalendarDayButton25)
check(not ns.Days.List():IsShown(), "the list closes")

-- Today follows the zone: Sydney is already on the 18th.
ns.db.zone = "sydney"
CalendarFrame_Update()
check(CalendarTodayFrame.box == CalendarDayButton20, "today in Sydney: the 18th")
ns.db.zone = "uk"
CalendarFrame_Update()

WM.eventInfo = { title = "Raid", time = friday }
CalendarViewEventFrame.update() -- as CalendarFrame_ShowEventFrame calls it
eq(CalendarViewEventDateLabel:GetText(), "Saturday, December 19, 2026", "an event's date, converted")
eq(CalendarViewEventTimeLabel:GetText(), "3:00 AM", "an event's time, converted")
CalendarViewEventFrame_Update() -- and by name, as its OnShow does
eq(CalendarViewEventTimeLabel:GetText(), "3:00 AM", "an event's time, by either path")

WM.eventIndex = { offsetMonths = 0, monthDay = 20, eventIndex = 1 }
WM.holiday = { name = "Feast", description = "Eat.", startTime = CT(2026, 12, 20, 10, 0), endTime = CT(2026, 12, 27, 10, 0) }
CalendarViewHolidayFrame.update()
eq(CalendarViewHolidayFrame.ScrollingFont:GetText(), "Eat.\n\nBegins: 12/20 6:00 PM\nEnds: 12/27 6:00 PM", "a holiday's begin and end")

WM.raid = { name = "Molten Core", difficultyName = "", calendarType = "RAID_RESET", time = CT(2026, 12, 22, 8, 0) }
CalendarViewRaidFrame_Update()
eq(CalendarViewRaidFrame.ScrollingFont:GetText(), "Your |cffffd100Molten Core|r instance unlocks at 4:00 PM.", "a raid reset's time")
WM.raid = { name = "Onyxia", difficultyName = "40 Player", calendarType = "RAID_LOCKOUT", time = CT(2026, 12, 22, 20, 0) }
CalendarViewRaidFrame.update()
eq(CalendarViewRaidFrame.ScrollingFont:GetText(), "Your |cffffd100Onyxia (40 Player)|r lockout expires at 4:00 AM (Wednesday).", "a lockout on the next day")
-- The owner's case (2026-12-18): a Central-time realm (UTC-6), a PC in Chengdu (UTC+8). Hyjal
-- Summit unlocks at 09:00 server time on Tuesday 22 December: 23:00 the same day in Chengdu.
WM.realmOffset, WM.localOffset = -6 * 3600, 8 * 3600
ns.db.mode = "local"
T.Forget()
WM.raid = { name = "Hyjal Summit", difficultyName = "20 Player", calendarType = "RAID_RESET", time = CT(2026, 12, 22, 9, 0) }
CalendarViewRaidFrame_Update()
eq(CalendarViewRaidFrame.ScrollingFont:GetText(), "Your |cffffd100Hyjal Summit (20 Player)|r instance unlocks at 11:00 PM.", "Hyjal Summit's reset in Chengdu")
WM.realmOffset, WM.localOffset = -8 * 3600, 0
ns.db.mode = "other"
T.Forget()

WM.response = CT(2026, 12, 17, 20, 15)
local invitee = CreateFrame("Button")
invitee.inviteIndex = 1
CalendarEventInviteListButton_OnEnter(invitee)
lines = WM.TipLines()
eq(lines[2][1], "Friday, December 18, 2026", "an invite's answer: the date, converted")
eq(lines[3][1], "4:15 AM", "an invite's answer: the time, converted")

-- Creating and editing in the chosen zone (step 3). The owner's case: a Central-time realm
-- (UTC-6), a PC in Chengdu (UTC+8), times in Local.
WM.realmOffset, WM.localOffset = -6 * 3600, 8 * 3600
ns.db.mode = "local"
T.Forget()
CalendarFrame_Update()
local cef = CalendarCreateEventFrame
local function Stored() local s = WM.stored return ("%d-%02d-%02d %02d:%02d"):format(s.year, s.month, s.day, s.hour, s.minute) end
WM.CreateOn(CalendarDayButton21) -- Saturday 19 December, in Chengdu
local P = ns.Create.Pickers()
check(P and P.hour:IsShown() and not cef.HourDropdown:IsShown() and not cef.MinuteDropdown:IsShown(), "our pickers replace Blizzard's")
eq(CalendarCreateEventDateLabel:GetText(), "Saturday, December 19, 2026", "the window's date: the box's, in Chengdu")
eq(ns.Calendar.createNote:GetText(), "(Local time)", "the note names the zone")
check(WM.Picked(P.hour) == "12" and WM.Picked(P.minute) == "00" and WM.Picked(P.ampm) == "AM", "Blizzard's default, 12:00 AM, in Chengdu")
eq(Stored(), "2026-12-18 10:00", "stored as the realm's: 10:00 the day before")
WM.Menu(P.hour)[6].pick() -- 6
eq(Stored(), "2026-12-18 16:00", "6:00 AM Saturday in Chengdu is stored as 16:00 Friday, server time")
check(WM.buttonUpdates and WM.buttonUpdates > 0, "Blizzard's button is told to look again")
WM.Menu(P.minute)[7].pick() -- 30
eq(Stored(), "2026-12-18 16:30", "the minutes")
WM.Menu(P.ampm)[2].pick() -- PM
eq(Stored(), "2026-12-19 04:30", "6:30 PM Saturday in Chengdu: 04:30 Saturday, server time")
WM.Menu(P.ampm)[1].pick()
CalendarCreateEvent_SetEventTime() -- Blizzard storing its own (realm) time again...
eq(Stored(), "2026-12-18 16:30", "...is stored over with ours")
-- A zone switched while the window is open: the moment picked stays.
SlashCmdList.LECALENDARTIMEZONE("zone london")
eq(Stored(), "2026-12-18 16:30", "switching zones keeps what's stored")
local f = ns.Create.Form()
check(f.monthDay == 18 and f.hour == 22 and f.minute == 30, "and shows it in London: 22:30 on the 18th")
eq(ns.Calendar.createNote:GetText(), "(London time)", "the note follows")
SlashCmdList.LECALENDARTIMEZONE("local")
cef:Hide()
check(ns.Create.Form() == nil and cef.HourDropdown:IsShown() and not P.hour:IsShown(), "closed: Blizzard's pickers back")

-- Editing: the event's time shows in Chengdu; nothing changes until a pick.
WM.stored = nil
WM.EditOpen({ title = "test event", time = CT(2026, 12, 19, 6, 0) })
check(WM.Picked(P.hour) == "8" and WM.Picked(P.ampm) == "PM", "06:00 server shows as 8 PM in Chengdu")
eq(CalendarCreateEventDateLabel:GetText(), "Saturday, December 19, 2026", "and its date")
check(WM.stored == nil, "opening an event to edit changes nothing")
WM.Menu(P.minute)[4].pick() -- 15
eq(Stored(), "2026-12-19 06:15", "8:15 PM in Chengdu: 06:15 server")
cef:Hide()

-- Opened in server time, the window is Blizzard's own.
ns.db.mode = "server"
WM.CreateOn(CalendarDayButton21)
check(ns.Create.Form() == nil and cef.HourDropdown:IsShown() and not P.hour:IsShown(), "server time: Blizzard's pickers")
eq(ns.Calendar.createNote:GetText(), "(server time)", "the note says server time")
eq(Stored(), "2026-12-19 00:00", "Blizzard's own date and time")
cef:Hide()

-- 24-hour clocks: one hour picker, 00 to 23, no AM/PM.
ns.db.mode = "local"
WM.military, CalendarFrame.militaryTime = true, true
WM.CreateOn(CalendarDayButton21)
eq(#WM.Menu(P.hour), 24, "24 hours")
check(not P.ampm:IsShown(), "no AM/PM")
WM.Menu(P.hour)[7].pick() -- 06
eq(Stored(), "2026-12-18 16:00", "06 in Chengdu")
cef:Hide()
WM.military, CalendarFrame.militaryTime = false, false

WM.realmOffset, WM.localOffset = -8 * 3600, 0
ns.db.mode, ns.db.zone = "other", "uk"
T.Forget()
CalendarFrame_Update()

-- 24-hour clocks.
WM.military = true
CalendarFrame_Update()
eq(Texts(21), "Raid 03:00", "a 24-hour clock")
WM.military = false
CalendarFrame_Update()

-- The arrows by the label step through the zones and redraw at once.
eq(ns.db.mode, "other", "before the arrows: London")
CalendarFrame_Update()
ns.Calendar.nextArrow:GetScript("OnClick")(ns.Calendar.nextArrow)
eq(ns.db.mode, "server", "next after another zone: server time")
eq(ns.Calendar.label.text:GetText(), "Times: Server", "the label follows the arrow")
check(#ns.Days.Rows(21) == 0 and CalendarDayButton20EventButton1:IsShown(), "server time drawn at once")
ns.Calendar.nextArrow:GetScript("OnClick")(ns.Calendar.nextArrow)
eq(ns.db.mode, "local", "next: your PC's zone")
ns.Calendar.prevArrow:GetScript("OnClick")(ns.Calendar.prevArrow)
ns.Calendar.prevArrow:GetScript("OnClick")(ns.Calendar.prevArrow)
check(ns.db.mode == "other" and ns.db.zone == "uk", "back twice: the other zone, as picked")
eq(Texts(21), "Raid 3:00 AM", "and its days drawn at once")
ns.Calendar.nextArrow:GetScript("OnEnter")(ns.Calendar.nextArrow)
eq(WM.TipLines()[1][1], "Next: Server time", "an arrow says where it goes")
ns.db.label = false
ns.Refresh()
check(not ns.Calendar.prevArrow:IsShown() and not ns.Calendar.nextArrow:IsShown(), "the arrows hide with the label")
ns.db.label = true
ns.Refresh()

-- Commands: each change redraws the open calendar.
local updates = WM.updates or 0
SlashCmdList.LECALENDARTIMEZONE("server")
eq(ns.db.mode, "server", "/lecal server")
eq(WM.updates or 0, updates, "a change redraws by the addon's own code, not Blizzard's")
eq(CalendarDayButton20EventButton1Text2:GetText(), "7:00 PM", "server time: Blizzard's own button and text")
check(CalendarDayButton20EventButton1:IsShown() and #ns.Days.Rows(21) == 0, "server time: ours are gone")
check(CalendarTodayFrame.box == CalendarDayButton19, "server time: Blizzard's today")
eq(ns.Calendar.label.text:GetText(), "Times: Server", "the label follows")
SlashCmdList.LECALENDARTIMEZONE("zone sydney")
check(ns.db.mode == "other" and ns.db.zone == "sydney", "/lecal zone sydney")
WM.ClearPrinted()
SlashCmdList.LECALENDARTIMEZONE("zone australia")
check(WM.Printed("matches") and ns.db.zone == "sydney", "an unclear zone asks for more, changes nothing")
SlashCmdList.LECALENDARTIMEZONE("zone atlantis")
check(WM.Printed("no zone matches"), "an unknown zone says so")
SlashCmdList.LECALENDARTIMEZONE("zone UK")
eq(ns.db.zone, "uk", "a zone by its key, any case")
SlashCmdList.LECALENDARTIMEZONE("local")
eq(ns.db.mode, "local", "/lecal local")
WM.ClearPrinted()
SlashCmdList.LECALENDARTIMEZONE("status")
check(WM.Printed("Server: UTC%-8 now, keeping US Pacific"), "/lecal status: the server")
check(WM.Printed("Your PC: UTC%+0"), "/lecal status: the PC")
SlashCmdList.LECALENDARTIMEZONE("zones")
check(WM.Printed("New Zealand"), "/lecal zones lists them")
SlashCmdList.LECALENDARTIMEZONE("help")
check(WM.Printed("/lecal zone"), "/lecal help")
SlashCmdList.LECALENDARTIMEZONE("minimap")
check(ns.db.minimap.hide, "/lecal minimap hides the button")
SlashCmdList.LECALENDARTIMEZONE("minimap")

-- The options window: its page builds and syncs, and Defaults puts the zone settings back.
SlashCmdList.LECALENDARTIMEZONE("")
check(ns.Window.IsShown(), "/lecal opens the window")
check(ns.Window.CurrentPanel().built, "the General page is built")
ns.db.mode, ns.db.zone = "other", "japan"
ns.Window.RunDefaults()
check(ns.db.mode == "local" and ns.db.zone == "uk", "Defaults")
ns.Window.Toggle()
check(not ns.Window.IsShown(), "/lecal again closes it")
check(WM.settingsPanel and WM.settingsCategory, "an entry in Options > AddOns")

WM.done = true
