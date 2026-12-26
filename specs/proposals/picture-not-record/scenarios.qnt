/// The paths in `../../scenarios.qnt`, step for step, on the proposal, and a few more
/// at the end. `pictureTest.qnt` says what each comes to.
module scenarios {
  import clock.* from "../../clock"
  import ledger.* from "../../ledger"
  import pictureDevice.* from "./pictureDevice"

  import picturePomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 20, presses: 20, lines: 20, answers: 20, troubles: 20 }
  ).* from "./picturePomoduo"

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
    .then(does("you", pause)).then(does("you", stretch(-1))).then(tellsIntention("you"))

  /// A next intention typed, and "Back to work" is lost.
  run lostBackToWork = cardIsUp.then(typesNextIntention("you"))
    .then(press("you", skip)).then(requestFails("you")).then(tellsIntention("you"))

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

  /// The two devices go on through a phase that ends, with "you" not connected.
  run phaseEndsWithout = pageRollsOver("you").then(pageRollsOver("friend"))
    .then(roomWakesUp).then(rowArrives("friend"))

  // For the mistakes, which are put in at the start of a run

  run lostSkipEarlyWith(made: Mistake): bool = initWith(made).then(does("you", start))
    .then(press("you", skip)).then(requestFails("you")).then(minutePasses)
  run cardIsUpWith(made: Mistake): bool =
    initWith(made).then(does("you", start)).then(minutePasses).then(does("you", skip))
  run lostBackToWorkWith(made: Mistake): bool =
    cardIsUpWith(made).then(typesNextIntention("you"))
      .then(press("you", skip)).then(requestFails("you")).then(tellsIntention("you"))
  run nextIntentionSentWith(made: Mistake): bool =
    cardIsUpWith(made).then(typesNextIntention("you")).then(tellsIntention("you"))
  run backTwoPhasesLaterWith(made: Mistake): bool = initWith(made).then(does("you", start))
    .then(losesConnection("you")).then(minutePasses).then(minutePasses)
    .then(phaseEndsWithout).then(minutePasses).then(phaseEndsWithout)
    .then(regainsConnection("you")).then(rowArrives("you")).then(rowArrives("you"))

  // Paths that are not in `../../scenarios.qnt`

  /// `lostBackToWork` without its last step, which has nothing to tell here.
  run lostBackToWorkUntold = cardIsUp.then(typesNextIntention("you"))
    .then(press("you", skip)).then(requestFails("you"))

  /// A skip with the connection gone, which fails, and then a minute more of work.
  run skipWithNoConnection = init.then(does("you", start)).then(minutePasses)
    .then(losesConnection("you")).then(press("you", skip)).then(requestFails("you"))
    .then(minutePasses).then(regainsConnection("you"))

  /// Work runs out while the connection is gone, so the clock shows a break.
  run workEndsWithNoConnection = init.then(does("you", start)).then(minutePasses)
    .then(losesConnection("you")).then(minutePasses).then(phaseEndsWithout)
  /// The connection comes back in that break.
  run backInTheSameBreak =
    workEndsWithNoConnection.then(regainsConnection("you")).then(rowArrives("you"))

  /// And the next work starts, with the connection still gone. A line is typed for it.
  run typesInWorkWithNoConnection = workEndsWithNoConnection.then(minutePasses)
    .then(phaseEndsWithout).then(typesIntention("you")).then(tellsIntention("you"))
    .then(minutePasses)
    .then(regainsConnection("you")).then(rowArrives("you")).then(rowArrives("you"))

  /// The page reloads in that next work, when the connection is back. The rows
  /// between went with the page.
  run reloadsWithRowsMissed = workEndsWithNoConnection.then(minutePasses)
    .then(phaseEndsWithout).then(minutePasses)
    .then(closesPage("you")).then(regainsConnection("you")).then(opensPage("you"))
    .then(tellsIntention("you")).then(minutePasses)

  /// The page is closed for a minute of one work phase.
  run awayWithinWork = init.then(does("you", start)).then(closesPage("you"))
    .then(minutePasses).then(opensPage("you")).then(tellsIntention("you"))
    .then(minutePasses).then(phaseEnds)

  /// The page closes in a break, and opens a minute into the next work.
  run opensInWork = cardIsUp.then(closesPage("you"))
    .then(press("friend", skip)).then(roomAnswers("friend")).then(rowArrives("friend"))
    .then(minutePasses).then(opensPage("you")).then(tellsIntention("you")).then(minutePasses)

  /// Work runs out with "you" alone in the room and no connection.
  run workEndsAlone = init.then(closesPage("friend"))
    .then(press("you", start)).then(roomAnswers("you")).then(rowArrives("you"))
    .then(losesConnection("you"))
    .then(minutePasses).then(minutePasses).then(pageRollsOver("you")).then(roomWakesUp)

  /// The connection stays away until the room has ended the empty session, and
  /// through a work phase after that.
  run awayPastTheEnd = workEndsAlone
    .then(minutePasses).then(pageRollsOver("you")).then(roomWakesUp)
    .then(minutePasses).then(minutePasses).then(pageRollsOver("you"))
    .then(regainsConnection("you"))
    .then(rowArrives("you")).then(rowArrives("you")).then(rowArrives("you"))

  /// Alone, and paused in work.
  run pausedAlone = init.then(closesPage("friend"))
    .then(press("you", start)).then(roomAnswers("you")).then(rowArrives("you"))
    .then(minutePasses)
    .then(press("you", pause)).then(roomAnswers("you")).then(rowArrives("you"))

  /// Nobody is there for long enough that the room ends the session. On its way it
  /// forgets the friend, and then "you".
  run roomEndsEmptySession = minutePasses.then(roomWakesUp).then(minutePasses)
    .then(roomWakesUp).then(minutePasses).then(roomWakesUp)

  /// It ends with the page closed, and work is started again on opening it.
  run endsWithThePageClosed = pausedAlone.then(closesPage("you")).then(roomEndsEmptySession)
    .then(opensPage("you")).then(tellsIntention("you"))
    .then(press("you", start)).then(roomAnswers("you")).then(rowArrives("you"))
    .then(minutePasses)

  /// The same, with the page up and its connection gone.
  run endsWithTheConnectionGone = pausedAlone.then(losesConnection("you"))
    .then(roomEndsEmptySession)
    .then(regainsConnection("you")).then(rowArrives("you"))
    .then(press("you", start)).then(roomAnswers("you")).then(rowArrives("you"))
    .then(minutePasses)

  /// "Back to work" is pressed and "Next up" typed in before the room answers.
  run typesNextBeforeTheAnswer = cardIsUp.then(press("you", skip))
    .then(typesNextIntention("you")).then(roomAnswers("you")).then(bothHear)
    .then(tellsIntention("you"))

  // What a run comes to, for the tests to expect.

  val promise3Holds = and {
    noWorkLost, noWorkTwice, noWorkMerged, onePomoOpen, everyMinuteCounted, pageHearsEveryChange,
  }
  /// The same, on a run that ends with nothing due or on its way. On any other,
  /// `noWorkLost` and `everyMinuteCounted` have nothing to say yet.
  val keepsPromise3 = promise3Holds and Set("you", "friend").forall(id => isSettled(id))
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
  val aPressIsNeverAnswered = not(pressesAreAnswered)

  def ledgerOf(id: str): int -> Pomo = devices.get(id).ledger.pomos
  def owesTheRoom(id: str): bool = devices.get(id).owes
  def isSettledFor(id: str): bool = isSettled(id)
  def cardIsLateFor(id: str): bool = cardIsLate(id)
  def intentionSeenOf(id: str): int = room.members.get(id).intention
  def nextIntentionOf(id: str): int = devices.get(id).ledger.nextIntention
}
