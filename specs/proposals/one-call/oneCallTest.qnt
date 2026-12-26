/// What each path in `paths.qnt` comes to, as built, with each idea on its own, and
/// with all of the proposal. A test whose name says that something goes wrong passes
/// for as long as it does.
module oneCallTest {
  import rules.* from "./rules"
  import paths.* from "./paths"

  // As built. The first four are also in `roomCheck.qnt`.

  run asBuiltALostSocketLeavesTheHalvesApartTest =
    lostSocket(AS_BUILT).expect(theHalvesAreApart)
  run asBuiltALongLostSocketLeavesYouOffTheRosterTest =
    longLostSocket(AS_BUILT).expect(not(youAreListed))
  run asBuiltALateWordPutsYouOnAClosedCallTest =
    wordAfterClosing(AS_BUILT).expect(not(nobodyIsOnAClosedCall))
  run asBuiltALateWordPutsYouOnTheCallWhileAwayTest =
    wordAfterLeaving(AS_BUILT).expect(not(nobodyAwayIsOnTheCall))
  run asBuiltALongLostSocketLosesYourPickTest =
    longLostSocket(AS_BUILT).expect(not(yourPickStands))
  run asBuiltAnEarlyWordIsKeptTest =
    wordBeforeOpening(AS_BUILT).expect(theHalvesAgree and youAreOnTheCall)
  run asBuiltWordsOutOfOrderLeaveTheHalvesApartTest =
    wordsOutOfOrder(AS_BUILT).expect(theHalvesAreApart)
  run asBuiltAWordFromTheLastCallPutsYouOnThisOneTest =
    wordFromTheLastCall(AS_BUILT).expect(theHalvesAreApart)
  run asBuiltASecondTabChangesNothingTest =
    secondTab(AS_BUILT).expect(theHalvesAgree)
  run asBuiltHangingUpInOneTabTakesYouOffInBothTest =
    hangUpInOneTab(AS_BUILT).expect(theHalvesAreApart)

  // Idea 2 on its own: everything again on each new socket

  run sayingAgainKeepsTheHalvesTogetherTest =
    lostSocket(IDEA_TWO).expect(theHalvesAgree and youAreOnTheCall)
  run sayingAgainPutsYouBackOnTheRosterTest =
    longLostSocket(IDEA_TWO).expect(youAreListed and yourPickStands)
  run sayingAgainStillPutsYouOnAClosedCallTest =
    wordAfterClosing(IDEA_TWO).expect(not(nobodyIsOnAClosedCall))
  run sayingAgainStillPutsYouOnTheCallWhileAwayTest =
    wordAfterLeaving(IDEA_TWO).expect(not(nobodyAwayIsOnTheCall))

  // Idea 3 on its own: the room refuses a place that cannot be

  run refusingKeepsAClosedCallEmptyTest =
    wordAfterClosing(IDEA_THREE).expect(nobodyIsOnAClosedCall)
  run refusingKeepsTheAwayOffTheCallTest =
    wordAfterLeaving(IDEA_THREE).expect(nobodyAwayIsOnTheCall)
  run refusingStillLeavesTheHalvesApartTest =
    lostSocket(IDEA_THREE).expect(theHalvesAreApart)
  /// New with idea 3, and idea 2 does not mend it.
  run refusingAnEarlyWordLeavesYouOffTheCallTest =
    wordBeforeOpening(IDEA_THREE).expect(theHalvesAreApart)
  run bothIdeasStillLoseAnEarlyWordTest =
    wordBeforeOpening(BOTH_IDEAS).expect(theHalvesAreApart)
  run bothIdeasStillTakeWordsOutOfOrderTest =
    wordsOutOfOrder(BOTH_IDEAS).expect(theHalvesAreApart)
  run bothIdeasStillTakeAWordFromTheLastCallTest =
    wordFromTheLastCall(BOTH_IDEAS).expect(theHalvesAreApart)

  // The proposal: ideas 2 and 3, a page saying its place again when the room's call
  // opens, and one word at a time

  run aLostSocketTest =
    lostSocket(PROPOSAL).expect(theHalvesAgree and youAreOnTheCall)
  run aLongLostSocketTest =
    longLostSocket(PROPOSAL).expect(youAreListed and yourPickStands)
  run aWordAfterClosingTest =
    wordAfterClosing(PROPOSAL).expect(nobodyIsOnAClosedCall)
  run aWordAfterLeavingTest =
    wordAfterLeaving(PROPOSAL).expect(nobodyAwayIsOnTheCall)
  run aWordBeforeOpeningTest =
    wordBeforeOpening(PROPOSAL).expect(theHalvesAgree and youAreOnTheCall)
  run wordsOutOfOrderTest =
    wordsOutOfOrder(PROPOSAL).expect(theHalvesAgree)
  run aWordFromTheLastCallTest =
    wordFromTheLastCall(PROPOSAL).expect(theHalvesAgree)
  run aSecondTabTest =
    secondTab(PROPOSAL).expect(theHalvesAgree and youAreOnTheCall)
  /// Still open. The new page does not know of the old one's word.
  run aWordFromBeforeAReloadLeavesTheHalvesApartTest =
    wordFromBeforeAReload(PROPOSAL).expect(theHalvesAreApart)
  /// Still open, as built and here. A member has one place, however many pages.
  run hangingUpInOneTabTakesYouOffInBothTest =
    hangUpInOneTab(PROPOSAL).expect(theHalvesAreApart)
}

/// The proposal with one mistake in it. The check has to notice.
module oneCallMistakesTest {
  import rules.* from "./rules"
  import paths.* from "./paths"

  run sayingOffTooLetsASecondTabTakeYouOffTest =
    secondTab(OFF_TOO).expect(theHalvesAreApart)
  run neverRefusingPutsYouOnAClosedCallTest =
    wordAfterClosing(NEVER_REFUSES).expect(not(nobodyIsOnAClosedCall))
}
