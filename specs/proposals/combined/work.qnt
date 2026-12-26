/// The number the room gives each work phase, and how long each has run, both sent
/// on the clock row. The break after work n has the number n too.
///
/// They are worked out from the clock before and after a command, so the as-built
/// clock and room are used unchanged and these ride beside them here. In the app
/// they would be fields of the clock row, written by `apply`.
module work {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"

  /// What a device shows, or the room has.
  type Place = { clock: Clock, work: int }
  /// `ran` is the minutes each work phase has run so far. A row holds them as they were
  /// when it was written, and whoever reads it adds the time since, as with the time
  /// left.
  type NumberedRow = { row: Row, work: int, ran: int -> int }

  /// The number is of a visit and of the work phase in it, written as one: 203 is
  /// the third work phase of visit 2.
  pure val VISIT = 100

  /// How the number moves, and which work phases a row has the time of. The first is
  /// the proposal. The others are what it is compared with.
  type Numbering =
    | Numbered
    // The end of a session takes the next number, as in `numbered-work`.
    | EndAddsOne
    // A row has the time of the work phase it is in, or is in the break after.
    | TimeOfThisWork
    // And of the one the clock was in before that.
    | TimeOfTheLastToo

  /// Forward into work is the next number. A jump back into work keeps the number
  /// of the break, and a jump back out of work goes to the break before it. The
  /// first work phase has no break before it, so the number stays. The end of the
  /// session starts a new visit.
  pure def numberAfter(
    work: int, before: Clock, after: Clock, command: Command, numbering: Numbering
  ): int =
    if (command.does == End)
      if (numbering == EndAddsOne) work + 1 else (work / VISIT + 1) * VISIT + 1
    else if (before.phase == Break and after.phase == Work)
      if (jumpsBack(command)) work else work + 1
    else if (before.phase == Work and after.phase == Break and jumpsBack(command)
      and work % VISIT > 1) work - 1
    else work

  pure def minutesIn(ran: int -> int, work: int): int =
    if (ran.keys().contains(work)) ran.get(work) else 0

  /// The figures in `newer`, and those of `older` for the work phases it has none of.
  pure def merged(older: int -> int, newer: int -> int): int -> int =
    older.keys().union(newer.keys()).mapBy(k =>
      if (newer.keys().contains(k)) newer.get(k) else older.get(k))

  pure def placeAfter(place: Place, command: Command, votes: Votes): Place = {
    pure val after = apply(place.clock, command, votes)
    { clock: after, work: numberAfter(place.work, place.clock, after, command, Numbered) }
  }

  /// The time each work phase has run, after a command took the room from one place to
  /// another. A row has it for every work phase of this visit and the last one.
  pure def ranAfter(
    ran: int -> int, from: Place, place: Place, command: Command, numbering: Numbering
  ): int -> int = {
    pure val begins = place.clock.phase == Work and not(jumpsBack(command))
    // a late rollover lands some way into the phase
    pure val late = if (command.does == Rollover) elapsed(place.clock) else 0
    pure val now =
      if (begins) ran.put(place.work, minutesIn(ran, place.work) + late) else ran
    pure val kept = match numbering {
      | TimeOfThisWork => Set(place.work)
      | TimeOfTheLastToo =>
        if (place.work == from.work) now.keys() else Set(place.work, from.work)
      | _ => if (command.does != End) now.keys()
        else now.keys().filter(k => k == place.work or k / VISIT == from.work / VISIT)
    }
    now.keys().intersect(kept).mapBy(k => now.get(k))
  }

  /// The rows the room wrote, numbered in turn.
  pure def numbered(
    from: Place, ran: int -> int, rows: List[Row], numbering: Numbering
  ): List[NumberedRow] =
    rows.foldl({ last: from, ran: ran, done: [] }, (so, row) => {
      pure val place = { clock: row.clock,
        work: numberAfter(so.last.work, so.last.clock, row.clock, row.command, numbering) }
      pure val now = ranAfter(so.ran, so.last, place, row.command, numbering)
      { last: place, ran: now,
        done: so.done.append({ row: row, work: place.work, ran: now }) }
    }).done

  pure def placeOf(held: NumberedRow): Place = { clock: held.row.clock, work: held.work }

  /// Where this clock has got to with nobody there to roll it over. Four phases are
  /// as many as end in any run here.
  pure def caughtUp(place: Place, votes: Votes): Place =
    1.to(4).fold(place, (so, _) =>
      if (isDue(so.clock)) placeAfter(so, simply(Rollover), votes) else so)

  /// A minute passes. Work that is due to end has run its time.
  pure def minutesAged(clock: Clock, work: int, ran: int -> int): int -> int =
    if (clock.phase == Work and clock.running and clock.left > 0)
      ran.put(work, minutesIn(ran, work) + 1)
    else ran
}
