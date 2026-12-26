/// One device's view of the session. Whatever changes the clock it shows goes
/// through `shows`, which reconciles the ledger with it.
module device {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"
  import call.* from "../../call"
  import work.* from "./work"
  import ledger.* from "./ledger"

  /// Mistakes put in on purpose, one at a time, to show that each check can fail.
  type Fault =
    | NoFault
    // The numbering is one of the wrong ones.
    | WrongNumbering(Numbering)
    // The clock goes to the room's version and the ledger is left as it was.
    | AnswerSkipsTheLedger
    // Rule 2: a jump back into work clears the answers of its pomo, as built.
    | ReopeningClearsAnswers
    // Rule 3: the page opens with no row saved, as built.
    | RowIsNotSaved
    // Rule 4: the device's own intention is sent whenever it changes, as built.
    | IntentionIsSentAtOnce
    // Not a mistake, and not in the proposal: a row older than the one held still
    // answers its press.
    | LateRowAnswersToo
    // A card left alone until work starts answers itself "Still going".
    | CardAnswersItself
    // A card left alone until work starts takes its pomo with it.
    | IgnoredPomoIsLost
    // A new intention is written on pomos already filed.
    | IntentionReachesFiledPomos

  pure def numberingOf(fault: Fault): Numbering = match fault {
    | WrongNumbering(numbering) => numbering
    | _ => Numbered
  }

  /// A page that opens with no way to reach the room stays connecting.
  type Page = Shut | Connecting | Live

  type Device = {
    page: Page,
    // whether its network works, which is also whether its socket is open
    online: bool,
    shown: Clock,
    // the number of the work phase it shows, or shows the break after
    work: int,
    // the work phase the clock was in when the page opened, and how long it had run
    opened: { work: int, ran: int },
    // the room's last row, saved with the ledger
    held: NumberedRow,
    pending: Set[int],
    // this visit's presses, by which it knows its own rows
    own: Set[int],
    // on their way: presses to the room, answers that nothing came of one, and
    // rows. An answer that holds a row is that row, whichever way it comes.
    requests: List[{ press: int, command: Command }],
    nothings: Set[int],
    inbox: List[NumberedRow],
    // the last intention it sent, saved with the ledger, and whether it has joined
    // and sent nothing since
    told: int,
    owes: bool,
    ledger: Ledger,
    half: Half,
  }

  pure def newDevice(lengths: Lengths, micAllowed: bool): Device = {
    page: Shut, online: true, shown: freshClock(lengths), work: 1,
    opened: { work: 1, ran: 0 },
    held: { row: firstRow(lengths), work: 1, ran: Map(1 -> 0) },
    pending: Set(), own: Set(), requests: [], nothings: Set(), inbox: [], told: 0, owes: false,
    ledger: emptyLedger, half: newHalf(micAllowed),
  }

  /// The intention to tell the room: the one on the pomo of the work that the room's
  /// own last row shows running, and with none running the last one told. It never
  /// reads what the device predicts.
  pure def sends(device: Device, fault: Fault): int = {
    pure val ledger = device.ledger
    pure val clock = device.held.row.clock
    pure val work = device.held.work
    if (fault == IntentionIsSentAtOnce) ledger.intention
    else if (clock.phase == Work and clock.running and has(ledger, work))
      ledger.pomos.get(work).intention
    else device.told
  }

  pure def placeShown(device: Device): Place = { clock: device.shown, work: device.work }

  /// The clock is what the page shows, predictions and all. The time is by the room's
  /// own last row, and never a prediction.
  pure def ledgerFor(device: Device, place: Place): Ledger =
    reconciled(device.ledger, place, device.held.ran,
      if (device.opened.work == place.work) device.opened.ran else 0)

  /// The clock shows this, whatever it showed before and whoever changed it.
  pure def shows(device: Device, place: Place): Device = {
    ...device, shown: place.clock, work: place.work,
    half: followed(device.half, device.shown, place.clock),
    ledger: ledgerFor(device, place),
  }

  /// The page opens on this clock, with this row. The clock can have gone on from the
  /// row into a later work phase, by itself.
  pure def opensOn(device: Device, place: Place, held: NumberedRow): Device = {
    pure val ran =
      if (place.work == held.work) minutesIn(held.ran, held.work)
      else if (place.clock.phase == Work) elapsed(place.clock)
      else place.clock.lengths.work
    shows({ ...device, shown: place.clock, held: held,
      opened: { work: place.work, ran: ran } }, place)
  }

  /// The command applied here, before the room has answered.
  pure def predicts(device: Device, command: Command, votes: Votes): Device =
    shows(device, placeAfter(placeShown(device), command, votes))

  /// A press is answered. With none left, the room's clock shows.
  pure def settles(device: Device, press: int, fault: Fault): Device = {
    pure val rest = { ...device, pending: device.pending.exclude(Set(press)) }
    pure val shown =
      shows(rest, if (rest.pending == Set()) placeOf(rest.held) else placeShown(rest))
    if (fault == AnswerSkipsTheLedger) { ...shown, ledger: rest.ledger } else shown
  }

  /// A row, from the socket or as the answer to this device's press.
  pure def receives(device: Device, held: NumberedRow, fault: Fault): Device = {
    pure val holding = { ...device, held: held }
    if (held.row.revision <= device.held.row.revision)
      if (fault == LateRowAnswersToo) settles(device, held.row.press, fault) else device
    else if (device.own.contains(held.row.press)) settles(holding, held.row.press, fault)
    else shows(holding, placeOf(held))
  }

  pure def presses(device: Device, command: Command, press: int, votes: Votes): Device = {
    pure val sent = {
      ...device,
      own: device.own.union(Set(press)),
      pending: device.pending.union(Set(press)),
      requests: device.requests.append({ press: press, command: command }),
    }
    if (takes(device.shown, command)) predicts(sent, command, votes) else sent
  }

  /// The device's own timer reaches the end before the room says so.
  pure def rollsOver(device: Device, votes: Votes): Device =
    predicts(device, simply(Rollover), votes)

  /// The page opens and reaches the room. Its details go out straight away. For a
  /// work phase that the room has no time for any more, the saved row gives one: up to
  /// now or to its end, whichever is first.
  pure def joins(device: Device, held: NumberedRow): Device = {
    ...opensOn(device, placeOf(held), { ...held, ran: merged(device.held.ran, held.ran) }),
    page: Live, owes: true, half: newHalf(device.half.micAllowed),
  }

  /// The page opens with no way to reach the room. It shows the saved row.
  pure def waits(device: Device, votes: Votes, fault: Fault): Device =
    if (fault == RowIsNotSaved)
      { ...device, page: Connecting, shown: freshClock(device.shown.lengths),
        work: device.ledger.at }
    else { ...opensOn(device, caughtUp(placeOf(device.held), votes), device.held), page: Connecting }

  /// The page closes. The ledger, the row and the intention last sent stay, and the pomo goes on running.
  pure def shuts(device: Device): Device = {
    ...newDevice(device.shown.lengths, device.half.micAllowed),
    online: device.online, ledger: device.ledger, held: device.held, told: device.told,
  }

  pure def cardShows(device: Device): bool =
    device.shown.phase == Break and askedPomo(device.ledger) != 0

  /// Nothing is on its way to or from the device.
  pure def quiet(device: Device): bool =
    device.requests == [] and device.nothings == Set() and device.inbox == []

  pure def heldAged(held: NumberedRow): NumberedRow = {
    row: rowAged(held.row), work: held.work,
    ran: minutesAged(held.row.clock, held.work, held.ran),
  }

  /// A minute passes, for every clock the device holds.
  pure def deviceAged(device: Device): Device = {
    pure val later = {
      ...device,
      held: heldAged(device.held),
      inbox: device.inbox.foldl([], (rows, held) => rows.append(heldAged(held))),
    }
    if (device.page == Shut) later
    else {
      pure val now = { ...later, shown: aged(device.shown),
        ledger: if (device.shown.running) ranAMinute(device.ledger) else device.ledger }
      { ...now, ledger: ledgerFor(now, placeShown(now)) }
    }
  }

  /// The device after a step, with one of the mistakes about filed pomos made.
  pure def spoiled(before: Device, after: Device, fault: Fault): Device = {
    pure val ledger = after.ledger
    pure val was = before.ledger
    pure val ignored = Set(was.at).filter(id => ledger.at > id and isClosed(ledger, id)
      and ledger.pomos.get(id).finished == NotAnswered)
    if (fault == CardAnswersItself)
      ignored.fold(after, (device, id) => { ...device, ledger:
        withPomo(ledger, id, { ...ledger.pomos.get(id), finished: SaidStillGoing }) })
    else if (fault == ReopeningClearsAnswers)
      openIds(ledger).filter(id => isClosed(was, id)).fold(after, (device, id) =>
        { ...device, ledger:
          withPomo(ledger, id, { ...ledger.pomos.get(id), finished: NotAnswered }) })
    else if (fault == IgnoredPomoIsLost)
      ignored.fold(after, (device, id) => { ...device, ledger: without(ledger, id) })
    else if (fault == IntentionReachesFiledPomos and ledger.intention != was.intention)
      { ...after, ledger: { ...ledger, pomos: ledger.pomos.keys().mapBy(id =>
        { ...ledger.pomos.get(id), intention: ledger.intention }) } }
    else after
  }
}
