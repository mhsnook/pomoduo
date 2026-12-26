/// What the proposal comes to on each path in `scenarios.qnt`. A test named for
/// something going wrong is a promise this does not keep.
///
/// Each test takes several paths, one after another, because Quint spends longer
/// preparing a test than running it. A failure names the line it failed on.
module proposalTest {
  import pomos.* from "./pomos"
  import device.* from "./device"
  import faults.* from "./faults"
  import scenarios(MISTAKE = NoFault).* from "./scenarios"

  // Promise 3, on the paths that break it as built, and with more time away

  run aFailedPressKeepsThePomoTest =
    lostSkipEarly.expect(promise3Holds and minutesOn("you", 1) == 1)
    .then(lostSkipLater.expect(promise3Holds and minutesOn("you", 1) == 2))
    .then(lostJumpOutOfWork.expect(promise3Holds and pomosFor("you") == Set(1)))

  run pressesThatCrossKeepEveryPomoTest =
    bothSkip.expect(and {
      promise3Holds, pomosFor("you") == Set(1, 2), pomosFor("friend") == Set(1, 2),
    })
    .then(resetCrossesStart.expect(promise3Holds and pomosFor("you") == Set(1)))
    .then(bothJumpBack.expect(promise3Holds and pomosFor("you") == Set(1, 2)))
    .then(oneMoreMinute.expect(and {
      promise3Holds, pomosFor("you") == Set(1), minutesOn("you", 1) == 3,
    }))

  run aReloadGoesOnWithTheSamePomoTest =
    jumpBackAfterReload.expect(promise3Holds and pomosFor("you") == Set(1))
    .then(jumpBackWhileAway.expect(promise3Holds and pomosFor("you") == Set(1)))
    .then(reloadAfterReset.expect(promise3Holds and pomosFor("you") == Set(1)))

  /// Coming back in later work, the second pomo counts from the return. With the page
  /// up and the connection gone, it counts from the start.
  run laterWorkIsAPomoOfItsOwnTest =
    backInLaterWork.expect(and {
      promise3Holds, pomosFor("you") == Set(1, 2),
      minutesOn("you", 1) == 1, minutesOn("you", 2) == 1,
    })
    .then(connectionGoneTwoPhases.expect(and {
      promise3Holds, minutesOn("you", 1) == 2, minutesOn("you", 2) == 2,
    }))
    .then(connectionGoneWholePhase.expect(promise3Holds and pomosFor("you") == Set(1, 2)))

  /// The room has forgotten the skip by the time the page is back, so the pomo ran a
  /// minute and says two. The next session's work is a pomo of its own.
  run aSessionOverWhileAwayLeavesTheTimeWrongTest = overWhileAway.expect(and {
    not(aPomoIsLost), not(aPomoIsThereTwice), not(twoWorkPhasesAreOnePomo),
    minutesAreMissing, pomosFor("you") == Set(1, 3), minutesOn("you", 1) == 2,
  })

  // Promise 1

  run theNextIntentionStaysHereUntilWorkRunsTest =
    nextIntentionTyped.expect(not(aFriendSeesTheNextIntention) and not(hasSomethingToTell("you")))
    .then(lostBackToWork.expect(and {
      not(aFriendSeesTheNextIntention), not(hasSomethingToTell("you")),
      nextIntentionOf("you", 1) == 1,
    }))
    .then(intoStoppedWork.expect(and {
      not(aFriendSeesTheNextIntention), not(hasSomethingToTell("you")), intentionBox("you") == 1,
    }))
    .then(stoppedWorkStarts.expect(not(aFriendSeesTheNextIntention) and friendSees("you") == 1))

  /// "Next up" goes on showing the first line, and the second is the one used.
  run aLineTypedInLostWorkWinsUnseenTest = lineTypedInLostWork.expect(and {
    not(aFriendSeesTheNextIntention), nextIntentionOf("you", 1) == 1, friendSees("you") == 2,
  })

  // Promises 4, 5 and 6

  run ignoringTheCardChangesNothingTest =
    cardIgnored.expect(and {
      promise3Holds, not(aFiledPomoIsChanged), not(aFiledPomoIsGone),
      answerTo("you", 1) == NotAnswered, minutesOn("you", 1) == 1,
    })
    .then(cardAnsweredLater.expect(answerTo("you", 1) == SaidFinished and not(anAnswerIsGuessed)))
    .then(newIntentionInNextWork.expect(not(aFiledPomoIsChanged)))

  run theCardNeedsNoConnectionTest =
    cardWithNoConnection.expect(
      answerTo("you", 1) == SaidFinished and nextIntentionOf("you", 1) != 0)
    .then(reloadWithNoConnection.expect(not(theCardIsGone) and cardOf("you") == 1))

  /// A jump back clears the answer, and one that is lost does not.
  run aJumpBackReopensThePomoTest =
    jumpBackAndOn.expect(and {
      promise3Holds, pomosFor("you") == Set(1), minutesOn("you", 1) == 2,
    })
    .then(jumpBackAfterAnswer.expect(answerTo("you", 1) == NotAnswered and not(anAnswerIsGuessed)))
    .then(answerCrossesJumpBack.expect(promise3Holds and answerTo("you", 1) == NotAnswered))
    .then(lostJumpBack.expect(answerTo("you", 1) == SaidFinished and cardOf("you") == 1))

  /// As far as the device can tell, the jump back came after the answer.
  run anAnswerBeforeTheRoomsIsLostTest = answerBeforeTheRoom.expect(and {
    promise3Holds, answerTo("you", 1) == NotAnswered, cardOf("you") == 1,
  })

  // Prediction, which is as built

  /// The clock can go on showing this device's guesses. The ledger reads what the
  /// room said, so it is right all the same.
  run anAnswerOutOfOrderLeavesAPressUnansweredTest = answersOutOfOrder.expect(and {
    aPressIsNeverAnswered, not(aPomoIsLost), not(aPomoIsThereTwice), not(minutesAreMissing),
  })
    .then(laterWorkOutOfOrder.expect(and {
      aPressIsNeverAnswered, pomosFor("you") == Set(1, 2),
      minutesOn("you", 1) == 1, minutesOn("you", 2) == 1,
    }))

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
  run forgetsWithTheRoomTest =
    forgetsWithTheRoom::overWhileAway.expect(forgetsWithTheRoom::aFiledPomoIsGone)
  run nextIntentionIsSentTest =
    nextIntentionIsSent::nextIntentionSent.expect(nextIntentionIsSent::aFriendSeesTheNextIntention)
    .then(nextIntentionIsSent::intoStoppedWorkSent
      .expect(nextIntentionIsSent::aFriendSeesTheNextIntention))
  run cardAnswersItselfTest =
    cardAnswersItself::cardIgnored.expect(cardAnswersItself::anAnswerIsGuessed)
}
