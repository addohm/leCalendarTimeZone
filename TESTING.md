# Testing

What to check in game, and what's been confirmed. Results go under Confirmed or Problems, with
the build and date.

## To check (0.3.0-dev, 2026-12-19: step 3, creating and editing in your zone)

The `.toc` changed (a new file, Create.lua): fully restart the game after installing.

1. With Local on, right-click Saturday the 19th, Create Event: the window's date reads Saturday,
   December 19, with "(Local time)" beside it, and the time pickers start at 12:00 AM.
2. Pick 6:00 AM and create it: it shows at 06:00 in Saturday's box (it's stored as 16:00 Friday
   server time; `/lecal server` shows it there).
3. Open it to edit: the pickers show 06:00 and the date Saturday. Change the minutes and
   Update: it moves by just that much.
4. Open an event someone else made that you can edit (or Hyjal Raid if you can): its time shows
   in Chengdu (10:00 Friday), and Update stays greyed out until you change something.
5. With the window open, switch zones with the arrows: the date, time and note follow, and the
   event saves at the same moment as before.
6. With `/lecal server`, the window is Blizzard's own again: "(server time)", its pickers.
7. Creating and updating save as before: nothing blocked (BugSack).
8. With the 24-hour clock: one hour picker, 00 to 23, no AM/PM.

## To check (0.2.0-dev, 2026-12-18: step 2, events in your day)

Confirmed 2026-12-19: 1, 2, 3, 4 (opening and lighting), 7, 10 (creating saved fine) and the
label's place. Still open: 4's right-click menu, 5, 6 (a busy day), 8, 9.


The `.toc` changed (a new file, Days.lua): fully restart the game after installing. BugSack
catches any Lua error; send what it shows for leCalendarTimeZone.

1. Hyjal Raid (Thursday 20:00 server) sits in Friday's box as "10:00" in Local (Chengdu), with
   no "+1"; Thursday's box no longer shows it. The box's picture and background follow it.
2. Today's glow is on your date in the chosen zone (Chengdu is a day ahead of the server from
   10:00 to midnight); `/lecal server` puts it back on the server's date.
3. Hover a box: the tooltip names the box's date and lists its events at your times. Holidays'
   "Ongoing" lines still follow the server day (step 4).
4. Click an event in a box: its window opens (the right event) and its button lights up.
   Right-click it: the event's menu (copy, delete, accept, sign up...), without "create".
5. Click an empty part of a box that has events here: its first event opens. A box whose server
   events all moved to another day opens the moved event (Blizzard's own click; a known quirk).
   Right-clicking such a box may list that moved event's actions too.
6. A day with more than 4 events: an arrow at the top right of the box opens a list of all of
   them; clicking one opens it.
7. Holiday starts and ends, raid lockouts and resets sit in their box by your date and time.
8. Switch zones with the calendar open (`/lecal zone sydney`, `/lecal local`, `/lecal server`):
   the boxes redraw each time; in server time Blizzard's own buttons are back.
9. "Times: ..." and its arrows sit at the calendar's top left, above Sunday, clear of Filters.
   The arrows either side of it: each click steps Server, Local, the other zone (London
   unless you picked another) and redraws the boxes at once; hovering one says where it goes.
   Turning off "Show the zone and its arrows" in `/lecal` hides all three.
10. **Create a guild or personal event** with the zone on Local, including after switching zones
   with the calendar open. It must save as before. If the game says an action was blocked, or
   BugSack shows ADDON_ACTION_FORBIDDEN or "blocked", send it: that's the risk this step guards
   against (creating events is restricted to Blizzard's own code).

## To check (0.1.0-dev, 2026-12-18: the raid window fix)

`/reload` is enough after installing. Turn on Lua errors while testing: `/console scriptErrors 1`.

1. Open a raid lockout or reset (Hyjal Summit's on Tuesday 22 December): its window's time is
   local ("unlocks at 23:00" in Chengdu for 09:00 server), and the name keeps its difficulty
   ("Hyjal Summit (20 Player)") in gold.

## To check (0.1.0-dev, 2026-12-17: step 1, converted times)

Still open from the list below: 7 (invite answers) and 8 (the more-events list: a day with more
than 4 entries gets a small "more" button in its box; it opens a list of that day's events).

First install: run `tools\install_forever.cmd`, then fully restart the game (a new addon).
Events still sit in their server day in this step: a time on another day says so.

1. Login: one chat line with the version and build; no Lua errors. `/lecal status` names the
   server as UTC-8, keeping US Pacific (guessed), and your PC's offset.
2. Open the calendar (default: your PC's zone). "Times: Local" by the filter button; hovering it
   explains, clicking it opens the options.
3. A guild or player event: the time in its day's box is your local time; "+1" or "-1" after it
   when that's another day. Hover the day: the tooltip's time matches, with the weekday when it's
   another day.
4. Click the event: the date and time at the top of its window are local (the date moves too).
5. A holiday (Darkmoon Faire, say): its window's "Begins" and "Ends" dates and times are local.
6. A raid lockout or reset: its window's time is local.
7. In an event you can edit, hover someone in the invite list: when they answered, local.
8. A day with more events than fit: the "more events" list shows local times.
9. Create or edit an event: "(server time)" by its date; the hours you pick are server time.
10. `/lecal zone london`, `/lecal zone sydney`, `/lecal server`, `/lecal local`: the open
    calendar redraws each time and the label follows. `/lecal` opens the options: the same
    choices, the "Now:" line, and the server's zone.
11. With the 24-hour clock on (the minimap clock's options), times read 24-hour.
12. The minimap button: click for options, right-click opens the calendar; the AddOns list entry
    opens the options too.

## Confirmed

- ac5ee10, 2026-12-18 (server on Central time, UTC-6; PC in Chengdu, UTC+8): items 1-4 and 10-12.
  `/lecal status` named the server UTC-6 keeping US Central (guessed). Hyjal Raid at 20:00
  Thursday server read "10:00 +1" in its box, "10:00 (Friday)" in the day's tooltip, and Friday,
  December 18, 10:00 in its window. The 24-hour clock, the options, commands, minimap button and
  AddOns entry worked. The day tooltip converted the Call to Arms begin/end (22:00) and Hyjal
  Summit's reset (23:00). Holiday times in the tooltip changed; Winter Veil's range stays 12/15 -
  1/02 (an end before 10:00 server stays on the same date in Chengdu).
- ac5ee10, 2026-12-18: item 5: Feast of Winter Veil's window reads Begins 12/15 20:00, Ends 1/02
  20:00 in Local (06:00 server), and the 2 January tooltip "Ends 20:00". Item 9: the create
  window works in server time, and the saved event shows in the chosen zone (a test event at
  01:00 +1). Creating in your own zone is now step 3.
- eea87bd, 2026-12-19 (step 2): Hyjal Raid in Friday the 18th's box at 10:00; Mount Hyjal (8 PM
  Thursday server) in Friday the 25th's at 10:00, its window Friday, December 25, 10:00, its button
  lit; aasdf on Sunday the 20th at 01:00; today's glow on Saturday the 19th (Chengdu); Hyjal Summit
  and Onyxia's resets on Tuesday the 22nd; Stranglethorn Fishing and Darkmoon Faire on Mondays
  (they start Sunday, server time); the day tooltip (Saturday the 19th: test event 20:00, "This is
  your event", then Ongoing). An event created at 06:00 (server time, as the window said) saved
  without being blocked and shows at 20:00 Saturday. The label and arrows sit at the top left.

## Problems

- ac5ee10, 2026-12-18: the raid window still said "unlocks at 09:00" (server time) in local mode.
  The addon called Blizzard's GetDungeonNameWithDifficulty, which is local to Blizzard's calendar
  file, so its hook failed silently. Fixed in the next commit: the name is made the same way from
  the game's strings.
