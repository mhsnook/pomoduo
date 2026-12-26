# State machines

Every piece of state in pomoduo that moves between named states, grouped by
the feature it belongs to. Some are written as one function; most are spread
across flags, rows and handlers. Each section says where the states live
today. For how the pieces fit together, see
[`architecture.md`](architecture.md).

The features each own one machine: the clock, the break vote, being in a
session, the call, and the pomo. Two more come from keeping devices in step
rather than from any feature. A few smaller ones sit in the page.

## The clock

`src/shared/clock.ts`, through `apply`. The room and every device run it.

The state is the phase (work or break) and whether the clock runs
(`endsAt` is set). The kind of the current break, the vote's tally, each
playlist's place, and whether the call is open ride along.

```mermaid
stateDiagram-v2
  direction LR
  state "work, stopped" as WS
  state "work, running" as WR
  state "break, stopped" as BS
  state "break, running" as BR
  [*] --> WS : fresh session
  WS --> WR : start
  WR --> WS : pause or reset
  BS --> BR : start
  BR --> BS : pause or reset
  WR --> BR : rollover, skip, cross
  BR --> WR : rollover, skip, cross
  WS --> BS : cross
  BS --> WS : cross
  WS --> BR : skip
  BS --> WR : skip
```

- A cross is a `nudge` or `stretch` past the end of the phase, or a `nudge`
  back past its start. It keeps the clock running or stopped as it was.
  `skip` always runs the next phase; `reset` always stops at the top of this
  one.
- `end` comes only from the room, after an empty session's grace, and sends
  any state to work, stopped, with nothing banked.
- Going forward into a break takes the vote and sets the break's kind. Going
  back into a break keeps the kind it had.
- The call opens on a yap break and closes on any other phase. Two
  exceptions: a fresh session starts with it open, and the first `start` of
  work closes it.
- `rollover` does nothing until the end time has passed, and chains from the
  exact end time.

## The break vote

`src/shared/vote.ts`, run inside `apply` when work ends.

Each member's pick is none, dance or yap. Picking the same kind again takes
the pick back. A pick stands from one pomo to the next.

The tally holds a bank for each kind and the kind that lost last. When work
ends with two or more members here:

```mermaid
flowchart TD
  B{"each kind's votes plus its bank"} -->|one is higher| W["that kind"]
  B -->|level, nothing cast or banked| Q["yap"]
  B -->|level otherwise| L["the kind that lost last, else dance"]
  W --> T["the winner's bank goes to 0; the loser banks the votes it cast"]
  Q --> T
  L --> T
```

A room of one gets a dance and leaves the tally as it was.

## Being in a session

`handle` in `src/shared/session.ts`, which the Durable Object in
`src/server/session.ts` calls for each request, socket and alarm. Two levels:
each member, and the session as a whole.

A member is here while any of their devices has a socket open:

```mermaid
stateDiagram-v2
  direction LR
  state "not on the roster" as none
  [*] --> none
  none --> here : first details, with a socket open
  none --> away : first details, no socket open
  here --> away : last socket closes
  away --> here : a socket opens
  away --> none : away for 10 minutes
  here --> none : the session ends
  away --> none : the session ends
```

A socket alone does not put a member on the roster; their first `member`,
`vote` or `voice` request does. Only members who are here count in the vote.
Going away takes a member off the call.

The session is occupied while any socket is open. When the last one closes
the room notes the time (`emptySince`). If nobody is back within one work
phase plus one break, the room sends `end` and clears the roster.

One alarm serves both levels and the clock. It is set for the earliest of the
end of a running phase, the moment the member away longest comes off the
roster, and the end of an empty session's grace.

## The call

The call is the session's, and each member's place on it is their own.

Whether the call is open is the clock's `callOpen`, above.

A member's place on it lives in two halves. The device holds it as React
state in `src/client/session/call.tsx`; the room keeps a copy in the member's
row (`onCall`, `listening`, `muted`, `mic`), written through `POST .../voice`.

```mermaid
stateDiagram-v2
  state "closed" as closed
  state "open, not on" as idle
  state "asking for the mic" as asking
  state "hung up" as hung
  [*] --> closed
  closed --> idle : the call opens
  closed --> on : a yap break opens it and the mic is already allowed
  idle --> asking : pick up, mic not allowed yet
  idle --> on : pick up, mic allowed
  hung --> asking : pick up, mic not allowed yet
  hung --> on : pick up, mic allowed
  asking --> on : the browser answers, yes or no
  on --> hung : hang up
  state on {
    state "coming up" as waiting
    state "talking" as talking
    state "listening" as listening
    [*] --> waiting
    waiting --> talking : peer connected and the SFU names the mic
    waiting --> listening : no mic, and connected or nobody to hear
    talking --> listening : the mic fails
  }
  on --> closed : the call closes
  idle --> closed : the call closes
  hung --> closed : the call closes
  asking --> closed : the call closes
```

- On the device, being on the call is worked out each render:
  `callOpen && !hungUp && (answered || (mic allowed && phase is break))`.
  When the call opens or closes, every per-call flag resets.
- Open and not on rings while another member is on the call. Hung up does
  not ring, and it stops a break's call from joining on its own.
- After 10 seconds coming up, the device says its mic has not reached the
  other side.
- Mute is separate from all of these and carries from one call to the next.
  A muted mic keeps sending silence, so the SFU does not drop the track.
- The browser's answer about the mic (unknown, prompt, granted, denied) is
  separate too. A clean ask counts as granted, because some browsers never
  report it.
- The room clears a member's call columns when the call closes and when they
  go away, in `handle` (`src/shared/session.ts`).

## A pomo

`src/client/lib/ledger.ts` holds every rule here as pure functions.
`afterClockChange` moves the ledger when the clock changes, whoever changed
it, and `afterJoin` catches it up once when the device joins.
`src/client/SessionPage.tsx` holds the ledger and applies each step to the
latest of it. Everything in this section stays on the device: the room hears
the member's intention and nothing else.

A pomo's state is its `end` (empty while open), `runningSince`, and its two
answers:

| Field       | Values                                   | Missing means                   |
| ----------- | ---------------------------------------- | ------------------------------- |
| `finished`  | `true` (Finished), `false` (Still going) | not answered                    |
| `onTask`    | `barely`, `mostly`, `fully`              | not answered                    |
| `confirmed` | true once either question is answered    | never missing; false when filed |

A pomo filed before the answers existed has neither field and loads as it was
saved. It reads as not answered, whatever its `confirmed` says. Nothing
rewrites it until the person answers it.

```mermaid
stateDiagram-v2
  state "open, running" as run
  state "open, paused" as pause
  state "closed, not answered" as closed
  state "closed, answered" as answered
  state "dropped" as dropped
  [*] --> run : work starts running with no pomo open
  run --> pause : the clock stops in work
  pause --> run : the clock starts in work
  run --> closed : work ends
  pause --> closed : work ends
  run --> dropped : work ends under a minute, no answer or note
  pause --> dropped : work ends under a minute, no answer or note
  closed --> answered : either question is answered
  answered --> answered : an answer changes
  answered --> closed : both answers are taken back
  closed --> run : a jump back into running work
  closed --> pause : a jump back into stopped work
  answered --> run : a jump back into running work, answers cleared
  answered --> pause : a jump back into stopped work, answers cleared
  run --> closed : on joining, the clock has left its work phase
  pause --> closed : on joining, the clock has left its work phase
```

- Pressing an answer saves it on the pomo at once. Pressing the chosen answer
  again takes it back. `confirmed` is worked out again on every press, and is
  not touched otherwise.
- A jump back is a `nudge` back past the start of a break. It reopens the
  pomo the card is asking about, with `finished`, `onTask` and `confirmed`
  cleared and its note and worked time kept. With no such pomo, work running
  opens a new one.
- A pomo under a minute is dropped when work ends, unless it has an answer or
  a note. A pomo with a note is never dropped.
- The edit dialog can put a pomo in any state by hand, both answers included.
  An empty end reopens it, and only one pomo can be open at a time. Saving it
  changes only the fields the person changed, on the pomo as it is by then,
  because the clock can close or reopen the pomo while the dialog is open.
  Reopening a pomo, or renaming the open one, moves the intention with it.
  Closing one leaves the intention as it was.
- `reset` and `end` during work pause the open pomo rather than close it.
- A note holds only what the person wrote. It starts empty.

### The card and the next intention

Beside the pomos, the ledger holds three things for the card, all saved on the
device so a reload keeps them:

- **the pomo being asked about**: one pomo's id, or none.
- **the next intention**: the line drafted under "Next up". It is never sent
  to the room.
- **the last pomo asked about**: the id of the last pomo a break asked about, for
  a jump back out of the work that follows.

All three belong to the saved work day, as the intention does: a visit that
starts a new day starts without any of them. A day that starts mid-visit is
under [The work day](#the-work-day). A line typed on the front page
starts fresh too. It becomes the intention, and nothing is being asked about.
With that line left blank the visit joins as any other does.

The card shows while the clock is in a break and the pomo being asked about is
in the ledger and closed. It is not a dialog and waits behind nothing.

| When                                               | The pomo being asked about                                                                         | The next intention                                           | The intention       |
| -------------------------------------------------- | -------------------------------------------------------------------------------------------------- | ------------------------------------------------------------ | ------------------- |
| Work ends and the open pomo is filed               | that pomo                                                                                          | as it was                                                    | as it was           |
| Work ends going forward, pomo dropped or none open | none                                                                                               | as it was                                                    | as it was           |
| A jump back out of work, and no pomo is filed      | the last pomo a break asked about, if it is closed and filed under the current work day; else none | the intention                                                | as it was           |
| "Still going" is pressed                           | same                                                                                               | the pomo's intention, if empty                               | as it was           |
| "Finished" is pressed                              | same                                                                                               | emptied, if it is the pomo's intention                       | as it was           |
| "Next up" is typed in                              | same                                                                                               | what was typed                                               | as it was           |
| A break turns to work, other than by a jump back   | none                                                                                               | emptied                                                      | see below           |
| A jump back into work                              | none, and that pomo reopens                                                                        | as it was, or emptied if it is the reopened pomo's intention | the reopened pomo's |

- Pressing the chosen answer again takes it back and leaves the next intention
  alone.
- Saving the edit dialog with "Did you finish?" changed, for the pomo being
  asked about, does to the next intention what pressing that answer does.
- A break that asks about no pomo leaves the last pomo asked about as it was.
- A jump back into work with no pomo to reopen changes neither intention.
- A pomo reopened by hand in a break is still open when work starts, and carries
  on. The intention stays that pomo's. The next intention waits for the break
  after it, or is emptied if it is that pomo's intention.

When a break turns to work with a pomo being asked about and none open, the
intention becomes:

```mermaid
flowchart TD
  D{"is a next intention typed?"} -->|yes| N["the next intention"]
  D -->|no| F{"was the pomo answered Finished?"}
  F -->|yes| E["empty"]
  F -->|"no: Still going, or not answered"| K["what it was"]
```

With no pomo being asked about, the intention stays what it was.

Invariants:

- For every clock change the device sees, every pomo that ran a minute or more
  is in the ledger exactly once. No step opens a pomo while another is open, and
  a jump back reopens the pomo being asked about rather than opening one. There
  are two exceptions, and both are the device not being there to see the clock
  move. A pomo closed on joining is not being asked about, so a jump back into
  work from that break opens a second pomo for the same work phase. A jump back
  into work while the device was away looks like work starting, so joining opens
  a second pomo too.
- While a pomo is open, the intention is that pomo's intention, however the pomo
  came to be open.
- During a break the intention does not change, so the room and every friend
  keep seeing the intention of the pomo that just ended. The one exception is a
  pomo reopened by hand, whose intention they see instead. The next intention
  reaches the room only by becoming the intention when work starts.
- The answers, the note and the next intention are never in a request to the
  room.
- No step needs the connection. Every answer and the next intention are
  written to the device as they change.
- Ignoring the card changes no pomo. The answers stay missing and can be given
  from the edit dialog at any time.

### Looking back

`src/client/lib/history.ts` turns the pomos into the two History views, as pure
functions of the pomos and the time. They read only what this device saved. Until
the page has joined the room, a pomo that a closed tab left open is shown ending
at its full length at most.
Weeks run Monday to Sunday, in work days.

**Week.** A column per day and a block per pomo: its height is the time worked,
its colour is `onTask`, and it is an outline when `onTask` is missing, whatever
`confirmed` says. The arrows turn to the nearest week that has a pomo, and to
this one. Pressing a block opens the edit dialog, and the chosen day's pomos are
listed below with their times and answers.

**Average.** One week made from several, lined up by weekday and by place in the
day, so every first pomo of a Monday is taken together:

- It looks at the last six complete weeks that have a pomo. This week is never
  one of them, and a late night past 4am is still in the week of the day being
  worked on. A week with no pomos is passed over, and the page says how many
  were. The first week counts once it is over, whatever day it started on.
- With four or more, it leaves out the most unusual one. Each pomo's minutes are
  compared with the mean of the other weeks' minutes at the same weekday and
  place, counting a missing pomo as none, and the week with the largest total
  difference goes. On a tie the newest goes. Answers play no part. With fewer
  than four it leaves out none.
- A block's height is the mean time worked over the weeks that got that far. It
  is paler the fewer of them did.
- Its colour is the mean of the answers given, between the two nearest colours.
  A pomo without an answer counts towards the height and how pale the block is,
  not the colour. With no answers at all the block is an outline.
- The time under a day is what its blocks add up to: what the day comes to when
  you get through all of it. Only the headline, Monday to Friday, allows for how
  often you get that far.
- The page says how many weeks are in the average, the dates they span, and the
  dates of the week left out. With no complete week it says it needs one.

### Joining

`afterJoin` runs once, when the connection is first live and before any change
from the room arrives, on the latest ledger:

| The clock is                         | The ledger holds                | Then                                                                                                                                                               |
| ------------------------------------ | ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| in the work phase a pomo is open for | that open pomo                  | It carries on, with its worked time caught up, and the intention is its own.                                                                                       |
| past that work phase                 | an open pomo a closed tab left  | It closes at the earlier of now and its full length, not answered. No card shows for it, no pomo is being asked about, and the last pomo asked about is forgotten. |
| in a break                           | a closed pomo being asked about | The card comes back with its answers and the next intention.                                                                                                       |
| in work                              | a closed pomo being asked about | Work started while the device was gone: the intention is set as above, once.                                                                                       |
| running work                         | no open pomo                    | A pomo opens.                                                                                                                                                      |

The device cannot tell which work phase the clock is in, only that it is in
work and not stopped at the top of it. It takes that as the work phase the open
pomo is for. So a device that comes back in a later work phase carries on with
the old pomo, and counts the time it was away as worked. A pomo paused by
`reset` closes if the page reloads before the clock starts again.

### The work day

Each pomo is filed under a work day, which rolls over at 4am. The ledger holds
the day being worked on, saved on the device. It is worked out when a visit
starts and again whenever a pomo opens, by a press or on joining, so a tab left
open overnight files the morning's pomos under the new day:

| When a pomo opens, the day being worked on is                             | The pomo and the ledger take | The day question |
| ------------------------------------------------------------------------- | ---------------------------- | ---------------- |
| today's                                                                   | that day                     | not asked        |
| an earlier one, and its last pomo ended less than three hours ago         | that day                     | asked            |
| an earlier one, and its last pomo is longer ago than that, or it has none | today's                      | not asked        |

- The answer "switch" moves the ledger and the open pomo to today's day. No
  other pomo moves.
- A pomo that is carried on, resumed or reopened keeps its day.
- 4am passing changes nothing by itself. Until a pomo opens, the side column
  shows the earlier day and its count.
- Decided: a reload on a new day blanks the intention, and a tab left open
  across the day keeps it, because it may have been typed that morning. A next
  intention that becomes the intention is kept the same way. So after a card
  nobody answered, with no next intention typed, the first pomo of the new day
  opens with the earlier day's intention.
- No pomo is being asked about by the time a pomo opens, and a jump back never
  asks about one from an earlier day.

## Keeping devices in step

These come from running one clock across many devices, not from a feature.

**What a device shows.** `src/client/session/connection.ts`. The connection
is connecting until it has server time and the clock, members and track
lengths, then live. It has no state for a lost socket; party-db reconnects on
its own.

While any of the device's own presses is unanswered, it shows its own
prediction. A row from the room is handled like this:

```mermaid
flowchart TD
  R["a clock row arrives"] --> S{"newer than the one held?"}
  S -->|no| X["ignored"]
  S -->|yes| O{"one of this device's commands?"}
  O -->|yes| P["that press is answered; with none left, show the room's clock"]
  O -->|no| RO{"a rollover this device already made?"}
  RO -->|yes| Q["taken quietly"]
  RO -->|no| C["shown at once, and the video follows"]
```

A row from another member shows at once even while a press is unanswered.
The device also flips the phase on its own timer.

**Server time.** `src/client/lib/server-time.ts`. The offset starts as a
guess from the wall clock, is measured once on joining, and moves after that
only when a message shows it is more than 100 ms off.

## In the page

Smaller machines that belong to one device's page.

**The players.** `src/client/lib/player.ts`, called from
`src/client/SessionPage.tsx`. Each phase has one YouTube player, and the page
reads the player's own state changes. A change counts as
a click on the video only when it goes against what the page last told that
player, more than 800 ms after it told it.

| Player reports | Whose           | Only if                                                | Becomes                                                      |
| -------------- | --------------- | ------------------------------------------------------ | ------------------------------------------------------------ |
| playing, cued  | either          | always                                                 | the track's length is sent to the room                       |
| ended          | either          | always                                                 | the next track in that playlist                              |
| playing        | the other phase | not just told to play                                  | `skip` if the clock is stopped, else a dialog asks to switch |
| playing        | the current one | the clock is stopped, last told was not play           | `start`                                                      |
| paused         | the current one | the clock runs, it has played, last told was not pause | `pause`                                                      |

If a player told to play is not playing 1.5 seconds later, the browser has
blocked the sound, and the next click or key anywhere tries again.

Both players stay on the page in every phase, and while History is open, so
either can be clicked. The
current phase's is the larger, and in a yap break, when neither plays, they are
the same size. Neither is ever smaller than 200 by 200 px, and nothing on the
page is drawn over them except an open dialog: each playlist opens below its
own player.

**A phase change.** When the phase changes, `src/client/components/PhaseGround.tsx`
keeps the last phase's colour behind the page and spreads the new one over it
from the middle of the clock. The clock shrinks in a break and the players
trade sizes at the same time. With "Less motion" on, or when the system asks for
reduced motion, all of it happens at once.

**History.** `src/client/components/History.tsx`. The "History" button puts the
history views where the intention box or the card, the clock and its controls
were, and "Back to the clock" puts those back as they were. Nothing else moves: the clock keeps
running, the players stay mounted at their own size below the views, and the
side column keeps the time left, the call, the vote and today's pomos. A phase
change leaves History open.

**A small screen.** Below 1024 px the two columns become one, down to 360 px
wide, in this order: the call, the intention box, the clock and its controls,
the vote, the card, the phase's progress, the members, the players, today's
pomos. History takes the place of the intention box. In a dance break, or
working alone, the players come before the members. The clock, the call and the
vote always come before the card, so it pushes none of them down.

The header stays put and the column scrolls beneath it, not behind it, so the
header is never over a player. Whenever the big clock is out of view, for having
scrolled away or because History is open, the header shows the time left in
place of the app's name. Pressing "History" or "Clock" goes back to the top.

Below 640 px the card asks one question at a time: "Did you finish?", then "Stayed
on task?". "Next up" shows throughout, answered or not. What is answered folds into one line, and pressing
that line opens both questions again with its answer until it is pressed once
more. Which question shows comes from the answers themselves: only whether the
line is open is the card's own state, and a new pomo starts it closed.

Below 1024 px every control is at least 44 by 44 px except a block in History,
whose height is its time. Each block of a week has a row in the day's list that
opens the same dialog.

**Joining.** Once the connection is live the page catches the ledger up,
once, as [Joining](#joining) says. If the visit came from the front page and the clock is stopped, it then
presses start, once.

**Dialogs.** Each dialog belongs to the state that wants it: the day question
to the ledger, the switch to the players, the name to the roster, and
settings and editing to a click. `src/client/lib/dialogs.ts` shows one at a
time, in this order: settings, editing, the switch, the day question, the
name. The others wait and show once it closes. A switch still waiting when
the phase changes is dropped.

The "How'd it go?" card is not a dialog. It sits in the main column where the
intention box sits in work, and nothing waits for it. Its note button opens
the editing dialog for the pomo it is asking about. When work starts, other than by a
jump back, while someone is typing in "Next up", the intention box takes the
focus and the typing carries on there.
