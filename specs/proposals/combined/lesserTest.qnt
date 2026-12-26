/// More that differs from the proposal in one thing, for `check-random.sh`: three
/// as-built mistakes about filed pomos, less than rule 5, and a rule it does not have.
module lesserTest {
  import work.* from "./work"
  import ledger.* from "./ledger"
  import device.* from "./device"
  import scenarios.* from "./scenarios"

  /// Not in the proposal: a row answers its press however late it comes.
  run aLateRowCouldAnswerItsPressTest = answersOutOfOrderWith(LateRowAnswersToo)
    .expect(not(aPressIsNeverAnswered) and not(theClocksDiffer))

  run cardAnswersItselfTest = cardIgnoredWith(CardAnswersItself).expect(anAnswerIsGuessed)
  run ignoredPomoIsLostTest = cardIgnoredWith(IgnoredPomoIsLost).expect(aFiledPomoIsGone)
  run intentionReachesFiledPomosTest =
    newIntentionInNextWorkWith(IntentionReachesFiledPomos).expect(aFiledPomoIsChanged)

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
