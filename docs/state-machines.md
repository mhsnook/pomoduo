# State machines

Every piece of state in pomoduo that moves between named states: where it
lives, what moves it, and what must stay true. For how the pieces fit
together, see [`architecture.md`](architecture.md). The words are defined in
[`CONTEXT.md`](../CONTEXT.md).

[The domain](#the-domain) names the parts and how they drive each other. Then
come the machines, the design demo worked against them, the promises, the specs
that check them, and what is still open.

Each machine lists its invariants by name. A name marked **not kept** is what
the machine is meant to hold and does not, with the path that breaks it. Times
are in ms unless a unit is given.

## The domain

| Entity         | What it is                                                                                 | Where it lives                      |
| -------------- | ------------------------------------------------------------------------------------------ | ----------------------------------- |
| Session        | One address, one clock and one roster. Occupied, empty, or over.                           | the room                            |
| Clock          | The phase, whether it runs, what is left, the phase lengths, and each playlist's place.    | the room, predicted on each device  |
| Member         | A device's place in a session: name, intention, here or away, pick, and place on the call. | the room                            |
| Vote and bank  | Each member's pick, and what losing picks carry to the next vote.                          | the room                            |
| Call           | Open or closed for the session. Each member is on it or not, muted or not.                 | the room, and the device's half     |
| Track          | A video's length. The room learns it from the first player that loads it.                  | the room                            |
| Playlist       | A phase's list of videos, and which one is up.                                             | the device; its place is the room's |
| Pomo           | One work interval, with a note and two answers.                                            | the device                          |
| Ledger         | Every pomo on this device, whichever session it was in.                                    | the device                          |
| Work day       | The day a pomo is filed under. Turns over at 4am.                                          | the device                          |
| Intention      | The line for the pomo now.                                                                 | the device, copied to the room      |
| Next intention | The line drafted for the pomo after.                                                       | the device                          |
| Device         | One browser: its member id, settings, mic, players, and view of server time.               | the device                          |

A friend, an invite that rings, a knock, a held message and the general room
are in the glossary and have no state in the code today.

**Shared through the room.** The `clock` row, the `members` rows and the
`tracks` rows, and nothing else. Of a member's own work, only the intention is
in there.

**Only on the device.** In `localStorage` under `pomoduo:`: `pomos`, `day`,
`intention`, `askingId`, `lastAskedId`, `nextIntention`, `settings` and
`member`. In memory, and gone on a reload: the rest of what is under
[In the page](#in-the-page), and the device's half of the call, mute included.

How the machines drive each other:

```mermaid
flowchart TD
  M["a member's control"] -->|command| CL["the clock"]
  V["a click on a player"] -->|start, pause, skip| CL
  T["the room's alarm, or the device's own timer"] -->|rollover| CL
  S["being in a session"] -->|"empty too long: end"| CL
  S -->|who is here| BV["the break vote"]
  M -->|a pick| BV
  CL -->|work ends going forward| BV
  BV -->|the break's kind| CL
  CL -->|"a yap break opens it, anything else closes it"| CA["the call"]
  S -->|going away takes a member off| CA
  M -->|pick up, hang up, mute| CA
  CL -->|"runs, stops, changes phase"| P["the pomo"]
  P -->|a pomo is filed| CD["the card"]
  CD -->|the answer to Did you finish| NI["the next intention"]
  M -->|answers, Next up| CD
  CL -->|"a break turns to work"| NI
  NI -->|becomes| IN["the intention"]
  IN -->|the only part a friend sees| S
  P -->|opened past 4am| DQ["the day question"]
  CL -->|music plays or not, and where| PL["the players"]
  CL -->|a new phase| PG["the page's colour, sounds and tab icon"]
```

## The clock

`src/shared/clock.ts`, through `apply(clock, command, now, votes)`. The room
and every device run it.

**State.** `phase` is work or break. The clock runs when `endsAt` is set and is
stopped when it is null; stopped, `remainingMs` says what is left. That makes
four states. Riding along are `durations`, `playlist` (each playlist's place),
`breakKind`, `tally` and `callOpen`.

Three words used below:

- **left** is `endsAt - now` running, or `remainingMs` stopped, never below 0.
- **elapsed** is the phase's length less what is left, never below 0. A phase
  stretched past its length has an elapsed of 0.
- **fresh** is stopped with exactly the phase's length left.

```mermaid
stateDiagram-v2
  direction LR
  state "work, stopped" as WS
  state "work, running" as WR
  state "break, stopped" as BS
  state "break, running" as BR
  [*] --> WS : fresh session
  WS --> WR : start
  WR --> WS : pause, reset, end
  BS --> BR : start
  BR --> BS : pause, reset
  WR --> BR : rollover, skip, cross
  BR --> WR : rollover, skip, cross
  WS --> BS : cross
  BS --> WS : cross, end
  WS --> BR : skip
  BS --> WR : skip
  BR --> WS : end
```

| Command        | Fired by                                                 | Guard                                         | What it writes                                                                                              |
| -------------- | -------------------------------------------------------- | --------------------------------------------- | ----------------------------------------------------------------------------------------------------------- |
| `start`        | Start or Resume, Enter in the intention box, a player    | stopped                                       | Runs from what is left. In work, `callOpen` becomes false.                                                  |
| `pause`        | Pause, a player                                          | running                                       | Stops with what is left.                                                                                    |
| `nudge` by d   | Back a minute, Forward a minute                          | elapsed + d ≥ the length                      | Crosses forward: the next phase, fresh length, running or stopped as it was.                                |
|                |                                                          | 0 ≤ elapsed + d < the length                  | Left becomes the length less (elapsed + d).                                                                 |
|                |                                                          | elapsed + d < 0                               | Crosses back: the previous phase with the overshoot left, at most its length, running or stopped as it was. |
| `stretch` by d | Shorter, Longer, "+1 min"                                | left + d ≤ 0                                  | Crosses forward, as above.                                                                                  |
|                |                                                          | left + d > 0                                  | Left changes by d. The video does not move.                                                                 |
| `skip`         | Skip to break, Back to work, the switch dialog, a player | always                                        | The next phase from the top, running.                                                                       |
| `reset`        | Start over                                               | always                                        | The top of this phase, stopped.                                                                             |
| `durations`    | The minutes in Settings                                  | fresh                                         | The new lengths, and this phase starts at its new length.                                                   |
|                |                                                          | not fresh                                     | The new lengths. What is left stays.                                                                        |
| `rollover`     | The room's alarm, and each device's own timer            | running, and `endsAt` has passed              | The next phase, ending one length after the old `endsAt`.                                                   |
| `end`          | The room only                                            | see [Being in a session](#being-in-a-session) | Work, stopped, call open, dance, nothing banked. Lengths and playlist places are kept.                      |

A command whose guard fails returns null: no row is written and the revision
stays.

- Going forward into a break takes the vote and sets the break's kind. Going
  back into one keeps the kind it had.
- Entering any phase sets `callOpen` to whether it is a yap break. A fresh
  session starts with the call open, and the first `start` of work closes it.
  An adjustment inside fresh work leaves it open.
- A phase left going forward moves its playlist's place on by what elapsed, and
  so do `reset` and `end`. A yap break plays no music, so its playlist stays
  put.
- `pause` can land after the end time and before the rollover. The clock then
  sits stopped with nothing left, and the next `start` rolls over at once.

Invariants:

- `callFollowsPhase`: a yap break has the call open. An open call means a yap
  break, or work that is stopped and has not run since the session began.
- `kindSetOnEntry`: `breakKind` changes only when work ends going forward, or
  at `end`.
- `sameNextEnd`: a rollover chains from the exact end, so every device and the
  room reach the same `endsAt`, however late each runs it.
- `lengthsPositive`: both lengths are above 0. The schema refuses anything else.
- `jumpIsExact`: a jump inside a phase moves the end by exactly the jump.
  **Not kept** once a phase is stretched past its length, because elapsed stops
  at 0. With 30 minutes left of a 25 minute phase, forward a minute leaves 24,
  and back a minute goes to the phase before.

## The break vote

`src/shared/vote.ts`, run inside `apply` when work ends going forward.

**State.** A member's pick is none, dance or yap (`vote` in their row). The
tally is a bank for each kind and `lastLoser`, in the clock row.

A press on a kind sends that kind, or none if it was already yours. The page
shows the pick when the room's row comes back, not at the press. A pick stands
from one pomo to the next, and through its member going away, until they change
it or come off the roster.

Only members who are here count. When work ends with two or more of them:

```mermaid
flowchart TD
  B{"each kind's votes plus its bank"} -->|one is higher| W["that kind"]
  B -->|level, nothing cast or banked| Q["yap"]
  B -->|level otherwise| L["the kind that lost last, else dance"]
  W --> T["the winner's bank goes to 0; the loser banks the votes it cast and becomes the last loser"]
  Q --> T
  L --> T
```

With one member here, or none, the break is a dance and the tally stays as it
was. A quiet room's yap counts as a vote dance lost, so the next tie goes to
dance.

Invariants:

- `oneBank`: at most one kind has anything banked.
- `soloKeepsTally`: a vote with fewer than two members here changes no tally.
- `silenceBanksNothing`: a member who picked none adds to no bank.

## Being in a session

`handle(state, event, now)` in `src/shared/session.ts`. The Durable Object in
`src/server/session.ts` calls it for each request, socket and alarm, one at a
time.

**A member.** Here means one of their devices has a socket open.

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

| Event     | Fired by                                             | What it writes                                                                                         |
| --------- | ---------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `member`  | The device, 400 ms after its name or intention rests | Name, intention, `here` from the sockets, `seenAt`. Nothing if neither changed.                        |
| `vote`    | A press in the vote                                  | The pick.                                                                                              |
| `voice`   | The device's half of the call                        | `onCall`, `listening`, `muted`, `mic`, `seenAt`.                                                       |
| `track`   | A player that has loaded a video                     | The length, if above 0 and not known yet.                                                              |
| `open`    | A socket opening                                     | `here`, for a member on the roster. The session is no longer empty.                                    |
| `close`   | A socket closing                                     | Away once it was the last of theirs, and off the call. The session is empty if it was the last of all. |
| `command` | A member's control                                   | The clock row, and what follows from it.                                                               |
| `alarm`   | The room                                             | Below.                                                                                                 |

The first `member`, `vote` or `voice` request puts a member on the roster. A
socket alone does not.

**The session.** Occupied while any socket is open, even one with no member id.
Empty from `emptySince`, when the last one closes. Over when it has been empty
for one work phase plus one break: the room applies `end`, deletes every
member, and forgets `emptySince`. A socket opening before then makes it
occupied again. While it is empty the clock carries on, and each break is a
dance because nobody is here to vote.

**The alarm** is set after every event for the earliest of the end of a running
phase, the moment the member away longest comes off the roster, and the end of
an empty session. When it runs it does all three jobs in this order, each only
if due: take the long gone off the roster, roll over, end.

Invariants:

- `hereMeansSocket`: after every event, a member on the roster is here exactly
  when a socket carries their id.
- `connectedMeansListed`: a device that is live is on the roster. **Not kept**
  after a socket is lost for ten minutes on a page that stays open, a laptop
  asleep for instance. The room drops the member. The socket comes back on its
  own, but the device sends its details only when they change, so its member is
  on nobody's roster and in nobody's vote until they type, vote, or join the
  call.
- `alarmCoversAll`: while anything is due, the alarm is set for no later than
  the first of them.
- `closedMeansNobodyOn`: with the call closed nobody is on it. The change that
  closes the call clears everyone, but a `voice` request that arrives after it
  is written as sent, so this is **not kept** if requests cross.
- `awayMeansOffCall`: same rule for a member who is away, and same exception.

## The call

The call is the session's, and each member's place on it is their own. Whether
it is open is the clock's `callOpen`.

A member's place lives in two halves. The device holds it as React state in
`src/client/session/call.tsx`. The room keeps a copy in the member's row, for
the others to read.

**The device's half.**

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
  idle --> on : in a yap break, the browser allows the mic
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
    talking --> waiting : the peer connection drops
    talking --> listening : the mic fails
    listening --> waiting : Allow the mic, and the browser says yes
    listening --> waiting : someone to hear, and not connected
  }
  on --> closed : the call closes
  idle --> closed : the call closes
  hung --> closed : the call closes
  asking --> closed : the call closes
```

- No one flag holds the state. Being on the call is worked out each render:
  `callOpen && !hungUp && (answered || (mic allowed && phase is break))`.
- When the call opens or closes, `answered`, `hungUp`, `notice`, `live`,
  `listening` and `slow` reset. `asking` does not, so a question to the browser
  outlives the call it was asked in. An answer that comes while the call is
  closed puts nobody on the next one. One that comes once the next is open does.
- **Rings** is open, not on, not hung up, and another member here is on the
  call. Hung up does not ring, and it stops a break's call from joining on its
  own.
- After 10 seconds coming up, the page says the mic has not reached the other
  side. Picking up, or the call opening or closing, clears that.
- In the last 3 seconds of a phase, a member on the call sees the count.

**Mute** is on or off, moved only by its button, and carries from one call to
the next. A muted mic keeps sending silence, so the SFU does not drop the
track.

**The mic** is the browser's answer: unknown, prompt, granted or denied. A
clean ask counts as granted, because some browsers never report it, and it
goes on counting until an ask fails. "Allow the mic" asks ahead of a break, or
while listening, without picking up.

**The room's half** is `onCall`, `listening`, `muted` and `mic`. The device
sends all four when it goes on the call and whenever one changes, and all of
them off when it comes off. The room clears `onCall`, `listening` and `mic`
itself when the call closes and when the member goes away, and leaves `muted`.
Friends pull a mic only from a member who is here, on the call, and has one.

None of the device's half is saved. A reload during a yap break forgets that
you hung up and that you muted, so with the mic allowed you are back on the
call and live.

Invariants:

- `noMicBeforeBreak`: the call a session opens before work never joins on its
  own.
- `muteIsYours`: nothing but its button moves mute, for as long as the page
  stays open.
- `halvesAgree`: the room's half says what the device's half says. **Not kept**
  when a socket drops and comes back. The room takes the member off the call,
  and the device, still on it, has nothing new to send. Their page says they
  are on the call, and everyone else sees them off it and stops pulling their
  mic. Joining the call while the socket is down does the same.

## A pomo

`src/client/lib/ledger.ts` holds every rule here as pure functions.
`afterClockChange` moves the ledger when the clock changes, whoever changed
it, and `afterJoin` catches it up once when the device joins.
`src/client/SessionPage.tsx` holds the ledger, applies each step to the latest
of it, and saves each field as it changes. Everything in this section stays on
the device: the room hears the member's intention and nothing else.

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
  [*] --> run : a clock change leaves work running, with no pomo open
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
  closed --> [*] : deleted by hand
  answered --> [*] : deleted by hand
```

- Pressing an answer saves it on the pomo at once. Pressing the chosen answer
  again takes it back. `confirmed` is worked out again on every press, and is
  not touched otherwise.
- A jump back is a `nudge` back past the start of a break. It reopens the
  pomo the card is asking about, with `finished`, `onTask` and `confirmed`
  cleared and its note and worked time kept. With no such pomo, work running
  opens a new one.
- A pomo under a minute is dropped when work ends, unless it has an answer or
  a note.
- Any change that leaves work running opens a pomo if none is open, a stretch
  or new lengths included. So a pomo closed by hand while the clock runs is
  followed by a new one at the next change, not at once.
- `reset` and `end` during work pause the open pomo rather than close it.
- A note holds only what the person wrote. It starts empty.

**The edit dialog** can put a pomo in any state by hand, both answers included.
It holds a draft and the pomo as it was when the dialog opened (`editing`).

| Event  | Guard                                                                                                          | What it does                                                                                       |
| ------ | -------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| Save   | The day and times read as such, the end is not before the start, and no other pomo is open if the end is empty | Changes only the fields the person changed, on the pomo as it is by then. An empty end reopens it. |
| Delete | The pomo was closed when the dialog opened                                                                     | Takes it out of the ledger.                                                                        |
| Cancel | none                                                                                                           | Nothing.                                                                                           |

Reopening a pomo, or renaming the open one, moves the intention with it.
Closing one leaves the intention as it was.

Times changed by hand drop the worked time, and the pomo counts from start to
end from then on.

### The card and the next intention

Beside the pomos, the ledger holds three things for the card, all saved on the
device so a reload keeps them:

- **the pomo being asked about** (`askingId`): one pomo's id, or none.
- **the next intention** (`nextIntention`): the line drafted under "Next up".
- **the last pomo asked about** (`lastAskedId`): the id of the last pomo a
  break asked about, for a jump back out of the work that follows.

All three belong to the saved work day, as the intention does: a visit that
starts a new day starts without any of them. A day that starts mid-visit is
under [The work day](#the-work-day). A line typed on the front page
starts fresh too. It becomes the intention, and nothing is being asked about.
With that line left blank the visit joins as any other does.

The card shows while the clock is in a break, the pomo being asked about is in
the ledger and closed, and History is not open. It is not a dialog and waits
behind nothing.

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
- A break turns to work whether the clock runs or not, so the next intention
  becomes the intention, and reaches the room, on a cross into stopped work.
- Typing in the intention box changes the intention and the open pomo's
  together. The edit dialog changes only the pomo's.

When a break turns to work with a pomo being asked about and none open, the
intention becomes:

```mermaid
flowchart TD
  D{"is a next intention typed?"} -->|yes| N["the next intention"]
  D -->|no| F{"was the pomo answered Finished?"}
  F -->|yes| E["empty"]
  F -->|"no: Still going, or not answered"| K["what it was"]
```

A pomo deleted while it was being asked about takes the card with it, and still
counts as asked about here. With no pomo being asked about, the intention stays
what it was.

Invariants:

- `onePomoOpen`: at most one pomo is open. No step opens or reopens one while
  another is open, and joining closes all but the last.
- `filedOnce`: for every clock change the ledger is told of, a pomo that ran a
  minute or more is in the ledger exactly once, and a jump back reopens the
  pomo being asked about rather than making a second.
  `src/client/lib/ledger.test.ts` walks every run of four commands. What the
  ledger is not told of is under [promise 3](#promises-and-where-they-are-kept).
- `intentionIsOpenPomos`: while a pomo is open, the intention is that pomo's
  intention, however the pomo came to be open.
- `intentionHoldsInBreak`: no step changes the intention while the clock stays
  in a break. The one exception is a pomo reopened by hand, whose intention
  becomes the intention.
- `privateStaysHere`: no request to the room has an answer, a note or a next
  intention in it. `connection.ts` sends a name and an intention, a pick, a
  place on the call, a video's length, and commands.
- `ledgerNeedsNoRoom`: no step here waits for a connection.
- `ignoringChangesNothing`: a break that passes with the card untouched leaves
  the pomo as it was filed.

### Looking back

`src/client/lib/history.ts` turns the pomos into the two History views, as pure
functions of the pomos and the time. They read only what this device saved. Until
the page has joined the room, a pomo that a closed tab left open is shown ending
at its full length at most.
Weeks run Monday to Sunday, in work days.

`src/client/components/History.tsx` holds the view's own state, which starts
over each time History opens:

| State     | Starts as                    | Moved by                                               |
| --------- | ---------------------------- | ------------------------------------------------------ |
| `mode`    | week                         | Week, Average                                          |
| `monday`  | the week being worked in     | The arrows, each off when there is no week that way    |
| `weekday` | the day being worked on      | Pressing a day, or a block in it. Both views share it. |
| `pressed` | none, and none on a new mode | Pressing a block in the average, which marks its row   |
| `now`     | the time it opened           | A timer, every 30 seconds                              |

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

Invariants:

- `noAnswerGuessed`: a missing answer is an outline and "Not answered", and
  adds to no count or colour of answers.
- `averageSaysItsWeeks`: an average never shows without its count of weeks and
  which one was left out, or that none was.

### Joining

`afterJoin` runs once, when the connection is first live and before any change
from the room arrives, on the latest ledger:

| The clock is                         | The ledger holds                | Then                                                                                                                                                               |
| ------------------------------------ | ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| in the work phase a pomo is open for | that open pomo                  | It carries on, with its worked time caught up, and the intention is its own.                                                                                       |
| past that work phase                 | an open pomo a closed tab left  | It closes at the earlier of now and its full length, not answered. No card shows for it, no pomo is being asked about, and the last pomo asked about is forgotten. |
| in a break                           | a closed pomo being asked about | The card comes back with its answers and the next intention.                                                                                                       |
| in work, running or stopped          | a closed pomo being asked about | Work started while the device was gone: the intention is set as above, once.                                                                                       |
| running work                         | no open pomo                    | A pomo opens.                                                                                                                                                      |

The device cannot tell which work phase the clock is in, only that it is in
work and not fresh. It takes that as the work phase the open pomo is for. So a
device that comes back in a later work phase carries on with the old pomo, and
counts the time it was away as worked. A pomo paused by `reset` closes if the
page reloads before the clock starts again. The ledger does not know sessions
apart, so the same goes for a pomo left open in another one.

If the visit came from the front page and the clock is stopped, the page then
presses start, once.

### The work day

Each pomo is filed under a work day, which rolls over at 4am by the device's own
time. The ledger holds the day being worked on (`day`), saved on the device, and
whether the day question is up (`askDay`). The day is worked out when a visit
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
- `dayIsCurrent`: a pomo that opens more than three hours after the last one is
  filed under today.

## Keeping devices in step

These come from running one clock across many devices, not from a feature.

**The connection.** `src/client/session/connection.ts`. `status` is connecting
until the device has server time and the clock, members and track lengths, then
live for good. If the request for server time fails it stays connecting, and
nothing tries again until a reload. It has no state for a lost socket; party-db
reconnects on its own and replays each change it missed, in order.

**What a device shows.** `row` is the room's latest clock. `pending` holds this
device's commands the room has not answered.

| Event                                      | What it does                                                             | Tells the page |
| ------------------------------------------ | ------------------------------------------------------------------------ | -------------- |
| A press                                    | Shows the predicted clock at once, adds to `pending`, sends the command. | yes            |
| The device's own timer reaches the end     | Applies `rollover` itself, without waiting.                              | yes            |
| A row from the room                        | The chart below.                                                         | see below      |
| An answer with no row, or a failed request | That press is answered. With none left, shows the room's clock.          | no             |

```mermaid
flowchart TD
  R["a clock row arrives"] --> S{"newer than the one held?"}
  S -->|no| X["ignored"]
  S -->|yes| O{"one of this device's commands?"}
  O -->|yes| P["that press is answered; with none left, show the room's clock"]
  O -->|no| RO{"a rollover this device already made?"}
  RO -->|yes| Q["taken quietly"]
  RO -->|no| C["shown at once, and the page is told"]
```

A row from another member shows at once even while a press is unanswered.
"Tells the page" means a `change` for the ledger and the sounds, and a `video`
for the players. Every other request (`member`, `vote`, `voice`, `track`) is
sent once and never again if it fails.

Invariants:

- `revisionOnlyRises`: the held row's `revision` never goes down.
- `videoMovesOnce`: each command reaches a device's video at most once.
- `pageHearsEveryChange`: every phase change and every start or stop the clock
  shows is told to the page. **Not kept** when the room does not do what a press
  predicted: the clock goes to the room's version and the page is not told. It
  happens when the request fails, and when another change reaches the room
  first. "Skip to break" with no connection puts the clock back in work while
  the ledger has already ended the pomo. Two people pressing it together leaves
  the room in work, and the ledger of whoever's press came second in a break. The
  other hears the second press as anyone's change, and starts a new pomo.

**Server time.** `src/client/lib/server-time.ts`. The offset starts as a
guess from the wall clock, is measured once on joining, and moves after that
only when a message shows it is more than 100 ms off. The clock on the page
follows it. The ledger does not: a pomo's times come from the wall clock at the
moment the page hears of a change. A device that slept through the end of a
pomo hears of it on waking, and files the time it slept as worked.

## In the page

Smaller machines that belong to one device's page. They are React state in
`src/client/SessionPage.tsx` unless another file is named, and a reload starts
all but the settings and the member id over.

### From the front page to a session

`src/client/App.tsx`. The path decides: `/s/<id>` is that session, and anything
else is the front page.

| Event             | From       | To                                                                     |
| ----------------- | ---------- | ---------------------------------------------------------------------- |
| "Start working"   | front page | A new session, `opened` with the line typed. It starts the clock.      |
| Opening an invite | anywhere   | That session. Nothing is pressed.                                      |
| Back or forward   | either     | What the path says, with `opened` cleared, so no session starts again. |

Leaving a session's page closes its connection.

### The players

`src/client/lib/player.ts`, called from `SessionPage.tsx`. Each phase has one
YouTube player. For each, the page keeps the track that is up (`tracks`), what
it last told the player and when (`told`), and whether the player has ever
played (`played`).

The current phase's player is told to play while music plays, which is while
the clock runs outside a yap break. Every other player is told to pause. A
player's own report counts as a click on the video when it goes against that:

| Player reports | Whose           | Only if                                                                 | Becomes                                                      |
| -------------- | --------------- | ----------------------------------------------------------------------- | ------------------------------------------------------------ |
| playing, cued  | either          | the room has no length for it                                           | the track's length is sent to the room                       |
| ended          | either          | always                                                                  | the next track in that playlist                              |
| playing        | the other phase | not told to play in the last 800 ms                                     | `skip` if the clock is stopped, else a dialog asks to switch |
| playing        | the current one | the clock is stopped, last told was not play, over 800 ms ago           | `start`                                                      |
| paused         | the current one | the clock runs, it has played, last told was not pause, over 800 ms ago | `pause`                                                      |

The 800 ms does not cover the other phase's player being told to pause. A
player that reports playing just after a phase change can bring the switch
dialog up with nobody having clicked.

**Sound blocked.** If a player told to play is not playing 1.5 seconds later,
the browser has blocked the sound (`musicBlocked`). The page says so with a
button, and that or the next click or key anywhere tries again. It clears when
the player plays, and does not show while no music should.

**A track picked by hand** loads and plays if its phase is current and the
clock runs. That is also true in a yap break, so picking one there plays music
over the call.

Both players stay on the page in every phase, and while History is open, so
either can be clicked. The
current phase's is the larger, and in a yap break, when neither plays, they are
the same size. Neither is ever smaller than 200 by 200 px, and nothing on the
page is drawn over them except an open dialog: each playlist opens below its
own player. A phase with no videos has no player, and says so in its place.

### A phase change

When the phase changes, `src/client/components/PhaseGround.tsx`
keeps the last phase's colour behind the page and spreads the new one over it
from the middle of the clock. The clock shrinks in a break and the players
trade sizes at the same time. With "Less motion" on, or when the system asks for
reduced motion, all of it happens at once. A change of phase rings, a start
beeps, and any other change clicks.

### History, open or closed

The "History" button puts the
history views where the intention box or the card, the clock and its controls
were, and "Back to the clock" puts those back as they were. Nothing else moves: the clock keeps
running, the players stay mounted at their own size below the views, and the
side column keeps the time left, the call, the vote and today's pomos. A phase
change leaves History open. "＋ set your task" in the roster closes it.

### A small screen

Below 1024 px the two columns become one, down to 360 px
wide, in this order: the call, the intention box, the clock and its controls,
the vote, the card, the phase's progress, the members, the players, today's
pomos. History takes the place of the intention box. In a dance break, or
working alone, the players come before the members. The clock, the call and the
vote always come before the card, so it pushes none of them down.

The header stays put and the column scrolls beneath it, not behind it, so the
header is never over a player. Whenever the big clock is out of view, for having
scrolled away or because History is open, the header shows the time left in
place of the app's name. Pressing "History" or "Clock" goes back to the top.

Below 640 px the card (`src/client/components/ReviewCard.tsx`) asks one
question at a time. Which step shows comes from the answers, and only whether
the line is open (`redoing`) is the card's own state:

```mermaid
stateDiagram-v2
  state "Did you finish?" as finish
  state "Stayed on task?" as task
  state "folded into a line" as folded
  state "both questions, open" as both
  [*] --> finish : a new pomo to ask about
  finish --> task : answered, not on task yet
  finish --> folded : answered, on task already
  task --> folded : answered
  finish --> both : the line is pressed, on task answered
  task --> both : the line is pressed
  folded --> both : the line is pressed
  both --> folded : the line is pressed, both answered
  both --> task : the line is pressed, only finish answered
  both --> finish : the line is pressed, finish not answered
```

What is answered shows in the line. "Next up" shows throughout, answered or
not. Taking both answers back with both questions open removes the line and
leaves them open.

Below 1024 px every control is at least 44 by 44 px except a block in History,
whose height is its time. Each block of a week has a row in the day's list that
opens the same dialog.

### Dialogs

Each dialog belongs to the state that wants it, and `src/client/lib/dialogs.ts`
shows the first that is wanted, in this order:

| Dialog     | Wanted while                                                                     | Stops being wanted when                          |
| ---------- | -------------------------------------------------------------------------------- | ------------------------------------------------ |
| settings   | `showSettings`                                                                   | Done, or dismissed                               |
| editing    | `editing` holds a pomo                                                           | Saved, deleted, or dismissed                     |
| the switch | `confirmSwitch` names a phase                                                    | Yes, no, dismissed, or the phase changes         |
| the day    | `askDay`                                                                         | Either answer, or dismissed, which means "Still" |
| the name   | no name in the settings, another member is here, and it was not asked this visit | Done, dismissed, or a name is typed in Settings  |

The others wait and show once it closes. One that comes earlier in the order
takes the place of one already open, and a draft in the one it replaced is
lost. Escape, the cross and a click outside all dismiss.

The "How'd it go?" card is not a dialog. It sits in the main column where the
intention box sits in work, and nothing waits for it. Its note button opens
the editing dialog for the pomo it is asking about. When work starts, other than by a
jump back, while someone is typing in "Next up", the intention box takes the
focus and the typing carries on there.

Invariant, `oneDialog`: at most one dialog shows, and the card is never one.

### Settings

`src/client/lib/settings.ts`. Each change is saved as it is made.

| Setting                | What it gates                                                           |
| ---------------------- | ----------------------------------------------------------------------- |
| `name`                 | What friends see, and whether the name is asked for                     |
| `lessMotion`           | The spreading colour, the swaying clock, and the ring's pulse           |
| `videos`               | Each phase's playlist                                                   |
| Work and break minutes | Not a setting of the device: each change sends `durations` for everyone |

### The smallest ones

| State              | Where                           | Moves                                                                                                     |
| ------------------ | ------------------------------- | --------------------------------------------------------------------------------------------------------- |
| Invite             | `copied`                        | "Invite" to "Link copied" on a press, and back after 2 seconds. Refused by the browser, it does not move. |
| The big clock      | `clockInView`                   | In view or out of it, which decides the header's clock                                                    |
| A playlist         | `<details>` in `PhaseVideo.tsx` | Open or closed. The browser holds it.                                                                     |
| A pasted link      | `draft`, `invalid`              | Typing clears the error. "Add" adds the video, or says it is not a link.                                  |
| How the vote works | a popover in `VotePanel.tsx`    | Open or closed. The browser holds it, and a click outside closes it.                                      |
| Video titles       | `titles` in `lib/youtube.ts`    | The id until the title comes. One that never comes stays the id.                                          |
| The member id      | `pomoduo:member`                | Made on the first visit, then never changes                                                               |

## The design demo, screen by screen

The design demo is a click-through of thirteen beats, kept outside this
repository. Each is a state the app has, except the last.

| Beat | Screen               | State                                                                | Controls, and the event each fires                                                                                  |
| ---- | -------------------- | -------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| 1    | The front page       | No session                                                           | The line: typed. The start button: a new session, then `start` once joined.                                         |
| 2    | Working alone        | Work running, pomo open and running, call closed                     | Play and pause: `start`, `pause`. Plus and minus: `stretch`. History: open. The intention: typed, sent to the room. |
| 3    | Both playlists open  | The same, playlists open                                             | A track: picked, on this device only. A pasted link: added to this device's settings.                               |
| 4    | Friends arrive       | The same, two more members here                                      | Invite: `copied`. Each friend: `open`, then `member`.                                                               |
| 5    | The vote             | The same, picks cast                                                 | A kind: `vote`                                                                                                      |
| 6    | The call rings       | Yap break running, call open and ringing, pomo filed and asked about | Join: pick up                                                                                                       |
| 7    | On the call          | The same, on and talking                                             | Mute: mute. Leave: hang up. Nudge, beside a friend not on yet: nothing in the app.                                  |
| 8    | The card             | The same, answers given                                              | Each answer: saved. "Next up": the next intention. On a phone, the folded line: reopens the questions.              |
| 9    | The next pomo        | Work running, call closed, next intention now the intention          | As beat 2                                                                                                           |
| 10   | A dance break        | Dance break running, call closed, the card up                        | As beat 8                                                                                                           |
| 11   | History, by week     | Work fresh, History open, `mode` week                                | The arrows: `monday`. A day: `weekday`. A block: shows its details; in the app it opens the edit dialog.            |
| 12   | History, the average | The same, `mode` average                                             | Week and Average: `mode`                                                                                            |
| 13   | A closing card       | None. It belongs to the demo.                                        | Links out                                                                                                           |

Where the demo implies something the model does not have:

- A friend can be nudged onto the call, and the button remembers it was pressed.
- The call shows how long it has been open, who is talking, and your mic's
  level.
- A week's day list groups pomos by task. The app lists each pomo.
- On a phone, "Next up" waits until both questions are answered, and reopening
  the questions clears both answers. The app shows it throughout and clears
  nothing.
- In a yap break there is no way to open the music. The app leaves both
  playlists open to a press.
- With History open the side column goes. The app keeps it.
- The most unusual week is judged by focus as well as time. The app uses time
  alone, so an unanswered pomo is never guessed at.

What the app has that no demo screen shows:

| State                                    | What the app shows today                                                                                  |
| ---------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| Connecting                               | A stopped 25:00 and "Joining the session…". The controls can be pressed. No side column but today's list. |
| Never reached the room                   | The same, for good                                                                                        |
| Connection lost after joining            | Nothing. The clock runs on and rolls over by itself. A press shows, then undoes itself without a word.    |
| A pick, a name or an intention not sent  | Nothing. A pick simply does not light.                                                                    |
| Paused, or stopped at the top of a phase | "Resume" and "left, paused", or "Start" and "to go"                                                       |
| Work crossed back into a break           | The break it was, the card for the last pomo, and the call open if it was a yap                           |
| Joining in work                          | The clock where it is, and, if it runs, a pomo that opens there                                           |
| Joining in a break                       | The break with no card, unless this device filed a pomo it was asking about                               |
| Joining a yap break with the mic allowed | On the call at once                                                                                       |
| A friend who is away                     | Greyed, "away", for ten minutes                                                                           |
| Session over, and someone comes back     | A fresh clock, and "Everyone left, so the session ended"                                                  |
| The call open before any work            | The call, not ringing until someone is on it                                                              |
| Mic not asked for yet                    | "Allow the mic" under the phase's progress                                                                |
| Asking for the mic                       | "Asking for the mic…"                                                                                     |
| Mic refused, missing or busy             | On the call and listening, with a sentence on what went wrong                                             |
| Call coming up                           | "Getting your mic on the call…"                                                                           |
| No Realtime app on the server            | The same, then after 10 seconds that the mic has not reached the other side                               |
| Hung up                                  | The call without the ringing, and "Join the call"                                                         |
| Sound blocked                            | "Play the music", and why                                                                                 |
| YouTube itself blocked                   | Two dark boxes and no word                                                                                |
| A playlist with nothing in it            | A line asking for a link                                                                                  |
| A break after a pomo under a minute      | No card, and no intention box either                                                                      |
| No pomos yet                             | "no pomos yet" in the list, "No pomos" for a week                                                         |
| No complete week                         | That the average needs one                                                                                |
| Past 4am                                 | The day question                                                                                          |
| No name, and a friend here               | The name dialog; the friend sees "someone"                                                                |
| A video of the other phase clicked       | The switch dialog, or the switch itself with the clock stopped                                            |

## Promises and where they are kept

The promises are in [`architecture.md`](architecture.md#promises).

| Promise                                      | Machine                                                                | Invariants                                         | Kept?     |
| -------------------------------------------- | ---------------------------------------------------------------------- | -------------------------------------------------- | --------- |
| 1. A friend sees your intention only         | [The card and the next intention](#the-card-and-the-next-intention)    | `privateStaysHere`, `intentionHoldsInBreak`        | Not fully |
| 2. The card stands in nobody's way           | [Dialogs](#dialogs), [A small screen](#a-small-screen)                 | `oneDialog`                                        | Yes       |
| 3. Every pomo is in the ledger exactly once  | [A pomo](#a-pomo), [Keeping devices in step](#keeping-devices-in-step) | `filedOnce`, `onePomoOpen`, `pageHearsEveryChange` | Not fully |
| 4. Nothing is lost by ignoring the card      | [A pomo](#a-pomo)                                                      | `ignoringChangesNothing`                           | Yes       |
| 5. No answer is guessed                      | [Looking back](#looking-back)                                          | `noAnswerGuessed`                                  | Yes       |
| 6. The views and the card need no connection | [Looking back](#looking-back), [Joining](#joining)                     | `ledgerNeedsNoRoom`                                | Not fully |
| 7. An average says its weeks                 | [Looking back](#looking-back)                                          | `averageSaysItsWeeks`                              | Yes       |
| 8. Nothing is only in a hover                | None. It is a rule for the page.                                       | none                                               | Yes       |
| 9. The video is never covered or too small   | [The players](#the-players)                                            | none                                               | Not fully |
| 10. Solo keeps working                       | [The break vote](#the-break-vote), and all of the above                | `soloKeepsTally`                                   | As above  |

**1. A friend sees your intention only.** Answers and notes never leave the
device. A next intention can reach the room before you start work on it, two
ways:

- The clock is stopped in a break and someone presses "Shorter" or "Forward a
  minute" past its end. Work is now stopped at the top, and the next intention
  is already the intention, which the room hears 400 ms later. An empty session
  that ends during a break does the same when you come back.
- You press "Back to work" and the request fails, or the room had already
  turned to work and the press turns it back. The clock returns to the break,
  the ledger has moved on, and the next `member` request that gets through
  carries the line.

**2. The card stands in nobody's way.** Its "Add a note" button opens the
editing dialog, which does cover the clock, the call and the vote until it is
closed. That is a press, not the card.

**3. Every pomo is in the ledger exactly once.** It holds for every change the
ledger is told of. These are the ways around it:

- A press the room does not act on as predicted (`pageHearsEveryChange`).
  "Skip to break" with no connection, 40 seconds into a pomo, drops it. The
  clock goes back to work and runs to the end with no pomo open, and those 24
  minutes are in no ledger. Later than a minute in, the pomo is filed short.
  Any other clock change in that work phase opens a new pomo for the rest.
- Another change that crosses yours. "Start over" reaching the room just before
  your "Start" leaves the pomo stopped while the clock runs. Two jumps back at
  once can leave one pomo open through a break and into the next work phase.
- A page that rolls over by itself just before someone's "+1 min" arrives. It has
  filed the pomo, the row takes it back to work, and a stretch is not a jump
  back, so a second pomo opens for the same work phase. Nothing was lost and
  nobody was away.
- The device was not there to see the clock move. A pomo closed on joining is
  not being asked about, so a jump back into work from that break opens a
  second pomo for the same work phase. A jump back into work while the device
  was away looks like work starting, so joining opens a second pomo too. The
  tests call both decided.
- A device that comes back in a later work phase carries on with the old pomo,
  so two work phases are one pomo. The tests call this a known limit.
- Two tabs of one browser each hold the whole ledger and save over each other.
  Both open a pomo of their own for the same work phase, and the last to save
  wins.
- The end of a pomo set by hand while the clock runs. The rest of that work
  phase is in no pomo until the clock next changes.

**6. The views and the card need no connection.** On a page that has joined,
both hold. Reload with no way to reach the room and the views still work. The
card does not come back, because the page shows a work clock until it joins.
With no network at all the page itself does not load: nothing keeps a copy of
the app on the device.

**9. The video is never covered or too small.** The sizes hold. Any open dialog
is drawn over the whole page, players included, while the video may be playing.

**10. Solo keeps working.** A room of one keeps and breaks the same promises. A
failed press is the one that matters there, since nobody else is moving the
clock.

## The specs

`specs/` holds these machines as a model in [Quint](https://quint-lang.org), and
checks the promises that are about state: 1, 3, 4, 5, 6, and 10. The other four
are about the page.

- `pnpm spec` checks the types and runs the named tests. It is not part of
  `pnpm check`, because it takes more than ten seconds.
- `pnpm spec:full` is a first draft. It takes random runs with fixed seeds, then
  every run of some smaller models. It needs Java and takes several minutes.

| Module                             | What it covers                                                                                 |
| ---------------------------------- | ---------------------------------------------------------------------------------------------- |
| `clock.qnt`, `vote.qnt`            | The clock and its commands, the break vote and the bank.                                       |
| `session.qnt`                      | The room: the roster, sockets, the alarm, the end of an empty session, the call's column.      |
| `call.qnt`                         | A device's half of the call, on or off.                                                        |
| `ledger.qnt`                       | The pomos, the card, both intentions, and joining.                                             |
| `device.qnt`                       | A press and its answer, rows from the room, the device's own timer, reloads.                   |
| `pomoduo.qnt`                      | One room with its devices, all that can go wrong between them, and the promises as properties. |
| `clockCheck.qnt`, `roomCheck.qnt`  | The clock's invariants, and the room's and the call's, on their own.                           |
| `scenarios.qnt`, `pomoduoTest.qnt` | Named paths, and what each comes to as built.                                                  |
| `faults.qnt`                       | Mistakes put in on purpose, to show that the checks notice.                                    |
| `instances.qnt`                    | The sizes the product is checked at.                                                           |

A minute is the smallest step of time, work is two of them and a break is one.
Notes, "Stayed on task?", the edit dialog, the work day, two tabs, muting and the
players are left out.

A promise the app breaks today is a test that passes and says so, such as
`aFailedSkipLosesThePomoTest`. When the app changes, change the model with it, and
that test will fail.

This is a first pass. What follows is from the named tests and from checking small
models: one device followed, a friend who presses, and at most three presses.

**As built.** Promises 4 and 5 held on every run checked. So did promise 3 for as
long as no press was lost, no two changes crossed, and nobody was away. Otherwise
promise 3 fails in the ways listed [above](#promises-and-where-they-are-kept), and
so do promise 1 and the card on a reload with no connection.

The specs model the app as it is. Each proposal under
[Simpler than this](#simpler-than-this) has its own model in `specs/proposals/`,
and `pnpm spec` runs each one's named tests.

## Simpler than this

Seven proposals were modelled against the paths in `specs/scenarios.qnt`. Each is
a folder under [`specs/proposals/`](../specs/proposals/) with its model, its
scorecard and what was not checked. These are proposals only: nothing in the app
does any of this.

The machines above are complex for two reasons, and most broken promises sit
where the two meet:

- A device writes down what it works out from the clock it is showing at that
  moment: the ledger, the card, both intentions. A change it misses, sees twice,
  or predicted and the room never made is then on record, and some of it is sent
  to a friend.
- The clock says which phase it is in and not which work phase, so a device
  cannot tell the work it left from the work it came back to.

Predicting a press is one source of a wrong picture, and not the only one. With no
prediction at all (`room-only`), eight of the failing paths close and seven
still fail. With prediction kept and work phases numbered (`numbered-work`), every lost,
doubled or merged pomo closes.

### Recommended: one record

[`specs/proposals/one-record/`](../specs/proposals/one-record/). Written from
scratch, with three kinds of state:

| Kind           | What is in it                                                                                                          | Who writes it                         |
| -------------- | ---------------------------------------------------------------------------------------------------------------------- | ------------------------------------- |
| The room's     | The clock and its work number. A work row per number: when it began, how long it ran, when each member was first here. | The room only                         |
| A person's own | By work number: the intention, the note and the two answers.                                                           | That person's typing and presses only |
| The picture    | The last rows from the room, read at the time it is, with the person's own notes.                                      | Nobody. It is not state.              |

- The work number goes up when the clock enters work going forward. A jump back
  into work keeps the number, so the work phase you jump out of and return to is
  one pomo.
- The room writes the work row in the same commit as the clock row, from one
  function, on every press and every alarm.
- A pomo in the ledger is a work row the person was here for, with their notes
  for that number. The card is up in the break after one.
- "Next up" is the intention for the next number. It is one field, so nothing
  moves when work starts.
- What is sent as a member's intention is the line for the work the room's own
  row shows running.
- A device saves the last rows it was sent, so a reload with no connection shows
  what it showed.

A press the room has not answered may be drawn on top of the picture, and is
dropped when it is answered or fails. Nothing stored or sent is worked out from
it. The model has this as a switch and walks both settings side by side: the
room's rows, the notes and every message stay equal. So whether a press shows at
once or after a round trip is a choice for the page, and can change later.

Three properties, each shown on every run of small models (two devices, two
presses, one trouble) and on random runs of larger ones, not for any length:

- `quietMeansSame`: a connected device with nothing on its way shows the room's
  clock, and a ledger of the room's rows and its own notes. Any two such devices
  show the same.
- `picturesDoNotRipple`: what is stored and sent is the same with unanswered
  presses drawn or not.
- `quietComes`: once presses and troubles stop, one alarm and two rounds of
  deliveries leave every device quiet. Shown for one order of delivery; for any
  order, only that quiet comes in the end.

**What it keeps.** Promises 1, 4, 5 and 6 on every named path. Promise 3 for
every path that breaks it as built: there is one row per work number and one
writer, so a pomo has nowhere to be lost, doubled or merged.

**What it costs.**

- A whole work phase with no connection is in the ledger only if its card is
  answered. The room cannot tell a lost connection from a closed page. As built,
  that pomo is filed. A page that says when it closes would let the room go on
  counting a member who only lost the connection; that is not modelled.
- Alone with no connection, the room sees an empty session, runs on for one work
  phase and one break, and ends it. The ledger then has only what the room ran.
  This weakens promise 10 for a person who is offline for longer than that.
- With no connection the clock cannot be pressed. It goes on counting, the card
  comes up, and lines and answers can be typed.
- A pomo's times are the room's, so the edit dialog loses its day and times.
- A friend sees a line only while work runs: not before the first start, while
  paused, or in a break.
- A pomo under a minute does not show unless it was answered.
- A pomo with no line of its own shows the line of the one before, so changing
  the earlier line changes both.
- The room keeps a session's work rows after it ends, until there is a general
  room to take them. Anyone who opens the session can read when it ran and who
  was there.

**What it would change in the app.**

- `afterClockChange`, `afterJoin`, the device's own rollover, the open pomo, the
  pomo being asked about, the last pomo asked about and the next intention as a
  thing apart all go. Device fields go from 12 to 7, and the fields a clock
  change can move on the device go from the pomos and five more to none.
- `pending`, `own`, `settle` and the revision check in `connection.ts` can be a
  TanStack DB transaction whose `mutationFn` posts the command and waits for the
  room's `seq`, which party-db already supports.
- The clock row gains the work number, and the room gains a work-row table.
- Answers survive a jump back. As built it clears them.
- Pomos saved before this have no work number and keep times of their own.

Not checked: the break vote with picks, the call, the roster, sounds and players,
the work day, the note, "Stayed on task?", two tabs, two devices of one person,
anything under a minute, and any model larger than the sizes above in full.

### Recommended beside it: one call

[`specs/proposals/one-call/`](../specs/proposals/one-call/). A member's place in
the session and on the call, which `one-record` leaves out.

- **The call as one value.** The eight flags reach 49 of their 256 settings. One
  value has ten states and a step function, in a pure module tested as the clock
  is. This closes none of the four failures by itself; it removes the settings
  that four faults in the page come from.
- **Say everything again on each new socket.** The device sends its name,
  intention, pick and place on the call whenever its socket opens. This keeps
  `connectedMeansListed` and `halvesAgree`. party-db has had `transport.onOpen`
  since 0.1.0; the app is on 0.0.4.
- **The room refuses a place that cannot be.** A `voice` request while the call
  is closed, or from a member who is away, is not written. This keeps
  `closedMeansNobodyOn` and `awayMeansOffCall`. The room clears `muted` when a
  member comes off the call.

As first put, the second and third ideas each added a failure, and four more
rules close them; they are in the proposal's README. Saying the intention again
on each socket breaks promise 1 unless the intention is sent only while work
runs, which `one-record` already does.

Still open: a word sent just before a reload that arrives after it, and two tabs
of one browser, which are one member with one place. Not checked in full: the
whole proposal did not finish in five minutes.

### If the ledger stays on the device: combined

[`specs/proposals/combined/`](../specs/proposals/combined/). The smallest change
to the machines as built that keeps the promises:

1. The room numbers each work phase, and the ledger is keyed by the number.
2. No clock change clears an answer or a note.
3. The last room row is saved with the ledger.
4. The intention is sent only while the room's own row shows that work running.
5. The clock row carries a list of how long each recent work phase ran.

It closes every as-built failure of promise 3, restores promise 4, closes the
card on a reload with no connection, and closes all three ways a next intention
reaches a friend. It is not smaller: the ledger goes from 6 fields to 4 and from
25 cases to 16, and the device goes from 12 fields to 15 with two more on the
clock row. Rule 5 is `one-record`'s work rows in a tighter space. An unanswered
press still leaves a page on its own clock until a reload (`answersOutOfOrder`).

### Modelled and not recommended

| Proposal                                                       | What it showed                                                                                    | Why not                                                                                                  |
| -------------------------------------------------------------- | ------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| [`numbered-work`](../specs/proposals/numbered-work/)           | One number on the clock row closes every lost, doubled or merged pomo, with no press waiting.     | A late row reopens a pomo and clears its answer, which weakens promise 4. `combined` carries it forward. |
| [`room-boundaries`](../specs/proposals/room-boundaries/)       | With the room recording when work ran, joining needs no table of cases. Promises 1, 3 and 6 hold. | Kept prediction and the device's ledger steps beside it, so it is no smaller. `one-record` is its end.   |
| [`picture-not-record`](../specs/proposals/picture-not-record/) | A record that moves only on the room's rows closes every failure a prediction causes.             | With no connection the record waits: no card when work ends. Promises 6 and 10 are weaker.               |
| [`room-only`](../specs/proposals/room-only/)                   | No prediction closes eight paths and leaves seven.                                                | The same cost, and a press that shows nothing is pressed twice.                                          |

A CRDT such as Yjs was considered and not modelled. It merges concurrent edits
with nobody in charge. The clock has someone in charge, the room, which orders
every command and keeps time when nobody is connected, and its shared rows
already converge. What breaks today is a private record made from a passing
view, which a CRDT would leave as it is. It may fit a person's own notes across
their devices, once there is a general room.

### What this asks of party-db

- Rows kept on the device across reloads, with their cursor:
  [party-db#107](https://github.com/mhsnook/party-db/issues/107). Until then the
  app saves the last rows itself.
- A signal that a device has caught up after a reconnect, which is part of
  [party-db#89](https://github.com/mhsnook/party-db/issues/89).
- A command run on the device and in the room,
  [party-db#80](https://github.com/mhsnook/party-db/issues/80), would replace the
  app's own way of sending a press.
- Writing the clock row and a work row in one commit, and writing from an alarm,
  work in the version the app has.

### Smaller ones

These stand whichever of the above is taken up.

- **Whether a phase's music plays.** `musicPlays` leaves a yap break out, and
  `PhaseVideo` is given `phase === p && running`, which does not. One of them
  would do.
- **`confirmed`.** It is worked out from the two answers and read in one place,
  when a pomo ends. Reading the answers there would do.
- **`endsAt` and `remainingMs`.** One of the two always means nothing. A clock
  that is either running until a time or stopped with so much left could not
  hold both.
- **What is being edited.** `editing` is a copy of the pomo. An id and a draft
  would let the dialog see the pomo as it is, open or closed.

## Open

Where the code does something and nothing says whether it is meant. Lines are
as of this writing.

The clock and the session:

- A jump in a phase stretched past its length is not the size it says.
  `src/shared/clock.ts:162`
- A press the room does not follow undoes itself with no word to the ledger or
  the person. `src/client/session/connection.ts:213`
- A device whose socket was gone for ten minutes is not put back on the roster.
  `src/client/SessionPage.tsx`, `src/shared/session.ts:218`
- If the first request for server time fails, the page stays on "Joining the
  session…" for good. `src/client/session/connection.ts:114`
- The controls work while connecting. A press then moves the ledger from a clock
  that is not the room's, before the ledger has joined.
  `src/client/session/connection.ts:152`
- An answer that arrives after a newer row is ignored, and its press is never
  counted as answered. From then on the device would show its own predictions.
  It needs a socket that reconnects too far behind to be replayed, a press made
  while connecting, or two quick presses whose answers arrive out of order.
  `src/client/session/connection.ts:190`
- Each keystroke in the minutes sends the new length to everyone, so typing 45
  passes through 4. Emptying the box puts the old number back.
  `src/client/SessionPage.tsx`

The call:

- A socket that drops and comes back leaves you on the call on your own page
  and off it on everyone else's. `src/client/session/call.tsx:273`
- The room writes a place on the call when the call is closed or the member is
  away. `src/shared/session.ts:288`
- A reload in a yap break undoes a hang up and a mute.
  `src/client/session/call.tsx:124`
- After 10 seconds without a connection, someone only listening is told their
  mic has not reached the other side. `src/client/session/call.tsx:201`
- A mic that fails after the browser allowed it leaves you listening with no
  way to try again but to hang up and join. `src/client/components/CallPanel.tsx:123`
- Picking a track in a yap break plays it. `src/client/SessionPage.tsx`

The ledger:

- A device that slept through the end of a pomo counts the sleep as work. A
  reload would have stopped at the full length. `src/client/SessionPage.tsx`
- Joining a stopped clock, a pomo's time is counted up to the clock's last
  change, which may be a new length rather than the pause. It is also the room's
  time set against the device's. `src/client/lib/ledger.ts`
- One ledger serves every session, so a pomo left open in one can carry on in
  another. `src/client/lib/ledger.ts`
- Two tabs save over each other. `src/client/SessionPage.tsx`
- A save the browser refuses, for want of room, is not caught.
  `src/client/lib/storage.ts:14`
- A pomo that a jump back reopens while its dialog is up can still be deleted,
  which leaves work running with none open. `src/client/components/PomoDialogs.tsx:77`

The page:

- A name cleared in Settings with a friend here brings up the name dialog. The
  comment above it says it should not. `src/client/SessionPage.tsx`
- If the browser refuses the clipboard, "Invite" does nothing and the address is
  not shown another way. `src/client/SessionPage.tsx`
- The other phase's player reporting playing just after it was told to pause
  counts as a click. `src/client/lib/player.ts:49`
- If YouTube's script does not load, nothing says so.
  `src/client/lib/youtube.ts:48`
- Which of the demo's differences above are still wanted, the nudge most of all.
