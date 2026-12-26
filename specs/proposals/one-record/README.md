# One record

Written from scratch rather than changed from the app. There are three kinds of
state. The room keeps the clock and when work ran. A person's device keeps what they
wrote. What a page shows is worked out from the two each time it is drawn, and is
never saved or sent. A press the room has not answered can change what one page shows
for a moment. It changes nothing else.

A proposal only. Nothing in the app does this.

## The machine

### The three kinds of state

| Kind           | What is in it                                                                                                                                                                                                             | Who writes it                         |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------- |
| The room's     | The clock and its **work number**. A **work row** per number: when it began, how long it ran, how long it had run when each member was first here. Who is here, and each one's intention.                                 | The room only                         |
| A person's own | By work number: the intention and "Did you finish?". The note and "Stayed on task?" would sit beside them.                                                                                                                | That person's typing and presses only |
| The picture    | `picture` ([`world.qnt`](world.qnt)): the last rows from the room, read at the time it is, with the device's unanswered presses on top if `OPTIMISTIC` (`optimistic` in the model). The ledger and card are read from it. | Nobody. It is not state.              |

The device also saves the last rows it was sent, so that a reload with no connection
shows the same. It holds its unanswered presses in memory, for the picture.

- **The number.** Forward into work adds one. The break after work 3 is also 3. A jump
  back into work keeps the number, and a jump back out of work takes one away. So the
  work phase you jump out of and return to is one pomo. When a session ends, its
  numbers are never used again.
- **The ledger** (`ledgerOf`, [`notes.qnt`](notes.qnt)): each work row the person was
  here for that is open or ran a minute from when they were first here, with their notes
  for that number. A work phase they answered is also theirs.
- **The card** is up in the break after a pomo in the ledger.
- **The intention** for work n is the last line typed for n or an earlier number. "Next
  up" in the break after n is the line for n + 1. It is one field, so nothing moves when
  work starts.
- **What is sent** as the intention is the line for the work the room's own row shows
  running. It is sent whenever the room's copy differs. Others see it while work runs.

### What each event writes

| Event                                  | The room's rows                                           | The person's notes                                                                             |
| -------------------------------------- | --------------------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| A press reaches the room               | the clock, the number, the work row if work runs          |                                                                                                |
| The room's alarm: a phase runs out     | the same                                                  |                                                                                                |
| The alarm: nobody here for long enough | a fresh clock, a new number, no lines. Work rows stay.    |                                                                                                |
| Someone comes or goes                  | who is here; and, on coming while work runs, the work row |                                                                                                |
| The intention reaches the room         | that member's line                                        |                                                                                                |
| A line is typed                        |                                                           | the line for that number                                                                       |
| An answer is pressed in the ledger     |                                                           | the answer                                                                                     |
| An answer is pressed on the card       |                                                           | the answer. "Finished" also empties the next line if none is typed. "Still going" undoes that. |
| Rows arrive; a press fails; a reload   |                                                           |                                                                                                |

## Scorecard

### The three properties

- **`quietMeansSame`: shown on small models, and on random runs of larger ones.** A
  connected device with nothing on its way shows the room's clock, and a ledger of the
  room's rows and its own notes. So any two show the same clock and rows.
- **`quietComes`: shown on small models.** From every state reached, one alarm and two
  rounds of deliveries, in one fixed order, leave every device quiet with nothing left
  to say. In any order, it was shown only that quiet comes in the end (`comesToRest`,
  with one press and one trouble), not how soon.
- **`picturesDoNotRipple`: shown on small models, and on random runs of larger ones.**
  The model walks both settings side by side through the same events. The room's rows,
  the notes and every message stay equal. It is close to true by construction: only
  `picture` is given the unanswered presses. A line or an answer carries the number of
  the box or card it was given on. With an optimistic picture that can be work the room
  has not reached, or never does.

"Shown on small models" means every run of a model of the size given under
[What was checked](#what-was-checked), not a proof for any length.

### Promises

Every path in `specs/scenarios.qnt`, and those that broke an earlier proposal. The two
settings store the same on every one. "Holds" is for all six promises.

| Scenario                                                                                                                                         | As built                                                               | `OPTIMISTIC` false                                                                        | `OPTIMISTIC` true                                            |
| ------------------------------------------------------------------------------------------------------------------------------------------------ | ---------------------------------------------------------------------- | ----------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| `cardIsUp`                                                                                                                                       | Holds                                                                  | Holds                                                                                     | The same                                                     |
| `lostSkipEarly`                                                                                                                                  | 3: the pomo is lost                                                    | Holds. The press never shows.                                                             | Holds. The break shows until the press fails.                |
| `lostSkipLater`                                                                                                                                  | 3: filed short                                                         | Holds                                                                                     | The same                                                     |
| `lostJumpOutOfWork`                                                                                                                              | 3: filed short                                                         | Holds                                                                                     | The same                                                     |
| `bothSkip`                                                                                                                                       | 3: one of them loses the next pomo                                     | Holds. The room still skips twice.                                                        | The same                                                     |
| `resetCrossesStart`                                                                                                                              | 3: nothing is counted                                                  | Holds                                                                                     | The same                                                     |
| `bothJumpBack`                                                                                                                                   | 3: two work phases in one pomo                                         | One pomo, of one number. The as-built checks count two work phases.                       | The same                                                     |
| `oneMoreMinute`                                                                                                                                  | 3: two pomos                                                           | Holds. Your page shows the break until the row arrives.                                   | The same                                                     |
| `jumpBackAfterReload`                                                                                                                            | 3: two pomos                                                           | Holds                                                                                     | The same                                                     |
| `jumpBackWhileAway`                                                                                                                              | 3: two pomos                                                           | Holds                                                                                     | The same                                                     |
| `backInLaterWork`                                                                                                                                | 3: two work phases in one pomo                                         | Holds: two, the second from the return                                                    | The same                                                     |
| `reloadAfterReset`                                                                                                                               | 3: two pomos                                                           | Holds                                                                                     | The same                                                     |
| `connectionGoneTwoPhases`                                                                                                                        | 3: two pomos for one work phase                                        | Holds: one each, the second from the return                                               | The same                                                     |
| `intoStoppedWork`                                                                                                                                | 1: a friend sees the next intention                                    | Holds                                                                                     | The same                                                     |
| `lostBackToWork`                                                                                                                                 | 1: the same                                                            | Holds                                                                                     | Holds. Your own page shows it as the intention for a moment. |
| `answersOutOfOrder`                                                                                                                              | A press is never answered                                              | Holds                                                                                     | The same                                                     |
| `reloadWithNoConnection`                                                                                                                         | 6: the card is gone                                                    | Holds                                                                                     | The same                                                     |
| `cardWithNoConnection`, `cardIgnored`, `cardAnsweredLater`, `nextIntentionTyped`, `nextIntentionSent`, `newIntentionInNextWork`, `jumpBackAndOn` | Holds                                                                  | Holds                                                                                     | The same                                                     |
| `answersWithNoConnection`                                                                                                                        | Holds                                                                  | Holds, because the answer makes the pomo theirs                                           | The same                                                     |
| `answerBeforeTheRoom`                                                                                                                            | Holds                                                                  | Holds                                                                                     | The same                                                     |
| `overWhileAway`                                                                                                                                  | 3: one minute reads as two                                             | Holds, because the room keeps its work rows                                               | The same                                                     |
| `awayPastTheEnd`                                                                                                                                 | 3 and 10 hold: both work phases are filed                              | **Only what the room ran.** The second pomo shows until the connection is back, and goes. | The same                                                     |
| `connectionBackAfterTheEnd`                                                                                                                      | Holds                                                                  | Holds                                                                                     | The same                                                     |
| `skipPressedTwice`                                                                                                                               | Work again. The first press shows at once, so a second is less likely. | Work again. Nothing showed after the first press.                                         | Work again, as built                                         |

`pageRollsOver` has no meaning here: nothing is written when a phase runs out on a
page. `tellsIntention` stays only where there is a line to tell. `bothHear` takes in
everything waiting, because members coming and going are rows too.

Promise by promise:

- **1 holds.** What is sent reads the room's own row.
- **3 holds for work the person was connected for.** Lost, doubled and merged pomos have
  nowhere to come from: there is one row per number and one writer. What can still break
  it is the room numbering wrongly, which would reach everyone, and the rule for whose
  pomo it is. **A whole work phase with no connection is in the ledger only if you
  answer its card** (`awayForAWholePhase`). As built it is filed. This is the largest
  cost here.
- **4 and 5 hold**, apart from the last two items under
  [Still wrong](#still-wrong).
- **6 holds**, as far as the page can load at all.
- **10** is as above, with one device, and see "Alone with no connection" below.

### How much state

|                                                    | As built                 | `numbered-work`          | Here                                                                      |
| -------------------------------------------------- | ------------------------ | ------------------------ | ------------------------------------------------------------------------- |
| Model variables, less those for checking           | 3: room, devices, budget | 4                        | 2: world, budget                                                          |
| Device fields, less those for checking             | 12, one of them the call | 13                       | 7: open, online, rows held, notes, unanswered presses, and the two queues |
| Saved on the device, beside the pomos              | 5                        | 3                        | 1: the rows held                                                          |
| Fields a clock change can move there               | the pomos, and 5 more    | the pomos, and 3 more    | none                                                                      |
| In the room, for each work phase                   | none                     | a number on the clock    | the number, and 3 fields                                                  |
| Cases (`if`) in ledger and device                  | 45                       | 42, and 4 for the number | 31, the room and the network included                                     |
| Lines, less comments and blanks, ledger and device | 268                      | 300 with the number      | 320, the room and the network included                                    |

The last two rows favour the app: its room is another 151 lines and 25 cases, and its
network is in `pomoduo.qnt`. This one leaves out the call, the picks and the roster.

### What changes for someone using the app

- Pomo times are the room's, and cannot be changed by hand. **The edit dialog loses its
  day and times.** The intention, note and answers can still be changed. Deleting a pomo
  would be one more field on the note. None of this is modelled.
- A work phase counts from when you were first in the session during it, to its end,
  whether or not your page stays open.
- With no connection, the clock on the page goes on counting, the card comes up, and you
  can type and answer. You cannot press the clock: the press fails, and its buttons
  should be off.
- **Alone with no connection**, the room sees an empty session. It runs on for one work
  phase and one break, then ends it. When you are back the clock is fresh, and the
  ledger has only what the room ran.
- Going back into work keeps the answers you gave. As built it clears them.
- Pausing, or crossing into stopped work, shows a friend nothing until work runs. In a
  break they see no line.
- "Finished" leaves the next line alone if you typed one, even the same one.
- "Next up" keeps its line when "Back to work" fails, or when someone jumps back.
- Jumping back out of a work phase and in again carries on the same pomo. As built that
  is two.
- A pomo under a minute does not show, unless you answered it. Its notes stay, and it
  shows again if a jump back makes it longer.
- With `OPTIMISTIC` false, every press waits for a round trip and needs some sign that it
  was heard, or people press twice.
- With `OPTIMISTIC` true, a page can show a break, a card or a pomo for a moment and take
  it back. Sounds and players that follow the picture would do so too, as today.
- With either, your page can go into the break just before someone's "+1 min" arrives,
  and come back.

Since the setting changes nothing that is stored or sent, the app could start with it
off and turn it on later in the page alone.

### What the room and the wire gain, and what the device loses

- The clock row gains the work number. A new shared table has a row per work phase. The
  room writes both in one commit, from one function.
- Each member's row gains the last of their presses that the room has answered. Rows and
  the answer to a press are then one message, and a late one is known by its revision.
- The room keeps its work rows when a session ends. **That is where a person's pomos'
  times live** until there is a general room, which could then take them. The device
  keeps the last rows of each session it was in, and the notes. Everyone who opens the
  session can read when it ran and who was there. If the room deleted them, pomos would
  go from the ledger (`aRoomThatForgetsItsWorkRowsIsNoticedTest`).
- The device loses `afterClockChange`, `afterJoin`, its own rollover, the pomo that is
  open, the one being asked about, the last one asked about, and the next intention as
  a thing apart.

### Still wrong

Each is a passing test in [`oneRecordTest.qnt`](oneRecordTest.qnt) that says so.

- `aWholePhaseWithNoConnectionIsNotAPomoTest`: above. The room cannot tell a lost
  connection from a closed page. If pages said when they close, the room could go on
  counting a member who only lost the connection. That is one more message, not modelled.
- `aloneTheRoomEndsAndThePomoAfterGoesTest`: the same, once the room has ended the
  session.
- `anAnswerToWorkThatNeverRanStaysTest`: with no connection, your page runs on into a
  work phase, and you answer its card. The room was paused. When the real one with that
  number starts, it is already answered.
- `changingAnEarlierLineChangesALaterPomoTest`: a pomo with no line of its own shows the
  line of the one before. Go back and change that, and both change.

Not a test: a member whose page is closed keeps their last line in the room, and it shows
in the next work phase until they are back.

## What was checked

- `check.sh`, which `pnpm spec` runs: every path above with both settings at once, and
  four mistakes put in on purpose, each noticed. A clock change that clears an answer. An
  intention sent from the picture. A room that forgets its work rows. A late answer that
  moves the next line. It uses the TypeScript backend with one instance of the model. The
  default backend gave the same results.
- `check-fully.sh`, by hand, under five minutes. No property was broken in:
  - 1,000 random runs of up to 60 steps with two devices, and 1,000 with one: eight
    minutes, five presses, three lines, three answers and three troubles. A third had
    two pomos of a minute or more. A card up with no connection came in none with two
    devices and in 4 with one, so that rests on the named paths and the small models.
  - Every run of `tinyAlone` (one device, two minutes, a press, a line, an answer, a
    trouble) and `tinyTogether` (two devices, a minute, a press, a trouble).
    `comesToRest` too.
- The larger small models, once each, by hand (`SIZES`). No property was broken in:
  - `smallAlone`: one device, two minutes, two presses, a line, an answer, a trouble.
    810,258 states.
  - `tinyTogetherLine`: `tinyTogether` and a line. `comesToRest` too.
  - `smallTogether`: two devices, two minutes, two presses and a trouble. 3,150,298
    states, in 23 minutes beside other work.

A trouble is a page closed, a connection lost, or a request or an answer that fails.

What was not checked:

- Anything at a larger size in full, and the bound in `quietComes` for other orders.
- The break vote with picks, the call, the roster, sounds and players, the work day and
  the 4am question, two sessions, two tabs, and two devices of one person, whose notes
  would not meet.
- Seconds. The model's smallest step is a minute, and messages take less.
- Pomos saved before this, which have no work number and would need times of their own.
- That party-db can commit a work row with the clock row, or deliver them together. It is
  taken from the other proposals, not tested.
- Every device is taken to know the room's time.
- A page that has never joined and has no connection has no rows to show.

## Departures from the brief

- The next intention is not a field of its own. It is the intention for the next number.
- An answer does not decide the next line at view time. The card's press writes it. Read
  at view time, answering an old pomo from the ledger changed the line of the one running
  now (`aLateAnswerThatMovesTheLineIsNoticedTest` has that result).
- Whether a work phase has ended is read from the clock, not kept on its row.
