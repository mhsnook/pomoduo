/// What each path in `scenarios.qnt` comes to. Both settings are walked at once, so
/// `holdsAtRest` says that every promise holds with either, and that the room, the
/// notes and the messages came to the same. What still goes wrong is a passing test
/// whose name says so.
module oneRecordTest {
  import clock.* from "../../clock"
  import record.* from "./record"
  import notes.* from "./notes"
  import world.* from "./world"
  import scenarios.* from "./scenarios"

  // Promise 3

  run theCardComesUpTest = cardIsUp.expect(and {
    holdsAtRest, cardFor("you", 1), cardFor("friend", 1), minutesFor("you") == Map(1 -> 1),
  })
  run aFailedSkipKeepsThePomoTest = lostSkipEarly.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 1), pomoOf("you", 1).open,
  })
  run aFailedSkipFilesThePomoWholeTest = lostSkipLater.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 2), cardFor("you", 1),
  })
  run aFailedJumpOutOfWorkKeepsThePomoTest = lostJumpOutOfWork.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 2), shows("you", Work, 1),
  })
  /// The room still skips twice, so both are back at work.
  run skippingTogetherMakesTheNextPomoOnBothTest = bothSkip.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 1, 2 -> 1), minutesFor("friend") == minutesFor("you"),
  })
  run startCrossingAResetCountsTest = resetCrossesStart.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 1),
  })
  /// They go back past the start of the first work phase, into a break before it, and
  /// into it again. It has one number and is one pomo. The as-built checks count two.
  run jumpingBackTogetherIsOnePomoTest = bothJumpBack.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 2),
  })
  /// The picture goes to the break and comes back.
  run oneMoreMinuteUndoesTheBreakTest = plusOneOnItsWay
    .expect(allHolds and shows("you", Break, 1) and cardFor("you", 1)).then(aMinute)
    .expect(and {
      holdsAtRest, shows("you", Break, 1), minutesFor("you") == Map(1 -> 3),
    })
  run jumpBackAfterAReloadIsOnePomoTest = jumpBackAfterReload.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 2),
  })
  run jumpBackWhileAwayIsOnePomoTest = jumpBackWhileAway.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 2),
  })
  run comingBackInLaterWorkIsTwoPomosTest = backInLaterWork.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 1, 2 -> 1), minutesFor("friend") == Map(1 -> 1, 2 -> 2),
  })
  run reloadingAfterStartOverIsOnePomoTest = reloadAfterReset.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 2),
  })
  /// The second counts from when the connection came back.
  run aLostConnectionIsTwoPomosTest = connectionGoneTwoPhases.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 2, 2 -> 1), minutesFor("friend") == Map(1 -> 2, 2 -> 2),
  })
  run anAnswerOutOfOrderIsAnsweredTest = answersOutOfOrder.expect(holdsAtRest)

  // Promise 1

  run theNextIntentionWaitsInStoppedWorkTest = intoStoppedWork
    .expect(holdsAtRest and friendSees == 0 and shows("you", Work, 2))
    .then(tellsNothing("you"))
  /// A press that shows at once shows the line in the intention box, and it goes
  /// nowhere.
  run aBackToWorkOnItsWaySendsNothingTest = backToWorkWaits
    .expect(allHolds and not(picturesAgree)).then(tellsNothing("you"))
  run aFailedBackToWorkKeepsTheNextIntentionTest = lostBackToWork.expect(and {
    holdsAtRest, friendSees == 0, nextUp("you") == 1, cardFor("you", 1),
  })
  run theNextIntentionIsSentWhenWorkStartsTest = nextWorkStarts.expect(and {
    holdsAtRest, friendSees == 1, pomoOf("you", 2).line == 1,
  })
  run aFriendSeesNoLineInTheBreakTest = nextWorkStarts.then(does("you", skip))
    .expect(holdsAtRest and friendSees == 0)
  run theNextIntentionStaysHereTest = nextIntentionTyped.expect(and {
    holdsAtRest, friendSees == 0,
  })
  run theNextIntentionCannotBeSentTest = nextIntentionSent

  // Promises 4, 5 and 6

  run ignoringTheCardChangesNothingTest = cardIgnored.expect(and {
    holdsAtRest, pomoOf("you", 1) == { minutes: 1, open: false, line: 0, finished: NotAnswered },
  })
  run anAnswerCanComeLaterTest = cardAnsweredLater.expect(and {
    holdsAtRest, pomoOf("you", 1).finished == SaidFinished,
  })
  run theCardNeedsNoConnectionTest = cardWithNoConnection.expect(and {
    allHolds, cardFor("you", 1), pomoOf("you", 1).finished == SaidFinished, nextUp("you") == 1,
  })
  run aReloadWithNoConnectionKeepsTheCardTest = reloadWithNoConnection.expect(and {
    allHolds, cardFor("you", 1),
  })
  run aFiledPomoKeepsItsIntentionTest = newIntentionInNextWork.expect(and {
    holdsAtRest, pomoOf("you", 1).line == 0, pomoOf("you", 2).line == 1,
  })
  run aJumpBackIsTheSamePomoTest = jumpBackAndOn.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 2), cardFor("you", 1),
  })

  // Those that broke an earlier proposal

  /// The room did not see "you" in the second work phase. The answer says they were.
  run anAnswerWithNoConnectionStaysTest = answersWithNoConnection.expect(and {
    holdsAtRest, pomoOf("you", 2).finished == SaidFinished, minutesFor("you") == Map(1 -> 2, 2 -> 2),
  })
  run anAnswerBeforeTheRoomsStaysTest = answerBeforeTheRoom.expect(and {
    holdsAtRest, pomoOf("you", 1).finished == SaidFinished, cardFor("you", 1),
  })
  run aSessionOverWhileAwayKeepsTheTimeTest = overWhileAway.expect(and {
    holdsAtRest, minutesFor("you") == Map(1 -> 1, 101 -> 1),
  })
  /// The picture went on into a work phase that the room did not run, and showed a
  /// pomo for it.
  run aloneTheRoomEndsAndThePomoAfterGoesTest = awayPastTheEnd
    .expect(allHolds and minutesFor("you") == Map(1 -> 2, 2 -> 2)).then(isBack("you"))
    .expect(holdsAtRest and minutesFor("you") == Map(1 -> 2) and shows("you", Work, 101))
  run theCardComesWithNoConnectionTest =
    workEndsWithNoConnection.expect(allHolds and cardFor("you", 1))
  run aPomoEndsWhereTheRoomEndedItTest = connectionBackAfterTheEnd.expect(and {
    holdsAtRest, minutesFor("you").get(1) == 2, shows("you", Work, 2),
  })
  /// Two people, or one who presses again: the room goes to the break and on.
  run aSecondPressSkipsTheBreakTest = skipPressedTwice.expect(and {
    holdsAtRest, shows("you", Work, 2), minutesFor("you") == Map(1 -> 1, 2 -> 1),
  })

  // New ones

  /// The pomo is open again and has an answer.
  run anAnswerOutlivesTheFailedSkipTest = lostSkipAnswered.expect(and {
    holdsAtRest, pomoOf("you", 1).open, pomoOf("you", 1).finished == SaidFinished,
  })
  run anAnswerOutlivesAJumpBackTest = jumpBackAfterAnswer.expect(and {
    holdsAtRest, pomoOf("you", 1).open, pomoOf("you", 1).finished == SaidFinished,
  })
  run aLateAnswerMovesNoLineTest = oneLineForTwo.then(answersTheFirst).expect(and {
    holdsAtRest, pomoOf("you", 2).line == 1, friendSees == 1,
  })
  run pressingWithNoConnectionShowsForAMomentTest = pressWithNoConnection
    .expect(allHolds and not(picturesAgree)).then(isLost("you"))
    .expect(allHolds and picturesAgree and shows("you", Work, 1))

  // Still wrong

  /// A pomo with no line of its own reads the one before it, whatever that says now.
  run changingAnEarlierLineChangesALaterPomoTest = oneLineForTwo
    .expect(holdsAtRest and pomoOf("you", 2).line == 1).then(changesTheFirstLine)
    .expect(holdsAtRest and pomoOf("you", 2).line == 2)
  /// Answered for work that only the picture ran. The real one starts out answered.
  run anAnswerToWorkThatNeverRanStaysTest = answersWorkThatNeverRan.expect(and {
    holdsAtRest, pomoOf("you", 2) == { minutes: 0, open: true, line: 0, finished: SaidFinished },
  })
  /// The picture showed a pomo and a card, and both go when the connection is back.
  run aWholePhaseWithNoConnectionIsNotAPomoTest = awayForAWholePhase
    .expect(allHolds and cardFor("you", 2) and minutesFor("you") == Map(1 -> 2, 2 -> 2))
    .then(isBack("you"))
    .expect(holdsAtRest and noCard("you") and minutesFor("you") == Map(1 -> 2))

  // Mistakes put in on purpose, each on a path that holds above. The check has to
  // notice.

  run aClockChangeThatClearsAnAnswerIsNoticedTest = cardIsUp
    .then(mistakeIs(JumpBackClearsAnswer)).then(answersThenJumpsBack)
    .expect(anAnswerIsNotWhatWasPressed and not(storedPartsDiffer))
  /// The room takes the line from the one setting and not from the other.
  run sendingWhatThePictureShowsIsNoticedTest = backToWorkWaits
    .then(mistakeIs(SendsFromPicture)).then(tellsOnly("you"))
    .expect(storedPartsDiffer).then(isLost("you")).then(roomTakes("you"))
    .expect(storedPartsDiffer and aFriendSeesTheNextIntention)
  run aRoomThatForgetsItsWorkRowsIsNoticedTest = leavesAndForgets
    .expect(aFiledPomoIsGone)
  /// The second pomo loses the line it ran with, and so does the friend's view of it.
  run aLateAnswerThatMovesTheLineIsNoticedTest = oneLineForTwo
    .then(mistakeIs(LateAnswerMovesLine)).then(answersTheFirst)
    .expect(allHolds and pomoOf("you", 2).line == 0)
}
