/// The paths of `specs/scenarios.qnt`, step for step, on the proposal, and a few more
/// at the end. `proposalTest.qnt` says what each comes to.
///
/// Two paths are a step shorter. As built, `intoStoppedWork` and `lostBackToWork`
/// end with `tellsIntention`. Here there is nothing to tell by then, so the step
/// cannot run.
module scenarios {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import record.* from "./record"
  import pomos.* from "./pomos"
  import device.* from "./device"
  import faults.* from "./faults"

  const MISTAKE: Fault

  import pomoduo(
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
  /// The phase runs out, on both pages and in the room.
  run phaseEnds =
    pageRollsOver("you").then(pageRollsOver("friend")).then(roomWakesUp).then(bothHear)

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

  /// The friend presses "+1 min" as work runs out. The room takes it in time, and
  /// your own timer has already gone to the break.
  run oneMoreMinute = init.then(does("you", start)).then(minutePasses).then(minutePasses)
    .then(press("friend", stretch(1))).then(roomAnswers("friend"))
    .then(pageRollsOver("you")).then(bothHear).then(minutePasses)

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
    .then(does("you", pause)).then(does("you", stretch(-1)))

  /// A next intention typed, and "Back to work" is lost.
  run lostBackToWork = cardIsUp.then(typesNextIntention("you"))
    .then(press("you", skip)).then(requestFails("you"))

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
  /// own timer keeps time, and then every change it missed arrives in turn.
  run connectionGoneTwoPhases = init.then(does("you", start)).then(losesConnection("you"))
    .then(minutePasses).then(minutePasses)
    .then(pageRollsOver("you")).then(pageRollsOver("friend"))
    .then(roomWakesUp).then(rowArrives("friend"))
    .then(minutePasses)
    .then(pageRollsOver("you")).then(pageRollsOver("friend"))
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

  // Paths that are not in `specs/scenarios.qnt`

  /// And then the stopped work is started.
  run stoppedWorkStarts = intoStoppedWork.then(does("you", start)).then(tellsIntention("you"))

  /// And something goes to the room before it is. This cannot run without a mistake.
  run intoStoppedWorkSent = intoStoppedWork.then(tellsIntention("you"))

  /// The card is answered, and a jump back into work is lost.
  run lostJumpBack = cardIsUp.then(answers("you", 1, SaidFinished))
    .then(press("you", nudge(-1))).then(requestFails("you"))

  /// The card is answered, and a jump back into work gets through.
  run jumpBackAfterAnswer = cardIsUp.then(answers("you", 1, SaidFinished))
    .then(does("you", nudge(-1)))

  /// The same, with the room's row still on its way when the card is answered.
  run answerCrossesJumpBack = cardIsUp
    .then(press("friend", nudge(-1))).then(roomAnswers("friend"))
    .then(answers("you", 1, SaidFinished)).then(bothHear).then(minutePasses)

  /// Back into work and out again, and the card answered, all before the room has
  /// answered either press.
  run answerBeforeTheRoom = cardIsUp
    .then(press("you", nudge(-1))).then(press("you", skip))
    .then(answers("you", 1, SaidFinished))
    .then(roomAnswers("you")).then(roomAnswers("you")).then(bothHear).then(bothHear)

  /// "Back to work" is lost, with a new line typed in the intention box first. Then
  /// it gets through.
  run lineTypedInLostWork = nextIntentionTyped
    .then(press("you", skip)).then(typesIntention("you")).then(requestFails("you"))
    .then(does("you", skip)).then(tellsIntention("you"))

  /// Out of work and into the next, and the second answer passes the row that ended
  /// the first work phase.
  run laterWorkOutOfOrder = init.then(does("you", start)).then(minutePasses)
    .then(press("you", skip)).then(press("you", skip))
    .then(roomAnswers("you")).then(roomAnswers("you"))
    .then(answerOvertakesFor("you", 3))
    .then(bothHear).then(bothHear).then(minutePasses)

  /// The connection is gone for the whole of the second work phase.
  run connectionGoneWholePhase = connectionGoneTwoPhases.then(phaseEnds)

  /// Everyone leaves in work, and comes back after the session is over. The friend
  /// skips to the break before they go. Then a new session starts.
  run overWhileAway = init.then(does("you", start)).then(minutePasses)
    .then(closesPage("you"))
    .then(press("friend", skip)).then(roomAnswers("friend")).then(rowArrives("friend"))
    .then(closesPage("friend"))
    .then(minutePasses).then(roomWakesUp).then(minutePasses).then(roomWakesUp)
    .then(minutePasses).then(roomWakesUp)
    .then(opensPage("you")).then(opensPage("friend"))
    .then(tellsIntention("you")).then(tellsIntention("friend"))
    .then(does("you", start)).then(minutePasses)

  // What a run comes to, for the tests to expect.

  val promise3Holds = and {
    noWorkLost, noWorkTwice, noWorkMerged, everyMinuteCounted, recordsAgree, devicesAgree,
  }
  val aPomoIsLost = not(noWorkLost)
  val aPomoIsThereTwice = not(noWorkTwice)
  val twoWorkPhasesAreOnePomo = not(noWorkMerged)
  val minutesAreMissing = not(everyMinuteCounted)
  val aFriendSeesTheNextIntention = not(friendSeesIntentionOnly)
  val anAnswerIsGuessed = not(noAnswerGuessed)
  val aFiledPomoIsChanged = not(ignoringChangesNothing)
  val aFiledPomoIsGone = not(filedStaysFiled)
  val theCardIsGone = not(cardNeedsNoRoom)
  val aPressIsNeverAnswered = not(pressesAreAnswered)

  def pomosFor(id: str): Set[int] = ledgerOf(id)
  def minutesOn(id: str, pomo: int): int = workedOn(id, pomo)
  def answerTo(id: str, pomo: int): Finished = answerOn(id, pomo)
  def intentionBox(id: str): int = {
    val shown = devices.get(id).shown.record
    intentionFor(devices.get(id).rows, shown, shown.work, now)
  }
  def friendSees(id: str): int = room.members.get(id).intention
  def hasSomethingToTell(id: str): bool = aboutToTell(devices.get(id))
  def cardOf(id: str): int = askedPomo(devices.get(id), now)
  def nextIntentionOf(id: str, pomo: int): int = devices.get(id).rows.get(pomo).next
}
