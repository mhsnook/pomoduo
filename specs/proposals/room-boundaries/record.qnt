/// The room's record of its work phases: when each one ran. The room writes it
/// beside the clock row, from the same change. A device works it out with the same
/// function for a press the room has not answered.
///
/// Times are in minutes since the start of the run, by the room's time.
module record {
  import vote.* from "../../vote"
  import clock.* from "../../clock"

  /// One stretch of a work phase. While it runs, `until` is when the clock will reach
  /// the end, so a phase that runs out needs no write, and a copy that is never
  /// updated again still has an end.
  type Span = { from: int, until: int }

  type WorkRow = {
    // in order, never overlapping
    spans: List[Span],
    // how many times a jump back has gone back into it from the break
    reopened: int,
    // the work phase whose break came before it, or 0
    after: int,
    // the revision of the clock row it was last written with
    revision: int,
  }

  /// `work` is the number of the phase the clock is in, or of the one before the
  /// break it is in. Numbers only go up and are never used again.
  type Record = { work: int, works: int -> WorkRow }

  pure val neverRan: WorkRow = { spans: [], reopened: 0, after: 0, revision: 0 }
  pure val firstRecord: Record = { work: 1, works: Map(1 -> neverRan) }

  pure def larger(a: int, b: int): int = if (a > b) a else b
  pure def smaller(a: int, b: int): int = if (a < b) a else b
  pure def latest(numbers: Set[int]): int = numbers.fold(0, (last, n) => larger(last, n))

  pure def workIn(record: Record, number: int): WorkRow =
    if (record.works.keys().contains(number)) record.works.get(number) else neverRan

  /// The minutes a phase ran, from `since` until `now`.
  pure def ranFor(work: WorkRow, since: int, now: int): int =
    work.spans.foldl(0, (sum, span) =>
      sum + larger(0, smaller(span.until, now) - larger(span.from, since)))

  /// The spans with nothing after `now`.
  pure def cutAt(spans: List[Span], now: int): List[Span] =
    spans.foldl([], (kept, span) =>
      if (span.from >= now) kept else kept.append({ ...span, until: smaller(span.until, now) }))

  /// The rows a change wrote, marked with its revision.
  pure def written(before: Record, after: Record, revision: int): int -> WorkRow =
    after.works.keys()
      .filter(n => not(before.works.keys().contains(n)) or before.works.get(n) != after.works.get(n))
      .mapBy(n => { ...after.works.get(n), revision: revision })

  /// A copy of the record with the rows the room sent, wherever they are newer. No
  /// phase runs on but the one the clock is in, so the rest are over by now.
  pure def merged(copy: int -> WorkRow, sent: int -> WorkRow, work: int, now: int): int -> WorkRow =
    copy.keys().union(sent.keys()).mapBy(n => {
      pure val newer = sent.keys().contains(n) and (not(copy.keys().contains(n))
        or sent.get(n).revision > copy.get(n).revision)
      pure val row = if (newer) sent.get(n) else copy.get(n)
      if (n == work) row else { ...row, spans: cutAt(row.spans, now) }
    })

  /// The spans with the clock running from `from` until `until`. A change that does
  /// not stop the clock carries the last one on.
  pure def runOn(spans: List[Span], from: int, until: int): List[Span] =
    if (length(spans) > 0 and spans[length(spans) - 1].until == from)
      spans.replaceAt(length(spans) - 1, { ...spans[length(spans) - 1], until: until })
    else spans.append({ from: from, until: until })

  /// The number after a change. Going forward into work takes a new one, and so does
  /// a new session. A jump back out of a phase that ran under a minute goes back to
  /// the last one that ran longer.
  pure def numberAfter(record: Record, before: Clock, after: Clock, command: Command, now: int): int = {
    pure val ran = record.works.keys().filter(n => ranFor(record.works.get(n), 0, now) >= 1)
    if (command.does == End) latest(record.works.keys()) + 1
    else if (before.phase == Break and after.phase == Work and not(jumpsBack(command)))
      latest(record.works.keys()) + 1
    else if (before.phase == Work and after.phase == Break and jumpsBack(command)
      and not(ran.contains(record.work)) and ran != Set()) latest(ran)
    else record.work
  }

  /// The record after a clock change. When the session ends the room forgets every
  /// phase, and keeps only the number it has reached.
  pure def recorded(record: Record, before: Clock, after: Clock, command: Command, now: int): Record = {
    pure val number = numberAfter(record, before, after, command, now)
    pure val stopped =
      { ...workIn(record, record.work), spans: cutAt(workIn(record, record.work).spans, now) }
    pure val works = record.works.put(record.work, stopped)
    pure val work =
      if (works.keys().contains(number)) works.get(number) else { ...neverRan, after: record.work }
    pure val again = before.phase == Break and after.phase == Work and jumpsBack(command)
    // a rollover starts from the exact end of the phase before
    pure val from =
      if (command.does == Rollover) now + after.left - after.lengths.work else now
    pure val moved = {
      ...work,
      spans: if (after.phase == Work and after.running) runOn(work.spans, from, now + after.left)
        else work.spans,
      reopened: if (again) work.reopened + 1 else work.reopened,
    }
    { work: number,
      works: if (command.does == End) Map(number -> moved) else works.put(number, moved) }
  }
}
