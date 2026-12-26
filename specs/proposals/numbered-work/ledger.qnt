/// The ledger on one device, keyed by work number.
///
/// Nothing here is told what changed. `reconciled` is given the clock and the
/// work number a device now shows, and makes the ledger right for them. Doing it
/// again changes nothing.
///
/// Lines are numbers and 0 is an empty line, as in the as-built ledger, and the
/// same things are left out.
module ledger {
  import clock.* from "../../clock"

  type Finished = NotAnswered | SaidFinished | SaidStillGoing

  type Pomo = {
    open: bool,
    // the time banked before it last started running
    banked: int,
    // whether it is running, and for how long since it last started
    going: bool,
    since: int,
    // how long ago it opened, while it is open
    age: int,
    intention: int,
    finished: Finished,
    // For checking only: what the person last pressed since the pomo was last
    // open, what it had when it was filed, and the work phases it ran in.
    pressed: Finished,
    filed: { worked: int, intention: int },
    phases: Set[int],
  }

  type Ledger = {
    // by work number
    pomos: int -> Pomo,
    // the work phase the intention is for, and so the pomo the card asks about
    at: int,
    intention: int,
    nextIntention: int,
  }

  /// Whether the device has been watching, or is catching up with a clock that
  /// stopped, if it is stopped, so long ago.
  type Seen = AsItHappens | CatchingUp(int)

  pure val emptyLedger: Ledger = { pomos: Map(), at: 1, intention: 0, nextIntention: 0 }

  /// A pomo under a minute is dropped when work ends.
  pure val MIN_POMO = 1

  pure def workedOf(pomo: Pomo): int = pomo.banked + (if (pomo.going) pomo.since else 0)

  pure def newPomo(intention: int): Pomo = {
    open: true, banked: 0, going: true, since: 0, age: 0, intention: intention,
    finished: NotAnswered, pressed: NotAnswered,
    filed: { worked: 0, intention: 0 }, phases: Set(),
  }

  pure def resumed(pomo: Pomo): Pomo =
    if (pomo.going) pomo else { ...pomo, going: true, since: 0 }

  /// Stops the pomo as of `ago` ticks ago.
  pure def pausedAt(pomo: Pomo, ago: int): Pomo =
    if (not(pomo.going)) pomo
    else {
      pure val ran = if (pomo.since > ago) pomo.since - ago else 0
      { ...pomo, banked: pomo.banked + ran, going: false, since: 0 }
    }

  pure def closedAt(pomo: Pomo, ago: int): Pomo = {
    pure val stopped = pausedAt(pomo, ago)
    { ...stopped, open: false, age: 0,
      filed: { worked: stopped.banked, intention: stopped.intention } }
  }

  pure def openIds(ledger: Ledger): Set[int] =
    ledger.pomos.keys().filter(id => ledger.pomos.get(id).open)
  pure def has(ledger: Ledger, id: int): bool = ledger.pomos.keys().contains(id)
  pure def isClosed(ledger: Ledger, id: int): bool =
    has(ledger, id) and not(ledger.pomos.get(id).open)
  /// The pomo the card asks about, or 0 when it has none to show.
  pure def askedPomo(ledger: Ledger): int = if (isClosed(ledger, ledger.at)) ledger.at else 0

  pure def withPomo(ledger: Ledger, id: int, pomo: Pomo): Ledger =
    { ...ledger, pomos: ledger.pomos.put(id, pomo) }
  pure def without(ledger: Ledger, id: int): Ledger =
    { ...ledger, pomos: ledger.pomos.keys().exclude(Set(id)).mapBy(k => ledger.pomos.get(k)) }

  /// Files every open pomo but this one, and drops one under a minute. A device
  /// catching up closes it at the earlier of now and its full length.
  pure def closedBut(ledger: Ledger, keep: int, lengths: Lengths, seen: Seen): Ledger =
    openIds(ledger).exclude(Set(keep)).fold(ledger, (rest, id) => {
      pure val pomo = rest.pomos.get(id)
      pure val over = match seen {
        | AsItHappens => 0
        | CatchingUp(_) => if (pomo.age > lengths.work) pomo.age - lengths.work else 0
      }
      pure val closed = closedAt(pomo, over)
      if (closed.banked >= MIN_POMO) withPomo(rest, id, closed) else without(rest, id)
    })

  /// The clock is before the work phase the intention is for. The intention is the
  /// last one work started on. The line it had is on that work phase's pomo, and if
  /// there is none it is the next intention again.
  pure def putBack(ledger: Ledger, work: int): Ledger = {
    pure val last = ledger.pomos.keys().filter(id => id <= work)
      .fold(0, (most, id) => if (id > most) id else most)
    {
      ...ledger,
      at: work,
      intention: if (last != 0) ledger.pomos.get(last).intention else ledger.intention,
      nextIntention: if (has(ledger, ledger.at)) ledger.nextIntention else ledger.intention,
    }
  }

  /// The intention is for this work phase from now on. One that has a pomo already
  /// has its line there, and the next intention stays for the work after it.
  pure def movedOn(ledger: Ledger, work: int): Ledger = {
    pure val finished = has(ledger, ledger.at)
      and ledger.pomos.get(ledger.at).finished == SaidFinished
    {
      ...ledger,
      at: work,
      intention:
        if (has(ledger, work)) ledger.pomos.get(work).intention
        else if (ledger.nextIntention != 0) ledger.nextIntention
        else if (finished) 0
        else ledger.intention,
      nextIntention: if (has(ledger, work)) ledger.nextIntention else 0,
    }
  }

  /// Work is on, or was and is stopped. Its pomo opens, or opens again.
  pure def takenUp(ledger: Ledger, work: int, running: bool, seen: Seen): Ledger = {
    pure val stopped = match seen { | AsItHappens => 0 | CatchingUp(ago) => ago }
    if (not(has(ledger, work)))
      if (running) withPomo(ledger, work, newPomo(ledger.intention)) else ledger
    else {
      pure val pomo = ledger.pomos.get(work)
      pure val open =
        if (pomo.open) pomo
        else { ...pomo, open: true, finished: NotAnswered, pressed: NotAnswered,
          intention: ledger.intention }
      {
        ...withPomo(ledger, work, if (running) resumed(open) else pausedAt(open, stopped)),
        nextIntention:
          if (not(pomo.open) and ledger.nextIntention == ledger.intention) 0
          else ledger.nextIntention,
      }
    }
  }

  /// The whole of it: the ledger for this clock in this work phase, or in the
  /// break after it. The intention moves on once work runs, so a next intention
  /// waits while work is up and has not started. `eager` is a mistake, for the
  /// tests: the intention does not wait.
  pure def reconciled(
    ledger: Ledger, clock: Clock, work: int, seen: Seen, eager: bool
  ): Ledger = {
    pure val inWork = clock.phase == Work
    pure val closed = closedBut(ledger, if (inWork) work else 0, clock.lengths, seen)
    pure val placed = if (work < closed.at) putBack(closed, work) else closed
    if (not(inWork)) placed
    else {
      pure val moved =
        if (work > placed.at and (clock.running or eager)) movedOn(placed, work) else placed
      if (moved.at == work) takenUp(moved, work, clock.running, seen) else moved
    }
  }

  pure def nextIntentionAfter(pomo: Pomo, nextIntention: int): int =
    if (pomo.finished == SaidStillGoing and nextIntention == 0) pomo.intention
    else if (pomo.finished == SaidFinished and nextIntention == pomo.intention) 0
    else nextIntention

  /// "Did you finish?" answered on any closed pomo, as built.
  pure def answered(ledger: Ledger, id: int, answer: Finished): Ledger = {
    pure val pomo = ledger.pomos.get(id)
    pure val given = if (pomo.finished == answer) NotAnswered else answer
    pure val now = { ...pomo, finished: given, pressed: given }
    { ...withPomo(ledger, id, now), nextIntention:
        if (id == ledger.at) nextIntentionAfter(now, ledger.nextIntention)
        else ledger.nextIntention }
  }

  /// A line typed in the intention box, in this work phase. It takes the place of
  /// a next intention that was waiting for the work to start.
  pure def typedIntention(ledger: Ledger, line: int, work: int): Ledger = {
    ...ledger,
    at: work,
    intention: line,
    nextIntention: if (work != ledger.at) 0 else ledger.nextIntention,
    pomos: ledger.pomos.keys().mapBy(id => {
      pure val pomo = ledger.pomos.get(id)
      if (pomo.open) { ...pomo, intention: line } else pomo
    }),
  }

  /// A minute passes, by the device's own time. It passes with the page closed too.
  pure def ledgerAged(ledger: Ledger): Ledger = {
    ...ledger,
    pomos: ledger.pomos.keys().mapBy(id => {
      pure val pomo = ledger.pomos.get(id)
      if (not(pomo.open)) pomo
      else { ...pomo, age: pomo.age + 1, since: if (pomo.going) pomo.since + 1 else 0 }
    }),
  }
}
