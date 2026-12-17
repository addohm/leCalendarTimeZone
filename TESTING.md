# Testing

What to check in game, and what's been confirmed. Results go under Confirmed or Problems, with
the build and date.

## To check (0.1.0-dev, 2026-12-17: step 1, converted times)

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

Nothing yet.

## Problems

None yet.
