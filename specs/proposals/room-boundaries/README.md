# The room keeps the pomo boundaries

The room numbers each work phase and records when it ran, in the same write as
the clock row. A device no longer follows the clock to build its ledger. It keeps
only what is private to the person, in a row keyed by the work number. A pomo is
the room's record of a work phase joined with the person's row for it, worked out
when it is read. A press is still predicted, but the ledger reads only what the
room has said, so a wrong prediction never reaches it.

A proposal only. Nothing in the app does this.

## The machine

**The room's record** (`record.qnt`), one row per work phase:

- its **number**. Going forward into work takes a new one and so does a new
  session, and none is used twice. A jump back into work keeps the number. A jump
  back out of a phase that ran under a minute returns to the last that ran longer.
- its **stretches**: from when, until when. While one runs, "until" is when the
  clock will reach the end, so a phase that runs out needs no write.
- how many times a jump back has **reopened** it.
- the number of the phase whose break came **before** it.
- the revision of the clock row it was last written with, so a device can tell which
  copy is newer.

**The person's rows** (`pomos.qnt`), on the device, keyed by session and work
number: when they were first here for the phase, the intention, the answers and
how often the phase had been reopened when they were given, and the next intention
typed in the break after it.

**One step**, `caughtUp`, runs on everything the room sends, joining included: each
phase that has run since the page joined gets a row if it has none, and its
intention is settled then. Doing it again changes nothing.

What the brief asked to decide:

- **The copy.** A device saves every work row it is sent and the last clock row,
  and keeps the work rows when the room forgets them. The ledger and the card read
  that copy. A phase left running in a copy ends when the clock was due to, or when
  the device learns that the clock is in another phase, whichever is first.
- **Whose pomo it is.** Yours, if the phase ran a minute or more from when you were
  first here for it. Your time runs from then to the end of the phase, whether or
  not your page stays open. As built does the same. So ten seconds at the start of
  a phase and then a closed tab still counts as the whole pomo.
- **Across sessions.** The room can delete its record when a session ends. It must
  keep the last number, or the key must hold which session it is. A pomo keeps the
  times the device last heard.
- **When the intention is sent.** The room is sent the line on the person's row for
  the phase it is in, or on their last row before that. A row exists once the phase
  has run, or once they type in its intention box. The next intention is on the row
  of the pomo before and is never sent from there. The box shows it when work is up
  and stopped. The friend sees it when work starts.

## Scorecard

### Promises

| Promise                       | As built          | Here                                                         |
| ----------------------------- | ----------------- | ------------------------------------------------------------ |
| 1. Only the intention is seen | Broken on 2 paths | Holds                                                        |
| 3. Every pomo exactly once    | Broken on 12      | Holds. One path files a wrong time.                          |
| 4. Ignoring loses nothing     | Holds             | Holds, but an answer can be lost to a race: see new failures |
| 5. No answer is guessed       | Holds             | Holds                                                        |
| 6. No connection needed       | Broken on 1       | Holds. With no network at all the page still does not load.  |
| 10. Solo                      | As above          | As above: random runs with one device broke nothing          |

"One pomo open" and "one pomo for each number" hold by construction: the open pomo
is the one for the phase the clock is in, and rows are keyed by number. What is
checked is that a number is one work phase. The check compares it with the count of
work phases in `specs/session.qnt`. That count goes by nearly the same rule, so it
is a check of the wiring more than of the rule.

### Scenarios

Paths from `specs/scenarios.qnt`:

| Scenario                                                                                                                    | As built                       | Here                              |
| --------------------------------------------------------------------------------------------------------------------------- | ------------------------------ | --------------------------------- |
| `lostSkipEarly`                                                                                                             | pomo lost                      | kept                              |
| `lostSkipLater`                                                                                                             | filed short                    | filed whole                       |
| `lostJumpOutOfWork`                                                                                                         | minutes missing                | kept                              |
| `bothSkip`                                                                                                                  | next pomo lost for one of them | both have both                    |
| `resetCrossesStart`                                                                                                         | pomo lost                      | kept                              |
| `bothJumpBack`                                                                                                              | two phases in one pomo         | two pomos                         |
| `oneMoreMinute`                                                                                                             | a second pomo                  | one, of three minutes             |
| `jumpBackAfterReload`                                                                                                       | a second pomo                  | one                               |
| `jumpBackWhileAway`                                                                                                         | a second pomo                  | one                               |
| `backInLaterWork`                                                                                                           | two phases in one pomo         | two, the second from the return   |
| `reloadAfterReset`                                                                                                          | a second pomo                  | one                               |
| `connectionGoneTwoPhases`                                                                                                   | a second pomo                  | two pomos, one for each phase     |
| `intoStoppedWork`                                                                                                           | friend sees the next intention | stays here until work starts      |
| `lostBackToWork`                                                                                                            | friend sees the next intention | stays here, still under "Next up" |
| `reloadWithNoConnection`                                                                                                    | card gone                      | card up                           |
| `answersOutOfOrder`                                                                                                         | a press never answered         | the same, and the ledger is right |
| `cardWithNoConnection`, `cardIgnored`, `cardAnsweredLater`, `newIntentionInNextWork`, `jumpBackAndOn`, `nextIntentionTyped` | kept                           | kept                              |

`intoStoppedWork` and `lostBackToWork` end as built with `tellsIntention`. Here
nothing is waiting to be told, so that step cannot run and the paths stop before it.

Paths added here. Their as-built results, and that of `lostJumpOutOfWork`, are from
running the same steps on a copy of the as-built model, which is not kept.

| Scenario                   | As built                       | Here                    |
| -------------------------- | ------------------------------ | ----------------------- |
| `lostJumpBack`             | the answer on the card is lost | the answer stays        |
| `connectionGoneWholePhase` | a second pomo                  | two, one for each phase |
| `overWhileAway`            | wrong time                     | the same wrong time     |
| `answerBeforeTheRoom`      | the answer stays               | **the answer is lost**  |

### Closed, and new

Closes every as-built failure of promises 1, 3 and 6 in `pomoduoTest.qnt`. The
press that is never answered stays open, as prediction is unchanged.

Still open, as built: `overWhileAway`. You close the page in work, a friend skips
to the break, and the session is over before you are back. The pomo is there once,
but it says two minutes when the phase ran one. If the phase really ran under a
minute, there is a pomo where there should be none. Keeping the record after the
session ends would close it for anyone who returns to that room.

New:

- `answerBeforeTheRoom`: go back into work, out again, and answer the card, all
  before the room has answered the first press. The answer is stamped as older than
  the jump back and is dropped, so the card asks again. It takes two presses and an
  answer within one round trip.
- `lineTypedInLostWork`: a line typed in the intention box during a "Back to work"
  that then fails is kept for the next work phase, and wins over "Next up", which
  does not show it.
- The ledger is behind the clock by one round trip after a press. The card is not.
- An answer can pass older rows, as built. Until they arrive, a phase that one of
  them ended can read as running until it was due to end. The rows are taken when
  they come, whatever the order, and the ledger is then right.
- Pomos rest on the room's numbering. A mistake there reaches every ledger, where
  now a mistake stays on one device.

### How much state

|                                  | As built                                                                    | Here                                                   |
| -------------------------------- | --------------------------------------------------------------------------- | ------------------------------------------------------ |
| Model variables, less check-only | 3: room, devices, budget                                                    | 4: and the room's record                               |
| On the device, beside the pomos  | 5: next id, intention, asking, last asked, next intention                   | 1: when the page joined                                |
| In each pomo on the device       | 7                                                                           | 5, and its copy of the room's row                      |
| In the room, for each work phase | none                                                                        | 4, and the current number on the clock                 |
| Ways the ledger moves            | 3 on leaving work, 6 on entering it, 5 on running or stopping, 5 on joining | 1, for everything the room says                        |
| What the intention is            | set by 3 steps                                                              | set by 2 steps, one of them from 1 function of 5 cases |
| The room's part                  | none                                                                        | 4 cases for the number, 3 for the stretches            |
| A row arriving                   | 4 cases, one tells the page                                                 | 4 cases, none tells the ledger                         |
| Lines, ledger and device modules | 356                                                                         | 362, the room's record included                        |

The total is no smaller. What goes is the product of clock changes and
ledger states: no step of the ledger depends on what the clock was before.

### For someone using the app

- No press waits for the room.
- The friend sees your next intention when work starts, not when a stopped clock
  crosses into work.
- The card comes back for a pomo that ended while your page was closed. As built it
  is filed with no card.
- Coming back in a later work phase makes a second pomo, from when you came back.
- A page that opens with no connection shows what it last knew, not a fresh clock.
- Pomo times come from the room, so a laptop that slept through the end of a pomo
  should not file its sleep as work. The model has no sleep in it.

### In the wire schema and the room

- A new shared table with a row per work phase: number, stretches, reopened, before,
  revision.
- The work number on the clock row.
- `apply`, or a function beside it, also works out the changed work rows. The room
  writes them in the same commit as the clock row. A device runs it to predict.
- Everyone in the session can read when its work phases ran, including those before
  they came. It does not say who was there, or anything a person wrote.
- The device saves its copy itself. party-db's copy goes when the room deletes rows.
- Ending a session may delete the work rows but not the last number.

## What was not checked

- Nothing was checked in full, only named paths and random runs of up to 60 steps:
  15,000 with one device and 10,000 with two, none breaking a promise. They are
  thin in places. One run in twelve had two work phases that each ran a minute, one
  in a hundred at most had a next intention typed, and 3 in all reloaded with the card up and
  no connection. `overWhileAway` breaks `everyMinuteCounted` and random runs never
  found it.
- `ignoringChangesNothing` and `filedStaysFiled` are not asked while a row that an
  answer passed is still on its way.
- A phase counts as started the moment the clock runs in it, even if it stops at
  once. The next intention can be sent then.
- Left out, as in the as-built model: the note, "Stayed on task?", the work day,
  the edit dialog, and two tabs. The edit dialog needs new state here. Times set by
  hand would have to sit on the person's row and win over the room's, and a deleted
  pomo would have to leave a mark so that it is not given a row again.
- Pomos saved before this have no work number. They would need times of their own,
  as a hand-edited one does.
- Sounds and players still follow the clock on the page. A press the room does not
  follow still undoes itself with no word to them, so `pageHearsEveryChange` has no
  answer here. It is no longer part of promise 3.
- `everyMinuteCounted` is looser than as built. It asks that every minute you were
  connected is counted, and no more than the phase ran from when you first were.
  As built asks for exactly the first, which cannot fit time spent away.
- Every device is taken to know the room's time.
- That party-db delivers a clock row and its work rows together was read from
  `docs/architecture.md`, not tested.

## Running it

`check.sh` runs the named tests, with six mistakes put in on purpose
(`faults.qnt`), each of which the checks notice. `check-random.sh` takes random
runs, and `pnpm spec` leaves it out.
