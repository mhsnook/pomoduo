/// The paths of `specs/scenarios.qnt`, step for step, on the proposal. The last
/// group is new. `combinedTest.qnt` says what each comes to.
module scenarios {
  import clock.* from "../../clock"
  import work.* from "./work"
  import ledger.* from "./ledger"
  import device.* from "./device"

  import pomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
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
  run cardIsUp = cardIsUpWith(NoFault)
  run cardIsUpWith(made: Fault): bool =
    initWith(made).then(does("you", start)).then(minutePasses).then(does("you", skip))

  /// "Skip to break" under a minute in, and the request is lost.
  run lostSkipEarly = lostSkipWith(NoFault).then(minutePasses)
  run lostSkipWith(made: Fault): bool = initWith(made).then(does("you", start))
    .then(press("you", skip)).then(requestFails("you"))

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
  /// is up and has not started. As built the page then tells the room its intention.
  /// Here it has nothing to tell, so `intoStoppedWorkTold` cannot run.
  run intoStoppedWork = intoStoppedWorkWith(NoFault)
  run intoStoppedWorkWith(made: Fault): bool = cardIsUpWith(made)
    .then(typesNextIntention("you"))
    .then(does("you", pause)).then(does("you", stretch(-1)))
  run intoStoppedWorkTold(made: Fault): bool =
    intoStoppedWorkWith(made).then(tellsIntention("you"))

  /// A next intention typed, and "Back to work" is lost. As built it is told then, and
  /// here there is nothing to tell.
  run lostBackToWork = cardIsUp.then(typesNextIntention("you"))
    .then(press("you", skip)).then(requestFails("you"))
  /// The same, with the press not answered yet.
  run unansweredBackToWork(made: Fault): bool = cardIsUpWith(made)
    .then(typesNextIntention("you")).then(press("you", skip))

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
  run answersOutOfOrder = answersOutOfOrderWith(NoFault)
  run answersOutOfOrderWith(made: Fault): bool = initWith(made)
    .then(press("you", start)).then(press("you", skip))
    .then(roomAnswers("you")).then(roomAnswers("you"))
    .then(answerOvertakesFor("you", 2))
    .then(bothHear).then(bothHear)

  /// The page reloads in a break with the card up, and cannot reach the room.
  run reloadWithNoConnection = reloadWithNoConnectionWith(NoFault)
  run reloadWithNoConnectionWith(made: Fault): bool = cardIsUpWith(made).then(closesPage("you"))
    .then(losesConnection("you")).then(opensPage("you"))

  /// The connection goes with the card up. The card is answered all the same.
  run cardWithNoConnection = cardIsUp.then(losesConnection("you"))
    .then(answers("you", 1, SaidFinished)).then(typesNextIntention("you"))

  /// The card is left alone until work is on again.
  run cardIgnored = cardIgnoredWith(NoFault)
  run cardIgnoredWith(made: Fault): bool = cardIsUpWith(made).then(minutePasses).then(phaseEnds).then(minutePasses)

  /// And then the pomo is answered from the ledger.
  run cardAnsweredLater = cardIgnored.then(answers("you", 1, SaidFinished))

  /// The card is up and a line is typed under "Next up".
  run nextIntentionTyped = cardIsUp.then(typesNextIntention("you"))

  /// And something goes to the room. As built nothing does, and this cannot run.
  run nextIntentionSent = nextIntentionTyped.then(tellsIntention("you"))

  /// The next work begins with a new intention.
  run newIntentionInNextWork = newIntentionInNextWorkWith(NoFault)
  run newIntentionInNextWorkWith(made: Fault): bool = cardIgnoredWith(made).then(typesIntention("you"))

  /// Back into work from the break, a minute more, and the break again.
  run jumpBackAndOn = cardIsUp.then(does("you", nudge(-1))).then(minutePasses).then(phaseEnds)

  // New paths

  /// "Back to work" at once goes too far, and "you" goes back twice, through the
  /// break and into the work before it.
  run backPastAnUnusedWork = cardIsUp.then(does("you", skip))
    .then(does("you", nudge(-1))).then(does("you", nudge(-1))).then(minutePasses)

  /// The second work phase, a minute in.
  run secondWork = cardIsUp.then(does("you", skip)).then(minutePasses)

  /// Back out of the second work phase, and into it again when the break ends.
  run backOutAndInAgain = secondWork
    .then(does("you", nudge(-1))).then(does("you", nudge(-1)))
    .then(minutePasses).then(phaseEnds).then(minutePasses)

  /// `bothJumpBack` in the second work phase, which has a break before it.
  run bothJumpBackLater = secondWork
    .then(press("friend", nudge(-1))).then(press("you", nudge(-1)))
    .then(roomAnswers("friend")).then(roomAnswers("you"))
    .then(bothHear).then(bothHear)
    .then(minutePasses).then(phaseEnds).then(minutePasses)

  /// Back out of the second work phase, on into the first, and through to the
  /// second again.
  run backThroughTheBreak = secondWork
    .then(does("you", nudge(-1))).then(does("you", nudge(-1))).then(does("you", nudge(-1)))
    .then(minutePasses).then(phaseEnds).then(minutePasses).then(phaseEnds).then(minutePasses)

  /// The next intention waits in stopped work, and then work starts.
  run startsStoppedWork = intoStoppedWork.then(does("you", start)).then(tellsIntention("you"))

  /// A line typed in the intention box while it waits.
  run typesInStoppedWork = intoStoppedWork.then(typesIntention("you"))
    .then(does("you", start)).then(tellsIntention("you")).then(minutePasses)

  /// A next intention typed, and the friend presses "Back to work" and "Skip to
  /// break" at once. The room has left the second work phase before you hear of it.
  run workOverBeforeItIsHeard = cardIsUp.then(typesNextIntention("you"))
    .then(press("friend", skip)).then(press("friend", skip))
    .then(roomAnswers("friend")).then(roomAnswers("friend"))
    .then(bothHear).then(bothHear)
  /// The same, and the intention is told between the two rows.
  run workOverAsItIsTold = cardIsUp.then(typesNextIntention("you"))
    .then(press("friend", skip)).then(press("friend", skip))
    .then(roomAnswers("friend")).then(roomAnswers("friend"))
    .then(bothHear).then(tellsIntention("you")).then(bothHear)

  /// The friend presses both, and you type a next intention before you hear. It is told
  /// between the two rows.
  run typedAsItsWorkIsSkipped = cardIsUp
    .then(press("friend", skip)).then(press("friend", skip))
    .then(roomAnswers("friend")).then(roomAnswers("friend"))
    .then(typesNextIntention("you"))
    .then(bothHear).then(tellsIntention("you")).then(bothHear)

  /// The answer to one press is never counted, and later both press "Skip to
  /// break" at once.
  run bothSkipWithOneUnanswered = answersOutOfOrder
    .then(does("friend", skip)).then(minutePasses)
    .then(press("friend", skip)).then(press("you", skip))
    .then(roomAnswers("friend")).then(roomAnswers("you"))
    .then(bothHear).then(bothHear).then(minutePasses).then(pageRollsOver("you"))

  /// "Finished" is pressed on the card, and "Skip to break" then fails.
  run lostSkipAnswered = init.then(does("you", start)).then(minutePasses)
    .then(press("you", skip)).then(answers("you", 1, SaidFinished)).then(requestFails("you"))

  /// A line typed under "Next up" in the second break, and back out through the
  /// second work phase to the break before it.
  run nextLineThenBackPastTheWork = secondWork.then(does("you", skip))
    .then(typesNextIntention("you"))
    .then(does("you", nudge(-1))).then(does("you", nudge(-1))).then(does("you", nudge(-1)))

  /// The phase runs out on both pages and in the room, and "you" does not hear.
  run phaseEndsUnheard = pageRollsOver("you").then(pageRollsOver("friend"))
    .then(roomWakesUp).then(rowArrives("friend"))

  /// The connection is gone until the second break, and the card is answered there.
  /// Then every change it missed arrives in turn.
  run answersWithNoConnection = init.then(does("you", start)).then(losesConnection("you"))
    .then(minutePasses).then(minutePasses).then(phaseEndsUnheard)
    .then(minutePasses).then(phaseEndsUnheard)
    .then(minutePasses).then(minutePasses).then(phaseEndsUnheard)
    .then(answers("you", 2, SaidFinished)).then(regainsConnection("you"))
    .then(rowArrives("you")).then(rowArrives("you")).then(rowArrives("you"))

  /// Back into work and out again, and the card answered, all before the room has
  /// answered either press. From `room-boundaries`.
  run answerBeforeTheRoom = cardIsUp
    .then(press("you", nudge(-1))).then(press("you", skip))
    .then(answers("you", 1, SaidFinished))
    .then(roomAnswers("you")).then(roomAnswers("you")).then(bothHear).then(bothHear)

  /// The card is answered, and then back into work, a minute more, and the break.
  run answeredThenBackAndOn = answeredThenBackAndOnWith(NoFault)
  run answeredThenBackAndOnWith(made: Fault): bool = cardIsUpWith(made)
    .then(answers("you", 1, SaidFinished))
    .then(does("you", nudge(-1))).then(minutePasses).then(phaseEnds)

  /// The page closes a minute into work, and opens with no connection when the work
  /// is over. The card is one it has never shown.
  run opensInTheBreakWithNoConnection = init.then(does("you", start)).then(minutePasses)
    .then(closesPage("you")).then(losesConnection("you"))
    .then(minutePasses).then(pageRollsOver("friend")).then(roomWakesUp)
    .then(rowArrives("friend")).then(opensPage("you"))

  /// The page opens with no connection a minute into work, and stays up to its end.
  run workEndsAfterReload = init.then(does("you", start)).then(minutePasses)
    .then(closesPage("you")).then(losesConnection("you")).then(opensPage("you"))
    .then(minutePasses).then(pageRollsOver("you"))

  /// Work is up and stopped with the next intention waiting, and "Start" is lost.
  run lostStart = intoStoppedWork
    .then(press("you", start)).then(requestFails("you"))

  /// A next intention typed with the connection gone. The friend pauses the break, and
  /// your page goes on into work alone. Then the connection is back.
  run backAheadOfTheRoom = backAheadOfTheRoomWith(NoFault)
  run backAheadOfTheRoomWith(made: Fault): bool = cardIsUpWith(made)
    .then(losesConnection("you")).then(typesNextIntention("you"))
    .then(press("friend", pause)).then(roomAnswers("friend")).then(rowArrives("friend"))
    .then(minutePasses).then(pageRollsOver("you")).then(regainsConnection("you"))

  /// A line typed in the intention box before the first "Start".
  run lineBeforeStart = init.then(typesIntention("you"))

  /// A line typed in the intention box while work is paused.
  run lineWhilePaused = init.then(does("you", start))
    .then(minutePasses).then(does("you", pause)).then(typesIntention("you"))

  /// A line typed in the intention box while work runs and the connection is gone.
  run lineWithNoConnection = init.then(does("you", start)).then(losesConnection("you"))
    .then(typesIntention("you")).then(minutePasses).then(regainsConnection("you"))

  /// Everyone leaves in work, and comes back after the session is over. The friend
  /// skips to the break before they go. Then a new session starts. From
  /// `room-boundaries`.
  run overWhileAway = init.then(does("you", start)).then(minutePasses)
    .then(closesPage("you"))
    .then(press("friend", skip)).then(roomAnswers("friend")).then(rowArrives("friend"))
    .then(closesPage("friend"))
    .then(minutePasses).then(roomWakesUp).then(minutePasses).then(roomWakesUp)
    .then(minutePasses).then(roomWakesUp)
    .then(opensPage("you")).then(opensPage("friend"))
    .then(tellsIntention("you")).then(tellsIntention("friend"))
    .then(does("you", start)).then(minutePasses)

  /// The same, and the friend comes back first. That session ends too before you do.
  run overTwiceWhileAway = init.then(does("you", start)).then(minutePasses)
    .then(closesPage("you")).then(friendDoes(skip)).then(closesPage("friend"))
    .then(emptyUntilItEnds).then(opensPage("friend")).then(closesPage("friend"))
    .then(emptyUntilItEnds).then(opensPage("you")).then(tellsIntention("you"))
  run emptyUntilItEnds = minutePasses.then(wakesIfDue).then(minutePasses).then(wakesIfDue)
    .then(minutePasses).then(wakesIfDue)
  action wakesIfDue = if (room.alarmIn <= 0) roomWakesUp else deviceMoves("you", devices.get("you"), spent)

  /// The page closes in the first work phase, and opens a minute into the second with
  /// no connection. Then it reloads with one.
  run opensLaterThenReloads = init.then(does("you", start))
    .then(closesPage("you")).then(losesConnection("you"))
    .then(minutePasses).then(minutePasses)
    .then(pageRollsOver("friend")).then(roomWakesUp).then(rowArrives("friend"))
    .then(minutePasses)
    .then(pageRollsOver("friend")).then(roomWakesUp).then(rowArrives("friend"))
    .then(minutePasses).then(opensPage("you"))
    .then(closesPage("you")).then(regainsConnection("you")).then(opensPage("you"))

  /// Work runs out with "you" alone in the room and no connection. This and the next
  /// are from `picture-not-record`.
  run workEndsAlone = workEndsAloneWith(NoFault)
  run workEndsAloneWith(made: Fault): bool = initWith(made).then(closesPage("friend"))
    .then(press("you", start)).then(roomAnswers("you")).then(rowArrives("you"))
    .then(losesConnection("you"))
    .then(minutePasses).then(minutePasses).then(pageRollsOver("you")).then(roomWakesUp)

  /// The connection stays away until the room has ended the empty session, and
  /// through a work phase after that.
  run awayPastTheEnd = workEndsAlone.then(worksOnAlone).then(isBackAfterTheEnd)
  run worksOnAlone = minutePasses.then(pageRollsOver("you")).then(roomWakesUp)
    .then(minutePasses).then(minutePasses).then(pageRollsOver("you"))
  run isBackAfterTheEnd = regainsConnection("you")
    .then(rowArrives("you")).then(rowArrives("you")).then(rowArrives("you"))
  /// And through one more.
  run awayFarPastTheEnd(made: Fault): bool = workEndsAloneWith(made).then(worksOnAlone)
    .then(minutePasses).then(pageRollsOver("you"))
    .then(minutePasses).then(minutePasses).then(pageRollsOver("you"))
    .then(isBackAfterTheEnd)
  /// And a new session starts.
  run startsAlone = press("you", start).then(roomAnswers("you")).then(rowArrives("you"))
    .then(minutePasses)

  /// The connection goes a minute into work, work runs out, and it comes back a minute
  /// later. From `room-only`, with your own page rolling over.
  run connectionBackAfterTheEnd = init.then(does("you", start)).then(minutePasses)
    .then(losesConnection("you")).then(minutePasses).then(phaseEndsUnheard)
    .then(minutePasses).then(regainsConnection("you")).then(rowArrives("you"))

  /// The page closes in the first work phase and opens in the third.
  run backTwoWorksLater(made: Fault): bool = initWith(made).then(does("you", start))
    .then(minutePasses).then(closesPage("you"))
    .then(friendDoes(skip)).then(friendDoes(skip)).then(minutePasses)
    .then(friendDoes(skip)).then(friendDoes(skip))
    .then(opensPage("you")).then(tellsIntention("you")).then(minutePasses)
  /// And in the second.
  run backOneWorkLater(made: Fault): bool = initWith(made).then(does("you", start))
    .then(minutePasses).then(closesPage("you"))
    .then(friendDoes(skip)).then(friendDoes(skip)).then(minutePasses)
    .then(opensPage("you")).then(tellsIntention("you"))
  run friendDoes(command: Command): bool =
    press("friend", command).then(roomAnswers("friend")).then(rowArrives("friend"))

  /// The page opens a minute into a work phase that you were not there for.
  run opensInWork = cardIsUp.then(closesPage("you")).then(friendDoes(skip))
    .then(minutePasses).then(opensPage("you")).then(tellsIntention("you"))
    .then(minutePasses)

  /// The page is closed for a minute of one work phase, and is back before its end.
  run awayWithinWork = init.then(does("you", start)).then(closesPage("you"))
    .then(minutePasses).then(opensPage("you")).then(tellsIntention("you"))
    .then(minutePasses).then(phaseEnds)

  /// The connection goes in the break, which the friend pauses. Your page goes on
  /// through a work phase that the room never ran, and is then back.
  run workTheRoomNeverRan = cardIsUp.then(losesConnection("you"))
    .then(friendDoes(pause)).then(minutePasses).then(pageRollsOver("you"))
    .then(minutePasses).then(roomWakesUp).then(minutePasses).then(pageRollsOver("you"))
    .then(regainsConnection("you")).then(rowArrives("you"))
  /// And then the room gets to that work phase.
  run theRoomRunsIt = does("friend", skip).then(minutePasses)

  /// The connection goes a minute into work, the friend skips to the break, and your
  /// page goes on to the end of the work.
  run skippedWithoutYou = init.then(does("you", start)).then(minutePasses)
    .then(losesConnection("you")).then(friendDoes(skip)).then(minutePasses)
    .then(pageRollsOver("you")).then(pageRollsOver("friend")).then(roomWakesUp)
    .then(rowArrives("friend"))
    .then(regainsConnection("you")).then(rowArrives("you")).then(rowArrives("you"))

  /// The connection goes in the break. The friend starts the second work phase at once,
  /// and skips on to the third. Your page is a minute behind, by its own timer.
  run aMinuteBehind = cardIsUp.then(losesConnection("you"))
    .then(friendDoes(skip)).then(minutePasses).then(pageRollsOver("you"))
    .then(friendDoes(skip)).then(friendDoes(skip)).then(minutePasses)
    .then(regainsConnection("you"))
    .then(rowArrives("you")).then(rowArrives("you")).then(rowArrives("you"))

  // What a run comes to, for the tests to expect.

  /// Two of these say nothing until everything has arrived and no phase is due to
  /// end, so that is asked for too.
  val promise3Holds = and {
    DEVICES.forall(isSettled),
    noWorkLost, noWorkTwice, noWorkMerged, onePomoOpen, everyMinuteCounted, timeIsRight, ledgerFitsClock,
  }
  val aPomoIsLost = not(noWorkLost)
  val aPomoIsThereTwice = not(noWorkTwice)
  val twoWorkPhasesAreOnePomo = not(noWorkMerged)
  val minutesAreMissing = not(everyMinuteCounted)
  val theTimeIsWrong = not(timeIsRight)
  val theLedgerIsBehindTheClock = not(ledgerFitsClock)
  val aFriendSeesTheNextIntention = not(friendSeesIntentionOnly)
  val aFriendSeesALineAhead = not(friendSeesNothingAhead)
  val anAnswerIsGuessed = not(noAnswerGuessed)
  val anAnswerIsTaken = not(noAnswerTaken)
  val aFiledPomoIsChanged = not(ignoringChangesNothing)
  val aFiledPomoIsGone = not(filedStaysFiled)
  val theCardIsGone = not(cardNeedsNoRoom)
  val theClocksDiffer = not(devicesAgree)
  val aPressIsNeverAnswered = not(pressesAreAnswered)

  /// Promises 4 and 5: every answer is as the person left it, and every filed pomo is
  /// there as it was filed.
  val answersStand = and {
    noAnswerGuessed, noAnswerTaken, ignoringChangesNothing, filedStaysFiled,
  }

  /// The pomo the card on the page asks about, or 0 with no card.
  def cardOf(id: str): int =
    if (cardShows(devices.get(id))) askedPomo(devices.get(id).ledger) else 0
  def minutesOn(id: str, pomo: int): int = workedOf(ledgerOf(id).get(pomo))
  /// The minutes the room has for each work phase.
  val minutesOf = minutes
  def nextUpOf(id: str): int = nextLine(devices.get(id).ledger)
  def ledgerOf(id: str): int -> Pomo = devices.get(id).ledger.pomos
  def nextIntentionOf(id: str): int = devices.get(id).ledger.nextIntention
  def friendSees(id: str): int = room.members.get(id).intention
  def intentionBox(id: str): int = devices.get(id).ledger.intention
  action tells(id: str): bool = tellsIntention(id)
  action hears(id: str): bool = rowArrives(id)
  def hasNothingToTell(id: str): bool = not(aboutToTell(devices.get(id)))
}
