# CLAUDE.md

Orientation for Claude working on leCalendarTimeZone. Read this first.

## What this is

Nothing built yet: the repo holds only the standard docs. TODO: what is it? The name suggests another le-addon for WoW Forever that shows calendar times in your own time zone; confirm or correct.

## Layout

- `README.md`, `CHANGELOG.md`, `DEPLOY.md`, `SECURITY.md`, `ROADMAP.md`: the
  standard docs
- `CLAUDE.md`: this file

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
