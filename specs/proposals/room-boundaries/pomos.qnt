/// The ledger on one device. What is private to the person is a row keyed by the
/// number of the work phase. A pomo is that row joined with the room's record of the
/// phase, worked out when it is read. Nothing here follows the clock.
///
/// A line someone types is a number, as in `specs/ledger.qnt`, and the same things
/// are left out: "Stayed on task?", the note, the edit dialog and the work day.
module pomos {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import record.* from "./record"

  type Finished = NotAnswered | SaidFinished | SaidStillGoing

  type Private = {
    // when the person was first here for this phase, or NOT_HERE
    since: int,
    intention: int,
    // the answer, and how often the phase had been reopened when it was given
    finished: Finished,
    answeredAt: int,
    // the next intention, typed in the break after this phase
    next: int,
  }

  /// Keyed by work number. In the app, by session and work number.
  type Rows = int -> Private

  pure val NOT_HERE = -1
  /// A phase the person was here for under a minute is no pomo of theirs.
  pure val MIN_POMO = 1

  pure def newPrivate(since: int, intention: int): Private =
    { since: since, intention: intention, finished: NotAnswered, answeredAt: 0, next: 0 }

  /// A pomo's time runs from when the person was first here until the phase ends,
  /// whether or not their page stays open.
  pure def worked(rows: Rows, record: Record, number: int, now: int): int =
    if (not(rows.keys().contains(number)) or rows.get(number).since == NOT_HERE) 0
    else ranFor(workIn(record, number), rows.get(number).since, now)

  /// The ledger: every work phase that is a pomo of this person's.
  pure def pomosIn(rows: Rows, record: Record, now: int): Set[int] =
    rows.keys().filter(n => worked(rows, record, n, now) >= MIN_POMO)

  /// An answer given before a jump back reopened the pomo no longer counts.
  pure def finishedIn(rows: Rows, record: Record, number: int): Finished =
    if (rows.get(number).answeredAt == workIn(record, number).reopened)
      rows.get(number).finished
    else NotAnswered

  /// The person's last row for a phase numbered `number` or before, or 0.
  pure def lastRow(rows: Rows, number: int): int =
    latest(rows.keys().filter(n => n <= number))

  /// What the intention box says in a work phase: the phase's own line, or what the
  /// break before it left.
  pure def intentionFor(rows: Rows, record: Record, number: int, now: int): int = {
    pure val before = lastRow(rows, workIn(record, number).after)
    if (rows.keys().contains(number)) rows.get(number).intention
    else if (before == 0) 0
    else if (worked(rows, record, before, now) < MIN_POMO) rows.get(before).intention
    else if (rows.get(before).next != 0) rows.get(before).next
    else if (finishedIn(rows, record, before) == SaidFinished) 0
    else rows.get(before).intention
  }

  /// Gives the person a row for each phase that ran while they were here, if it has
  /// none yet. Its intention is settled then. `visit` is when the page joined.
  /// Doing this again changes nothing.
  pure def caughtUp(rows: Rows, record: Record, visit: int, now: int): Rows = {
    pure val here = record.works.keys().filter(n =>
      record.works.get(n).spans.select(span => span.until > visit) != []
        and (not(rows.keys().contains(n)) or rows.get(n).since == NOT_HERE))
    range(0, here.size()).foldl({ rows: rows, left: here }, (sofar, _) => {
      pure val n = sofar.left.fold(latest(sofar.left), (least, k) => smaller(least, k))
      pure val line = intentionFor(sofar.rows, record, n, now)
      pure val row = if (sofar.rows.keys().contains(n)) { ...sofar.rows.get(n), since: visit }
        else newPrivate(visit, line)
      { rows: sofar.rows.put(n, row), left: sofar.left.exclude(Set(n)) }
    }).rows
  }

  /// "Did you finish?" Pressing the answer it has takes it back.
  pure def answered(rows: Rows, record: Record, number: int, answer: Finished): Rows =
    rows.put(number, {
      ...rows.get(number),
      finished: if (finishedIn(rows, record, number) == answer) NotAnswered else answer,
      answeredAt: workIn(record, number).reopened,
    })

  /// A line typed in the intention box, in the phase numbered `number`.
  pure def typedIntention(rows: Rows, number: int, line: int): Rows =
    rows.put(number, if (rows.keys().contains(number)) { ...rows.get(number), intention: line }
      else newPrivate(NOT_HERE, line))

  pure def typedNext(rows: Rows, number: int, line: int): Rows =
    rows.put(number, { ...rows.get(number), next: line })
}
