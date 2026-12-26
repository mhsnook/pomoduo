# The picture is not the record

A device keeps two things apart.

- **The picture** is the clock on the page: the room's latest row, rolled over by
  the device's own timer, with its own unanswered presses on top. A press still
  shows at once. The picture is worked out from the row each time and is never
  kept for its own sake.
- **The record** is the last row the device has recorded and the ledger, saved
  together. The ledger holds the pomos, the pomo being asked about and both
  intentions. Only a row from the room moves it: each row once, in order, over the
  socket, whoever caused it, and at the row's own `stampedAt`.

The card, the intention box, and the intention sent to the room all follow the
record. When the room does not do what a press predicted, the picture goes back and
the record has nothing to undo.

## What it decides

**With the connection gone**, the ledger waits. When the connection comes back, the
missed rows replay in order and each is recorded at the time it carries. Until then
the clock on the page goes on alone, and the record stays where the last row left it:

- The ledger views work, and show the pomo as open. Its time should be shown as no
  more than its full length until the room says how it ended. That is for the page and
  is not modelled.
- A card that is already up stays up and can be answered, and "Next up" typed in.
- A card for work that ends while the connection is gone does not come until the row
  does. **This weakens promise 6, and promise 10 with it.**

**On a reload** there are no rows to replay, only the latest. The saved row says how
far the record got:

| The room's row is            | Then                                                                                                 |
| ---------------------------- | ---------------------------------------------------------------------------------------------------- |
| the saved one                | Nothing was missed. The ledger is as it was.                                                         |
| the one after it             | One change was missed and this is it. It is recorded as any row is. Work it starts counts from now.  |
| further on, or none is saved | What happened between is gone. `afterJoin` catches the ledger up, as built.                          |
| out of reach                 | The page is connecting. The saved row and the ledger still say whether a card is up, so it is shown. |

Saving the row was not in the strategy as first put. It is what closes the three
reload scenarios below, and the card on a reload with no connection.

## Scenarios

The paths are the ones in [`scenarios.qnt`](../../scenarios.qnt), step for step. All are
run by `check.sh`. Some are run on to the end of the phase, because `noWorkLost` and
`everyMinuteCounted` say nothing while a phase is ending.

| Scenario                  | Promise | As built                               | Here                                                |
| ------------------------- | ------- | -------------------------------------- | --------------------------------------------------- |
| `lostSkipEarly`           | 3       | the pomo is lost                       | holds                                               |
| `lostSkipLater`           | 3       | filed short                            | holds                                               |
| `lostJumpOutOfWork`       | 3       | not in the as-built tests              | holds                                               |
| `bothSkip`                | 3       | the second to press loses the next one | holds, for both                                     |
| `resetCrossesStart`       | 3       | nothing is counted                     | holds                                               |
| `bothJumpBack`            | 3       | two work phases in one pomo            | holds                                               |
| `oneMoreMinute`           | 3       | a second pomo                          | holds                                               |
| `connectionGoneTwoPhases` | 3       | a second pomo                          | holds                                               |
| `jumpBackAfterReload`     | 3       | a second pomo                          | holds, by the saved row                             |
| `jumpBackWhileAway`       | 3       | a second pomo                          | holds, by the saved row                             |
| `reloadAfterReset`        | 3       | a second pomo                          | holds, by the saved row                             |
| `backInLaterWork`         | 3       | two work phases in one pomo            | **the same**                                        |
| `lostBackToWork`          | 1       | a friend sees the next intention       | holds; its last step has nothing to send, see below |
| `intoStoppedWork`         | 1       | a friend sees the next intention       | **the same**                                        |
| `cardIgnored`             | 3, 4    | holds                                  | holds                                               |
| `cardAnsweredLater`       | 4, 5    | holds                                  | holds                                               |
| `newIntentionInNextWork`  | 4       | holds                                  | holds                                               |
| `jumpBackAndOn`           | 3       | holds                                  | holds                                               |
| `nextIntentionTyped`      | 1       | holds                                  | holds                                               |
| `cardWithNoConnection`    | 6       | holds                                  | holds                                               |
| `reloadWithNoConnection`  | 6       | the card is gone                       | holds, by the saved row                             |
| `answersOutOfOrder`       | none    | a press is never answered              | answered                                            |

`lostBackToWork` ends with `tellsIntention`. Here the failed press leaves nothing to
tell, so that step cannot be taken, and `lostBackToWorkUntold` is the path without it.
In `answersOutOfOrder` the answer that overtakes changes nothing: a press is answered by
its row.

More paths, for what this proposal changes:

| Scenario                      | Promise | As built                                                      | Here                                                               |
| ----------------------------- | ------- | ------------------------------------------------------------- | ------------------------------------------------------------------ |
| `skipWithNoConnection`        | 3       | not run                                                       | holds                                                              |
| `workEndsWithNoConnection`    | 6       | not run with two; alone, the card comes                       | **no card until the connection is back**                           |
| `workEndsAlone`               | 6, 10   | the card comes                                                | **no card until the connection is back**                           |
| `awayPastTheEnd`              | 3, 10   | both work phases are in the ledger                            | **only what the room ran is**                                      |
| `typesInWorkWithNoConnection` | none    | not run                                                       | **a line typed for the second pomo is written on the first**       |
| `reloadsWithRowsMissed`       | 3       | cannot be run: that model closes no page with rows on the way | **two work phases in one pomo**                                    |
| `endsWithThePageClosed`       | 3       | holds                                                         | **two work phases in one pomo**                                    |
| `endsWithTheConnectionGone`   | 3       | two work phases in one pomo                                   | **the same**                                                       |
| `awayWithinWork`              | none    | not run                                                       | the minute away counts as worked, as `docs/state-machines.md` says |

## Promises

| Promise | Kept?                                                                                                                                                                                                                                                                                                                              |
| ------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1       | Not fully. No failed press leaks a next intention. A cross into stopped work still does.                                                                                                                                                                                                                                           |
| 3       | Not fully. For a page that stays up in a session that does not end, every work phase the room ran is there once. It breaks for a page that was closed for two rows or more, or whose session ended with a pomo paused. Weaker than as built for someone alone whose connection is gone for longer than one work phase and a break. |
| 4       | Yes.                                                                                                                                                                                                                                                                                                                               |
| 5       | Yes.                                                                                                                                                                                                                                                                                                                               |
| 6       | Weaker in one way: work that ends with no connection has no card until it is back. Stronger in another: a card that was up survives a reload.                                                                                                                                                                                      |
| 10      | Weaker, by the two above. Nobody else is there to move the clock, and the device still waits to be told.                                                                                                                                                                                                                           |

**It closes** every as-built failure that starts from a prediction: the failed presses, the
crossed ones, the page that rolls over early, and "Back to work" that fails.

**It leaves** three:

- A closed page that missed two rows or more. The device does not know which work phase the
  clock is in, so `afterJoin` takes a later one for the one its pomo is open for.
- A session that ends while a page is up, its connection gone and its pomo paused. The end
  pauses a pomo and does not close it, so the next start carries on with the old one. The
  as-built tests do not name this one.
- The next intention becoming the intention in stopped work. That is a rule of the ledger,
  and this changes none of those.

**It brings in** five. The first is from the saved row, and the rest from the ledger waiting
with no connection:

- The same as the second above, with the page closed: the end of the session is the one row
  it missed, so it is recorded as any row is. As built, joining closes the pomo. Taking an
  `End` row as the start of a new session, on joining and while up, looks like one rule for
  both. It has not been modelled.
- No card for work that ends in that time.
- The room ends an empty session after one work phase and one break. Someone alone with no
  connection works on past that by the clock on their page, and none of it is in the ledger.
  As built it is.
- The intention box is still the last pomo's, so a line typed for the next one goes on it.
- A reload in that time loses the waiting rows, and with them the pomos they would have
  made. As built the ledger has them already.

The hypothesis holds for a device that keeps its connection, or gets it back within a session
that is still going. It does not hold for someone alone with no connection, or for a page that
comes back after the session has ended.

## How much state

|                                         | As built                                                                | Here                                                                                     |
| --------------------------------------- | ----------------------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| A device's own variables in the model   | 8: page, shown, held, pending, own, owes, ledger, call                  | 6: page, held, pending, owes, ledger, call. `shown` is worked out from held and pending. |
| Saved on the device                     | the ledger                                                              | the ledger and the row it was last moved by                                              |
| Ways the clock moves the ledger         | 4: a press, the device's own timer, another's row, joining              | 2: a row, joining                                                                        |
| Cases when a row arrives                | 5: old, own with more unanswered, own and last, own rollover, another's | 1                                                                                        |
| Cases when a press is answered or fails | 2: more unanswered, or last                                             | 1                                                                                        |
| Cases on joining                        | 1, `afterJoin`                                                          | 3: the saved row, the one after it, further on                                           |
| Ledger rules                            | `afterClockChange`, `afterJoin`                                         | the same two, unchanged                                                                  |

The model has two variables that the as-built one has not: how long ago the room wrote its
row, which the app has as `stampedAt`, and which mistake a test puts in.

## What someone would notice

- The clock answers a press at once, as today. The card, the intention box and a friend's
  view of the intention follow when the row arrives, a round trip later.
- "Skip to break" that fails puts the clock back and nothing else has happened.
- With no connection, the clock goes on, but no card comes and the ledger stands still. The
  page should say so.

## The wire and the room

No change to the schema or the room. The row has `revision`, `stampedAt`, `command`,
`deltaMs` and `commandId` already, and party-db replays each change since a page's last one,
keeping the last 10,000 for a room. On the device:

- The ledger takes its times from `stampedAt`, turned into the device's own time by the
  offset in `server-time.ts`. `afterClockChange` is given that where it is now given the
  time of hearing.
- The row in the answer to a press is not used. Only the socket's is.
- The saved row needs the session it is from, since one ledger serves every session.
- A socket too far behind to replay gets one row with a gap before it. The page would treat
  that as it treats a reload.

## Mistakes put in on purpose

| Mistake               | What it does                                                                     | Noticed by                                                          |
| --------------------- | -------------------------------------------------------------------------------- | ------------------------------------------------------------------- |
| `PressIsRecorded`     | A press moves the ledger at once and its row does not, which is the app as built | `pressIsRecordedTest`, `pressIsRecordedShowsTheNextIntentionTest`   |
| `OwnRowIsNotRecorded` | The row of the device's own press moves the picture only                         | `ownRowIsNotRecordedTest`                                           |
| `RowTimeIsIgnored`    | A row is recorded at the time the page hears of it                               | `rowTimeIsIgnoredTest`, beside `rowTimeIsKeptTest` on the same path |
| `NextIntentionIsSent` | The next intention goes to the room as it is typed                               | `nextIntentionIsSentTest`                                           |

The mistakes in `faults.qnt` that are about the ledger's own rules are not put in again.

## What is checked, and what is not

`check.sh` runs every scenario above. It takes about 10 seconds of processor time where the
as-built scenarios take 14 on the same machine, and that machine was busy, so whether it
meets five seconds on a quiet one is not measured.

`check-fully.sh` was run part by part, and found nothing wrong in:

- 3,000 random runs each of two devices and of one, with presses that fail and connections
  that go: all of promise 3, and what is modelled of 1, 4, 5 and 6. The same for two devices
  with answers that overtake.
- 3,000 random runs of each with everything that can happen, page reloads too: the same,
  without the properties of promise 3 that the scenarios above break.
- Every run of a small model (76,432 states, about a minute): one device, a friend who
  presses, four minutes, two presses, one thing going wrong, no reloads. All of the above.
  With `PressIsRecorded` put in, it is noticed.

The random runs are weak. With reloads in, 5,000 of them did not find the two work phases in
one pomo that a scenario shows, and a session that ends is in none of the small model's runs.

"What is modelled of 1" is `friendSeesNothingFromABreak`: the room never has a next intention
while it is still in the break it was typed in. `friendSeesIntentionOnly` itself fails, by
`intoStoppedWork`.

`everyMinuteCounted` and `noWorkLost` count every minute the page was up. The as-built ones
count only the minutes it was also connected, by which a ledger that catches up has too many.

Not checked:

- Two people pressing during a call. A prediction still opens and closes the device's half of
  the call, as built, so one that fails can still forget that you picked up.
- A socket that is gone while requests get through. The model has one connection for both.
- A press that waits for its answer for a minute or more. The model has every request answered
  or failed within the minute.
- An alarm that fires late, which would put a late `stampedAt` on a rollover.
- A replay with a gap in it, two tabs, the edit dialog, the 4am question, and more than one
  session on one ledger.
- Keeping party-db's place in the replay across a reload. It would make a reload the same as a
  lost connection and might close `backInLaterWork`. party-db does not do it today.
