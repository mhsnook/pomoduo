/// The paths worth reading. `oneCallTest.qnt` says what each comes to, as built and
/// with each idea. What a path is about is the last thing in it; after that,
/// `settles` lets everyone finish what they were saying.
module paths {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"
  import place.* from "./place"
  import rules.* from "./rules"

  const WITH: Rules
  import oneCall(RULES = WITH, CROSSING = true).* from "./oneCall"

  action stays = moves(room, pages, [], words)
  action saysIfNeeded(id: str): bool =
    if (needsSaying(pages.get(id)) and not(pages.get(id).waiting)) says(id) else stays
  action hearsIfSent(id: str, on: bool): bool =
    if (words.contains({ page: id, on: on })) hears({ page: id, on: on }) else stays
  run turnFor(id: str): bool =
    saysIfNeeded(id).then(hearsIfSent(id, true)).then(hearsIfSent(id, false))
  /// Each page can have one word on its way and one to say after it.
  run settles = 2.reps(_ => turnFor("you").then(turnFor("friend")).then(turnFor("yourOtherTab")))

  run tells(id: str): bool = says(id).then(hears({ page: id, on: true }))
  run pressed(id: str, command: Command): bool = presses(id, command).then(roomAnswers(id))

  /// You are on the call that a session opens with, before any work.
  run pickedUpOnly = init.then(opensPage("you")).then(usesCall("you", PicksUp))
    .then(usesCall("you", MicAnswers(true)))
  run onTheCall = pickedUpOnly.then(tells("you"))

  // The four that the app does not keep

  run lostSocket = onTheCall.then(losesConnection("you")).then(regainsConnection("you"))
    .then(settles)

  run longLostSocket = init.then(opensPage("you")).then(picks("you", PickYap))
    .then(losesConnection("you"))
    .then(GONE_AFTER.reps(_ => minutePasses)).then(wakes).then(regainsConnection("you"))

  run wordAfterClosing = pickedUpOnly.then(says("you"))
    .then(pressed("you", simply(Start))).then(hears({ page: "you", on: true }))

  run wordAfterLeaving = pickedUpOnly.then(says("you"))
    .then(closesPage("you")).then(hears({ page: "you", on: true }))

  // Others that the ideas turn on

  /// Your own timer reaches a yap break first, your mic is ready, and your word is
  /// in the room before the room's clock is.
  run wordBeforeOpening = init.then(opensPage("you")).then(opensPage("friend"))
    .then(usesCall("you", BrowserAllows)).then(pressed("you", simply(Start)))
    .then(minutePasses).then(minutePasses)
    .then(rollsOver("you")).then(tells("you")).then(wakes).then(settles)

  /// You pick up and hang up, and the two words arrive the wrong way round.
  run wordsOutOfOrder = pickedUpOnly.then(says("you")).then(usesCall("you", HangsUp))
    .then(saysIfNeeded("you")).then(hearsIfSent("you", false))
    .then(hears({ page: "you", on: true })).then(settles)

  /// Your word from one call arrives in the next, which you are not on.
  run wordFromTheLastCall = init.then(opensPage("you")).then(opensPage("friend"))
    .then(usesCall("you", PicksUp)).then(usesCall("you", MicAnswers(false))).then(says("you"))
    .then(pressed("you", simply(Start)))
    .then(saysIfNeeded("you")).then(hearsIfSent("you", false))
    .then(pressed("you", simply(Skip))).then(hears({ page: "you", on: true })).then(settles)

  /// On the call in one tab, you open another.
  run secondTab = onTheCall.then(opensPage("yourOtherTab")).then(settles)

  /// You reload with a word on its way, and it arrives after the new page does.
  run wordFromBeforeAReload = pickedUpOnly.then(says("you"))
    .then(closesPage("you")).then(opensPage("you"))
    .then(hears({ page: "you", on: true })).then(settles)

  // What a run comes to, for the tests to expect.

  val youAreListed = connectedMeansListed
  val yourPickStands = picksAgree
  val nobodyIsOnAClosedCall = closedMeansNobodyOn
  val nobodyAwayIsOnTheCall = awayMeansOffCall
  /// At rest, too, so that it says something.
  val theHalvesAgree = atRest and halvesAgree
  val theHalvesAreApart = not(halvesAgree)
  val youAreOnTheCall = room.members.get("you").onCall
}
