/// What each path in `paths.qnt` comes to, as built, with each idea on its own, and
/// with all of the proposal. A test whose name says that something goes wrong passes
/// for as long as it does.
module oneCallTest {
  import rules.* from "./rules"
  import paths(WITH = AS_BUILT) as asBuilt from "./paths"
  import paths(WITH = IDEA_TWO) as sayingAgain from "./paths"
  import paths(WITH = IDEA_THREE) as refusing from "./paths"
  import paths(WITH = BOTH_IDEAS) as both from "./paths"
  import paths(WITH = PROPOSAL) as proposal from "./paths"

  // As built. The first four are also in `roomCheck.qnt`.

  run asBuiltALostSocketLeavesTheHalvesApartTest =
    asBuilt::lostSocket.expect(asBuilt::theHalvesAreApart)
  run asBuiltALongLostSocketLeavesYouOffTheRosterTest =
    asBuilt::longLostSocket.expect(not(asBuilt::youAreListed))
  run asBuiltALateWordPutsYouOnAClosedCallTest =
    asBuilt::wordAfterClosing.expect(not(asBuilt::nobodyIsOnAClosedCall))
  run asBuiltALateWordPutsYouOnTheCallWhileAwayTest =
    asBuilt::wordAfterLeaving.expect(not(asBuilt::nobodyAwayIsOnTheCall))
  run asBuiltALongLostSocketLosesYourPickTest =
    asBuilt::longLostSocket.expect(not(asBuilt::yourPickStands))
  run asBuiltAnEarlyWordIsKeptTest =
    asBuilt::wordBeforeOpening.expect(asBuilt::theHalvesAgree and asBuilt::youAreOnTheCall)
  run asBuiltWordsOutOfOrderLeaveTheHalvesApartTest =
    asBuilt::wordsOutOfOrder.expect(asBuilt::theHalvesAreApart)
  run asBuiltAWordFromTheLastCallPutsYouOnThisOneTest =
    asBuilt::wordFromTheLastCall.expect(asBuilt::theHalvesAreApart)
  run asBuiltASecondTabChangesNothingTest =
    asBuilt::secondTab.expect(asBuilt::theHalvesAgree)

  // Idea 2 on its own: everything again on each new socket

  run sayingAgainKeepsTheHalvesTogetherTest =
    sayingAgain::lostSocket.expect(sayingAgain::theHalvesAgree and sayingAgain::youAreOnTheCall)
  run sayingAgainPutsYouBackOnTheRosterTest =
    sayingAgain::longLostSocket.expect(sayingAgain::youAreListed and sayingAgain::yourPickStands)
  run sayingAgainStillPutsYouOnAClosedCallTest =
    sayingAgain::wordAfterClosing.expect(not(sayingAgain::nobodyIsOnAClosedCall))
  run sayingAgainStillPutsYouOnTheCallWhileAwayTest =
    sayingAgain::wordAfterLeaving.expect(not(sayingAgain::nobodyAwayIsOnTheCall))

  // Idea 3 on its own: the room refuses a place that cannot be

  run refusingKeepsAClosedCallEmptyTest =
    refusing::wordAfterClosing.expect(refusing::nobodyIsOnAClosedCall)
  run refusingKeepsTheAwayOffTheCallTest =
    refusing::wordAfterLeaving.expect(refusing::nobodyAwayIsOnTheCall)
  run refusingStillLeavesTheHalvesApartTest =
    refusing::lostSocket.expect(refusing::theHalvesAreApart)
  /// New with idea 3, and idea 2 does not mend it.
  run refusingAnEarlyWordLeavesYouOffTheCallTest =
    refusing::wordBeforeOpening.expect(refusing::theHalvesAreApart)
  run bothIdeasStillLoseAnEarlyWordTest =
    both::wordBeforeOpening.expect(both::theHalvesAreApart)
  run bothIdeasStillTakeWordsOutOfOrderTest =
    both::wordsOutOfOrder.expect(both::theHalvesAreApart)
  run bothIdeasStillTakeAWordFromTheLastCallTest =
    both::wordFromTheLastCall.expect(both::theHalvesAreApart)

  // The proposal: ideas 2 and 3, a page saying its place again when the room's call
  // opens, and one word at a time

  run aLostSocketTest =
    proposal::lostSocket.expect(proposal::theHalvesAgree and proposal::youAreOnTheCall)
  run aLongLostSocketTest =
    proposal::longLostSocket.expect(proposal::youAreListed and proposal::yourPickStands)
  run aWordAfterClosingTest =
    proposal::wordAfterClosing.expect(proposal::nobodyIsOnAClosedCall)
  run aWordAfterLeavingTest =
    proposal::wordAfterLeaving.expect(proposal::nobodyAwayIsOnTheCall)
  run aWordBeforeOpeningTest =
    proposal::wordBeforeOpening.expect(proposal::theHalvesAgree and proposal::youAreOnTheCall)
  run wordsOutOfOrderTest =
    proposal::wordsOutOfOrder.expect(proposal::theHalvesAgree)
  run aWordFromTheLastCallTest =
    proposal::wordFromTheLastCall.expect(proposal::theHalvesAgree)
  run aSecondTabTest =
    proposal::secondTab.expect(proposal::theHalvesAgree and proposal::youAreOnTheCall)
  /// Still open. The new page does not know of the old one's word.
  run aWordFromBeforeAReloadLeavesTheHalvesApartTest =
    proposal::wordFromBeforeAReload.expect(proposal::theHalvesAreApart)
}

/// The proposal with one mistake in it. The check has to notice.
module oneCallMistakesTest {
  import rules.* from "./rules"
  import paths(WITH = OFF_TOO) as saysOffToo from "./paths"
  import paths(WITH = NEVER_REFUSES) as neverRefuses from "./paths"

  run sayingOffTooLetsASecondTabTakeYouOffTest =
    saysOffToo::secondTab.expect(saysOffToo::theHalvesAreApart)
  run neverRefusingPutsYouOnAClosedCallTest =
    neverRefuses::wordAfterClosing.expect(not(neverRefuses::nobodyIsOnAClosedCall))
}
