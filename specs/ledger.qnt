/// The ledger on one device: `src/client/lib/ledger.ts`.
///
/// A line someone types is a number, new each time, and 0 is an empty line. Two
/// lines are the same exactly when their numbers are.
///
/// Left out: "Stayed on task?", which is saved and cleared beside "Did you
/// finish?" and moves nothing else; the note and the edit dialog's times; the
/// work day and the 4am question.
module ledger {
  import clock.* from "./clock"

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
    pomos: int -> Pomo,
    // the id the next pomo takes; ids stand in for the order of the list
    nextId: int,
    intention: int,
    // the pomo being asked about, and the last one a break asked about; 0 is none
    asking: int,
    lastAsked: int,
    nextIntention: int,
  }

  pure val emptyLedger: Ledger =
    { pomos: Map(), nextId: 1, intention: 0, asking: 0, lastAsked: 0, nextIntention: 0 }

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
  pure def hasOpen(ledger: Ledger): bool = openIds(ledger).size() > 0
  /// The last open pomo. There is only ever one, except by a fault.
  pure def openId(ledger: Ledger): int =
    openIds(ledger).fold(0, (last, id) => if (id > last) id else last)

  pure def isClosed(ledger: Ledger, id: int): bool =
    ledger.pomos.keys().contains(id) and not(ledger.pomos.get(id).open)
  /// The pomo the card asks about, or 0 when it has none to show.
  pure def askedPomo(ledger: Ledger): int =
    if (isClosed(ledger, ledger.asking)) ledger.asking else 0

  pure def withPomo(ledger: Ledger, id: int, pomo: Pomo): Ledger =
    { ...ledger, pomos: ledger.pomos.put(id, pomo) }
  pure def without(ledger: Ledger, id: int): Ledger =
    { ...ledger, pomos: ledger.pomos.keys().exclude(Set(id)).mapBy(k => ledger.pomos.get(k)) }

  pure def opened(ledger: Ledger): Ledger =
    { ...withPomo(ledger, ledger.nextId, newPomo(ledger.intention)), nextId: ledger.nextId + 1 }

  pure def leaveWork(ledger: Ledger, jumpedBack: bool): Ledger = {
    pure val id = openId(ledger)
    if (id != 0 and workedOf(ledger.pomos.get(id)) >= MIN_POMO)
      { ...withPomo(ledger, id, closedAt(ledger.pomos.get(id), 0)), asking: id }
    else {
      pure val rest = if (id != 0) without(ledger, id) else ledger
      if (not(jumpedBack)) { ...rest, asking: 0 }
      else {
        ...rest,
        asking: if (isClosed(rest, ledger.lastAsked)) ledger.lastAsked else 0,
        nextIntention: ledger.intention,
      }
    }
  }

  pure def startNextWork(ledger: Ledger): Ledger = {
    pure val moved = {
      ...ledger,
      asking: 0,
      lastAsked: if (ledger.asking != 0) ledger.asking else ledger.lastAsked,
      nextIntention: 0,
    }
    if (ledger.asking == 0) moved
    else {
      pure val finished = ledger.pomos.keys().contains(ledger.asking)
        and ledger.pomos.get(ledger.asking).finished == SaidFinished
      { ...moved, intention:
          if (ledger.nextIntention != 0) ledger.nextIntention
          else if (finished) 0
          else ledger.intention }
    }
  }

  pure def returnToWork(ledger: Ledger): Ledger = {
    pure val id = askedPomo(ledger)
    if (id == 0 or hasOpen(ledger)) { ...ledger, asking: 0 }
    else {
      pure val asked = ledger.pomos.get(id)
      {
        ...withPomo(ledger, id,
          { ...asked, open: true, finished: NotAnswered, pressed: NotAnswered }),
        asking: 0,
        intention: asked.intention,
        nextIntention:
          if (ledger.nextIntention == asked.intention) 0 else ledger.nextIntention,
      }
    }
  }

  /// What one change of the clock does to the ledger, whoever made it.
  pure def afterClockChange(
    ledger: Ledger, before: Clock, after: Clock, command: Command
  ): Ledger = {
    pure val back = jumpsBack(command)
    pure val moved =
      if (before.phase == Work and after.phase == Break) leaveWork(ledger, back)
      else if (before.phase == Break and after.phase == Work)
        if (back) returnToWork(ledger) else startNextWork(ledger)
      else ledger
    pure val id = openId(moved)
    if (after.phase == Break) moved
    else if (id != 0 and after.running and not(before.phase == Work and before.running))
      withPomo(moved, id, resumed(moved.pomos.get(id)))
    else if (id != 0 and not(after.running) and before.running)
      withPomo(moved, id, pausedAt(moved.pomos.get(id), 0))
    else if (id != 0 or not(after.running)) moved
    else opened(moved)
  }

  /// Catches the ledger up with the clock this device just joined. `changedAgo`
  /// is how long ago a stopped clock stopped.
  pure def afterJoin(ledger: Ledger, clock: Clock, changedAgo: int): Ledger = {
    pure val inWork = clock.phase == Work and not(isFresh(clock))
    pure val carried = if (inWork) openId(ledger) else 0
    pure val abandoned = openIds(ledger).exclude(Set(carried))
    pure val closed = {
      ...ledger,
      pomos: ledger.pomos.keys().mapBy(id => {
        pure val pomo = ledger.pomos.get(id)
        // at the earlier of now and its full length
        pure val over = pomo.age - clock.lengths.work
        if (abandoned.contains(id)) closedAt(pomo, if (over > 0) over else 0) else pomo
      }),
    }
    pure val told =
      if (abandoned != Set()) { ...closed, asking: 0, lastAsked: 0 } else closed
    pure val moved = if (clock.phase == Work and told.asking != 0) startNextWork(told) else told
    pure val id = openId(moved)
    if (id != 0)
      withPomo(moved, id,
        if (clock.running) resumed(moved.pomos.get(id))
        else pausedAt(moved.pomos.get(id), changedAgo))
    else if (clock.phase == Work and clock.running) opened(moved)
    else moved
  }

  pure def nextIntentionAfter(pomo: Pomo, nextIntention: int): int =
    if (pomo.finished == SaidStillGoing and nextIntention == 0) pomo.intention
    else if (pomo.finished == SaidFinished and nextIntention == pomo.intention) 0
    else nextIntention

  /// "Did you finish?" answered on any closed pomo, from the card or from the
  /// ledger. Pressing the answer it has takes it back. Only the pomo being asked
  /// about moves the next intention.
  pure def answered(ledger: Ledger, id: int, answer: Finished): Ledger = {
    pure val pomo = ledger.pomos.get(id)
    pure val given = if (pomo.finished == answer) NotAnswered else answer
    pure val now = { ...pomo, finished: given, pressed: given }
    { ...withPomo(ledger, id, now), nextIntention:
        if (id == ledger.asking) nextIntentionAfter(now, ledger.nextIntention)
        else ledger.nextIntention }
  }

  pure def typedIntention(ledger: Ledger, line: int): Ledger = {
    ...ledger,
    intention: line,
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
