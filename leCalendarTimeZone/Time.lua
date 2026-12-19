-- leCalendarTimeZone: the time maths. The calendar gives every time as realm time (a date and a
-- clock time, no zone). Here that becomes a moment (UTC epoch seconds), and the moment becomes the
-- date and time in the zone the player chose: the server's own (no change), the PC's (Lua's date),
-- or one from Data/Zones.lua.
local _, ns = ...

local Time = {}
ns.Time = Time

local floor = math.floor

-- Dates as day numbers ---------------------------------------------------------------------------

-- Days since 1 January 1970 for a calendar date (proleptic Gregorian; Howard Hinnant's algorithm).
function Time.DaysFromCivil(y, m, d)
	if m <= 2 then y = y - 1 end
	local era = floor(y / 400)
	local yoe = y - era * 400
	local mp = (m + 9) % 12
	local doy = floor((153 * mp + 2) / 5) + d - 1
	local doe = yoe * 365 + floor(yoe / 4) - floor(yoe / 100) + doy
	return era * 146097 + doe - 719468
end

-- The calendar date of a day number: year, month, day.
function Time.CivilFromDays(z)
	z = z + 719468
	local era = floor(z / 146097)
	local doe = z - era * 146097
	local yoe = floor((doe - floor(doe / 1460) + floor(doe / 36524) - floor(doe / 146096)) / 365)
	local y = yoe + era * 400
	local doy = doe - (365 * yoe + floor(yoe / 4) - floor(yoe / 100))
	local mp = floor((5 * doy + 2) / 153)
	local d = doy - floor((153 * mp + 2) / 5) + 1
	local m = mp < 10 and mp + 3 or mp - 9
	if m <= 2 then y = y + 1 end
	return y, m, d
end

-- The weekday of a day number, as the calendar counts them: 1 Sunday to 7 Saturday.
-- 1 January 1970 was a Thursday.
function Time.Weekday(days)
	return (days + 4) % 7 + 1
end

-- Seconds since 1970 for a date and clock time read as if it were UTC.
local function Seconds(year, month, day, hour, minute)
	return Time.DaysFromCivil(year, month, day) * 86400 + (hour or 0) * 3600 + (minute or 0) * 60
end
Time.Seconds = Seconds

-- A date and clock time from seconds read as if they were UTC: a CalendarTime-shaped table.
local function Fields(s)
	local days = floor(s / 86400)
	local rest = s - days * 86400
	local y, m, d = Time.CivilFromDays(days)
	return { year = y, month = m, monthDay = d, weekday = Time.Weekday(days), hour = floor(rest / 3600),
		minute = floor(rest % 3600 / 60) }
end
Time.Fields = Fields

-- Zones ------------------------------------------------------------------------------------------

local byKey = {}
for _, z in ipairs(ns.ZONES) do byKey[z.key] = z end

function Time.Zone(key)
	return byKey[key]
end

-- A zone's offset from UTC (seconds) at a moment.
function Time.ZoneOffset(zone, utc)
	local off, ch = zone.offset, zone.changes
	for i = 1, #ch, 2 do
		if ch[i] > utc then break end
		off = ch[i + 1]
	end
	return off
end

-- The realm ---------------------------------------------------------------------------------------

-- The realm's offset from UTC now, in seconds, to the nearest quarter hour: the game's clock in
-- realm time minus its clock in UTC. Without GetServerTimeLocal, the calendar's own "now".
function Time.RealmOffsetNow()
	local utc = GetServerTime()
	local localNow = ns.Try(C_DateAndTime.GetServerTimeLocal)
	if not localNow then
		local now = C_DateAndTime.GetCurrentCalendarTime()
		localNow = Seconds(now.year, now.month, now.monthDay, now.hour, now.minute)
		utc = utc - utc % 60
	end
	return floor((localNow - utc) / 900 + 0.5) * 900
end

-- The zone the realm keeps, so its offset is right on any date (daylight saving): the one picked
-- in the options, or the first zone for this region whose offset now is the realm's. nil when
-- none matches: the realm's offset now is used for every date.
local guessed, guessedAt
function Time.GuessRealmZone()
	local now = GetServerTime()
	if guessed ~= nil and guessedAt and now - guessedAt < 3600 then return guessed or nil end
	local off = Time.RealmOffsetNow()
	local region = ns.Try(GetCurrentRegion)
	local found = false
	for pass = 1, 2 do
		for _, z in ipairs(ns.ZONES) do
			local inRegion = false
			for _, r in ipairs(z.regions) do
				if r == region then inRegion = true end
			end
			-- First the region's own zones, then any zone at all.
			if (pass == 1 and inRegion or pass == 2) and Time.ZoneOffset(z, now) == off then
				found = z
				break
			end
		end
		if found then break end
	end
	guessed, guessedAt = found, now
	return found or nil
end

-- Forget the guess (the options changed, or the calendar opened again).
function Time.Forget()
	guessed, guessedAt = nil, nil
end

function Time.RealmZone()
	local key = ns.db.serverZone
	if key and key ~= "auto" and byKey[key] then return byKey[key] end
	return Time.GuessRealmZone()
end

-- The realm's offset at a moment: its zone's, else what it is now.
function Time.RealmOffset(utc)
	local zone = Time.RealmZone()
	if zone then return Time.ZoneOffset(zone, utc) end
	return Time.RealmOffsetNow()
end

-- A realm date and time (a CalendarTime) as a moment. Around a change of offset, the offset is
-- looked up again at the first guess, so times on either side come out right.
function Time.RealmToUTC(ct)
	local s = Seconds(ct.year, ct.month, ct.monthDay, ct.hour, ct.minute)
	local off = Time.RealmOffset(s - Time.RealmOffsetNow())
	off = Time.RealmOffset(s - off)
	return s - off
end

-- The chosen zone ----------------------------------------------------------------------------------

-- What the times are shown in: "server", "local" or "other" (then ns.db.zone).
function Time.Mode()
	local mode = ns.db.mode
	if mode == "other" and not byKey[ns.db.zone] then return "server" end
	return mode == "local" and "local" or mode == "other" and "other" or "server"
end

-- A moment as a date and time in the chosen zone: a CalendarTime-shaped table.
function Time.FromUTC(utc)
	local mode = Time.Mode()
	if mode == "local" then
		local t = date("*t", utc)
		return { year = t.year, month = t.month, monthDay = t.day, weekday = t.wday, hour = t.hour, minute = t.min }
	elseif mode == "other" then
		return Fields(utc + Time.ZoneOffset(byKey[ns.db.zone], utc))
	end
	return Fields(utc + Time.RealmOffset(utc))
end

-- A realm date and time in the chosen zone: the converted table, and how many days it moved
-- (-1 for the day before, 1 for the day after). In server time it's the same table, 0 days.
function Time.Convert(ct)
	if not ct or Time.Mode() == "server" then return ct, 0 end
	local out = Time.FromUTC(Time.RealmToUTC(ct))
	local shift = Time.DaysFromCivil(out.year, out.month, out.monthDay) - Time.DaysFromCivil(ct.year, ct.month, ct.monthDay)
	return out, shift
end

-- The other way (step 3, creating and editing events): a date and time in the chosen zone as a
-- moment. Around a change of offset the offset is looked up again at the first guess, as in
-- RealmToUTC; in the PC's zone, Lua's time() does it from the PC's own rules.
function Time.ToUTC(t)
	local mode = Time.Mode()
	if mode == "server" then return Time.RealmToUTC(t) end
	if mode == "local" then
		return time({ year = t.year, month = t.month, day = t.monthDay, hour = t.hour, min = t.minute, sec = 0 })
	end
	local zone = byKey[ns.db.zone]
	local s = Seconds(t.year, t.month, t.monthDay, t.hour, t.minute)
	local off = Time.ZoneOffset(zone, s - Time.ZoneOffset(zone, s))
	return s - off
end

-- A date and time in the chosen zone as the realm's: what the calendar stores.
function Time.ToRealm(t)
	local utc = Time.ToUTC(t)
	return Fields(utc + Time.RealmOffset(utc))
end

-- The chosen zone's name, short, for the calendar's label: "Server", the zone's name, or "Local".
function Time.ZoneName()
	local mode = Time.Mode()
	if mode == "other" then return byKey[ns.db.zone].label end
	if mode == "local" then return "Local time" end
	return "Server time"
end

-- Shorter, for the label on the calendar: "Server", "Local", or the zone's first city ("Sydney"
-- from "Australia East (Sydney, Melbourne)"), else its name up to a comma.
function Time.ShortName()
	local mode = Time.Mode()
	if mode == "local" then return "Local" end
	if mode == "server" then return "Server" end
	local name = byKey[ns.db.zone].label
	return name:match("%(([^,%)]+)") or name:match("^([^,]+)")
end

-- The PC's offset from UTC now (seconds), for /lecal status and the options.
function Time.LocalOffsetNow()
	local utc = GetServerTime()
	local t = date("*t", utc)
	return Seconds(t.year, t.month, t.day, t.hour, t.min) - (utc - utc % 60)
end

-- An offset as "UTC-8" or "UTC+5:30".
function Time.FormatOffset(off)
	local sign = off < 0 and "-" or "+"
	off = math.abs(off)
	local h, m = floor(off / 3600), floor(off % 3600 / 60)
	return "UTC" .. sign .. h .. (m > 0 and (":%02d"):format(m) or "")
end
