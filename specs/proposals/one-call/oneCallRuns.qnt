/// The ways in for `search.sh`, which looks for runs that nobody named.
module oneCallRuns {
  import rules.* from "./rules"
  import oneCall.* from "./oneCall"

  action asBuilt = begins(AS_BUILT)
  action asBuiltInOrder = begins({ ...AS_BUILT, crossing: false })
  action bothIdeasInOrder = begins({ ...BOTH_IDEAS, crossing: false })
  action proposal = begins(PROPOSAL)

  /// No reloads. A word from before one is the hole the proposal leaves.
  action stepWithNoReload = withDropouts
  action stepWithReloads = step
  action stepInTwoTabs = {
    nondet id = Set("you", "yourOtherTab").oneOf()
    any { withDropouts, opensPage(id), says(id), losesConnection(id), regainsConnection(id) }
  }

  val listed = connectedMeansListed
  val closed = closedMeansNobodyOn
  val away = awayMeansOffCall
  val agree = halvesAgree
  val pickStands = picksAgree
  val here = hereMeansSocket
}
