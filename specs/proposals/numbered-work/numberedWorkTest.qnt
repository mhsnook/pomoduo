/// What each path in `scenarios.qnt` comes to with numbered work phases. A path
/// that breaks a promise as built and keeps it here expects the promise to hold.
/// One still broken is a passing test whose name says what goes wrong.
///
/// Work phases are counted as the as-built checks count them, so that the two can
/// be compared, except in the group that says otherwise.
module numberedWorkTest {
  import work.* from "./work"
  import ledger.* from "./ledger"
  import device.* from "./device"
  import scenarios(MISTAKE = NoFault, COUNTED = AsTheAppCounts).* from "./scenarios"
  import scenarios(MISTAKE = NoFault, COUNTED = ByNumber) as byNumber from "./scenarios"

  // Mistakes, one each. The checks have to notice.
  import scenarios(MISTAKE = WrongNumbering(EveryEntryCounts), COUNTED = AsTheAppCounts)
    as everyEntryCounts from "./scenarios"
  import scenarios(MISTAKE = WrongNumbering(JumpOutKeepsNumber), COUNTED = AsTheAppCounts)
    as jumpOutKeepsNumber from "./scenarios"
  import scenarios(MISTAKE = AnswerSkipsTheLedger, COUNTED = AsTheAppCounts)
    as answerSkipsTheLedger from "./scenarios"
  import scenarios(MISTAKE = IntentionDoesNotWait, COUNTED = AsTheAppCounts)
    as intentionDoesNotWait from "./scenarios"

  // Promise 3, broken as built because the page is not told

  run aFailedSkipKeepsThePomoTest = lostSkipEarly.expect(promise3Holds)
  run aFailedSkipReopensThePomoTest = lostSkipLater.expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1), ledgerOf("you").get(1).banked == 2,
  })
  run aFailedJumpOutOfWorkReopensThePomoTest = lostJumpOutOfWork.expect(promise3Holds)
  run skippingTogetherOpensTheNextPomoOnBothTest = bothSkip.expect(and {
    promise3Holds,
    ledgerOf("you").keys() == Set(1, 2), ledgerOf("friend").keys() == Set(1, 2),
  })
  run startCrossingAResetCountsTest = resetCrossesStart.expect(promise3Holds)
  run jumpingBackTogetherKeepsTwoPomosTest = bothJumpBack.expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1, 2),
  })

  // Promise 3, broken as built some other way

  run oneMoreMinuteReopensThePomoTest = oneMoreMinute.then(phaseEnds).expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1), workedOf(ledgerOf("you").get(1)) == 3,
  })
  run jumpBackAfterAReloadReopensThePomoTest = jumpBackAfterReload.then(phaseEnds).expect(promise3Holds)
  run jumpBackWhileAwayReopensThePomoTest = jumpBackWhileAway.then(phaseEnds).expect(promise3Holds)
  /// Two pomos, as there should be. The first has the minute the page was closed.
  run comingBackInLaterWorkCountsTheTimeAwayTest = backInLaterWork.then(phaseEnds).expect(and {
    not(aPomoIsLost), not(aPomoIsThereTwice), not(twoWorkPhasesAreOnePomo),
    ledgerOf("you").get(1).banked == 2, minutesAreMissing,
  })
  run reloadingAfterStartOverKeepsThePomoTest = reloadAfterReset.expect(promise3Holds)
  run aLostConnectionKeepsOnePomoEachTest = connectionGoneTwoPhases.then(phaseEnds).expect(and {
    not(aPomoIsLost), not(aPomoIsThereTwice), not(twoWorkPhasesAreOnePomo),
    ledgerOf("you").keys() == Set(1, 2), not(theLedgerIsBehindTheClock),
  })

  // Promise 1

  run theNextIntentionWaitsInStoppedWorkTest = intoStoppedWork.expect(and {
    not(aFriendSeesTheNextIntention), nextIntentionOf("you") == 1,
  })
  run thereIsNothingToTellInStoppedWorkTest = intoStoppedWork.then(tellsNothing("you"))
  run aFailedBackToWorkPutsTheNextIntentionBackTest = lostBackToWork.expect(and {
    not(aFriendSeesTheNextIntention), nextIntentionOf("you") == 1,
  })

  // Promises 4, 5 and 6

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
  run aReloadWithNoConnectionLosesTheCardTest = reloadWithNoConnection.expect(theCardIsGone)
  run aJumpBackReopensThePomoTest = jumpBackAndOn.expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1), ledgerOf("you").get(1).banked == 2,
  })
  run aFiledPomoKeepsItsIntentionTest = newIntentionInNextWork.expect(not(aFiledPomoIsChanged))
  run theNextIntentionStaysHereTest =
    nextIntentionTyped.expect(not(aFriendSeesTheNextIntention))

  run anAnswerOutOfOrderLeavesAPressUnansweredTest =
    answersOutOfOrder.expect(aPressIsNeverAnswered)

  // New paths

  run goingBackPastAnUnusedWorkReopensThePomoTest = backPastAnUnusedWork.then(phaseEnds).expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1),
  })
  /// The next intention becomes the intention, and reaches the room, on the start.
  run theNextIntentionIsTakenOnTheStartTest = startsStoppedWork.expect(and {
    ledgerOf("you").get(2).intention == 1, nextIntentionOf("you") == 0, friendSees("you") == 1,
  })
  run aLineTypedInStoppedWorkIsKeptTest = typesInStoppedWork.expect(and {
    ledgerOf("you").get(2).intention == 2, friendSees("you") == 2,
    not(aFriendSeesTheNextIntention),
  })
  /// The answer goes, as it does on a jump back into work.
  run aFailedSkipTakesBackTheAnswerTest = lostSkipAnswered.expect(and {
    promise3Holds, ledgerOf("you").get(1).open, ledgerOf("you").get(1).finished == NotAnswered,
  })

  // Where a work phase begun again counts as one or as two

  /// Both came before the start of the second work phase and into it again. It has
  /// one number and one pomo, and the as-built checks count two work phases.
  run jumpingBackOutAndInAgainIsOnePomoTest = bothJumpBackLater.expect(and {
    twoWorkPhasesAreOnePomo, ledgerOf("you").keys() == Set(1, 2),
  })
  run countedByNumberItIsOneWorkPhaseTest =
    byNumber::bothJumpBackLater.expect(byNumber::promise3Holds)
  run throughTheBreakAndBackIsTheSameTwoPomosTest =
    byNumber::backThroughTheBreak.expect(and {
      byNumber::promise3Holds, byNumber::ledgerOf("you").keys() == Set(1, 2),
    })

  // The mistakes

  run everyEntryCountsTest =
    everyEntryCounts::jumpBackAndOn.expect(everyEntryCounts::aPomoIsThereTwice)
  run jumpOutKeepsNumberTest =
    jumpOutKeepsNumber::backPastAnUnusedWork.expect(jumpOutKeepsNumber::aPomoIsThereTwice)
  run answerSkipsTheLedgerTest = answerSkipsTheLedger::lostSkipEarly.expect(and {
    answerSkipsTheLedger::aPomoIsLost, answerSkipsTheLedger::theLedgerIsBehindTheClock,
  })
  run intentionDoesNotWaitTest = intentionDoesNotWait::intoStoppedWorkTold
    .expect(intentionDoesNotWait::aFriendSeesTheNextIntention)
}

/// The as-built mistakes about filed pomos, on the same paths. `check-fully.sh`
/// runs these.
module mistakesTest {
  import work.* from "./work"
  import device.* from "./device"
  import scenarios(MISTAKE = CardAnswersItself, COUNTED = AsTheAppCounts)
    as cardAnswersItself from "./scenarios"
  import scenarios(MISTAKE = IgnoredPomoIsLost, COUNTED = AsTheAppCounts)
    as ignoredPomoIsLost from "./scenarios"
  import scenarios(MISTAKE = IntentionReachesFiledPomos, COUNTED = AsTheAppCounts)
    as intentionReachesFiledPomos from "./scenarios"

  run cardAnswersItselfTest =
    cardAnswersItself::cardIgnored.expect(cardAnswersItself::anAnswerIsGuessed)
  run ignoredPomoIsLostTest =
    ignoredPomoIsLost::cardIgnored.expect(ignoredPomoIsLost::aFiledPomoIsGone)
  run intentionReachesFiledPomosTest = intentionReachesFiledPomos::newIntentionInNextWork
    .expect(intentionReachesFiledPomos::aFiledPomoIsChanged)
}
