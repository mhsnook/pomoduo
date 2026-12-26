# room-only

A device makes no prediction. A press sends its command and changes nothing on
the page. The device shows the clock on the last row the room sent, and every row
reaches the page and the ledger by the same path, in the order the room wrote
them, whoever pressed. When the device's own timer reaches the end it does not
roll over: the page waits for the room's row. The clock, the room and the ledger's
rules are as built.

The answer to a press carries no row. It comes by a request of its own, so a row
on it could pass earlier rows, and the ledger would miss a change
(`anAnswerThatBringsItsRowIsNoticedTest`).

**While the page waits at the end of a phase** it shows 0:00 in the same phase
and the same colour. There is no sound, no card and no change of music. The
controls stay on, so "+1 min" still counts if it reaches the room first.

## Result

The hypothesis holds. `pageHearsEveryChange` held on every run checked, and each
failure that came from a prediction the room did not follow is gone. With
everyone's connection up and no page reloaded, promise 3 held with presses lost
and presses crossing, which it does not as built.

It is not enough alone. A device that was away still misses changes, and still
cannot tell work phases apart. It also costs more when the connection drops: a
phase does not end on the page, no card comes, and the pomo runs on past its end.
Promises 6 and 10 are weaker than as built.

## Promises

| Promise                         | Holds? | Where                                                                                                                                                                           |
| ------------------------------- | ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1. A friend sees your intention | No     | Kept on `lostBackToWork`. Still broken on `intoStoppedWork`, and on `backToWorkPressedTwice`.                                                                                   |
| 3. Every pomo exactly once      | No     | Kept while nobody is away. Still broken by a reload or a lost connection, on the five paths below.                                                                              |
| 4. Ignoring the card            | Yes    | `cardIgnored`, `cardAnsweredLater`, `newIntentionInNextWork`                                                                                                                    |
| 5. No answer is guessed         | Yes    | `cardIgnored`, `cardAnsweredLater`                                                                                                                                              |
| 6. The card needs no connection | Weaker | A card already up still works (`cardWithNoConnection`). A pomo that ends with no connection gets no card until it is back. As built it gets one.                                |
| 10. Solo keeps working          | Weaker | Random runs with one device held the same as with two. The named paths all have two. With no connection the clock stops at 0:00. As built the phases go on turning on the page. |

## Scenarios

"Kept" means that the whole of promise 3 held, unless the row says otherwise.

| Scenario                  | As built                                           | Under `room-only`                                                     |
| ------------------------- | -------------------------------------------------- | --------------------------------------------------------------------- |
| `lostSkipEarly`           | the pomo is lost                                   | kept                                                                  |
| `lostSkipLater`           | the pomo is filed short                            | kept                                                                  |
| `lostJumpOutOfWork`       | minutes are missing                                | kept                                                                  |
| `bothSkip`                | the second to press loses the next pomo            | kept                                                                  |
| `resetCrossesStart`       | the pomo is lost                                   | kept                                                                  |
| `oneMoreMinute`           | a second pomo for one work phase                   | kept                                                                  |
| `bothJumpBack`            | two work phases are one pomo                       | kept                                                                  |
| `lostBackToWork`          | a friend sees the next intention                   | promise 1 kept, and the card and the line stay                        |
| `answersOutOfOrder`       | a press is never counted as answered               | cannot happen                                                         |
| `jumpBackAfterReload`     | a second pomo for one work phase                   | the same                                                              |
| `jumpBackWhileAway`       | a second pomo for one work phase                   | the same                                                              |
| `backInLaterWork`         | two work phases are one pomo                       | the same                                                              |
| `reloadAfterReset`        | a second pomo for one work phase                   | the same                                                              |
| `connectionGoneTwoPhases` | three pomos for two work phases, of 2, 1 and 1 min | two pomos, but the first is 4 min and runs into the second work phase |
| `intoStoppedWork`         | a friend sees the next intention                   | the same                                                              |
| `reloadWithNoConnection`  | the card is gone                                   | the same                                                              |
| `cardWithNoConnection`    | promise 6 kept                                     | the same                                                              |
| `cardIgnored`             | promises 3, 4 and 5 kept                           | the same                                                              |
| `cardAnsweredLater`       | promises 4 and 5 kept                              | the same                                                              |
| `jumpBackAndOn`           | kept                                               | the same                                                              |
| `newIntentionInNextWork`  | promise 4 kept                                     | the same                                                              |
| `nextIntentionTyped`      | promise 1 kept                                     | the same                                                              |

New paths, for what waiting costs. `asBuiltCosts.qnt` runs them on the app as
built.

| Scenario                    | As built                                                        | Under `room-only`                                       |
| --------------------------- | --------------------------------------------------------------- | ------------------------------------------------------- |
| `startWithNoConnection`     | the clock starts, then stops again; a pomo is left running      | nothing happens, and no pomo opens                      |
| `workEndsWithNoConnection`  | the break starts and the card comes                             | 0:00, still in work, no card                            |
| `connectionBackAfterTheEnd` | the pomo is filed at its 2 minutes                              | the pomo is filed at 3, because it ran on until then    |
| `skipPressedTwice`          | the break shows after one press; a second goes back to work     | the first press shows nothing; a second skips the break |
| `backToWorkPressedTwice`    | ends in the break, the card gone and the line now the intention | the same end, with nothing shown after the first press  |

The room does the same in the last two either way. The difference is that as
built the button has changed by the second press, and here it has not. A friend
sees the line at the end of `backToWorkPressedTwice` as built too, though the
check there takes work to have started.

**Steps that no longer exist:** `pageRollsOver`, `nothingArrives`, `answerFails`
and `answerOvertakes`. `phaseEnds`, `oneMoreMinute` and `connectionGoneTwoPhases`
leave out `pageRollsOver`. `answersOutOfOrder` is gone. In `lostBackToWork` the
last step, `tellsIntention`, cannot run, because there is nothing to send;
`lostBackToWorkSent` checks that.

## New failures

- **A pomo runs on past its end** when the connection drops before work ends. It
  counts until the rows arrive, through a break and into the next work phase if
  it takes that long.
- **No break and no card** while the connection is gone.
- **A press that seems to do nothing gets pressed again.** "Skip" means the other
  phase, whichever that is by then, so two of them cancel out. Two "Back a
  minute" go back two.

## State

|                                     | As built             | `room-only`          |
| ----------------------------------- | -------------------- | -------------------- |
| Fields of a device in the model     | 12                   | 8                    |
| Ways a row can be taken             | 4                    | 1                    |
| Ways an answer can be taken         | 3                    | 0                    |
| What a press does on the device     | predicts, and sends  | sends                |
| What the device's own timer does    | rolls the clock over | nothing to the clock |
| Steps in the product                | 22                   | 18                   |
| Fields of the ledger, and its rules | 6                    | the same             |

`shown` and `held` become one row. `pending`, `own` and `nothings` go. Both counts
of fields leave out `heard`, which is for checking only.

## For someone using the app

- **A press with a connection** shows after a round trip to the room, for the
  person who pressed as for everyone else. How long that is has not been measured.
  Until then the button, the clock, the sounds and the players stay as they were.
- **A press with no connection** never shows. Nothing says so, unless the page is
  given a way to. As built the same press does nothing in the end either: it
  shows, undoes itself when the request fails, and can leave the ledger wrong.
- **The end of a phase with a connection** stands at 0:00 until the room's alarm
  has run and its row has arrived.
- **The end of a phase with no connection** stands at 0:00 for as long as the
  connection is gone. Then every missed phase goes by at once.

## The wire and the room

- The answer to a command loses its `row`. It still carries the server's time.
- The device no longer reads `commandId` on a clock row.
- The room does not change. Its alarm becomes the only thing that ends a phase.

## Checks

`check.sh` runs 31 named tests, two of them on mistakes put in on purpose: a
rollover the page is not told of, and an answer that brings its row.

`check-fully.sh` is not part of `pnpm spec`. It finished in 3 minutes and found no
violation:

- 1000 random runs each for two devices and for one. With presses crossing and
  lost: all of promise 3, `pageHearsEveryChange`, `rowsComeInOrder`, `devicesAgree`,
  and promises 4 and 5. With anything at all: the same without promise 3, apart
  from `onePomoOpen`.
- Every run of `smallRoomOnly`, with presses crossing and lost: the same as the
  first. That is one device, a friend who presses, three presses, five minutes and
  one lost press, with no line typed and no card answered.

The tests use Quint's TypeScript backend, which is faster here. That backend gives
wrong results when one module is instantiated twice with different constants, so
the mistakes are a variable and not a constant.

## Not checked

- How long a press or the end of a phase waits, or whether that is acceptable.
- The players and the sounds. Pausing a video on the player itself stops it at
  once while the clock waits for the room, and with no connection the two would
  stay apart.
- A connection gone too long for the missed rows to be replayed. The device would
  go straight to the latest row and miss the changes between.
- An alarm that is late or fails. As built the device's own timer hides it.
- A press made while connecting, which as built moves the ledger before it joins.
  Here it should not, but no step models it.
- Filing a pomo by the time on the room's row, not the time it arrived. It might
  close "a pomo runs on past its end". It has not been tried.
- What the as-built model leaves out: notes, "Stayed on task?", the edit dialog,
  the work day, and two tabs.
