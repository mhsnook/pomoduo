/// What the app does today on each path in `scenarios.qnt`, and what it would do
/// with the fix that docs/state-machines.md proposes under "Simpler than this". A
/// test that passes here has reached what its name says, so a broken promise is a
/// passing test for as long as the app breaks it.
module asBuiltTest {
  import ledger.* from "./ledger"
  import device.* from "./device"
  import faults.* from "./faults"
  import scenarios(WAY = Quietly, MISTAKE = NoFault).* from "./scenarios"

  // Promise 3, broken because the page is not told

  run aFailedSkipLosesThePomoTest = lostSkipEarly.expect(aPomoIsLost and thePageWasNotTold)
  run aFailedSkipFilesThePomoShortTest =
    lostSkipLater.expect(minutesAreMissing and not(aPomoIsLost))
  run skippingTogetherLosesTheNextPomoTest = bothSkip.expect(aPomoIsLost)
  /// Only the one whose press came second is left in the break.
  run skippingTogetherIsHeardByTheFirstTest = bothSkip.expect(and {
    ledgerOf("you").keys() == Set(1, 2), ledgerOf("you").get(2).going,
    ledgerOf("friend").keys() == Set(1),
  })
  run startCrossingAResetCountsNothingTest = resetCrossesStart.expect(aPomoIsLost)
  run jumpingBackTogetherMergesTwoPomosTest = bothJumpBack.expect(twoWorkPhasesAreOnePomo)

  // Promise 3, broken some other way

  run oneMoreMinuteMakesASecondPomoTest = oneMoreMinute.expect(aPomoIsThereTwice)
  run jumpBackAfterAReloadMakesASecondPomoTest = jumpBackAfterReload.expect(aPomoIsThereTwice)
  run jumpBackWhileAwayMakesASecondPomoTest = jumpBackWhileAway.expect(aPomoIsThereTwice)
  run comingBackInLaterWorkMergesTwoPomosTest =
    backInLaterWork.expect(twoWorkPhasesAreOnePomo)
  run reloadingAfterStartOverMakesASecondPomoTest = reloadAfterReset.expect(aPomoIsThereTwice)
  run aLostConnectionMakesASecondPomoTest = connectionGoneTwoPhases.expect(aPomoIsThereTwice)

  // Promise 1

  run crossingIntoStoppedWorkShowsTheNextIntentionTest =
    intoStoppedWork.expect(aFriendSeesTheNextIntention)
  run aFailedBackToWorkShowsTheNextIntentionTest =
    lostBackToWork.expect(aFriendSeesTheNextIntention)

  // Promises 4, 5 and 6

  /// The card goes unanswered, and the pomo is as it was filed.
  run ignoringTheCardChangesNothingTest = cardIgnored.expect(and {
    promise3Holds, ledgerOf("you").get(1).finished == NotAnswered,
    ledgerOf("you").get(1).banked == 1,
  })
  /// It can still be answered, in the work after.
  run anAnswerCanComeLaterTest = cardAnsweredLater.expect(and {
    ledgerOf("you").get(1).finished == SaidFinished, not(anAnswerIsGuessed),
  })
  run theCardNeedsNoConnectionTest = cardWithNoConnection.expect(and {
    ledgerOf("you").get(1).finished == SaidFinished, nextIntentionOf("you") != 0,
  })
  run aReloadWithNoConnectionLosesTheCardTest = reloadWithNoConnection.expect(theCardIsGone)

  /// A jump back reopens the pomo, and it is filed again as one.
  run aJumpBackReopensThePomoTest = jumpBackAndOn.expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1), ledgerOf("you").get(1).banked == 2,
  })

  // The paths that the mistakes below are put on

  run aFiledPomoKeepsItsIntentionTest = newIntentionInNextWork.expect(not(aFiledPomoIsChanged))
  run theNextIntentionStaysHereTest =
    nextIntentionTyped.expect(not(aFriendSeesTheNextIntention))

  run anAnswerOutOfOrderLeavesAPressUnansweredTest =
    answersOutOfOrder.expect(aPressIsNeverAnswered)
}

/// The proposal as it is written: the answer to a press is told like anyone
/// else's change, with the command on the row the device now holds.
module withFixTest {
  import ledger.* from "./ledger"
  import device.* from "./device"
  import faults.* from "./faults"
  import scenarios(WAY = LikeAnyChange, MISTAKE = NoFault).* from "./scenarios"

  // Closed

  run skippingTogetherTest = bothSkip.expect(promise3Holds)
  run startCrossingAResetTest = resetCrossesStart.expect(promise3Holds)
  run jumpingBackTogetherTest = bothJumpBack.expect(promise3Holds)
  run aFailedSkipUnderAMinuteTest = lostSkipEarly.expect(promise3Holds)

  // Not closed: work left by mistake is told as the next work starting

  run aFailedSkipMakesASecondPomoTest = lostSkipLater.expect(aPomoIsThereTwice)

  // Not closed: nothing to do with this device's own press

  run oneMoreMinuteStillMakesASecondPomoTest = oneMoreMinute.expect(aPomoIsThereTwice)
  run jumpBackAfterAReloadStillMakesASecondPomoTest =
    jumpBackAfterReload.expect(aPomoIsThereTwice)
  run jumpBackWhileAwayStillMakesASecondPomoTest = jumpBackWhileAway.expect(aPomoIsThereTwice)
  run comingBackInLaterWorkStillMergesTwoPomosTest =
    backInLaterWork.expect(twoWorkPhasesAreOnePomo)
  run reloadingAfterStartOverStillMakesASecondPomoTest =
    reloadAfterReset.expect(aPomoIsThereTwice)
  run aLostConnectionStillMakesASecondPomoTest =
    connectionGoneTwoPhases.expect(aPomoIsThereTwice)

  // Promise 1 is no better

  run crossingIntoStoppedWorkStillShowsTheNextIntentionTest =
    intoStoppedWork.expect(aFriendSeesTheNextIntention)
  run aFailedBackToWorkStillShowsTheNextIntentionTest =
    lostBackToWork.expect(aFriendSeesTheNextIntention)

  run anAnswerOutOfOrderStillLeavesAPressUnansweredTest =
    answersOutOfOrder.expect(aPressIsNeverAnswered)
}

/// The proposal with one thing added: a press that came to nothing is told as its
/// opposite, so that undoing "Skip to break" reopens the pomo.
module withFixUndoneTest {
  import ledger.* from "./ledger"
  import device.* from "./device"
  import faults.* from "./faults"
  import scenarios(WAY = LikeAnyChangeOrUndone, MISTAKE = NoFault).* from "./scenarios"

  run skippingTogetherTest = bothSkip.expect(promise3Holds)
  run startCrossingAResetTest = resetCrossesStart.expect(promise3Holds)
  run jumpingBackTogetherTest = bothJumpBack.expect(promise3Holds)
  run aFailedSkipUnderAMinuteTest = lostSkipEarly.expect(promise3Holds)
  run aFailedSkipReopensThePomoTest = lostSkipLater.expect(promise3Holds)

  /// Undone by going forward, a jump out of work that ran a minute starts another.
  run aFailedJumpOutOfWorkMakesASecondPomoTest = lostJumpOutOfWork.expect(aPomoIsThereTwice)
  run oneMoreMinuteStillMakesASecondPomoTest = oneMoreMinute.expect(aPomoIsThereTwice)
  run aFailedBackToWorkStillShowsTheNextIntentionTest =
    lostBackToWork.expect(aFriendSeesTheNextIntention)
  run crossingIntoStoppedWorkStillShowsTheNextIntentionTest =
    intoStoppedWork.expect(aFriendSeesTheNextIntention)
}

/// Each instance has one mistake in it, from `faults.qnt`, on a path that keeps
/// the promise as built. The check has to notice.
module mistakesTest {
  import device.* from "./device"
  import faults.* from "./faults"
  import scenarios(WAY = Quietly, MISTAKE = JumpBackOpensAnother) as jumpBackOpensAnother from "./scenarios"
  import scenarios(WAY = Quietly, MISTAKE = ShortPomoIsLost) as shortPomoIsLost from "./scenarios"
  import scenarios(WAY = Quietly, MISTAKE = IgnoredPomoIsLost) as ignoredPomoIsLost from "./scenarios"
  import scenarios(WAY = Quietly, MISTAKE = IntentionReachesFiledPomos) as intentionReachesFiledPomos from "./scenarios"
  import scenarios(WAY = Quietly, MISTAKE = CardAnswersItself) as cardAnswersItself from "./scenarios"
  import scenarios(WAY = Quietly, MISTAKE = NextIntentionIsSent) as nextIntentionIsSent from "./scenarios"

  run jumpBackOpensAnotherTest = jumpBackOpensAnother::jumpBackAndOn.expect(jumpBackOpensAnother::aPomoIsThereTwice)
  run shortPomoIsLostTest = shortPomoIsLost::cardIsUp.expect(shortPomoIsLost::aPomoIsLost)
  run ignoredPomoIsLostTest = ignoredPomoIsLost::cardIgnored.expect(ignoredPomoIsLost::aFiledPomoIsGone)
  run intentionReachesFiledPomosTest = intentionReachesFiledPomos::newIntentionInNextWork.expect(intentionReachesFiledPomos::aFiledPomoIsChanged)
  run cardAnswersItselfTest = cardAnswersItself::cardIgnored.expect(cardAnswersItself::anAnswerIsGuessed)
  run nextIntentionIsSentTest = nextIntentionIsSent::nextIntentionSent.expect(nextIntentionIsSent::aFriendSeesTheNextIntention)
}
