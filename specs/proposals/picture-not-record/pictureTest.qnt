/// What the proposal comes to on each path in `scenarios.qnt`. A promise it still
/// breaks is a passing test that names the failure, as in `../../pomoduoTest.qnt`.
module pictureTest {
  import ledger.* from "../../ledger"
  import pictureDevice.* from "./pictureDevice"
  import scenarios.* from "./scenarios"

  // Promise 3, broken as built and kept here

  run aFailedSkipKeepsThePomoTest = lostSkipEarly.expect(keepsPromise3)
  run aFailedSkipLaterKeepsEveryMinuteTest = lostSkipLater.expect(and {
    keepsPromise3, ledgerOf("you").keys() == Set(1), ledgerOf("you").get(1).banked == 2,
  })
  run aFailedJumpOutOfWorkKeepsThePomoTest = lostJumpOutOfWork.expect(keepsPromise3)
  run skippingTogetherIsHeardByBothTest = bothSkip.expect(and {
    keepsPromise3, ledgerOf("you").keys() == Set(1, 2), ledgerOf("friend").keys() == Set(1, 2),
  })
  run startCrossingAResetCountsTest = resetCrossesStart.expect(keepsPromise3)
  run jumpingBackTogetherKeepsTwoPomosTest = bothJumpBack.expect(keepsPromise3)
  run oneMoreMinuteIsTheSamePomoTest = oneMoreMinute.then(phaseEnds).expect(and {
    keepsPromise3, ledgerOf("you").keys() == Set(1),
  })
  run aLostConnectionCatchesUpTest = connectionGoneTwoPhases.then(phaseEnds).expect(and {
    keepsPromise3, ledgerOf("you").keys() == Set(1, 2),
    ledgerOf("you").get(1).banked == 2, ledgerOf("you").get(2).banked == 2,
  })
  run jumpBackAfterAReloadIsTheSamePomoTest = jumpBackAfterReload.then(phaseEnds).expect(keepsPromise3)
  run jumpBackWhileAwayIsTheSamePomoTest = jumpBackWhileAway.then(phaseEnds).expect(keepsPromise3)
  run reloadingAfterStartOverIsTheSamePomoTest = reloadAfterReset.expect(keepsPromise3)
  run skippingWithNoConnectionChangesNothingTest = skipWithNoConnection.then(phaseEnds).expect(and {
    keepsPromise3, ledgerOf("you").get(1).banked == 2,
  })
  run openingInWorkCountsFromThenTest = opensInWork.then(phaseEnds).expect(and {
    keepsPromise3, ledgerOf("you").get(2).banked == 1,
  })

  /// As built: a pomo runs on while its page is closed.
  run timeAwayWithinWorkCountsTest = awayWithinWork.expect(and {
    minutesAreMissing, not(aPomoIsLost), ledgerOf("you").keys() == Set(1),
    ledgerOf("you").get(1).banked == 2,
  })

  // Promise 3, broken here and not as built. The one row missed is the end of the
  // session, which pauses the pomo and does not close it.

  run aSessionEndingWithThePageClosedMergesTwoPomosTest =
    endsWithThePageClosed.expect(twoWorkPhasesAreOnePomo)

  // Promise 3, still broken

  run aSessionEndingWithTheConnectionGoneMergesTwoPomosTest =
    endsWithTheConnectionGone.expect(twoWorkPhasesAreOnePomo)

  run comingBackInLaterWorkMergesTwoPomosTest =
    backInLaterWork.expect(twoWorkPhasesAreOnePomo)
  run reloadingBeforeTheRowsReplayMergesTwoPomosTest =
    reloadsWithRowsMissed.expect(twoWorkPhasesAreOnePomo)

  // Promise 1

  run aFailedBackToWorkKeepsTheNextIntentionHereTest = lostBackToWorkUntold.expect(and {
    not(aFriendSeesTheNextIntention), nextIntentionOf("you") != 0, not(owesTheRoom("you")),
  })
  run crossingIntoStoppedWorkShowsTheNextIntentionTest =
    intoStoppedWork.expect(aFriendSeesTheNextIntention)
  run theNextIntentionStaysHereTest =
    nextIntentionTyped.expect(not(aFriendSeesTheNextIntention))
  run aLineTypedBeforeTheAnswerIsTheIntentionTest = typesNextBeforeTheAnswer.expect(and {
    intentionSeenOf("you") == 1, nextIntentionOf("you") == 0, not(aFriendSeesTheNextIntention),
  })

  // Promises 4 and 5

  run ignoringTheCardChangesNothingTest = cardIgnored.expect(and {
    keepsPromise3, ledgerOf("you").get(1).finished == NotAnswered,
    ledgerOf("you").get(1).banked == 1,
  })
  run anAnswerCanComeLaterTest = cardAnsweredLater.expect(and {
    ledgerOf("you").get(1).finished == SaidFinished, not(anAnswerIsGuessed),
  })
  run aJumpBackReopensThePomoTest = jumpBackAndOn.expect(and {
    keepsPromise3, ledgerOf("you").keys() == Set(1), ledgerOf("you").get(1).banked == 2,
  })
  run aFiledPomoKeepsItsIntentionTest = newIntentionInNextWork.expect(not(aFiledPomoIsChanged))

  // Promise 6

  run aCardThatIsUpNeedsNoConnectionTest = cardWithNoConnection.expect(and {
    ledgerOf("you").get(1).finished == SaidFinished, nextIntentionOf("you") != 0,
  })
  run aReloadWithNoConnectionKeepsTheCardTest = reloadWithNoConnection.expect(not(theCardIsGone))
  run withNoConnectionTheCardDoesNotComeTest = workEndsWithNoConnection.expect(cardIsLateFor("you"))
  run theCardComesWithTheConnectionTest = backInTheSameBreak.expect(and {
    keepsPromise3, not(cardIsLateFor("you")), ledgerOf("you").get(1).banked == 2,
  })
  /// The box is still the first pomo's, so that is where a line for the second goes.
  run aLineTypedWithNoConnectionGoesOnTheLastPomoTest =
    typesInWorkWithNoConnection.expect(and {
      keepsPromise3, ledgerOf("you").get(1).intention == 1,
    })

  // Promise 10

  run aloneTheCardDoesNotComeTest = workEndsAlone.expect(cardIsLateFor("you"))
  /// The room ran the first work phase only, and all it ran is there. The person
  /// worked through two.
  run aloneWorkAfterTheRoomEndsIsNotRecordedTest = awayPastTheEnd.expect(and {
    promise3Holds, isSettledFor("you"), ledgerOf("you").get(1).banked == 2,
    ledgerOf("you").keys().forall(k => k == 1 or workedOf(ledgerOf("you").get(k)) == 0),
  })

  run anAnswerOutOfOrderIsStillAnsweredTest =
    answersOutOfOrder.expect(and { keepsPromise3, not(aPressIsNeverAnswered) })

  // Mistakes put in on purpose. The check has to notice each.

  run pressIsRecordedTest = lostSkipEarlyWith(PressIsRecorded).expect(aPomoIsLost)
  run pressIsRecordedShowsTheNextIntentionTest = lostBackToWorkWith(PressIsRecorded)
    .expect(aFriendSeesTheNextIntention)
  run ownRowIsNotRecordedTest = cardIsUpWith(OwnRowIsNotRecorded).expect(aPomoIsLost)
  run rowTimeIsIgnoredTest = backTwoPhasesLaterWith(RowTimeIsIgnored).expect(minutesAreMissing)
  /// The same path with no mistake in it.
  run rowTimeIsKeptTest = backTwoPhasesLaterWith(NoMistake).expect(keepsPromise3)
  run nextIntentionIsSentTest =
    nextIntentionSentWith(NextIntentionIsSent).expect(aFriendSeesTheNextIntention)
}
