# One call

A member's place in the session and on the call, with three ideas modelled
together and each behind a switch of its own. **1.** The device holds its place
on the call as one value, moved by one step function over named events, in place
of eight flags. **2.** A page says everything again whenever its socket opens.
**3.** The room refuses a place on the call that cannot be: one that arrives
while the call is closed, or from a member who is away.

Ideas 2 and 3 as they were put close the four failures, and each opens a new one.
The proposal scored here adds four small rules that close those:

- **A page says its place again when the room's call opens**, as it does when
  its socket opens. The room has emptied its half in both cases.
- **One word at a time.** A page waits for the answer to one `voice` request
  before it sends the next, which says where it is by then.
- **A page that is not on the call says nothing of it on a new socket**, unless a
  word of its own is still unanswered.
- **The intention goes out only while the room's clock runs in work.** In a break
  or before "Start", a page that has to get back on the roster sends its details
  without it.

A "word" here is one `voice` request.

## Files

| File                                                    | What it has                                                                       |
| ------------------------------------------------------- | --------------------------------------------------------------------------------- |
| `place.qnt`                                             | Idea 1: the one value and its step function, `halfAfter`.                         |
| `flags.qnt`                                             | The eight flags as built, moved by the same events, beside the one value.         |
| `room.qnt`                                              | Idea 3, and the rule for `muted`.                                                 |
| `rules.qnt`                                             | The ideas as switches, and the sets of them that are tested.                      |
| `oneCall.qnt`                                           | The room, the pages and the words between them, after `roomCheck.qnt`.            |
| `intention.qnt`                                         | Idea 2 against promise 1. It adds steps to `pomoduo.qnt` as built.                |
| `paths.qnt`                                             | The named paths of the call.                                                      |
| `oneCallTest.qnt`, `flagsTest.qnt`, `intentionTest.qnt` | What each path comes to. `check.sh` runs these.                                   |
| `flagsEveryRunTest.qnt`, `oneCallRuns.qnt`              | Every run of the flags and of a small proposal, and random runs, for `search.sh`. |

## Scorecard

### The invariants, path by path

"Kept" and "broken" are what each path comes to, and each is a test but those
marked \*, which were run once by hand.

| Path                    | About                  | As built | Idea 2 only | Idea 3 only | 2 and 3    | Proposal   |
| ----------------------- | ---------------------- | -------- | ----------- | ----------- | ---------- | ---------- |
| `longLostSocket`        | `connectedMeansListed` | broken   | kept        | broken\*    | kept\*     | kept       |
| `wordAfterClosing`      | `closedMeansNobodyOn`  | broken   | broken      | kept        | kept\*     | kept       |
| `wordAfterLeaving`      | `awayMeansOffCall`     | broken   | broken      | kept        | kept\*     | kept       |
| `lostSocket`            | `halvesAgree`          | broken   | kept        | broken      | kept\*     | kept       |
| `wordBeforeOpening`     | `halvesAgree`          | kept     | kept\*      | **broken**  | **broken** | kept       |
| `wordsOutOfOrder`       | `halvesAgree`          | broken   | broken\*    | broken\*    | broken     | kept       |
| `wordFromTheLastCall`   | `halvesAgree`          | broken   | broken\*    | broken\*    | broken     | kept       |
| `secondTab`             | `halvesAgree`          | kept     | kept\*      | kept\*      | kept\*     | kept       |
| `wordFromBeforeAReload` | `halvesAgree`          | broken   | broken\*    | broken\*    | broken\*   | **broken** |
| `hangUpInOneTab`        | `halvesAgree`          | broken   | broken\*    | broken\*    | broken\*   | **broken** |

The first four are the ones that `roomCheck.qnt` already has as built. Idea 1
moves none of these: the paths use the one value throughout, and it is on or off
where the flags are but for the differences below.

- **Promise 1** is touched. Sending the intention as it is on each new socket
  breaks it on a path where the app keeps it
  (`sayingAllShowsTheNextIntentionTest`): in a break with no connection you type
  a next intention and press "Back to work", the press fails, and the connection
  returns. The rule above keeps it. Used for every time the intention is said, the
  rule also closes the two ways the app breaks promise 1 today, `lostBackToWork`
  and `intoStoppedWork`.
- **Promise 10** is not weakened. The first four paths have one person in them.

### Failures closed, and left

Closed: the four as-built failures, on their named paths and on every run of the
small model below, which has no reloads and no second tab; the two orders of arrival that break `halvesAgree` as built; and a
break vote's pick that was lost with the roster.

Introduced by the ideas as put, and closed by the added rules:

- Idea 3 loses an early word. Your own timer reaches a yap break before the room
  does, you join by yourself, and the room refuses you because its call is still
  closed. The app keeps this today by writing the word as sent.
- Idea 2, if a page also says that it is _not_ on the call, lets a second tab take
  you off it (`sayingOffTooLetsASecondTabTakeYouOffTest`).
- Idea 2 breaks promise 1, as above.

Still open:

- A word sent just before a reload that arrives after the new page has opened puts
  you on the call. A request would have to say which socket it goes with.
- Two tabs of one browser are one member with one place, so hanging up in one takes
  you off in both, on everyone else's page.

### The one value and the eight flags

Eight flags have 256 settings. Every run of the as-built flags, over the ten
events of the page and any order of clocks short of the session ending in a break,
reaches 49. The one value has ten:
closed; not on; asking; hung up; coming up, with a mic or to listen, late or not;
talking; listening. These settings mean nothing in the diagram, and the one value
cannot hold them:

| Setting                              | Reached as built? | What comes of it                                                                                                       |
| ------------------------------------ | ----------------- | ---------------------------------------------------------------------------------------------------------------------- |
| Asking to join, once the call closed | Yes               | The answer, even a no, puts you on the next call if that is open by then.                                              |
| Not on, with an old refusal          | Yes               | Refuse an ask ahead, allow the mic in the browser's settings, and a yap break has you listening with no mic going out. |
| Up, and late to come up              | Yes               | When a slow connection drops later, "Your mic has not reached the other side" shows at once.                           |
| On, and asking to join               | Yes               | A listener who hangs up and picks up again is on before the browser has answered.                                      |
| Picked up, or listening, call closed | Yes               | Nothing. The next call opening clears it.                                                                              |
| Up, and not on the call              | Yes               | Nothing. Going on the call clears it.                                                                                  |
| Picked up and hung up                | Yes               | It is hung up. Two flags say one thing.                                                                                |
| Hung up, up or late, call closed     | No                |                                                                                                                        |

With the first, second and fourth left out, the two machines are the same on every
run as to being on, listening, up, and asking (`otherwiseTheTwoAreTheSameTest`).

### Muted

The room clears it. As built it keeps `muted` when it takes a member off the call,
and the device's own "off" sends false, so the row depends on which came last. The
rule picked is that a member who is off the call has nothing in any of the four
columns, for three reasons: `muted` is read only for a member on the call; the
device keeps the real one and sends it each time it goes on; and with idea 3 the
room refuses the device's "off" after a call closes, so nobody else would clear it.

### State

|                                 | As built                                          | Proposal                                                                              |
| ------------------------------- | ------------------------------------------------- | ------------------------------------------------------------------------------------- |
| The call, on the device         | Eight flags and `allowed`, beside `muted`         | A place and a mic, beside `muted`                                                     |
| What the mic can be             | `allowed`, the browser's word, `asking`, `notice` | One value of five: not asked, being asked, allowed, refused, failed                   |
| What the page has told the room | Kept by React, as an effect that ran              | What it last said, and whether that is answered                                       |
| The pick                        | Only on the roster                                | On the page too, so that it can be said again. So idea 2 is not quite "no new state". |
| The room                        | `onCall`, `listening`, `muted`, `mic`             | The same                                                                              |
| Flags set by one event          | The call opening sets seven, picking up up to six | One place, and sometimes the mic                                                      |

### For someone using the app

- After a lost connection they are back on the roster, in the vote with their pick,
  and heard on the call, with nothing to press.
- An answer about the mic that comes after the call has closed no longer joins the
  next one.
- With the rule for the intention, a friend does not see what they have written
  until work starts. Today it shows before "Start". This is a cost.
- A quick hang up after picking up reaches the others one round trip later.

### In the wire schema and the room

- `member`: the intention becomes optional. Without it the room lists the member and
  leaves any intention it has.
- `voice` and `vote`: no change in shape.
- The room: one test at the top of `voice`, and `muted: false` in the two places
  that take a member off the call.
- `party-db` does not tell the app that its socket has opened, or that it has caught
  up. `partyTransport` keeps the socket to itself, and there is only `isConnecting`
  to read. Idea 2 needs that added there, or a transport of our own.

### What was checked

`check.sh` runs the named paths. `search.sh`, which `pnpm spec` does not run, takes
about two minutes:

- Every run of the flags beside the one value.
- Every run of a small proposal: one page, its mic allowed, with a friend who only
  presses. 23,119 states, no violation. An earlier wording of the rule for a new
  socket failed here, after passing every named path and 4,000 random runs.
- Random runs of everything, 4,000 of 40 steps. No violation, but these say little
  about `halvesAgree`: they also miss the reload path above, and they find nothing
  wrong with ideas 2 and 3 alone.

Checking every run of the whole proposal did not finish in five minutes.

### What was not checked

- Anything that depends on how long a socket takes to be seen as lost. The room is
  taken to notice at once. If it notices only after the new socket has opened, you
  are never away, and hanging up while it was down is not said again.
- Details and picks that cross other changes. They are taken to arrive at once. A
  pick from a second tab is not followed.
- A `voice` request that the room takes and whose answer is lost, or one that never
  gets through while the socket is up. The page would need to give up waiting.
- `listening`, `mic` and `muted` on their way to the room. The words carry on or off.
- Firefox, which never reports the browser's answer; a mic taken back in the
  browser's settings; and the rest of `pomoduo.qnt` with the call's changes in it.
