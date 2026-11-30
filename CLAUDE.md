# CLAUDE.md

## What this is

pomoduo: a pomodoro timer for coworking with a friend. A Vite + React
single-page app and one Cloudflare Worker with a Durable Object per session,
synced through party-db.

## Where things are

- `tree/` is the theory: what is valuable, what is decided, what is open.
  Read `tree/readme.md` first. Settle questions there before building them.
- `docs/` describes only what the code does today. Update it when behaviour
  changes.
- `CONTEXT.md` is the glossary. Use its words in code, copy, and commits.
- `src/shared/` holds pure modules: no storage, no network, and no clock of
  their own. A rule written here runs the same in the room, on every device,
  and in anything that stands in for the room, and is tested in Node. State
  machines belong here.
  - `clock.ts`: the clock and its commands, through `apply`. Room and devices.
  - `vote.ts`: the break vote and its bank, run inside `apply`.
  - `session.ts`: what the room does around the clock (presence, the call's
    columns, the alarm), through `handle`.
  - `schema.ts`: the rows and requests that cross the wire.
- `src/server/` is the Worker and the session room.
- `src/client/` is the app. `lib/` holds pure modules with co-located tests.

## Conventions

- Bog-standard, self-documenting, stock approaches. Ask before a non-stock
  choice.
- The clock changes only through `apply` in `src/shared/clock.ts`. Never set a
  clock row by hand, on either side.
- Members change the room only through its own endpoints, never party-db's
  write path.
- Unit tests cover pure modules: `*.test.ts` next to the module, run in Node.
  Every test under `src/server/` is the session room's, and runs in workerd
  through `@cloudflare/vitest-plugin`, against a real Durable Object.
- Information someone needs goes on the page or one tap away, never only in a
  hover or a `title`. A hover never reaches a touch screen. A `title` may repeat
  what the page already says.

## Gate

`pnpm check` runs format, lint, types, and tests. The pre-commit hook in
`.githooks/` runs it; `pnpm install` turns the hook on.
