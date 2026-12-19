# Changelog

All notable changes to leCalendarTimeZone. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Step 3 (0.3.0-dev): creating and editing events in the chosen zone. The window's date, note
  and time pickers are in your zone; each pick stores the server date and time it comes to, and
  Blizzard's own button saves it (2026-12-19).
- Arrows either side of the calendar's "Times" label: step through server time, your PC's
  zone and the other zone, redrawn at once (the owner's idea, 2026-12-18). The label and arrows
  sit at the calendar's top left, clear of the filter (2026-12-19).
- Step 2 (0.2.0-dev): events sit in their day in the chosen zone, with today, the box pictures,
  the day's tooltip and a list for busy days following it; in server time Blizzard's own
  drawing is back. The addon never writes Blizzard's calendar state, so saving events (restricted
  to Blizzard's code) isn't blocked; settings changes no longer redraw through Blizzard's
  functions (2026-12-18).
- Step 1 (0.1.0-dev): the calendar's times in the zone you choose (server, your PC's, or
  one of 30 zones with their daylight saving), account-wide. Day boxes, the day tooltip, the
  more-events list, event, holiday and raid windows, and invite answers are converted; a time on
  another day says "+1" or its weekday. "Times: <zone>" on the calendar, the options window
  (`/lecal`), chat commands, minimap button, install script and tests (2026-12-17).
- Standard docs: README, CLAUDE, CHANGELOG, DEPLOY, SECURITY and ROADMAP (2026-12-17).
- Docs filled in with what's known so far; open questions left as TODOs (2026-12-17).
- The plan: what the addon does, four build steps, research notes (2026-12-17).

### Changed

- The plan: creating and editing events in your zone moves up to step 3 (2026-12-18).

### Fixed

- The raid lockout and reset window now shows its time converted (it stayed in server
  time: the addon used a helper that's private to Blizzard's calendar) (2026-12-18).
