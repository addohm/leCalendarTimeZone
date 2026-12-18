# leCalendarTimeZone

A World of Warcraft: Forever addon that shows the in-game calendar in the time zone you choose:
the server's, your PC's, or another zone. A guild event at 7 PM on a Pacific realm reads
3 AM in London and 10 PM in Florida, with no maths. Settings are for the whole account.

Status: step 2 of the plan in [ROADMAP.md](ROADMAP.md). Every time the calendar shows is
converted, and events sit in their day in your zone ("today" too). Creating and editing events
stays in server time until step 3; holidays' ongoing days follow the server until step 4.

## Getting started

On the Windows PC with the game:

1. Clone the repo, check `WOW` at the top of `tools\install_forever.cmd`, run it from a
   terminal, then fully restart the game. See [DEPLOY.md](DEPLOY.md).
2. In game, `/lecal help` shows the version and build.

For development here: `python3 -m venv .venv && .venv/bin/pip install lupa`, then
`.venv/bin/python tests/run_tests.py`.

## Usage

- `/lecal` (or the minimap button, or Options → AddOns) opens the options: show the calendar's
  times in **Server time**, **My PC's time zone** or **Another zone** (30 zones, daylight saving
  followed on every date). The server's own zone is guessed; it can be set there too.
- `/lecal server`, `/lecal local`, `/lecal zone <part of a name>` (`/lecal zone london`) switch
  it; `/lecal zones` lists the zones; `/lecal status` shows the zones and offsets in use.
- The calendar names the zone in use by its filter button ("Times: London"); click it for the
  options. The arrows either side step through server time, your PC's zone and the other zone
  picked in the options. Right-click the minimap button to open the calendar.

## Docs

- [CHANGELOG.md](CHANGELOG.md): what changed in each version
- [DEPLOY.md](DEPLOY.md): how it's installed and released
- [SECURITY.md](SECURITY.md): secrets, access, reporting problems
- [ROADMAP.md](ROADMAP.md): the plan, what's done and what's next
- [TESTING.md](TESTING.md): what to check in game
- [CLAUDE.md](CLAUDE.md): notes for Claude working on it
