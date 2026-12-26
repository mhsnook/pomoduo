/// The record: the ledger, and the last row it was moved by. A device saves the
/// two together. Nothing but a row the room wrote moves it, and the rules for how
/// are the ones the ledger has as built.
module record {
  import clock.* from "../../clock"
  import session.* from "../../session"
  import ledger.* from "../../ledger"

  /// A row as it reaches a device. `age` stands in for the row's `stampedAt`: how
  /// long ago the room wrote it.
  type Heard = {
    row: Row,
    age: int,
    // For checking only: the work phase the room was in with this row.
    work: int,
  }

  /// No row yet. It is two behind the first, so that joining for the first time
  /// is never taken for having missed one row.
  pure def noRow(lengths: Lengths): Heard =
    { row: { ...firstRow(lengths), revision: -2 }, age: 0, work: 0 }

  /// The ledger as it was `ago` ticks ago, and brought forward again.
  pure def shifted(ledger: Ledger, by: int): Ledger = {
    ...ledger,
    pomos: ledger.pomos.keys().mapBy(id => {
      pure val pomo = ledger.pomos.get(id)
      if (not(pomo.open)) pomo
      else { ...pomo, age: pomo.age + by, since: if (pomo.going) pomo.since + by else 0 }
    }),
  }

  pure def isWorking(clock: Clock): bool = clock.phase == Work and clock.running

  /// For checking only: a pomo that ran a minute in a work phase is marked with it.
  pure def marked(ledger: Ledger, work: int): Ledger = {
    ...ledger,
    pomos: ledger.pomos.keys().mapBy(id => {
      pure val pomo = ledger.pomos.get(id)
      if (pomo.open and pomo.going) { ...pomo, phases: pomo.phases.union(Set(work)) } else pomo
    }),
  }

  /// One row, at the time it says: `afterClockChange` with the row's `stampedAt`
  /// for now, where the app as built gives it the time the page heard.
  pure def recordedAt(ledger: Ledger, last: Heard, newer: Heard, ago: int): Ledger = {
    pure val moved = shifted(
      afterClockChange(shifted(ledger, -ago), last.row.clock, newer.row.clock, newer.row.command),
      ago)
    if (ago > 0 and isWorking(newer.row.clock)) marked(moved, newer.work) else moved
  }

  pure def follows(last: Heard, newer: Heard): bool =
    newer.row.revision == last.row.revision + 1

  /// The page opens and has the latest row only. The row it last recorded, or the
  /// one after it, means that nothing was missed. A pomo the page was not open for
  /// starts now. Further on, what happened between is gone, and the ledger is
  /// caught up as it is as built.
  pure def recordedOnJoining(ledger: Ledger, last: Heard, newer: Heard): Ledger =
    if (newer.row.revision == last.row.revision) ledger
    else if (follows(last, newer))
      recordedAt(ledger, last, newer, if (isWorking(newer.row.clock)) 0 else newer.age)
    else afterJoin(ledger, newer.row.clock, newer.row.ago)

  pure def heardAged(heard: Heard): Heard =
    { ...heard, row: rowAged(heard.row), age: heard.age + 1 }
}
