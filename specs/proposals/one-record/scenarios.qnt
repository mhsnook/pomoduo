/// The paths of `specs/scenarios.qnt`, then those that broke an earlier proposal,
/// then new ones. Each is walked with both settings at once. `oneRecordTest.qnt`
/// says what each comes to.
///
/// Three kinds of step in the as-built paths have no meaning here. A page never
/// rolls over by itself: its picture is read at the time it is. `tellsIntention`
/// stays only where there is something to tell. And every change in the room goes
/// out, a member coming or going included, so `bothHear` takes in all that is
/// waiting rather than one row.
module scenarios {
  import clock.* from "../../clock"
  import record.* from "./record"
  import notes.* from "./notes"
  import world.* from "./world"

  import pomoduo(
    DEVICES = Set("you", "friend"), LENGTHS = { work: 2, rest: 1 },
    BUDGET = { minutes: 20, presses: 20, lines: 20, answers: 20, troubles: 20 }
  ).* from "./pomoduo"

  pure val start = simply(Start)
  pure val pause = simply(Pause)
  pure val skip = simply(Skip)
  pure val reset = simply(Reset)

  /// Everything waiting for a device with a connection arrives, in order.
  action hears(id: str): bool = happens((w, _) => {
    val device = w.devices.get(id)
    if (device.online) times(length(device.inbox), w, so => nextArrives(so, id, fault)) else w
  }, spent)
  run bothHear = hears("you").then(hears("friend"))
  /// A press that goes as it should.
  run does(id: str, command: Command): bool =
    press(id, command).then(roomAnswers(id)).then(bothHear)
  run aMinute = bothHear.then(minutePasses)
  run phaseEnds = roomWakesUp.then(bothHear)
  run tellsRoom(id: str): bool = tellsIntention(id).then(roomAnswers(id)).then(bothHear)

  action typesIntention(id: str): bool = all {
    SETTINGS.exists(o => pictureOf(id, o).clock.phase == Work),
    typesFor(id, pictureOf(id, false).work),
  }
  action typesNextIntention(id: str): bool = all {
    SETTINGS.exists(o => cardShows(id, o)),
    typesFor(id, pictureOf(id, false).work + 1),
  }

  // Steps for the tests, which can only reach what is defined here
  run tellsNothing(id: str): bool = tellsIntention(id).fail()
  run tellsOnly(id: str): bool = tellsIntention(id)
  run roomTakes(id: str): bool = roomAnswers(id)
  run isLost(id: str): bool = requestIsLost(id)
  run mistakeIs(mistake: Fault): bool = withMistake(mistake)
  /// The connection comes back, and all that was missed arrives in turn.
  run isBack(id: str): bool = connectionComesBack(id).then(bothHear)

  // The as-built paths

  run cardIsUp = init.then(does("you", start)).then(aMinute).then(does("you", skip))
  run lostSkipEarly = init.then(does("you", start))
    .then(press("you", skip)).then(requestIsLost("you")).then(aMinute)
  run lostSkipLater = init.then(does("you", start)).then(aMinute)
    .then(press("you", skip)).then(requestIsLost("you")).then(aMinute).then(phaseEnds)
  run lostJumpOutOfWork = init.then(does("you", start)).then(aMinute)
    .then(does("you", nudge(-1)))
    .then(press("you", nudge(-1))).then(requestIsLost("you")).then(aMinute)
  run bothSkip = init.then(does("you", start)).then(aMinute)
    .then(press("you", skip)).then(press("friend", skip))
    .then(roomAnswers("you")).then(roomAnswers("friend")).then(aMinute)
  run resetCrossesStart = init
    .then(press("friend", reset)).then(press("you", start))
    .then(roomAnswers("friend")).then(roomAnswers("you")).then(aMinute)
  /// Before "+1 min" arrives, your page shows the break.
  run plusOneOnItsWay = init.then(does("you", start)).then(aMinute).then(aMinute)
    .then(press("friend", stretch(1))).then(roomAnswers("friend"))
  run oneMoreMinute = plusOneOnItsWay.then(aMinute)
  run bothJumpBack = init.then(does("you", start)).then(aMinute)
    .then(press("friend", nudge(-1))).then(press("you", nudge(-1)))
    .then(roomAnswers("friend")).then(roomAnswers("you"))
    .then(aMinute).then(phaseEnds).then(aMinute)
  run nextIntentionTyped = cardIsUp.then(typesNextIntention("you"))
  run intoStoppedWork = nextIntentionTyped.then(does("you", pause)).then(does("you", stretch(-1)))
  /// "Back to work" is pressed, and has not reached the room.
  run backToWorkWaits = nextIntentionTyped.then(press("you", skip))
  run lostBackToWork = backToWorkWaits.then(requestIsLost("you"))
  run jumpBackAfterReload = init.then(does("you", start)).then(aMinute)
    .then(closesPage("you")).then(does("friend", skip))
    .then(opensPage("you")).then(does("friend", nudge(-1))).then(aMinute)
  run jumpBackWhileAway = cardIsUp.then(closesPage("you"))
    .then(does("friend", nudge(-1))).then(opensPage("you")).then(aMinute)
  run backInLaterWork = init.then(does("you", start)).then(aMinute)
    .then(closesPage("you")).then(does("friend", skip)).then(does("friend", skip))
    .then(aMinute).then(opensPage("you")).then(aMinute).then(bothHear)
  run reloadAfterReset = init.then(does("you", start)).then(aMinute)
    .then(does("you", reset)).then(closesPage("you")).then(opensPage("you"))
    .then(does("you", start)).then(aMinute)
  run connectionGoneTwoPhases = init.then(does("you", start)).then(connectionGoes("you"))
    .then(aMinute).then(aMinute).then(phaseEnds).then(aMinute).then(phaseEnds).then(aMinute)
    .then(connectionComesBack("you")).then(aMinute)
  run answersOutOfOrder = init.then(press("you", start)).then(press("you", skip))
    .then(roomAnswers("you")).then(roomAnswers("you"))
    .then(answerOvertakes("you")).then(bothHear)
  run reloadWithNoConnection = cardIsUp.then(closesPage("you"))
    .then(connectionGoes("you")).then(opensPage("you"))
  run cardWithNoConnection = cardIsUp.then(connectionGoes("you"))
    .then(answersFor("you", 1, SaidFinished, true)).then(typesNextIntention("you"))
  run cardIgnored = cardIsUp.then(aMinute).then(phaseEnds).then(aMinute)
  run cardAnsweredLater = cardIgnored.then(answersFor("you", 1, SaidFinished, false))
  /// The page has nothing to tell the room, so it cannot.
  run nextIntentionSent = nextIntentionTyped.then(tellsNothing("you"))
  run newIntentionInNextWork = cardIgnored.then(typesIntention("you"))
  run jumpBackAndOn = cardIsUp.then(does("you", nudge(-1))).then(aMinute).then(phaseEnds)

  // Those that broke an earlier proposal

  /// The connection is gone until the second break, and the card is answered there.
  run answersWithNoConnection = init.then(does("you", start)).then(connectionGoes("you"))
    .then(aMinute).then(aMinute).then(phaseEnds).then(aMinute).then(phaseEnds)
    .then(aMinute).then(aMinute).then(phaseEnds)
    .then(answersFor("you", 2, SaidFinished, true))
    .then(isBack("you"))
  /// Back into work and out again, and the card answered, before the room answers.
  run answerBeforeTheRoom = cardIsUp
    .then(press("you", nudge(-1))).then(press("you", skip))
    .then(answersFor("you", 1, SaidFinished, true))
    .then(roomAnswers("you")).then(roomAnswers("you")).then(bothHear)
  /// Everyone leaves in work, and comes back after the session is over. The friend
  /// skips to the break before they go.
  run overWhileAway = init.then(everyoneLeaves).then(theSessionEnds)
  run everyoneLeaves = does("you", start).then(aMinute)
    .then(closesPage("you")).then(does("friend", skip)).then(closesPage("friend"))
  run leavesAndForgets = init.then(everyoneLeaves).then(withMistake(RoomForgets))
    .then(theSessionEnds)
  run theSessionEnds = aMinute.then(roomWakesUp).then(aMinute).then(aMinute).then(roomWakesUp)
    .then(opensPage("you")).then(opensPage("friend"))
    .then(does("you", start)).then(aMinute)
  /// Alone, and the connection goes in work until the room has ended the session.
  run awayPastTheEnd = init.then(closesPage("friend")).then(does("you", start))
    .then(connectionGoes("you")).then(aMinute).then(aMinute).then(roomWakesUp)
    .then(aMinute).then(roomWakesUp).then(aMinute).then(aMinute)
  /// The connection goes in work, and work ends.
  run workEndsWithNoConnection = init.then(does("you", start)).then(aMinute)
    .then(connectionGoes("you")).then(aMinute).then(phaseEnds)
  run connectionBackAfterTheEnd = workEndsWithNoConnection.then(aMinute).then(phaseEnds)
    .then(isBack("you"))
  /// "Skip to break" pressed again before the room has answered.
  run skipPressedTwice = init.then(does("you", start)).then(aMinute)
    .then(press("you", skip)).then(press("you", skip))
    .then(roomAnswers("you")).then(roomAnswers("you")).then(aMinute)

  // New ones

  /// "Skip to break" and "Finished", and then the skip fails.
  run lostSkipAnswered = init.then(does("you", start)).then(aMinute)
    .then(press("you", skip)).then(answersFor("you", 1, SaidFinished, true))
    .then(requestIsLost("you"))
  /// The card is answered, and someone goes back into that work.
  run jumpBackAfterAnswer = cardIsUp.then(answersThenJumpsBack)
  run answersThenJumpsBack = answersFor("you", 1, SaidFinished, true)
    .then(does("friend", nudge(-1)))
  /// The next work starts with the line typed in the break before it.
  run nextWorkStarts = nextIntentionTyped.then(does("you", skip)).then(tellsRoom("you"))
  /// With a line on the first pomo, and a second pomo after it with none typed.
  run oneLineForTwo = init.then(typesIntention("you")).then(does("you", start))
    .then(tellsRoom("you")).then(aMinute).then(does("you", skip)).then(does("you", skip))
    .then(aMinute)
  run answersTheFirst = answersFor("you", 1, SaidFinished, false)
  /// Back into the first work, where another line is typed.
  run changesTheFirstLine = does("you", nudge(-1)).then(does("you", nudge(-1)))
    .then(does("you", nudge(-1))).then(typesIntention("you"))
  /// The connection goes in the break and the friend pauses it. Your picture runs on
  /// through a second work phase, which you answer. Then the real one begins.
  run answersWorkThatNeverRan = cardIsUp.then(connectionGoes("you"))
    .then(does("friend", pause)).then(aMinute).then(aMinute).then(aMinute)
    .then(answersFor("you", 2, SaidFinished, true))
    .then(connectionComesBack("you")).then(does("friend", start)).then(does("friend", skip))
  /// Work starts and ends with no connection, and nothing is answered.
  run awayForAWholePhase = workEndsWithNoConnection.then(aMinute).then(phaseEnds)
    .then(aMinute).then(aMinute).then(phaseEnds)
  /// "Pause", with no connection.
  run pressWithNoConnection = init.then(does("you", start)).then(connectionGoes("you"))
    .then(press("you", pause))

  // What a run comes to, for the tests to expect

  /// Every promise, with either setting, and all that was asked of the pictures.
  val allHolds = and {
    quietMeansSame, picturesDoNotRipple, quietComes, friendSeesIntentionOnly,
    noWorkLost, everyMinuteCounted, filedStaysFiled, answersArePressed,
    reloadShowsTheSame,
  }
  /// And everything has arrived, so that those about a quiet device say something.
  val holdsAtRest = and {
    allHolds, DEVICES.filter(isOpenPage).forall(id => SETTINGS.forall(o => isQuietIn(id, o))),
  }

  val storedPartsDiffer = not(picturesDoNotRipple)
  val aFriendSeesTheNextIntention = not(friendSeesIntentionOnly)
  val anAnswerIsNotWhatWasPressed = not(answersArePressed)
  val aFiledPomoIsGone = not(filedStaysFiled)
  // These are for when both settings show the same, or for the one that waits
  val picturesAgree = DEVICES.forall(id => pictureOf(id, false) == pictureOf(id, true))
  def shows(id: str, phase: Phase, work: int): bool = SETTINGS.forall(o => and {
    pictureOf(id, o).clock.phase == phase, pictureOf(id, o).work == work,
  })
  /// The minutes on each pomo in the ledger.
  def minutesFor(id: str): int -> int = {
    val ledger = ledgerShown(id, false)
    ledger.keys().mapBy(n => ledger.get(n).minutes)
  }
  def pomoOf(id: str, work: int): Pomo = ledgerShown(id, false).get(work)
  def cardFor(id: str, work: int): bool = SETTINGS.forall(o =>
    cardShows(id, o) and pictureOf(id, o).work == work)
  def noCard(id: str): bool = SETTINGS.forall(o => not(cardShows(id, o)))
  /// The line of "you" as the friend's page shows it.
  val friendSees = lineSeen(pictureOf("friend", false), "you")
  def nextUp(id: str): int = lineFor(deviceOf(id, false).notes, pictureOf(id, false).work + 1)
}
