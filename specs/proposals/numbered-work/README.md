# Numbered work

The room numbers each work phase and sends the number on the clock row. Going
forward into work adds one. A jump back into work keeps the number that work
phase had. A pomo's key is the session and that number, so a device no longer
works out what happened from the change it saw. `reconciled` in
[`ledger.qnt`](ledger.qnt) takes the clock and the number the device now shows,
and makes the ledger right for them: the pomo with this number is open if work is
on, every other one is closed, and a pomo that exists is reopened. It runs after
anything that changes the clock on the page, the answer to a press included, and
on joining. Running it twice changes nothing. The device still predicts its own
presses.

**What it comes to.** Numbering closes every lost, doubled and merged pomo on the
as-built paths, with one step for all of them and no rule for any one path. It
needs both halves: the number, and reconciling on every change of the clock
shown. With the number and no reconcile when a press is answered, the failed skip
still loses its pomo (`answerSkipsTheLedgerTest`). It brings one new failure: an
answer can be taken back when the page shows an old work phase again
([below](#what-is-new-and-not-all-of-it-better)). Four things are left:

- **Time away is counted as worked.** The number says which work phase a pomo
  is, not when it ended. A page closed a minute into work, and opened after it,
  files the pomo with time nobody was there for, up to the full length, as today.
- **A press that is never answered.** An answer that arrives after a newer row is
  ignored, and the page goes on with its own clock until a reload. The ledger is
  right for that clock, and it is the wrong clock. Pomos are then lost or doubled.
- **The card on a reload with no connection.** The page shows a work clock until
  it joins. This has nothing to do with the number.
- **Seconds around a failed skip.** Under a minute in, the predicted break drops
  the pomo, and the failure opens it again from nothing. In the app up to a
  minute is lost, where today the rest of the work phase is. The model's
  smallest step is a minute, so it cannot see this.

Promise 1 is not closed by the number alone. It takes one more rule, which the
number makes short: the ledger holds the work phase its intention is for (`at`),
and moves on when that number is behind and work is running. A next intention so
waits through stopped work, and goes back to being one when "Back to work" fails.
Without the wait, the first of its two paths is still broken
(`intentionDoesNotWaitTest`).

One path still shows a friend a line whose work never ran: the friend presses "Back
to work" and "Skip to break" at once, and the room has left that work phase
before your page hears of it (`workOverBeforeItIsHeard`). The as-built check calls
that broken, and the app does the same today. The work phase had begun in the
room, so it can also be read as kept.

## Scorecard

"Holds" is for the paths named and for the random runs under
[What was checked](#what-was-checked).

| Promise                    | As built  | Here                                                                                                                 |
| -------------------------- | --------- | -------------------------------------------------------------------------------------------------------------------- |
| 1. Friend sees intention   | Not fully | Closes both known ways. A work phase over at once still shows its line.                                              |
| 3. Every pomo exactly once | Not fully | Holds unless a press is never answered. One case depends on what counts as one work phase.                           |
| 4. Ignoring loses nothing  | Holds     | Weaker: a filed pomo is never lost or changed by ignoring the card, but an answer given can be taken back, as below. |
| 5. No answer guessed       | Holds     | Holds                                                                                                                |
| 6. Card needs no room      | Not fully | The same: a reload with no connection loses the card                                                                 |
| 10. Solo                   | As above  | As above, with one device                                                                                            |

### The named paths

Counted as the as-built checks count work phases.

| Scenario                  | As built                                          | Here                                                                         |
| ------------------------- | ------------------------------------------------- | ---------------------------------------------------------------------------- |
| `lostSkipEarly`           | 3 broken: the pomo is lost                        | Holds                                                                        |
| `lostSkipLater`           | Minutes missing                                   | Holds, all minutes counted                                                   |
| `lostJumpOutOfWork`       | No test                                           | Holds                                                                        |
| `bothSkip`                | 3 broken: the second to press loses the next pomo | Holds on both. The room still skips twice.                                   |
| `resetCrossesStart`       | 3 broken: nothing is counted                      | Holds                                                                        |
| `oneMoreMinute`           | 3 broken: two pomos                               | Holds: one pomo of three minutes                                             |
| `bothJumpBack`            | 3 broken: two work phases are one pomo            | Holds. See below for the same in a later work phase.                         |
| `jumpBackAfterReload`     | 3 broken: two pomos                               | Holds                                                                        |
| `jumpBackWhileAway`       | 3 broken: two pomos                               | Holds                                                                        |
| `backInLaterWork`         | 3 broken: two work phases are one pomo            | Two pomos. The first has the minute away in it.                              |
| `reloadAfterReset`        | 3 broken: two pomos                               | Holds                                                                        |
| `connectionGoneTwoPhases` | 3 broken: two pomos                               | One pomo for each work phase                                                 |
| `intoStoppedWork`         | 1 broken                                          | Holds. Its last step is gone: the intention is the same, so nothing is sent. |
| `lostBackToWork`          | 1 broken                                          | Holds                                                                        |
| `reloadWithNoConnection`  | 6 broken                                          | 6 broken                                                                     |
| `answersOutOfOrder`       | A press is never answered                         | The same                                                                     |
| `cardWithNoConnection`    | Holds                                             | Holds                                                                        |
| `cardIgnored`             | Holds                                             | Holds                                                                        |
| `cardAnsweredLater`       | Holds                                             | Holds                                                                        |
| `nextIntentionTyped`      | Holds                                             | Holds                                                                        |
| `newIntentionInNextWork`  | Holds                                             | Holds                                                                        |
| `jumpBackAndOn`           | Holds                                             | Holds                                                                        |

`nextIntentionSent` cannot run here either, as it should not. In `scenarios.qnt`
the last step of `intoStoppedWork` is kept as `intoStoppedWorkTold`, and
`thereIsNothingToTellInStoppedWorkTest` shows that it cannot run.

### What is new, and not all of it better

- **A work phase begun again is the same one.** Jump back out of work 2 into the
  break before it, and the next work is 2 again: its pomo reopens. As built it was
  filed, and a second one opens. "Start over" already keeps one pomo, and this
  does the same. But the as-built checks count two work phases there, and by that
  count this merges them, where the app does not (`backOutAndInAgain`). When two
  people jump back together the app merges them too (`bothJumpBackLater`).
- **The first work phase is an exception.** It has no break before it and keeps
  its number on a jump out, so the next work is 2 and has a pomo of its own. That
  is why `bothJumpBack` holds by the as-built count. The other rule, where the
  number stays on every jump out, was tried: "Back to work" and then back a
  minute twice opens a second pomo for the first work phase
  (`jumpOutKeepsNumberTest`).
- **An answer can be taken back by a clock that is out of date.** A pomo that
  reopens loses its answers, as on a jump back, and here a pomo reopens whenever
  the page shows its work phase again. Three ways, and as built the answer stays
  in each. The first two are modelled, and no promise checked here notices them,
  so they are named tests:
  - The connection is gone from one work phase into the break after the next, and
    the card is answered there. The changes it missed then arrive in turn, the
    work phase among them (`answersWithNoConnection`). A page that went straight to
    the newest row would not do this, and the ledger would allow it, but that is
    not modelled.
  - "Skip to break", "Finished", and then the skip fails (`lostSkipAnswered`). As
    built the pomo is also filed short.
  - "Finished", and a friend's "+1 min" arrives late.
- **A pomo closed by hand while its work runs would reopen** at the next change of
  the clock. As built a second one opens. There is one pomo per number, so the
  edit dialog would need a rule. Not modelled.

### State

|                                        | As built                                                               | Here                                      |
| -------------------------------------- | ---------------------------------------------------------------------- | ----------------------------------------- |
| Model variables                        | 4                                                                      | 5: the room's number                      |
| Clock row                              |                                                                        | one more field                            |
| Ledger fields                          | 6: pomos, next id, intention, asking about, last asked, next intention | 4: pomos, `at`, intention, next intention |
| Device fields, less those for checking | 12                                                                     | 13: the number shown                      |
| Ways a clock change moves the ledger   | 2: `afterClockChange` (before, after, command) and `afterJoin`         | 1: `reconciled` (clock, number)           |
| Cases in those, as `if`s               | 25                                                                     | 21, and 4 that work out the number        |
| Cases for a row that arrives           | 4                                                                      | 3: a rollover already made needs no case  |
| Clock changes the page is not told of  | 2                                                                      | none: there is no telling                 |

It is less state in the ledger and one number more everywhere else. The larger
gain is that the ledger depends on what the clock is and not on how it got there.

### For someone using the app

- No press waits for the room.
- When a press fails, the pomo comes back with the clock.
- Crossing into stopped work, the next intention shows in the intention box, and
  the friend goes on seeing the last one until work starts or a line is typed in
  the box.
- The card comes up for a pomo that a closed tab left open, if the page is back
  in the break. As built no card shows for it.

### In the wire and the room

- The clock row gains `work`, a whole number from 1, written by `apply`. A row
  without it reads as 1.
- No new request, and nothing else in the room changes. `end` adds one, so that a
  new visit does not reopen the last pomo of the old one.
- On the device, pomos are saved under the session and the number. Ones saved
  before this have neither and would keep their ids, never to be reopened.

## What was checked

- `check.sh`, which `pnpm spec` runs: every path above, and the new ones.
- `check-fully.sh`, by hand: seven mistakes that the checks notice. Two are wrong
  numberings, one leaves the ledger out when a press is answered, one lets the
  intention move early, and three are as-built ones about filed pomos.
- Also there, random runs of 50 steps with two devices and with
  one. Promises 3, 4, 5 and `ledgerFitsClock` held with lost presses, lost
  answers, lost connections, reloads, picks and the call, and so did promise 1
  but for the path above (`friendSeesNothingAhead`). Every minute was counted
  too, as long as no page closed. With answers passing rows, promise 3 broke only
  once a press had been left unanswered (`answeredMeansKept`). Random runs can
  miss a path.
- Also there, every run of one small model: one device, a friend who presses, two
  presses, three minutes and one lost press or answer. Promise 3 held.

What was not checked:

- Every run at a larger size. With three presses and four minutes it did not
  finish in four minutes.
- That the pomo is right by the as-built count of work phases, beyond the named
  paths. The random runs count by the number.
- Two sessions, and with them the key's other half. `at` would have to name the
  session too. Two tabs that save over each other are left out as well, though
  both would now open the same pomo.
- A session that ends while a work phase is jumped out of. `end` adds one to the
  break's number, which gives the number that work phase had, so its pomo would
  reopen on the next visit.
- An intention sent before a slow press has failed. The model, like the as-built
  one, takes requests to be answered within the 400 ms.
- Notes, "Stayed on task?", the edit dialog, the work day and the players, which
  the as-built model leaves out too.
