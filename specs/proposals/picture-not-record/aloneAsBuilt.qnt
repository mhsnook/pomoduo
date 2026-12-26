/// The paths in `scenarios.qnt` with "you" alone, on the app as built, to compare. Run by
/// `check-fully.sh`.
module aloneAsBuilt {
  import clock.* from "../../clock"
  import ledger.* from "../../ledger"
  import device.* from "../../device"
  import faults.* from "../../faults"
  import pomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = NoFault,
    BUDGET = { minutes: 20, presses: 20, lines: 20, answers: 20, troubles: 20 }
  ).* from "../../pomoduo"

  run workEndsAlone = init.then(closesPage("friend"))
    .then(press("you", simply(Start))).then(roomAnswers("you")).then(rowArrives("you"))
    .then(losesConnection("you"))
    .then(minutePasses).then(minutePasses).then(pageRollsOver("you")).then(roomWakesUp)
  run awayPastTheEnd = workEndsAlone
    .then(minutePasses).then(pageRollsOver("you")).then(roomWakesUp)
    .then(minutePasses).then(minutePasses).then(pageRollsOver("you"))
    .then(regainsConnection("you"))
    .then(rowArrives("you")).then(rowArrives("you")).then(rowArrives("you"))

  /// Alone, and paused in work.
  run pausedAlone = init.then(closesPage("friend"))
    .then(press("you", simply(Start))).then(roomAnswers("you")).then(rowArrives("you"))
    .then(minutePasses)
    .then(press("you", simply(Pause))).then(roomAnswers("you")).then(rowArrives("you"))

  /// Nobody is there for long enough that the room ends the session. On its way it
  /// forgets the friend, and then "you".
  run roomEndsEmptySession = minutePasses.then(roomWakesUp).then(minutePasses)
    .then(roomWakesUp).then(minutePasses).then(roomWakesUp)

  /// It ends with the page closed, and work is started again on opening it.
  run endsWithThePageClosed = pausedAlone.then(closesPage("you")).then(roomEndsEmptySession)
    .then(opensPage("you")).then(tellsIntention("you"))
    .then(press("you", simply(Start))).then(roomAnswers("you")).then(rowArrives("you"))
    .then(minutePasses)

  /// The same, with the page up and its connection gone.
  run endsWithTheConnectionGone = pausedAlone.then(losesConnection("you"))
    .then(roomEndsEmptySession)
    .then(regainsConnection("you")).then(rowArrives("you"))
    .then(press("you", simply(Start))).then(roomAnswers("you")).then(rowArrives("you"))
    .then(minutePasses)

  val yourPomos = devices.get("you").ledger.pomos
  val yourCardShows = cardShows(devices.get("you"))

  run theCardComesTest = workEndsAlone.expect(yourCardShows)
  run bothWorkPhasesAreThereTest = awayPastTheEnd.expect(and {
    yourPomos.get(1).banked == 2, yourPomos.get(2).banked == 2,
  })
  run endingWithThePageClosedKeepsTwoPomosTest = endsWithThePageClosed.expect(and {
    noWorkMerged, noWorkLost, yourPomos.keys() == Set(1, 2),
  })
  run endingWithTheConnectionGoneMergesTwoPomosTest =
    endsWithTheConnectionGone.expect(not(noWorkMerged))
}
