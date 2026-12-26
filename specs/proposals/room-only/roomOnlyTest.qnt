module roomOnlyTest {
  import roomOnlyFaults.* from "./faults"
  import roomOnlyScenarios(MISTAKE = NoFault).* from "./scenarios"
  run aFailedSkipCostsNothingTest = lostSkipEarly.expect(promise3Holds)
}
