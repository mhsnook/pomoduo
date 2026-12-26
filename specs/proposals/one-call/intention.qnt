/// Idea 2 against promise 1, in the whole product as built: what a page says of its
/// intention when its connection comes back. The pomos and the lines are only in
/// `pomoduo.qnt`, so this adds steps to it and changes none.
module intention {
  import clock.* from "../../clock"
  import session.* from "../../session"
  import ledger.* from "../../ledger"
  import device.* from "../../device"
  import faults.* from "../../faults"
  import pomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = NoFault,
    BUDGET = { minutes: 6, presses: 5, lines: 3, answers: 2, troubles: 3 }
  ).* from "../../pomoduo"

  /// The connection comes back, and the intention goes out again as it is, once
  /// what the page missed has arrived.
  action regainsAndSaysAll(id: str): bool = {
    val device = devices.get(id)
    all {
      not(device.online),
      device.page == Live,
      moves(roomOpens(room, id),
        devices.put(id, { ...device, online: true, owes: true }), [], spent),
    }
  }

  /// The rule proposed: a page says its intention only while the room's clock runs in
  /// work, and nothing of the page's own is waiting for an answer.
  def saysItsLine(device: Device): bool =
    device.held.clock.phase == Work and device.held.clock.running and device.pending == Set()

  pure def listed(held: Room, id: str): Room =
    if (held.members.get(id).listed) held else roomHearsIntention(held, id, 0)

  /// What a page has to say goes out: with its line in work, and without it in a
  /// break or before "Start", which still puts its member on the roster. It may say
  /// its line again at any time in work, as it has to when work starts.
  action saysByTheRule(id: str): bool = {
    val device = devices.get(id)
    all {
      device.online implies isSettled(id),
      device.requests == [],
      device.page == Live,
      moves(
        if (not(device.online)) room
        else if (saysItsLine(device)) roomHearsIntention(room, id, device.ledger.intention)
        else listed(room, id),
        devices.put(id, { ...device, owes: false }), [], spent),
    }
  }

  /// All that `pomoduo` can do but the call, with one way or the other of saying it.
  action anyOther = {
    nondet id = DEVICES.oneOf()
    any {
      minutePasses, roomWakesUp, pressesAny(id), roomAnswers(id), rowArrives(id),
      nothingArrives(id), pageRollsOver(id), typesIntention(id), typesNextIntention(id),
      answersAny(id), requestFails(id), answerFails(id), closesPage(id), opensPage(id),
      losesConnection(id),
    }
  }
  action byTheRule = {
    nondet id = DEVICES.oneOf()
    any { anyOther, regainsAndSaysAll(id), saysByTheRule(id) }
  }

  pure val start = simply(Start)
  pure val pause = simply(Pause)
  pure val skip = simply(Skip)

  run bothHear = rowArrives("you").then(rowArrives("friend"))
  run goes(command: Command): bool = press("you", command).then(roomAnswers("you")).then(bothHear)
  run cardIsUp = init.then(goes(start)).then(minutePasses).then(goes(skip))

  /// In a break with no connection you type a next intention and press "Back to
  /// work". The press fails, and then you try to say the line and cannot.
  run lineMovedOffline = cardIsUp.then(typesNextIntention("you")).then(losesConnection("you"))
    .then(press("you", skip)).then(requestFails("you"))

  run asBuiltReturn = lineMovedOffline.then(tellsIntention("you")).then(regainsConnection("you"))
  run sayingAllReturn = lineMovedOffline.then(tellsIntention("you"))
    .then(regainsAndSaysAll("you")).then(tellsIntention("you"))
  run ruleReturn = lineMovedOffline.then(saysByTheRule("you"))
    .then(regainsAndSaysAll("you")).then(saysByTheRule("you"))
  /// And then work starts, and the friend sees it.
  run ruleThenWork = ruleReturn.then(goes(skip)).then(saysByTheRule("you"))

  /// The two that the app breaks today, with the rule for every time the line is said.
  run ruleBackToWork = cardIsUp.then(typesNextIntention("you"))
    .then(press("you", skip)).then(requestFails("you")).then(saysByTheRule("you"))
  run ruleStoppedWork = cardIsUp.then(typesNextIntention("you"))
    .then(goes(pause)).then(goes(stretch(-1))).then(saysByTheRule("you"))

  /// Before the first "Start", the line you write is not seen yet.
  run ruleBeforeStart = init.then(typesIntention("you")).then(saysByTheRule("you"))

  val aFriendSeesTheNextIntention = not(friendSeesIntentionOnly)
  val aFriendSeesTheIntentionOnly = friendSeesIntentionOnly
  val aFriendSeesYourLine = devices.get("you").ledger.intention != 0
    and room.members.get("you").intention == devices.get("you").ledger.intention
}

module intentionTest {
  import intention.* from "./intention"

  run asBuiltALineMovedOfflineIsNeverSaidTest =
    asBuiltReturn.expect(aFriendSeesTheIntentionOnly)
  /// New with idea 2, if the intention goes out as it is.
  run sayingAllShowsTheNextIntentionTest =
    sayingAllReturn.expect(aFriendSeesTheNextIntention)
  run theRuleHoldsItBackTest = ruleReturn.expect(aFriendSeesTheIntentionOnly)
  run theRuleSaysItInWorkTest =
    ruleThenWork.expect(aFriendSeesTheIntentionOnly and aFriendSeesYourLine)
  run theRuleClosesTheFailedBackToWorkTest =
    ruleBackToWork.expect(aFriendSeesTheIntentionOnly)
  run theRuleClosesCrossingIntoStoppedWorkTest =
    ruleStoppedWork.expect(aFriendSeesTheIntentionOnly)
  run theRuleHidesYourLineBeforeStartTest = ruleBeforeStart.expect(not(aFriendSeesYourLine))
}
