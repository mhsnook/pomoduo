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
