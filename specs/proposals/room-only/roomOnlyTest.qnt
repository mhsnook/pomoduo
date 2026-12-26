/// What each path comes to under `room-only`. As in `../../pomoduoTest.qnt`, a
/// test that passes has reached what its name says, so a promise still broken is
/// a passing test that names the failure.
module roomOnlyTest {
  import clock.* from "../../clock"
  import ledger.* from "../../ledger"
  import roomOnlyDevice.* from "./device"
  import roomOnlyScenarios.* from "./scenarios"

  // Closed: broken as built, kept here

  run aFailedSkipLeavesThePomoOpenTest = lostSkipEarly.expect(and {
    promise3Holds, ledgerOf("you").get(1).going,
  })
  run aFailedSkipFilesThePomoWholeTest = lostSkipLater.expect(and {
    promise3Holds, ledgerOf("you").get(1).banked == 2,
  })
  run aFailedJumpOutOfWorkLeavesThePomoOpenTest = lostJumpOutOfWork.expect(promise3Holds)
  run skippingTogetherKeepsBothPomosTest = bothSkip.expect(and {
    promise3Holds,
    ledgerOf("you").keys() == Set(1, 2), ledgerOf("friend").keys() == Set(1, 2),
  })
  run startCrossingAResetCountsTest = resetCrossesStart.expect(promise3Holds)
  run oneMoreMinuteIsTheSamePomoTest = oneMoreMinute.expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1),
  })
  run jumpingBackTogetherKeepsTwoPomosTest = bothJumpBack.expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1, 2),
  })
  run aFailedBackToWorkKeepsTheCardTest = lostBackToWork.expect(and {
    not(aFriendSeesTheNextIntention), cardShows(deviceOf("you")), nextIntentionOf("you") != 0,
  })
  run aFailedBackToWorkSendsNothingTest = lostBackToWorkSent

  // Still open: the device was away, or cannot tell work phases apart

  run jumpBackAfterAReloadMakesASecondPomoTest = jumpBackAfterReload.expect(aPomoIsThereTwice)
  run jumpBackWhileAwayMakesASecondPomoTest = jumpBackWhileAway.expect(aPomoIsThereTwice)
  run comingBackInLaterWorkMergesTwoPomosTest =
    backInLaterWork.expect(twoWorkPhasesAreOnePomo)
  run reloadingAfterStartOverMakesASecondPomoTest = reloadAfterReset.expect(aPomoIsThereTwice)

  // Still open: the ledger's rules, with every row told

  run crossingIntoStoppedWorkShowsTheNextIntentionTest =
    intoStoppedWork.expect(aFriendSeesTheNextIntention)
  run aReloadWithNoConnectionLosesTheCardTest = reloadWithNoConnection.expect(theCardIsGone)

  // Kept as built, kept here

  run ignoringTheCardChangesNothingTest = cardIgnored.expect(and {
    promise3Holds, ledgerOf("you").get(1).finished == NotAnswered,
    ledgerOf("you").get(1).banked == 1,
  })
  run anAnswerCanComeLaterTest = cardAnsweredLater.expect(and {
    ledgerOf("you").get(1).finished == SaidFinished, not(anAnswerIsGuessed),
  })
  run theCardNeedsNoConnectionTest = cardWithNoConnection.expect(and {
    ledgerOf("you").get(1).finished == SaidFinished, nextIntentionOf("you") != 0,
  })
  run aJumpBackReopensThePomoTest = jumpBackAndOn.expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1), ledgerOf("you").get(1).banked == 2,
  })
  run aFiledPomoKeepsItsIntentionTest = newIntentionInNextWork.expect(not(aFiledPomoIsChanged))
  run theNextIntentionStaysHereTest =
    nextIntentionTyped.expect(not(aFriendSeesTheNextIntention))

  run typingItSendsNothingTest = nextIntentionSent

  // The connection goes while work runs. The pomo goes on counting until the rows
  // arrive.

  /// The first pomo runs through the break and into the next work phase.
  run aLostConnectionRunsOnePomoIntoTheNextTest = connectionGoneTwoPhases.expect(and {
    aPomoIsThereTwice, twoWorkPhasesAreOnePomo,
    ledgerOf("you").keys() == Set(1, 2), ledgerOf("you").get(1).banked == 4,
  })
  run aPomoRunsOnPastItsEndTest = connectionBackAfterTheEnd.expect(and {
    not(aPomoIsLost), ledgerOf("you").keys() == Set(1), ledgerOf("you").get(1).banked == 3,
  })
  run noCardComesWithNoConnectionTest = workEndsWithNoConnection.expect(and {
    waitsAtTheEnd(deviceOf("you")), not(cardShows(deviceOf("you"))),
    cardShows(deviceOf("friend")),
  })

  // A press waits

  run aPressShowsNothingUntilTheRowTest = skipIsWaiting.expect(and {
    shownBy(deviceOf("you")).phase == Work, ledgerOf("you").get(1).going,
  })
  run startDoesNothingWithNoConnectionTest = startWithNoConnection.expect(and {
    not(shownBy(deviceOf("you")).running), ledgerOf("you") == Map(),
  })
  /// The person wanted a break and is at work. The ledger has it right.
  run aSecondPressSkipsTheBreakTest = skipPressedTwice.expect(and {
    promise3Holds, shownBy(deviceOf("you")).phase == Work,
    ledgerOf("you").keys() == Set(1, 2),
  })
  /// The person wanted to work and is in the break, with no card, and a friend sees
  /// the line. It ends the same as built.
  run aSecondBackToWorkTakesTheCardTest = backToWorkPressedTwice.expect(and {
    promise3Holds, shownBy(deviceOf("you")).phase == Break,
    not(cardShows(deviceOf("you"))), aFriendSeesTheNextIntention,
  })

  // Mistakes from `faults.qnt`, on paths that keep the promise without them

  run aRolloverNotToldIsNoticedTest =
    cardIgnoredByMistake.expect(thePageWasNotTold and aPomoIsLost)
  /// The page is told of every row that shows. What it misses is the row that was
  /// passed, so it matters that rows come in order as well as by one path.
  run anAnswerThatBringsItsRowIsNoticedTest = skipsOutOfOrder.expect(and {
    twoWorkPhasesAreOnePomo, not(thePageWasNotTold),
  })
}
