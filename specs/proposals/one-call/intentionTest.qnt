/// What the paths in `intention.qnt` come to.
module intentionTest {
  import intention.* from "./intention"

  run asBuiltALineMovedOfflineIsNeverSaidTest =
    asBuiltReturn.expect(aFriendSeesTheIntentionOnly)
  /// New with idea 2, if the intention goes out as it is.
  run sayingAllShowsTheNextIntentionTest =
    sayingAllReturn.expect(aFriendSeesTheNextIntention)
  run theRuleHoldsItBackTest = ruleReturn.expect(aFriendSeesTheIntentionOnly)
  run theRuleSaysItInWorkTest =
    ruleThenWork.expect(aFriendSeesTheIntentionOnly and aFriendSeesYourLine)
  run theRuleClosesTheFailedBackToWorkTest =
    ruleBackToWork.expect(aFriendSeesTheIntentionOnly)
  run theRuleClosesCrossingIntoStoppedWorkTest =
    ruleStoppedWork.expect(aFriendSeesTheIntentionOnly)
  run theRuleHidesYourLineBeforeStartTest = ruleBeforeStart.expect(not(aFriendSeesYourLine))
}
