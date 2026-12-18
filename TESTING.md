# Testing

What to check in game, and what's been confirmed. Results go under Confirmed or Problems, with
the build and date.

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

## Problems

- ac5ee10, 2026-12-18: the raid window still said "unlocks at 09:00" (server time) in local mode.
  The addon called Blizzard's GetDungeonNameWithDifficulty, which is local to Blizzard's calendar
  file, so its hook failed silently. Fixed in the next commit: the name is made the same way from
  the game's strings.
