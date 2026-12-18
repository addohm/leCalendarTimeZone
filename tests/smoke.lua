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

-- Blizzard's calendar: loaded later (when first opened), then hooked.
check(not ns.Calendar.hooked, "nothing hooked before the calendar loads")
WM.days[18] = {
	{ title = "Raid", calendarType = "GUILD_EVENT", sequenceType = "", startTime = friday, endTime = friday },
}
WM.days[20] = {
	{ title = "Feast", calendarType = "HOLIDAY", sequenceType = "START", startTime = CT(2026, 12, 20, 10, 0), endTime = CT(2026, 12, 27, 10, 0) },
	{ title = "Dungeon", calendarType = "PLAYER", sequenceType = "", startTime = CT(2026, 12, 20, 8, 15), endTime = CT(2026, 12, 20, 8, 15) },
}
WM.LoadCalendar()
check(ns.Calendar.hooked, "hooked once Blizzard_Calendar loads")
CalendarFrame:Show()
eq(ns.Calendar.label.text:GetText(), "Times: London", "the label on the calendar")

CalendarFrame_UpdateDayEvents(18, 18, 0)
eq(CalendarDayButton18EventButton1Text2:GetText(), "3:00 AM +1", "a day's box: converted, the day after marked")
CalendarFrame_UpdateDayEvents(20, 20, 0)
eq(CalendarDayButton20EventButton1Text2:GetText(), nil, "a holiday in a day's box: still no time")
eq(CalendarDayButton20EventButton2Text2:GetText(), "4:15 PM", "the second event of a day: converted, same day")

CalendarDayButton18.day, CalendarDayButton18.monthOffset = 18, 0
CalendarDayButton_OnEnter(CalendarDayButton18)
local lines = WM.TipLines()
eq(lines[2][2], "3:00 AM (Saturday)", "the day's tooltip: the event's time, its weekday")
eq(lines[1][2], nil, "the day's tooltip: lines without a time keep none")

CalendarEventPickerFrame.dayButton = CalendarDayButton18
local pick = { Time = WM.Region("FontString") }
CalendarEventPickerFrame_InitButton(pick, { index = 1 })
eq(pick.Time:GetText(), "3:00 AM (Saturday)", "the more-events list")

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

-- 24-hour clocks.
WM.military = true
CalendarFrame_UpdateDayEvents(18, 18, 0)
eq(CalendarDayButton18EventButton1Text2:GetText(), "03:00 +1", "a 24-hour clock")
WM.military = false

-- Commands: each change redraws the open calendar.
local updates = WM.updates or 0
SlashCmdList.LECALENDARTIMEZONE("server")
eq(ns.db.mode, "server", "/lecal server")
check((WM.updates or 0) > updates, "a change redraws the open calendar")
eq(CalendarDayButton18EventButton1Text2:GetText(), "7:00 PM", "server time: Blizzard's own text")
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
