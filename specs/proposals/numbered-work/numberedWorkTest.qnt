module numberedWorkTest {
  import work.* from "./work"
  import ledger.* from "./ledger"
  import device.* from "./device"
  import scenarios(MISTAKE = NoFault, COUNTED = AsTheAppCounts).* from "./scenarios"

  run aFailedSkipKeepsThePomoTest = lostSkipEarly.expect(promise3Holds)
}
