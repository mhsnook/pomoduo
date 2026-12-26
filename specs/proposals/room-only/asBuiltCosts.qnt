/// The new paths of `scenarios.qnt`, on the app as built, to set beside what
/// `roomOnlyTest.qnt` says of them. `check-fully.sh` runs it.
module asBuiltCostsTest {
  import clock.* from "../../clock"
  import ledger.* from "../../ledger"
  import device.* from "../../device"
  import faults.* from "../../faults"
  import pomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = NoFault,
    BUDGET = { minutes: 20, presses: 20, lines: 20, answers: 20, troubles: 20 }
  ).* from "../../pomoduo"

  run bothHear = rowArrives("you").then(rowArrives("friend"))
  run does(id: str, command: Command): bool =
    press(id, command).then(roomAnswers(id)).then(bothHear)

  run startWithNoConnection = init.then(losesConnection("you"))
    .then(press("you", simply(Start))).then(requestFails("you"))

  run workEndsWithNoConnection = init.then(does("you", simply(Start))).then(minutePasses)
    .then(losesConnection("you")).then(minutePasses)
    .then(pageRollsOver("you")).then(pageRollsOver("friend"))
    .then(roomWakesUp).then(rowArrives("friend"))

  run connectionBackAfterTheEnd = workEndsWithNoConnection
    .then(minutePasses).then(regainsConnection("you")).then(rowArrives("you"))

  run skipIsWaiting = init.then(does("you", simply(Start))).then(minutePasses)
    .then(press("you", simply(Skip)))

  run skipPressedTwice = skipIsWaiting.then(press("you", simply(Skip)))
    .then(roomAnswers("you")).then(roomAnswers("you"))
    .then(bothHear).then(bothHear).then(minutePasses)

  run backToWorkPressedTwice = init.then(does("you", simply(Start))).then(minutePasses)
    .then(does("you", simply(Skip))).then(typesNextIntention("you"))
    .then(press("you", simply(Skip))).then(press("you", simply(Skip)))
    .then(roomAnswers("you")).then(roomAnswers("you"))
    .then(bothHear).then(bothHear).then(tellsIntention("you"))

  def you: Device = devices.get("you")
  def pomo(id: int): Pomo = you.ledger.pomos.get(id)

  /// The press undoes itself, and leaves a pomo running under a stopped clock.
  run startLeavesAPomoRunningTest = startWithNoConnection.expect(and {
    not(you.shown.running), pomo(1).going,
  })
  run theCardComesWithNoConnectionTest = workEndsWithNoConnection.expect(cardShows(you))
  run thePomoStopsAtItsEndTest = connectionBackAfterTheEnd.expect(pomo(1).banked == 2)
  run aPressShowsAtOnceTest = skipIsWaiting.expect(and {
    you.shown.phase == Break, cardShows(you),
  })
  run aSecondPressSkipsTheBreakTest = skipPressedTwice.expect(and {
    you.shown.phase == Work, you.ledger.pomos.keys() == Set(1, 2),
  })
  run aSecondBackToWorkTakesTheCardTest = backToWorkPressedTwice.expect(and {
    you.shown.phase == Break, not(cardShows(you)),
  })
}
