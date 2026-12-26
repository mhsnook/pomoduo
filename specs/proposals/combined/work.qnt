/// The number the room gives each work phase, sent on the clock row. The break
/// after work n has the number n too.
///
/// The number is worked out from the clock before and after a command, so the
/// as-built clock and room are used unchanged and it rides beside them here. In
/// the app it would be a field of the clock row, written by `apply`.
module work {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"

  /// What a device shows, or the room has.
  type Place = { clock: Clock, work: int }
  type NumberedRow = { row: Row, work: int }

  /// How the number moves. The first is the proposal. The others are mistakes.
  type Numbering =
    | Numbered
    // A jump back into work takes a new number.
    | EveryEntryCounts
    // A jump back out of work keeps the number of the work it left.
    | JumpOutKeepsNumber

  /// Forward into work is the next number. A jump back into work keeps the number
  /// of the break, and a jump back out of work goes to the break before it. The
  /// first work phase has no break before it, so the number stays at 1.
  pure def numberAfter(
    work: int, before: Clock, after: Clock, command: Command, numbering: Numbering
  ): int =
    if (command.does == End) work + 1
    else if (before.phase == Break and after.phase == Work)
      if (jumpsBack(command) and numbering != EveryEntryCounts) work else work + 1
    else if (before.phase == Work and after.phase == Break and jumpsBack(command)
      and work > 1 and numbering != JumpOutKeepsNumber) work - 1
    else work

  /// The rows the room wrote, numbered in turn.
  pure def numbered(from: Place, rows: List[Row], numbering: Numbering): List[NumberedRow] =
    rows.foldl({ last: from, done: [] }, (so, row) => {
      pure val work = numberAfter(so.last.work, so.last.clock, row.clock, row.command, numbering)
      { last: { clock: row.clock, work: work }, done: so.done.append({ row: row, work: work }) }
    }).done

  pure def placeOf(held: NumberedRow): Place = { clock: held.row.clock, work: held.work }

  /// Where this clock has got to with nobody there to roll it over. Four phases are
  /// as many as end in any run here.
  pure def caughtUp(place: Place, votes: Votes): Place =
    1.to(4).fold(place, (so, _) =>
      if (not(isDue(so.clock))) so
      else {
        pure val after = apply(so.clock, simply(Rollover), votes)
        { clock: after,
          work: numberAfter(so.work, so.clock, after, simply(Rollover), Numbered) }
      })
}
