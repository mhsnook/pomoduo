/// What each path in `scenarios.qnt` comes to with numbered work phases. A path
/// that breaks a promise as built and keeps it here expects the promise to hold.
/// One still broken is a passing test whose name says what goes wrong.
module combinedTest {
  import work.* from "./work"
  import ledger.* from "./ledger"
  import device.* from "./device"
  import scenarios.* from "./scenarios"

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

  // Promise 1, and rule 4: what is sent is worked out from the room's row

  run nothingIsToldInStoppedWorkTest =
    intoStoppedWork.expect(and {
    hasNothingToTell("you"), not(aFriendSeesTheNextIntention), friendSees("you") == 0,
      intentionBox("you") == 1,
    })
  run aFailedStartTellsNothingTest = lostStart.expect(hasNothingToTell("you"))
  run aFailedBackToWorkTellsNothingTest = lostBackToWork.expect(and {
    hasNothingToTell("you"), not(aFriendSeesTheNextIntention), nextIntentionOf("you") == 1 })
  run anUnansweredBackToWorkTellsNothingTest =
    unansweredBackToWork(NoFault).expect(hasNothingToTell("you"))
  run aReconnectAheadOfTheRoomTellsNothingTest =
    backAheadOfTheRoom.expect(hasNothingToTell("you")).then(hears("you"))
    .expect(and {
    hasNothingToTell("you"), not(aFriendSeesTheNextIntention), nextIntentionOf("you") == 1,
    })
  /// The work it was for is over before your page is up to date, so nothing is sent.
  /// The line stays for the next work.
  run workThatWasSkippedTellsNothingTest = workOverBeforeItIsHeard.expect(and {
    hasNothingToTell("you"), not(aFriendSeesTheNextIntention), friendSees("you") == 0, nextUpOf("you") == 1,
    })
  /// Told between the two rows, it is seen. The room had been in that work phase.
  run aLineToldAsItsWorkIsSkippedIsSeenTest = workOverAsItIsTold.expect(and {
    aFriendSeesTheNextIntention, not(aFriendSeesALineAhead), friendSees("you") == 1,
  })
  run theNextIntentionIsTakenOnTheStartTest = startsStoppedWork.expect(and {
    ledgerOf("you").get(2).intention == 1, nextIntentionOf("you") == 0, friendSees("you") == 1,
  })
  run aLineTypedInStoppedWorkIsKeptTest = typesInStoppedWork.expect(and {
    ledgerOf("you").get(2).intention == 2, friendSees("you") == 2,
    not(aFriendSeesTheNextIntention),
  })
  /// New here: a friend does not see it until the work starts.
  run aLineTypedBeforeTheStartWaitsTest = lineBeforeStart.expect(hasNothingToTell("you"))
    .then(does("you", start)).then(tells("you")).expect(friendSees("you") == 1)
  /// As built it is never sent.
  run aLineTypedWithNoConnectionIsToldLaterTest = lineWithNoConnection
    .then(tells("you")).expect(friendSees("you") == 1)

  // The wider rule, which tells a line typed before the start and nothing else

  run theWiderRuleTellsALineBeforeTheStartTest =
    lineBeforeStartTold(TypedLineIsSent).expect(and {
      friendSees("you") == 1, not(aFriendSeesTheNextIntention),
    })
  run theWiderRuleTellsNothingInStoppedWorkTest =
    intoStoppedWorkWith(TypedLineIsSent).expect(hasNothingToTell("you"))
  run theWiderRuleTellsNothingAfterAFailedStartTest =
    lostStartWith(TypedLineIsSent).expect(hasNothingToTell("you"))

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
  /// The page goes on with its own clock, behind the room's, until a reload. The
  /// number is on a row that it holds and does not show.
  run anUnansweredPressLosesMinutesTest = bothSkipWithOneUnanswered.expect(and {
    theClocksDiffer, aPomoIsLost, minutesAreMissing,
  })
  run aLineTypedForLaterWorkIsKeptTest =
    nextLineThenBackPastTheWork.expect(nextIntentionOf("you") == 1)
  // Rule 2: a clock change never touches an answer

  /// The second work phase comes by again among the changes it missed, and reopens
  /// the pomo. The card for it comes up with the answer it had.
  run anAnswerGivenWithNoConnectionStaysTest = answersWithNoConnection.expect(and {
    answersStand, ledgerOf("you").keys() == Set(1, 2),
    ledgerOf("you").get(2).finished == SaidFinished, cardOf("you") == 2,
  })
  run anAnswerBeforeTheRoomsStaysTest = answerBeforeTheRoom.expect(and {
    promise3Holds, answersStand, ledgerOf("you").get(1).finished == SaidFinished,
    cardOf("you") == 1,
  })
  run anAnswerStaysWhenTheSkipFailsTest = lostSkipAnswered.expect(and {
    promise3Holds, answersStand, ledgerOf("you").get(1).open,
    ledgerOf("you").get(1).finished == SaidFinished,
  })
  /// After a jump back and forward the card shows the answer, still "Finished", and
  /// nothing is under "Next up".
  run theCardShowsTheAnswerAfterAJumpBackTest = answeredThenBackAndOn.expect(and {
    promise3Holds, answersStand, cardOf("you") == 1, ledgerOf("you").get(1).banked == 2,
    ledgerOf("you").get(1).finished == SaidFinished, nextUpOf("you") == 0,
  })

  // Rule 3: the room's last row is saved with the ledger

  run aReloadWithNoConnectionKeepsTheCardTest = reloadWithNoConnection.expect(and {
    not(theCardIsGone), cardOf("you") == 1, not(theLedgerIsBehindTheClock),
  })
  run theCardComesOnOpeningWithNoConnectionTest = opensInTheBreakWithNoConnection.expect(and {
    cardOf("you") == 1, ledgerOf("you").get(1).banked == 2, answersStand,
  })
  run theCardComesAfterAReloadWithNoConnectionTest = workEndsAfterReload.expect(and {
    cardOf("you") == 1, ledgerOf("you").get(1).banked == 2, answersStand,
  })

  // One number is one pomo

  run jumpingBackOutAndInAgainIsOnePomoTest =
    backOutAndInAgain.expect(promise3Holds and ledgerOf("you").keys() == Set(1, 2))
  run jumpingBackTogetherLaterIsOnePomoTest =
    bothJumpBackLater.expect(promise3Holds and ledgerOf("you").keys() == Set(1, 2))

  // One mistake put in for each rule. The checks have to notice.

  run reopeningClearsAnswersTest =
    answeredThenBackAndOnWith(ReopeningClearsAnswers).expect(anAnswerIsTaken)
  run rowIsNotSavedTest = reloadWithNoConnectionWith(RowIsNotSaved).expect(theCardIsGone)
  run intentionIsSentAtOnceTest =
    unansweredBackToWork(IntentionIsSentAtOnce).then(tells("you")).expect(aFriendSeesALineAhead)
  run intentionIsSentAtOnceInStoppedWorkTest =
    intoStoppedWorkTold(IntentionIsSentAtOnce).expect(aFriendSeesALineAhead)
  run intentionIsSentAtOnceOnReconnectTest = backAheadOfTheRoomWith(IntentionIsSentAtOnce)
    .then(tells("you")).expect(aFriendSeesALineAhead)
}
