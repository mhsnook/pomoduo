/// Mistakes put into the proposal on purpose, to show that each check can fail.
/// Both bring back a second way in for a row. The as-built mistakes in
/// `../../faults.qnt` are in the ledger, which this proposal does not change.
module roomOnlyFaults {
  type Fault =
    | NoFault
    // A rollover shows and the page is not told.
    | RolloverIsNotTold
    // The answer to a press brings its row, and can pass the rows before it.
    | AnswerBringsItsRow
}
