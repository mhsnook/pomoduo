/// The same paths where they are counted by the number, and with one mistake each.
/// The checks have to notice every mistake.
module variantsTest {
  import work.* from "./work"
  import ledger.* from "./ledger"
  import device.* from "./device"
  import scenarios(MISTAKE = NoFault, COUNTED = ByNumber) as byNumber from "./scenarios"
  import scenarios(MISTAKE = WrongNumbering(EveryEntryCounts), COUNTED = AsTheAppCounts)
    as everyEntryCounts from "./scenarios"
  import scenarios(MISTAKE = WrongNumbering(JumpOutKeepsNumber), COUNTED = AsTheAppCounts)
    as jumpOutKeepsNumber from "./scenarios"
  import scenarios(MISTAKE = AnswerSkipsTheLedger, COUNTED = AsTheAppCounts)
    as answerSkipsTheLedger from "./scenarios"
  import scenarios(MISTAKE = IntentionDoesNotWait, COUNTED = AsTheAppCounts)
    as intentionDoesNotWait from "./scenarios"

  run countedByNumberThatIsRightTest =
    byNumber::backOutAndInAgain.expect(byNumber::promise3Holds)
  run countedByNumberItIsOneWorkPhaseTest =
    byNumber::bothJumpBackLater.expect(byNumber::promise3Holds)
  run throughTheBreakAndBackIsTheSameTwoPomosTest =
    byNumber::backThroughTheBreak.expect(and {
      byNumber::promise3Holds, byNumber::ledgerOf("you").keys() == Set(1, 2),
    })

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
