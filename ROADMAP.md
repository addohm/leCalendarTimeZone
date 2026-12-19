# Roadmap

What's done for leCalendarTimeZone, and what's next. Update it in the same commit as the
change.

## Done

- Standard docs (2026-12-17).
- Research and plan (2026-12-17): see *The plan* below.
- Step 1 built (2026-12-17, 0.1.0-dev); confirmed in game 2026-12-18 except the invite tooltip and
  the more-events list (TESTING.md). Raid window fix 63f1084 to check.
- Step 2 built (2026-12-18, 0.2.0-dev): waiting for the owner's in-game check (TESTING.md).
- Arrows by the calendar's label to step through the zones (2026-12-18, the owner's idea).
- Step 2 confirmed in game 2026-12-19 (creating an event with it on saved fine); a few checks open.
- Step 3 built (2026-12-19, 0.3.0-dev): waiting for the owner's in-game check (TESTING.md).

## The plan

Agreed 2026-12-17. The Blizzard calendar shows every time in realm time.
leCalendarTimeZone changes the calendar itself to show times in the zone
you choose, so a PST guild event needs no maths from London or Florida.

Decisions:

- **Zone setting:** Server, Local (the PC's zone) or Other (a zone picked
  from a list). One setting for the whole account.
- **Events move to their day in your zone:** PST 7:00 PM Friday shows as
  3:00 AM in Saturday's box in London. "Today" follows your zone too.
- **Creating and editing events in your zone** is step 3 (moved up from
  "later" on 2026-12-18, the owner's call): until then the create window
  works in server time. It gets its own step and tests because a wrong
  conversion would move a guild event for everyone.

Each step is tested in game by the owner before the next one starts.

1. **Zone setting and converted times.** Options panel and slash command;
   a label on the calendar naming the zone in use. Every time the calendar
   shows is converted; events still sit in their server day.
2. **Events in your day.** Fill Blizzard's day boxes from our own day
   buckets: the "today" highlight, day tooltip and "more events" list
   included, and clicks still open the right event.
3. **Create and edit events in your zone.** The create/edit window's date
   and hour pickers show your zone; on save the time is converted back to
   realm time, date included (`EventSetDate`, `EventSetTime`). Editing an
   existing event shows its time converted.
4. **Multi-day holidays.** Their ongoing days follow the zone too: the
   banner across the boxes and the "Ongoing" lines in a day's tooltip. (Their
   start and end entries, and raid lockouts and resets, already move with
   step 2.)
5. **Release kit.** Packaging script, zip and tag, LISTING.md, icon and
   banner, and an owner-run `tools/update_data.cmd` that rebuilds the zone
   data; CurseForge and Wago. (The install script came with step 1.)

### Research notes (Forever UI source 1.60.1, build 71427)

- Forever ships retail's `Blizzard_Calendar` (load on demand), with its
  own filter list: holidays, Darkmoon, raid lockouts, raid resets, weekly
  holidays, battlegrounds.
- All calendar times are realm time. The clock's "local time" CVar
  (`timeMgrUseLocalTime`) only changes the minimap clock.
- Offsets: realm = `GetServerTimeLocal() - GetServerTime()` (seconds,
  current only); local from Lua `date()`, right for any date; Other needs
  our own rule table. Past a daylight-saving switch the realm offset needs
  the region's rule (US or EU), since the game only gives today's.
- Every shown time goes through `GameTime_GetFormattedTime`, called from:
  `CalendarFrame_UpdateDayEvents`, `CalendarDayButton_OnEnter`,
  `CalendarViewHolidayFrame_Update`, `CalendarViewRaidFrame_Update`,
  `CalendarEventInviteListButton_OnEnter`, `CalendarViewEventFrame_Update`,
  `CalendarCreateEventFrame_Update`, `CalendarEventPickerFrame_InitButton`
  (and `CalendarCreateEvent_SetEventTime` saves the time). Post-hook these
  with `hooksecurefunc` and rewrite the text; don't replace
  `GameTime_GetFormattedTime`, the minimap clock shares it.
- Events come per realm day: `C_Calendar.GetDayEvent(monthOffset, day,
  index)`, month offsets -1 to 1 around the shown month. "Today" is
  `C_DateAndTime.GetCurrentCalendarTime()` (realm).
- `C_Calendar.AddEvent` and `UpdateEvent` are restricted (Blizzard's code
  only; the API docs' `HasRestrictions`). Saving an event goes through them,
  so the addon must never write Blizzard's calendar state (its tables, its
  frames' fields, or by calling its functions that set them): a tainted value
  on the way would get the save blocked. Step 2 draws its own buttons and only
  reads. Blizzard's Create/Update button only calls `AddEvent`/`UpdateEvent`:
  the date and time are stored as they're picked (`EventSetDate`,
  `EventSetTime`), so step 3 has its own pickers store them and leaves the
  button alone.
- Blizzard's day-box handlers find an event from the box it's in (the box's
  `day`, `monthOffset`, the button's `eventIndex`), so step 2 hides them and
  draws its own (`CalendarDayEventButtonTemplate`, own scripts) that open the
  event with `C_Calendar.OpenEvent`; Blizzard shows the window on
  `CALENDAR_OPEN_EVENT`, untainted.
- Calendar data isn't secret. `EventSetTime`/`EventSetDate` take plain
  numbers from addons (their "AllowedWhenUntainted" only limits secret
  values).
- No existing addon converts Blizzard's calendar (checked 2026-12-17).

## Ideas

None yet.
