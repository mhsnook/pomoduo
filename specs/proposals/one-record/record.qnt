/// The room's record: every row a session holds, and the one function that
/// changes them. The room writes them. A device reads the last ones it was sent,
/// at the time it is now, through the same functions.
///
/// Picks are left out, so a break is decided by who is here.
module record {
  import vote.* from "../../vote"
  import clock.* from "../../clock"

  /// One work phase: when it first ran, how many minutes it has run, and how many
  /// it had run when each member was first here for it, written once.
  type WorkRow = { began: int, ran: int, since: str -> int }

  type Rows = {
    // goes up with every write, so that a late message is known to be old
    revision: int,
    now: int,
    clock: Clock,
    // the work phase the clock is in, or the one before the break it is in
    work: int,
    works: int -> WorkRow,
    // the members: who is connected, their intentions, and the last press of each
    // that the room has answered
    here: Set[str],
    lines: str -> int,
    heard: str -> int,
  }

  pure val MIN_POMO = 1

  pure def newRows(members: Set[str], lengths: Lengths): Rows = {
    revision: 0, now: 0, clock: freshClock(lengths), work: 1, works: Map(),
    here: members, lines: members.mapBy(_ => 0), heard: members.mapBy(_ => 0),
  }

  pure def workRuns(rows: Rows): bool = rows.clock.phase == Work and rows.clock.running

  /// What anyone else is shown of a member's intention: nothing unless work runs.
  pure def lineSeen(rows: Rows, id: str): int = if (workRuns(rows)) rows.lines.get(id) else 0

  /// While work runs it has a row, with everyone here in it.
  pure def noted(rows: Rows): Rows =
    if (not(workRuns(rows))) rows
    else {
      pure val row =
        if (rows.works.keys().contains(rows.work)) rows.works.get(rows.work)
        else { began: rows.now, ran: 0, since: Map() }
      { ...rows, works: rows.works.put(rows.work, { ...row, since:
        row.since.keys().union(rows.here).mapBy(id =>
          if (row.since.keys().contains(id)) row.since.get(id) else row.ran) }) }
    }

  /// The break after work n has the number n too. So forward into work adds one, a
  /// jump back into work keeps the number, and a jump back out of work takes one
  /// away.
  pure def numberAfter(rows: Rows, after: Clock, command: Command): int =
    if (rows.clock.phase == Break and after.phase == Work and not(jumpsBack(command)))
      rows.work + 1
    else if (rows.clock.phase == Work and after.phase == Break and jumpsBack(command))
      rows.work - 1
    else rows.work

  /// One clock change, and what follows from it.
  pure def changed(rows: Rows, command: Command): Rows =
    if (not(takes(rows.clock, command))) rows
    else {
      pure val votes = { here: rows.here.size(), dance: 0, yap: 0 }
      pure val after = apply(rows.clock, command, votes)
      noted({ ...rows, clock: after, work: numberAfter(rows, after, command) })
    }

  /// The session ends. Its work rows stay. The next session's numbers start above
  /// any this one used: in the app the key would be the session's own number and
  /// the work number, which are one number here.
  pure def ended(rows: Rows): Rows = {
    ...rows,
    clock: freshClock(rows.clock.lengths),
    work: (rows.work / 100 + 1) * 100 + 1,
    lines: rows.lines.keys().mapBy(_ => 0),
  }

  /// A phase that has run out is over, whether or not the room has said so yet.
  pure def rolledOver(rows: Rows): Rows = changed(rows, simply(Rollover))

  pure def aMinuteOn(rows: Rows): Rows = {
    pure val from = rolledOver(rows)
    {
      ...from,
      now: from.now + 1,
      clock: aged(from.clock),
      works: if (not(workRuns(from))) from.works
        else from.works.setBy(from.work, row => { ...row, ran: row.ran + 1 }),
    }
  }

  /// Rows written `ago` minutes ago, read now.
  pure def readAfter(rows: Rows, ago: int): Rows =
    rolledOver(range(0, ago).foldl(rows, (so, _) => aMinuteOn(so)))
}
