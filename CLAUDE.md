# CLAUDE.md

Orientation for Claude working on leCalendarTimeZone. Read this first.

## What this is

A WoW: Forever addon that converts Blizzard's calendar (realm time) to the
zone the player picks: Server, Local or Other, account-wide, with events
moved to their day in that zone. No code yet: the plan and research notes
(which Blizzard functions to hook, how to get offsets) are in ROADMAP.md.
Build step by step; the owner tests each step in game before the next.

## Layout

- `README.md`, `CHANGELOG.md`, `DEPLOY.md`, `SECURITY.md`, `ROADMAP.md`: the
  standard docs
- `CLAUDE.md`: this file

- `.scratch/`: git-ignored downloads (Forever's Blizzard UI source in
  `.scratch/ui`, branch `forever` of Gethe/wow-ui-source)

No code folders yet.

## Workflow

1. Start from the latest: pull before changing anything.
2. Make the change with tests.
3. **Update the docs in the same commit.** Every change updates the docs it
   affects:
   - README.md: setup and usage
   - CHANGELOG.md: an entry under *Unreleased*
   - DEPLOY.md: when deploying or running it live changes
   - SECURITY.md: when secrets, access or permissions change
   - ROADMAP.md: when something on it is done, or new plans are made
   - this file: when the layout, workflow or conventions change
4. Run the checks (none yet; TODO: the lint and test commands once there is code), then commit.

## Conventions

TODO: coding style and naming, once there is code.

## Don't

- Commit secrets (`.env`, keys, tokens).
