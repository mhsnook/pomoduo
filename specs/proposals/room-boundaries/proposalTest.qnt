/// What the proposal comes to on each path in `scenarios.qnt`. A test
/// named for something going wrong is a promise this does not keep.
module proposalTest {
  import pomos.* from "./pomos"
  import device.* from "./device"
  import faults.* from "./faults"
  import scenarios(MISTAKE = NoFault).* from "./scenarios"

  // Promise 3, on the paths that break it as built

  run aFailedSkipKeepsThePomoTest = lostSkipEarly.expect(promise3Holds and minutesOn("you", 1) == 1)
  run aFailedSkipLaterFilesItWholeTest =
    lostSkipLater.expect(promise3Holds and minutesOn("you", 1) == 2)
  run aFailedJumpOutOfWorkKeepsThePomoTest =
    lostJumpOutOfWork.expect(promise3Holds and pomosFor("you") == Set(1))
  run skippingTogetherKeepsBothPomosTest =
    bothSkip.expect(promise3Holds and pomosFor("you") == Set(1, 2) and pomosFor("friend") == Set(1, 2))
  run startCrossingAResetIsCountedTest = resetCrossesStart.expect(promise3Holds)
  run jumpingBackTogetherKeepsTwoPomosTest =
    bothJumpBack.expect(promise3Holds and pomosFor("you") == Set(1, 2))
  run oneMoreMinuteIsTheSamePomoTest =
    oneMoreMinute.expect(promise3Holds and pomosFor("you") == Set(1) and minutesOn("you", 1) == 3)
  run jumpBackAfterAReloadIsTheSamePomoTest =
    jumpBackAfterReload.expect(promise3Holds and pomosFor("you") == Set(1))
  run jumpBackWhileAwayIsTheSamePomoTest =
    jumpBackWhileAway.expect(promise3Holds and pomosFor("you") == Set(1))
  /// The second counts from when the page came back.
  run comingBackInLaterWorkMakesTwoPomosTest = backInLaterWork.expect(and {
    promise3Holds, pomosFor("you") == Set(1, 2), minutesOn("you", 1) == 1, minutesOn("you", 2) == 1,
  })
  run reloadingAfterStartOverIsTheSamePomoTest =
    reloadAfterReset.expect(promise3Holds and pomosFor("you") == Set(1))
  run aLostConnectionKeepsTwoPomosTest = connectionGoneTwoPhases.expect(and {
    promise3Holds, minutesOn("you", 1) == 2, minutesOn("you", 2) == 2,
  })
  run aWholePhaseOfflineIsCountedTest =
    connectionGoneWholePhase.expect(promise3Holds and pomosFor("you") == Set(1, 2))

  /// The room has forgotten the skip by the time the page is back, so the pomo ran
  /// a minute and says two. The next session is no part of it.
  run aSessionOverWhileAwayLeavesTheTimeWrongTest = overWhileAway.expect(and {
    not(aPomoIsLost), not(aPomoIsThereTwice), not(twoWorkPhasesAreOnePomo),
    minutesAreMissing, pomosFor("you") == Set(1, 3), minutesOn("you", 1) == 2,
  })

  // Promise 1

  run crossingIntoStoppedWorkKeepsTheNextIntentionTest = intoStoppedWork.expect(and {
    not(aFriendSeesTheNextIntention), not(hasSomethingToTell("you")), intentionBox("you") == 1,
  })
  run startingItSendsTheIntentionTest = stoppedWorkStarts.expect(and {
    not(aFriendSeesTheNextIntention), friendSees("you") == 1,
  })
  run aFailedBackToWorkKeepsTheNextIntentionTest = lostBackToWork.expect(and {
    not(aFriendSeesTheNextIntention), not(hasSomethingToTell("you")),
    nextIntentionOf("you", 1) == 1,
  })
  run theNextIntentionStaysHereTest = nextIntentionTyped.expect(and {
    not(aFriendSeesTheNextIntention), not(hasSomethingToTell("you")),
  })

  // Promises 4, 5 and 6

  run ignoringTheCardChangesNothingTest = cardIgnored.expect(and {
    promise3Holds, not(aFiledPomoIsChanged), not(aFiledPomoIsGone),
    answerTo("you", 1) == NotAnswered, minutesOn("you", 1) == 1,
  })
  run anAnswerCanComeLaterTest = cardAnsweredLater.expect(and {
    answerTo("you", 1) == SaidFinished, not(anAnswerIsGuessed),
  })
  run aFiledPomoKeepsItsIntentionTest = newIntentionInNextWork.expect(not(aFiledPomoIsChanged))
  run theCardNeedsNoConnectionTest = cardWithNoConnection.expect(and {
    answerTo("you", 1) == SaidFinished, nextIntentionOf("you", 1) != 0,
  })
  run aReloadWithNoConnectionKeepsTheCardTest =
    reloadWithNoConnection.expect(not(theCardIsGone) and cardOf("you") == 1)
  run aJumpBackReopensThePomoTest = jumpBackAndOn.expect(and {
    promise3Holds, pomosFor("you") == Set(1), minutesOn("you", 1) == 2,
  })
  run aFailedJumpBackKeepsTheAnswerTest =
    lostJumpBack.expect(answerTo("you", 1) == SaidFinished and cardOf("you") == 1)
  run aJumpBackClearsTheAnswerTest = jumpBackAfterAnswer.expect(and {
    answerTo("you", 1) == NotAnswered, not(anAnswerIsGuessed),
  })
  run anAnswerCrossingAJumpBackIsClearedTest = answerCrossesJumpBack.expect(and {
    promise3Holds, answerTo("you", 1) == NotAnswered, not(anAnswerIsGuessed),
  })

  /// The jump back comes after the answer, as far as the device can tell.
  run anAnswerBeforeTheRoomsIsLostTest = answerBeforeTheRoom.expect(and {
    promise3Holds, answerTo("you", 1) == NotAnswered, cardOf("you") == 1,
  })

  // Prediction, which is as built

  /// The clock can go on showing this device's guesses. The ledger reads what the
  /// room said, so it is right all the same.
  run anAnswerOutOfOrderLeavesAPressUnansweredTest = answersOutOfOrder.expect(and {
    aPressIsNeverAnswered, not(aPomoIsLost), not(aPomoIsThereTwice), not(minutesAreMissing),
  })

  // Each of these has one mistake in it, from `faults.qnt`. The check has to notice.

  import scenarios(MISTAKE = JumpBackTakesANumber) as jumpBackTakesANumber from "./scenarios"
  import scenarios(MISTAKE = NumberStays) as numberStays from "./scenarios"
  import scenarios(MISTAKE = PredictionIsKept) as predictionIsKept from "./scenarios"
  import scenarios(MISTAKE = ForgetsWithTheRoom) as forgetsWithTheRoom from "./scenarios"
  import scenarios(MISTAKE = NextIntentionIsSent) as nextIntentionIsSent from "./scenarios"
  import scenarios(MISTAKE = CardAnswersItself) as cardAnswersItself from "./scenarios"

  run jumpBackTakesANumberTest = jumpBackTakesANumber::jumpBackAndOn
    .expect(jumpBackTakesANumber::aPomoIsThereTwice)
  run numberStaysTest = numberStays::cardIgnored.expect(numberStays::twoWorkPhasesAreOnePomo)
  run predictionIsKeptTest = predictionIsKept::lostSkipEarly.expect(predictionIsKept::aPomoIsLost)
  run forgetsWithTheRoomTest = forgetsWithTheRoom::overWhileAway
    .expect(forgetsWithTheRoom::aFiledPomoIsGone or forgetsWithTheRoom::aPomoIsLost)
  run nextIntentionIsSentTest = nextIntentionIsSent::nextIntentionSent
    .expect(nextIntentionIsSent::aFriendSeesTheNextIntention)
  run stoppedWorkIsSentTest = nextIntentionIsSent::intoStoppedWorkSent
    .expect(nextIntentionIsSent::aFriendSeesTheNextIntention)
  run cardAnswersItselfTest = cardAnswersItself::cardIgnored
    .expect(cardAnswersItself::anAnswerIsGuessed)
}
