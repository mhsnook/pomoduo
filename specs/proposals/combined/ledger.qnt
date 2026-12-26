/// The ledger on one device, keyed by work number.
///
/// Nothing here is told what changed. `reconciled` is given the clock a device now
/// shows with the number of its work phase, and how long each has run by the room's own
/// last row. It makes the ledger right for them. Doing it again changes nothing.
///
/// Lines are numbers and 0 is an empty line, as in the as-built ledger, and the
/// same things are left out.
module ledger {
  import clock.* from "../../clock"
  import work.* from "./work"

  type Finished = NotAnswered | SaidFinished | SaidStillGoing

  type Pomo = {
    open: bool,
    // how long its work phase had run when this person was first here for it, and
    // how long the room says it has run by now
    from: int,
    ran: int,
    // the minutes this page itself ran it for
    own: int,
    intention: int,
    finished: Finished,
    // For checking only: the intention it was filed with, and the work phases it
    // ran in.
    filed: int,
    phases: Set[int],
  }

  type Ledger = {
    // by work number
    pomos: int -> Pomo,
    // the work phase the intention is for, and so the pomo the card asks about
    at: int,
    intention: int,
    // the line typed under "Next up", for the pomo after
    nextIntention: int,
    // For the variant `TypedLineIsSent` only: the work phase that the line in the
    // intention box was typed in, or 0.
    typedIn: int,
    // For checking only: what the person last pressed for each pomo.
    pressed: int -> Finished,
  }

  pure val emptyLedger: Ledger = 
    { pomos: Map(), at: 1, intention: 0, nextIntention: 0,
      typedIn: 0, pressed: Map() }

  /// A pomo under a minute is dropped when work ends.
  pure val MIN_POMO = 1

  /// The longer of the room's time and the page's own, so that a page which worked on
  /// alone keeps what it ran.
  pure def workedOf(pomo: Pomo): int =
    if (pomo.ran - pomo.from > pomo.own) pomo.ran - pomo.from else pomo.own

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

  /// Every pomo has the time its work phase ran, where the room says. All but this
  /// one are filed, and one under a minute with no answer is dropped.
  pure def filedBut(ledger: Ledger, keep: int, ran: int -> int): Ledger = {
    pure val pomos = ledger.pomos.keys().mapBy(id => {
      pure val had = ledger.pomos.get(id)
      pure val pomo = if (ran.keys().contains(id)) { ...had, ran: ran.get(id) } else had
      if (id == keep or not(pomo.open)) pomo
      else { ...pomo, open: false, filed: pomo.intention }
    })
    { ...ledger, pomos: pomos.keys().filter(id => {
        pure val pomo = pomos.get(id)
        pomo.open or workedOf(pomo) >= MIN_POMO or pomo.finished != NotAnswered
      }).mapBy(id => pomos.get(id)) }
  }

  /// The clock is before the work phase the intention is for. The intention is the
  /// last one work started on. The line it had is on that work phase's pomo, and if
  /// there is none it is the next intention again.
  pure def putBack(ledger: Ledger, work: int): Ledger = {
    pure val last = ledger.pomos.keys().filter(id => id <= work)
      .fold(0, (most, id) => if (id > most) id else most)
    pure val line = if (last != 0) ledger.pomos.get(last).intention else ledger.intention
    {
      ...ledger,
      at: work,
      typedIn: 0,
      intention: line,
      nextIntention:
        if (has(ledger, ledger.at) or ledger.intention == line) ledger.nextIntention
        else ledger.intention,
    }
  }

  /// What the next pomo starts with, which is what the card shows under "Next up":
  /// the line typed there, or none after "Finished", or the same again. It is worked
  /// out from the answer, so an answer writes nothing but itself.
  pure def upcoming(ledger: Ledger): int =
    if (ledger.nextIntention != 0) ledger.nextIntention
    else if (has(ledger, ledger.at) and ledger.pomos.get(ledger.at).finished == SaidFinished) 0
    else ledger.intention

  /// The intention is for this work phase from now on. One that has a pomo already
  /// has its line there, and the next intention stays for the work after it.
  pure def movedOn(ledger: Ledger, work: int): Ledger =
    if (has(ledger, work)) { ...ledger, at: work, intention: ledger.pomos.get(work).intention }
    else { ...ledger, at: work, intention: upcoming(ledger), nextIntention: 0 }

  /// The whole of it: the ledger for this clock. The pomo of the work phase it is in
  /// opens, or opens again with the answers it had. `from` is how long that phase had
  /// run when this person was first here for it.
  pure def reconciled(ledger: Ledger, place: Place, ran: int -> int, from: int): Ledger = {
    pure val work = place.work
    pure val inWork = place.clock.phase == Work
    pure val filed = filedBut(ledger, if (inWork) work else 0, ran)
    pure val placed =
      if (work < filed.at) putBack(filed, work)
      else if (inWork and work > filed.at) movedOn(filed, work)
      else filed
    if (not(inWork)) placed
    else if (has(placed, work))
      withPomo(placed, work, { ...placed.pomos.get(work), open: true })
    else if (place.clock.running) withPomo(placed, work, {
      open: true, from: from, ran: minutesIn(ran, work), own: 0,
      intention: placed.intention, finished: NotAnswered, filed: 0, phases: Set(),
    })
    else placed
  }

  /// "Did you finish?" answered on any closed pomo. Nothing else changes an answer.
  pure def answered(ledger: Ledger, id: int, answer: Finished): Ledger = {
    pure val pomo = ledger.pomos.get(id)
    pure val given = if (pomo.finished == answer) NotAnswered else answer
    { ...withPomo(ledger, id, { ...pomo, finished: given }),
      pressed: ledger.pressed.put(id, given) }
  }
  pure def pressedOn(ledger: Ledger, id: int): Finished =
    if (ledger.pressed.keys().contains(id)) ledger.pressed.get(id) else NotAnswered

  /// A line typed in the intention box, in this work phase.
  pure def typedIntention(ledger: Ledger, line: int): Ledger = {
    ...ledger,
    intention: line,
    typedIn: ledger.at,
    pomos: ledger.pomos.keys().mapBy(id => {
      pure val pomo = ledger.pomos.get(id)
      if (pomo.open) { ...pomo, intention: line } else pomo
    }),
  }

  /// The page runs its clock for a minute.
  pure def ranAMinute(ledger: Ledger): Ledger =
    openIds(ledger).fold(ledger, (so, id) => {
      pure val pomo = so.pomos.get(id)
      withPomo(so, id, { ...pomo, own: pomo.own + 1 })
    })
}
