/// The paths of `../../scenarios.qnt` under `room-only`, by the same names, and
/// the new ones this machine needs. `roomOnlyTest.qnt` says what each comes to.
///
/// `pageRollsOver` no longer exists, and is left out wherever it was.
/// `answersOutOfOrder` is only a path for the mistake that brings it back.
module roomOnlyScenarios {
  import clock.* from "../../clock"
  import ledger.* from "../../ledger"
  import roomOnlyDevice.* from "./device"
  import roomOnlyFaults.* from "./faults"

  const MISTAKE: Fault

  import roomOnlyPomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = MISTAKE,
    BUDGET = { minutes: 20, presses: 20, lines: 20, answers: 20, troubles: 20 }
  ).* from "./pomoduo"

  pure val start = simply(Start)
  pure val pause = simply(Pause)
  pure val skip = simply(Skip)
  pure val reset = simply(Reset)

  /// Both devices hear the last row.
  run bothHear = rowArrives("you").then(rowArrives("friend"))
  /// A press that goes as it should.
  run does(id: str, command: Command): bool =
    press(id, command).then(roomAnswers(id)).then(bothHear)
  /// The phase runs out. Both pages wait at 0:00 for the room's row.
  run phaseEnds =
    roomWakesUp.then(bothHear)

  /// Work ran a minute and "you" skipped to the break, where the card is up.
  run cardIsUp = init.then(does("you", start)).then(minutePasses).then(does("you", skip))

  /// "Skip to break" under a minute in, and the request is lost.
  run lostSkipEarly = init.then(does("you", start))
    .then(press("you", skip)).then(requestFails("you")).then(minutePasses)

  /// The same, a minute in. The rest of the work phase runs out.
  run lostSkipLater = init.then(does("you", start)).then(minutePasses)
    .then(press("you", skip)).then(requestFails("you")).then(minutePasses).then(phaseEnds)

  /// "Back a minute" a minute after going back a minute, so it leaves work, and
  /// the request is lost.
  run lostJumpOutOfWork = init.then(does("you", start)).then(minutePasses)
    .then(does("you", nudge(-1)))
    .then(press("you", nudge(-1))).then(requestFails("you")).then(minutePasses)

  /// Both press "Skip to break" at once. The room goes to the break and back to work.
  run bothSkip = init.then(does("you", start)).then(minutePasses)
    .then(press("you", skip)).then(press("friend", skip))
    .then(roomAnswers("you")).then(roomAnswers("friend"))
    .then(bothHear).then(bothHear).then(minutePasses)

  /// "Start over" reaches the room just before "Start". The clock runs.
  run resetCrossesStart = init
    .then(press("friend", reset)).then(press("you", start))
    .then(roomAnswers("friend")).then(roomAnswers("you"))
    .then(bothHear).then(bothHear).then(minutePasses)

  /// The friend presses "+1 min" as work runs out. The room takes it in time,
  /// and your page is waiting at 0:00.
  run oneMoreMinute = init.then(does("you", start)).then(minutePasses).then(minutePasses)
    .then(press("friend", stretch(1))).then(roomAnswers("friend"))
    .then(bothHear).then(minutePasses)

  /// Both go back a minute at once. The second lands at the top of work, so the
  /// room goes into a break, and then on to the next work.
  run bothJumpBack = init.then(does("you", start)).then(minutePasses)
    .then(press("friend", nudge(-1))).then(press("you", nudge(-1)))
    .then(roomAnswers("friend")).then(roomAnswers("you"))
    .then(bothHear).then(bothHear)
    .then(minutePasses).then(phaseEnds).then(minutePasses)

  /// A next intention typed, and the stopped clock made shorter past its end. Work
  /// is up and has not started.
  run intoStoppedWork = cardIsUp.then(typesNextIntention("you"))
    .then(does("you", pause)).then(does("you", stretch(-1))).then(tellsIntention("you"))

  /// A next intention typed, and "Back to work" is lost. As built something then
  /// goes to the room. Here nothing does, so the path ends a step sooner.
  run lostBackToWork = cardIsUp.then(typesNextIntention("you"))
    .then(press("you", skip)).then(requestFails("you"))
  run lostBackToWorkSent = lostBackToWork.then(tellsIntention("you"))

  /// The page closed in work and opened in the break, and someone jumps back.
  run jumpBackAfterReload = init.then(does("you", start)).then(minutePasses)
    .then(closesPage("you"))
    .then(press("friend", skip)).then(roomAnswers("friend")).then(rowArrives("friend"))
    .then(opensPage("you")).then(tellsIntention("you"))
    .then(does("friend", nudge(-1))).then(minutePasses)

  /// The page is closed while someone jumps back into work.
  run jumpBackWhileAway = cardIsUp.then(closesPage("you"))
    .then(press("friend", nudge(-1))).then(roomAnswers("friend")).then(rowArrives("friend"))
    .then(opensPage("you")).then(tellsIntention("you")).then(minutePasses)

  /// The page closes in one work phase and opens in the next.
  run backInLaterWork = init.then(does("you", start)).then(minutePasses)
    .then(closesPage("you"))
    .then(press("friend", skip)).then(roomAnswers("friend")).then(rowArrives("friend"))
    .then(press("friend", skip)).then(roomAnswers("friend")).then(rowArrives("friend"))
    .then(minutePasses)
    .then(opensPage("you")).then(tellsIntention("you")).then(minutePasses)

  /// "Start over", and the page reloads before the clock starts again.
  run reloadAfterReset = init.then(does("you", start)).then(minutePasses)
    .then(does("you", reset))
    .then(closesPage("you")).then(opensPage("you")).then(tellsIntention("you"))
    .then(does("you", start)).then(minutePasses)

  /// The connection is gone from one work phase to the next, with the page up. Its
  /// page waits at 0:00, and then every change it missed arrives in turn.
  run connectionGoneTwoPhases = init.then(does("you", start)).then(losesConnection("you"))
    .then(minutePasses).then(minutePasses)
    .then(roomWakesUp).then(rowArrives("friend"))
    .then(minutePasses)
    .then(roomWakesUp).then(rowArrives("friend"))
    .then(minutePasses)
    .then(regainsConnection("you")).then(rowArrives("you")).then(rowArrives("you"))
    .then(minutePasses)

  /// Two quick presses, and the answer to the second passes the row of the first.
  run answersOutOfOrder = init
    .then(press("you", start)).then(press("you", skip))
    .then(roomAnswers("you")).then(roomAnswers("you"))
    .then(answerOvertakesFor("you", 2))
    .then(bothHear).then(bothHear)

  /// The page reloads in a break with the card up, and cannot reach the room.
  run reloadWithNoConnection = cardIsUp.then(closesPage("you"))
    .then(losesConnection("you")).then(opensPage("you"))

  /// The connection goes with the card up. The card is answered all the same.
  run cardWithNoConnection = cardIsUp.then(losesConnection("you"))
    .then(answers("you", 1, SaidFinished)).then(typesNextIntention("you"))

  /// The card is left alone until work is on again.
  run cardIgnored = cardIsUp.then(minutePasses).then(phaseEnds).then(minutePasses)

  /// And then the pomo is answered from the ledger.
  run cardAnsweredLater = cardIgnored.then(answers("you", 1, SaidFinished))

  /// The card is up and a line is typed under "Next up".
  run nextIntentionTyped = cardIsUp.then(typesNextIntention("you"))

  /// And something goes to the room. As built nothing does, and this cannot run.
  run nextIntentionSent = nextIntentionTyped.then(tellsIntention("you"))

  /// The next work begins with a new intention.
  run newIntentionInNextWork = cardIgnored.then(typesIntention("you"))

  /// Back into work from the break, a minute more, and the break again.
  run jumpBackAndOn = cardIsUp.then(does("you", nudge(-1))).then(minutePasses).then(phaseEnds)

  // New paths, for what waiting for the room costs

  /// "Start" with no connection.
  run startWithNoConnection = init.then(losesConnection("you"))
    .then(press("you", start)).then(requestFails("you"))

  /// The connection goes a minute into work, and work runs out.
  run workEndsWithNoConnection = init.then(does("you", start)).then(minutePasses)
    .then(losesConnection("you")).then(minutePasses)
    .then(roomWakesUp).then(rowArrives("friend"))

  /// And it comes back a minute later.
  run connectionBackAfterTheEnd = workEndsWithNoConnection.then(minutePasses)
    .then(regainsConnection("you")).then(rowArrives("you"))

  /// "Skip to break", and before the row arrives.
  run skipIsWaiting = init.then(does("you", start)).then(minutePasses)
    .then(press("you", skip))

  /// Nothing moved, so it is pressed again.
  run skipPressedTwice = skipIsWaiting.then(press("you", skip))
    .then(roomAnswers("you")).then(roomAnswers("you"))
    .then(bothHear).then(bothHear).then(minutePasses)

  /// "Back to work" pressed twice, with a next intention typed.
  run backToWorkPressedTwice = cardIsUp.then(typesNextIntention("you"))
    .then(press("you", skip)).then(press("you", skip))
    .then(roomAnswers("you")).then(roomAnswers("you"))
    .then(bothHear).then(bothHear).then(tellsIntention("you"))

  // What a run comes to, for the tests to expect.

  val promise3Holds = and {
    noWorkLost, noWorkTwice, noWorkMerged, onePomoOpen, everyMinuteCounted, pageHearsEveryChange,
  }
  val aPomoIsLost = not(noWorkLost)
  val aPomoIsThereTwice = not(noWorkTwice)
  val twoWorkPhasesAreOnePomo = not(noWorkMerged)
  val minutesAreMissing = not(everyMinuteCounted)
  val thePageWasNotTold = not(pageHearsEveryChange)
  val aFriendSeesTheNextIntention = not(friendSeesIntentionOnly)
  val anAnswerIsGuessed = not(noAnswerGuessed)
  val aFiledPomoIsChanged = not(ignoringChangesNothing)
  val aFiledPomoIsGone = not(filedStaysFiled)
  val theCardIsGone = not(cardNeedsNoRoom)

  def ledgerOf(id: str): int -> Pomo = devices.get(id).ledger.pomos
  def nextIntentionOf(id: str): int = devices.get(id).ledger.nextIntention
}
