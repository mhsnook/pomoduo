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
    promise3Holds, ledgerOf("you").keys() == Set(1), minutesOn("you", 1) == 2,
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
    promise3Holds, ledgerOf("you").keys() == Set(1), minutesOn("you", 1) == 3,
  })
  run jumpBackAfterAReloadReopensThePomoTest = jumpBackAfterReload.then(phaseEnds).expect(promise3Holds)
  run jumpBackWhileAwayReopensThePomoTest = jumpBackWhileAway.then(phaseEnds).expect(promise3Holds)
  run comingBackInLaterWorkKeepsTwoPomosTest = backInLaterWork.then(phaseEnds).expect(and {
    promise3Holds, minutesOn("you", 1) == 1, minutesOn("you", 2) == 1,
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
  /// The same with the line typed after the room had left that work phase. The friend
  /// sees it in the break. This takes a send in the gap between two rows.
  run aLineToldBeforeTheLastRowIsSeenTest = typedAsItsWorkIsSkipped.expect(and {
    aFriendSeesALineAhead, friendSees("you") == 1,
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
  /// The same for a line typed while work is paused.
  run aLineTypedWhilePausedWaitsTest = lineWhilePaused(NoFault).expect(hasNothingToTell("you"))
  /// As built it is never sent.
  run aLineTypedWithNoConnectionIsToldLaterTest = lineWithNoConnection
    .then(tells("you")).expect(friendSees("you") == 1)

  // The wider rule, which tells a line typed in stopped work, and nothing else more

  run theWiderRuleTellsALineBeforeTheStartTest =
    lineBeforeStartTold(TypedLineIsSent).expect(and {
      friendSees("you") == 1, not(aFriendSeesTheNextIntention),
    })
  run theWiderRuleTellsALineTypedWhilePausedTest =
    lineWhilePaused(TypedLineIsSent).then(tells("you")).expect(friendSees("you") == 1)
  run theWiderRuleTellsNothingInStoppedWorkTest =
    intoStoppedWorkWith(TypedLineIsSent).expect(hasNothingToTell("you"))
  run theWiderRuleTellsNothingAfterAFailedStartTest =
    lostStartWith(TypedLineIsSent).expect(hasNothingToTell("you"))

  // Promises 4, 5 and 6

  run ignoringTheCardChangesNothingTest = cardIgnored.expect(and {
    promise3Holds, ledgerOf("you").get(1).finished == NotAnswered,
    minutesOn("you", 1) == 1,
  })
  run anAnswerCanComeLaterTest = cardAnsweredLater.expect(and {
    ledgerOf("you").get(1).finished == SaidFinished, not(anAnswerIsGuessed),
  })
  run theCardNeedsNoConnectionTest = cardWithNoConnection.expect(and {
    ledgerOf("you").get(1).finished == SaidFinished, nextIntentionOf("you") != 0,
  })
  run aJumpBackReopensThePomoTest = jumpBackAndOn.expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1), minutesOn("you", 1) == 2,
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
    promise3Holds, answersStand, cardOf("you") == 1, minutesOn("you", 1) == 2,
    ledgerOf("you").get(1).finished == SaidFinished, nextUpOf("you") == 0,
  })

  // Rule 3: the room's last row is saved with the ledger

  run aReloadWithNoConnectionKeepsTheCardTest = reloadWithNoConnection.expect(and {
    not(theCardIsGone), cardOf("you") == 1, not(theLedgerIsBehindTheClock),
  })
  run theCardComesOnOpeningWithNoConnectionTest = opensInTheBreakWithNoConnection.expect(and {
    cardOf("you") == 1, minutesOn("you", 1) == 2, answersStand,
  })
  run theCardComesAfterAReloadWithNoConnectionTest = workEndsAfterReload.expect(and {
    cardOf("you") == 1, minutesOn("you", 1) == 2, answersStand,
  })

  // Rule 5: the row says how long each work phase ran

  run aSessionOverWhileAwayHasTheRightTimeTest = overWhileAway.expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1, 101), minutesOn("you", 1) == 1,
  })
  run aPomoStopsAtItsEndTest = connectionBackAfterTheEnd.expect(and {
    not(theTimeIsWrong), minutesOn("you", 1) == 2, cardOf("you") == 1,
  })
  run anyNumberOfWorkPhasesCanBeMissedTest = backTwoWorksLater(NoFault).expect(and {
    promise3Holds, ledgerOf("you").keys() == Set(1, 3), minutesOn("you", 1) == 1,
  })
  run openingInWorkCountsFromThenTest = opensInWork.then(phaseEnds).expect(and {
    promise3Holds, minutesOn("you", 2) == 1,
  })
  /// As built, and as the docs say: a pomo runs on while its page is closed.
  run timeAwayWithinWorkCountsTest = awayWithinWork.expect(and {
    minutesAreMissing, not(theTimeIsWrong), minutesOn("you", 1) == 2,
  })
  /// Alone with no connection, past the end of the session. Both work phases are
  /// there, and the next session's is a pomo of its own.
  run workAloneWithNoConnectionIsKeptTest = awayPastTheEnd.expect(and {
    ledgerOf("you").keys() == Set(1, 2), minutesOn("you", 1) == 2, minutesOn("you", 2) == 2,
  }).then(startsAlone).expect(and {
    ledgerOf("you").keys() == Set(1, 2, 101), minutesOn("you", 2) == 2, not(theTimeIsWrong),
  })
  /// The page ran a work phase alone, and the room comes to it later. They have one
  /// number and are one pomo, with all the minutes the page ran.
  run workTheRoomNeverRanIsOnePomoWithItTest = workTheRoomNeverRan
    .expect(ledgerOf("you").keys() == Set(1, 2) and minutesOn("you", 2) == 2)
    .then(theRoomRunsIt)
    .expect(ledgerOf("you").keys() == Set(1, 2) and minutesOn("you", 2) == 3)
  /// The room ran one minute of it, and the page two.
  run aPageThatWorkedOnAloneKeepsItsTimeTest = skippedWithoutYou.expect(and {
    ledgerOf("you").get(1).open == false, minutesOn("you", 1) == 2, minutesOf.get(1) == 1,
  })

  /// New here. The page ran one minute of work with no connection, and the ledger has
  /// two: that one in the second pomo, and the room's in the third.
  run aMinuteWithNoConnectionCanCountTwiceTest = aMinuteBehind.expect(and {
    not(aPomoIsLost), not(aPomoIsThereTwice),
    minutesOn("you", 2) == 1, minutesOn("you", 3) == 1,
  })

  // One number is one pomo

  run jumpingBackOutAndInAgainIsOnePomoTest =
    backOutAndInAgain.expect(promise3Holds and ledgerOf("you").keys() == Set(1, 2))
  run throughTheBreakAndBackIsTheSameTwoPomosTest =
    backThroughTheBreak.expect(promise3Holds and ledgerOf("you").keys() == Set(1, 2))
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

  // Less than rule 5, and why it is not enough

  run timeOfThisWorkTest =
    backOneWorkLater(WrongNumbering(TimeOfThisWork)).expect(theTimeIsWrong)
  /// Enough but for a page that was closed for two work phases or more.
  run timeOfTheLastTooTest =
    backOneWorkLater(WrongNumbering(TimeOfTheLastToo)).expect(not(theTimeIsWrong))
    .then(backTwoWorksLater(WrongNumbering(TimeOfTheLastToo)).expect(theTimeIsWrong))
  /// The next session's first pomo has the number of one worked alone.
  run endAddsOneTest = awayFarPastTheEnd(WrongNumbering(EndAddsOne)).then(startsAlone)
    .expect(ledgerOf("you").keys() == Set(1, 2, 3))
    .then(awayFarPastTheEnd(NoFault).then(startsAlone)
      .expect(ledgerOf("you").keys() == Set(1, 2, 3, 101)))
}
