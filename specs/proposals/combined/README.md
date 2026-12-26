# Combined

Five rules together, starting from [`numbered-work`](../numbered-work/README.md).
A proposal only. Nothing in the app does this.

1. **The room numbers each work phase.** A pomo's key is that number, so jumping back
   out of a work phase and in again is one pomo. After any change, `reconciled` in
   [`ledger.qnt`](ledger.qnt) makes the ledger right for the clock the page shows. It is
   never told what changed.
2. **Answers belong to the person.** Only the person's own press changes an answer. A
   pomo that reopens keeps the ones it has. The note would follow the same rule, and is
   not modelled.
3. **The room's last row is saved with the ledger.** A page that opens with no connection
   shows the clock and the card from it.
4. **What a friend is told is worked out, not remembered to be sent.** It is the
   intention on the pomo whose number the room's own last row shows running. With none
   running, it is what was told last.
5. **The row says how long each work phase ran.** A pomo has the longer of that time and
   the minutes this page itself ran it for.

A press still shows at once, and a wrong guess undoes itself. Rules 4 and 5 read the
room's own last row, never the guess, so a guess does not reach a friend or a pomo's
room time. Once everything has arrived every device shows the room's clock and has the
ledger that fits it. The one exception is a press that is never answered, below.

## Scorecard

### Promises

"Holds" is for the named paths and the runs under [What was checked](#what-was-checked).

| Promise                    | As built  | Here                                                                                        |
| -------------------------- | --------- | ------------------------------------------------------------------------------------------- |
| 1. Friend sees intention   | Not fully | Closes both known ways. A send in the gap between two rows can still show a line, as built. |
| 3. Every pomo exactly once | Not fully | Holds unless a press is never answered. A pomo can have the wrong time in the cases below.  |
| 4. Ignoring loses nothing  | Holds     | Holds. No clock change takes an answer back, where `numbered-work` weakened this.           |
| 5. No answer guessed       | Holds     | Holds                                                                                       |
| 6. Card needs no room      | Not fully | Holds                                                                                       |
| 10. Solo                   | As above  | As above, with one device                                                                   |

### What each rule does

| Rule                    | Closes                                                                                                                                                                                              | With the rule taken out                                           |
| ----------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------- |
| 1. Numbered work        | Every lost, doubled or merged pomo in the as-built tests                                                                                                                                            | `numbered-work` has those tests. Here, `answerSkipsTheLedgerTest` |
| 2. Answers              | `answersWithNoConnection`, `answerBeforeTheRoom`, `lostSkipAnswered`                                                                                                                                | `reopeningClearsAnswersTest`                                      |
| 3. Saved row            | `reloadWithNoConnection`. The card also comes for work that ended while the page was closed, or after it opened with no connection                                                                  | `rowIsNotSavedTest`                                               |
| 4. Intention worked out | Nothing is told by a failed press, an unanswered one, a cross into stopped work, or a reconnect. Also the friend's instant double skip (`workOverBeforeItIsHeard`), which `numbered-work` left open | `intentionIsSentAtOnceTest` and two more                          |
| 5. Time on the row      | Time counted after the work phase was over (`backInLaterWork`, `overWhileAway`)                                                                                                                     | `timeOfThisWorkTest`, `timeOfTheLastTooTest`                      |

Two rules made something in `numbered-work` unnecessary. With rule 4 the next intention
no longer has to wait on the device for work to start, so that case is gone. With rule 5
the ledger has no clock of its own and no separate step for catching up.

### Paths

From `specs/scenarios.qnt`, step for step:

| Scenario                  | As built                            | Here                                                 |
| ------------------------- | ----------------------------------- | ---------------------------------------------------- |
| `lostSkipEarly`           | 3 broken: the pomo is lost          | Holds                                                |
| `lostSkipLater`           | 3: minutes missing                  | Holds, all minutes counted                           |
| `lostJumpOutOfWork`       | No test                             | Holds                                                |
| `bothSkip`                | 3 broken: one loses the next pomo   | Holds on both                                        |
| `resetCrossesStart`       | 3 broken: nothing is counted        | Holds                                                |
| `oneMoreMinute`           | 3 broken: two pomos                 | Holds: one pomo of three minutes                     |
| `bothJumpBack`            | 3 broken: two work phases, one pomo | Holds                                                |
| `jumpBackAfterReload`     | 3 broken: two pomos                 | Holds                                                |
| `jumpBackWhileAway`       | 3 broken: two pomos                 | Holds                                                |
| `backInLaterWork`         | 3 broken: two work phases, one pomo | Holds: two pomos, each with its own time             |
| `reloadAfterReset`        | 3 broken: two pomos                 | Holds                                                |
| `connectionGoneTwoPhases` | 3 broken: two pomos                 | One pomo for each work phase                         |
| `intoStoppedWork`         | 1 broken                            | Holds. Nothing to tell, so its last step cannot run. |
| `lostBackToWork`          | 1 broken                            | Holds. The same.                                     |
| `reloadWithNoConnection`  | 6 broken                            | Holds: the card is up                                |
| `answersOutOfOrder`       | A press is never answered           | **The same**                                         |
| `cardWithNoConnection`    | Holds                               | Holds                                                |
| `cardIgnored`             | Holds                               | Holds                                                |
| `cardAnsweredLater`       | Holds                               | Holds                                                |
| `nextIntentionTyped`      | Holds                               | Holds                                                |
| `newIntentionInNextWork`  | Holds                               | Holds                                                |
| `jumpBackAndOn`           | Holds                               | Holds                                                |

The paths that broke other proposals. What is said for as built is from their READMEs:

| Scenario                    | Broke                | As built                   | Here                                                    |
| --------------------------- | -------------------- | -------------------------- | ------------------------------------------------------- |
| `answersWithNoConnection`   | `numbered-work`      | The answer stays           | The answer stays, and its card is up                    |
| `answerBeforeTheRoom`       | `room-boundaries`    | The answer stays           | The answer stays                                        |
| `overWhileAway`             | `room-boundaries`    | Wrong time                 | Holds: one minute, and the next session's pomo is apart |
| `awayPastTheEnd`            | `picture-not-record` | Both work phases are there | Both are there, and the next session's pomo is apart    |
| `connectionBackAfterTheEnd` | `room-only`          | Stops at its end           | Stops at its end                                        |

### After a jump back and forward

The card comes up again for the same pomo with the answer it had: "Finished" is still
chosen (`answeredThenBackAndOn`). Pressing it takes it back. So a pomo answered
"Finished" and then worked on for longer is not asked about again. While it is open the
ledger has an answer on it.

"Next up" follows from the answer: the line typed there, or nothing after "Finished", or
the same line again. As built "Still going" writes the line there. Here an answer writes
nothing but itself, which is what lets it stay through a jump back with no more rules.

### The least that gives the right time

| On the row              | Enough?                                                                                                                                  |
| ----------------------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| This work phase's time  | No. The row has moved on when the page is back in the next one (`timeOfThisWorkTest`).                                                   |
| And the last one's      | For a page closed through one change of work phase, but not two (`timeOfTheLastTooTest`).                                                |
| One for each work phase | Yes, for any number missed. This is what is modelled: a short list on the row, kept for this visit and the last one. No table is needed. |

The list alone was not enough. Working on alone with no connection, past the end of the
session, a pomo took the room's time of nothing and was dropped. So the page's own
minutes count too, and the longer wins. That is one rule for every pomo and not a case
for this path. Those minutes have to be counted as they pass, not taken from the time of
day, or a laptop that slept would count its sleep.

It also needs the number to start over for each session (`203` in the model is the third
work phase of visit 2). `numbered-work` adds one at the end of a session, and then a work
phase worked alone past the end can have the number of the next session's first, and be
one pomo with it (`endAddsOneTest`).

## What stays open

- **A press that is never answered**, as built (`answersOutOfOrder`). An answer that
  passes newer rows leaves the older press waiting, and the page keeps its own clock
  until a reload. Pomos can then be lost. Letting a row answer its press however late it
  comes closes that path (`aLateRowCouldAnswerItsPressTest`). It was not in the brief and
  is not in the proposal, but it looks worth adding.
- **A send in the gap between two rows.** The friend presses "Back to work" and "Skip to
  break" at once. If your intention goes out after the first row and before the second,
  the friend sees your next line in the break (`workOverAsItIsTold`). They see it even if
  you typed it after the room had left that work phase (`typedAsItsWorkIsSkipped`). The
  400 ms wait makes this unlikely and does not rule it out.
- **A page closed until two sessions have ended** finds that the room has dropped the
  time. The pomo is there once, and its time is taken as up to the end of its work phase,
  as built (`overTwiceWhileAway`).
- **Time away within a work phase** counts as worked if the page is back or the phase
  runs on, as built and as the docs say (`awayWithinWork`).

New here:

- **A friend sees a line only while work runs.** One typed before the first "Start", or
  while work is paused, waits for the clock to run (`lineBeforeStart`, `lineWhilePaused`).
  This is accepted. So does one typed in the last moment of work, until the next work.
- **Minutes with no connection can count twice.** If your page and the room were in
  different work phases, your page's minutes are in one pomo and the room's in the next
  (`aMinuteBehind`).
- **Work the room never ran shares its number with the room's.** Your page runs work
  phase 2 alone while the friend has the break paused. When the room gets to work phase 2
  it is the same pomo, with all your minutes in it (`workTheRoomNeverRan`). By your own
  clock that was two.
- **A pomo can keep more time than the room ran** when the friend skipped it early and
  your page, with no connection, ran on (`skippedWithoutYou`).

## State

|                                        | As built                                                               | Here                                                             |
| -------------------------------------- | ---------------------------------------------------------------------- | ---------------------------------------------------------------- |
| Model variables                        | 4                                                                      | 6: the room's number, and its times. A seventh is for the tests. |
| Clock row                              |                                                                        | two more fields                                                  |
| Ledger fields                          | 6: pomos, next id, intention, asking about, last asked, next intention | 4: pomos, `at`, intention, next intention                        |
| Pomo fields                            | 7                                                                      | 6: open, `from`, `ran`, `own`, intention, finished               |
| Device fields, less those for checking | 12                                                                     | 15: the number shown, where the page opened, the last line told  |
| Saved on the device                    | the ledger                                                             | the ledger, the room's last row and the last line told           |
| Ways a clock change moves the ledger   | 2: `afterClockChange` (before, after, command) and `afterJoin`         | 1: `reconciled`                                                  |
| Cases in those, as `if`s               | 25                                                                     | 16, and 7 in the room for the number and the times               |
| Cases for an answer                    | 4                                                                      | 1                                                                |

The ledger is smaller and has one way in. The device and the row hold more. Guessing a
press is still there, with its pending presses and its cases for a row that arrives.

## For someone using the app

- No press waits for the room.
- An answer stays until they take it back, whatever the clock does.
- A reload with no connection shows the clock and the card. A card also comes for work
  that ended while the page was closed.
- A friend sees their line when work starts, not when it is typed before that.
- A line typed with no connection reaches the friend when it is back, if that work is
  still running. In the as-built model it is not sent again.
- Coming back to a later work phase, the first pomo has the time it really ran.

## In the wire and the room

- The clock row gains the number of the visit and of the work phase in it, and a list of
  how long each work phase has run. `apply` writes both. A running phase's time is read
  as the time left is, by adding the time since the row was written.
- Ending a session starts a new visit, and drops the times of the visit before the one
  that ended.
- No new request and no new table.
- On the device, a pomo is saved under the session, the visit and the number. Ones saved
  before this keep their ids and never reopen.

## What was checked

- `check.sh`, which `pnpm spec` runs: every path above, and four mistakes put in on
  purpose, one of them for each of rules 2, 3 and 4. Each is noticed. The tests give the
  same results on both of Quint's evaluators. It takes about 6 seconds, where
  5 was asked for.
- `check-random.sh`, by hand:
  - Six more mistakes and lesser rules, each noticed, in `lesserTest.qnt`.
  - Every run of a small model: one device, a friend who presses, four minutes, two
    presses, one line, one answer, and one press or answer lost. All of the promises held
    in 215,675 states.
  - Random runs of up to 80 steps, with lost presses, lost answers, lost connections and
    reloads: 3,000 of two devices, 3,000 of one, and 2,000 with picks and the call too.
    All of the promises held. In 2,000 more an answer could pass the rows ahead of it,
    and promise 3 broke only once a press had been left unanswered.
  - In these runs an intention is told once every row has arrived, as in the as-built
    model. Without that, they find the gap between two rows.
  - Random runs notice the mistakes for rules 2, 3 and 4. They do not notice the lesser
    rows of rule 5 in 1,500 runs. Only the named paths do.

What was not checked:

- Every run with reloads, lost connections or two devices. One device with reloads and
  two things going wrong did not finish in two minutes.
- A laptop that sleeps with the page up. The model has no sleep.
- Seconds. The smallest step is a minute, so that a failed skip under a minute in keeps
  its seconds follows from rule 5 and is not shown.
- A page opened with no connection long after the session would have ended. It rolls the
  saved clock on through at most four phases here, and what it should show is not
  settled.
- A session whose list of times grows past a day's work, and its size on the wire.
- Notes, "Stayed on task?", the edit dialog, the work day, the players, two tabs and two
  sessions, as in `numbered-work`. A time set by hand would have to win over the row's.
