/// One device's view of the session, and what it tells its own page:
/// `src/client/session/connection.ts` and the parts of `SessionPage.tsx` that
/// join the clock to the ledger.
module device {
  import vote.* from "./vote"
  import clock.* from "./clock"
  import session.* from "./session"
  import call.* from "./call"
  import ledger.* from "./ledger"

  /// What the page does when the room's clock differs from the one it shows, and
  /// it was this device's own press that was answered.
  type WayIn =
    // As built: the clock moves and the page is not told.
    | Quietly
    // The proposal: told like anyone else's change, with the command on the row
    // now held.
    | LikeAnyChange
    // The proposal, read more closely: the same when the room answers with a
    // row, but a press that came to nothing is told as its opposite. A jump
    // back is undone by going forward, and anything else by a jump back.
    | LikeAnyChangeOrUndone

  /// A page that opens with no way to reach the room stays connecting.
  type Page = Shut | Connecting | Live

  type Device = {
    page: Page,
    // whether its network works, which is also whether its socket is open
    online: bool,
    shown: Clock,
    held: Row,
    pending: Set[int],
    // this visit's presses, by which it knows its own rows
    own: int -> Command,
    // on their way: presses to the room, answers that nothing came of one, and
    // rows. An answer that holds a row is that row, whichever way it comes.
    requests: List[{ press: int, command: Command }],
    nothings: Set[int],
    inbox: List[Row],
    // the intention is not sent yet
    owes: bool,
    ledger: Ledger,
    half: Half,
    // For checking only: the phase and running the page was last told of.
    heard: { phase: Phase, running: bool },
  }

  pure def newDevice(lengths: Lengths, micAllowed: bool): Device = {
    page: Shut, online: true, shown: freshClock(lengths), held: firstRow(lengths),
    pending: Set(), own: Map(), requests: [], nothings: Set(), inbox: [], owes: false,
    ledger: emptyLedger, half: newHalf(micAllowed),
    heard: { phase: Work, running: false },
  }

  /// The ledger moves, and a new intention is one to tell the room.
  pure def withLedger(device: Device, ledger: Ledger): Device =
    { ...device, ledger: ledger,
      owes: device.owes or ledger.intention != device.ledger.intention }

  pure def shows(device: Device, clock: Clock): Device =
    { ...device, shown: clock, half: followed(device.half, device.shown, clock) }

  /// `change`: the clock moves, and the page is told.
  pure def tells(device: Device, after: Clock, command: Command): Device = {
    pure val ledger = afterClockChange(device.ledger, device.shown, after, command)
    { ...withLedger(shows(device, after), ledger),
      heard: { phase: after.phase, running: after.running } }
  }

  /// `settle`: a press is answered. With none left, the room's clock shows.
  pure def settles(device: Device, press: int, made: bool, way: WayIn): Device = {
    pure val rest = { ...device, pending: device.pending.exclude(Set(press)) }
    pure val held = rest.held.clock
    pure val same = held.phase == rest.shown.phase and held.running == rest.shown.running
    if (rest.pending != Set()) rest
    else if (way == Quietly or same) shows(rest, held)
    else if (way == LikeAnyChangeOrUndone and not(made))
      tells(rest, held, nudge(if (jumpsBack(device.own.get(press))) 1 else -1))
    else tells(rest, held, rest.held.command)
  }

  /// `receive`: a row, from the socket or as the answer to this device's press.
  pure def receives(device: Device, row: Row, way: WayIn): Device = {
    pure val holding = { ...device, held: row }
    if (row.revision <= device.held.revision) device
    else if (device.own.keys().contains(row.press)) settles(holding, row.press, true, way)
    else if (row.command.does == Rollover and device.shown.phase == row.clock.phase
      and device.shown.running and device.shown.left == row.clock.left) shows(holding, row.clock)
    else tells(holding, row.clock, row.command)
  }

  pure def presses(device: Device, command: Command, press: int, votes: Votes): Device = {
    pure val sent = {
      ...device,
      own: device.own.put(press, command),
      pending: device.pending.union(Set(press)),
      requests: device.requests.append({ press: press, command: command }),
    }
    if (takes(device.shown, command)) tells(sent, apply(device.shown, command, votes), command)
    else sent
  }

  /// The device's own timer reaches the end before the room says so.
  pure def rollsOver(device: Device, votes: Votes): Device =
    tells(device, apply(device.shown, simply(Rollover), votes), simply(Rollover))

  /// The page opens and reaches the room. Its details go out straight away.
  pure def joins(device: Device, row: Row): Device = {
    pure val ledger = afterJoin(device.ledger, row.clock, row.ago)
    {
      ...device,
      page: Live, shown: row.clock, held: row, ledger: ledger, owes: true,
      half: newHalf(device.half.micAllowed),
      heard: { phase: row.clock.phase, running: row.clock.running },
    }
  }

  /// The page opens with no way to reach the room. It shows a clock at the top of
  /// work until it joins.
  pure def waits(device: Device): Device =
    { ...device, page: Connecting, shown: freshClock(device.shown.lengths) }

  /// The page closes. What is saved stays, and the pomo goes on running.
  pure def shuts(device: Device): Device = {
    ...device,
    page: Shut, shown: freshClock(device.shown.lengths), held: firstRow(device.shown.lengths),
    pending: Set(), own: Map(), requests: [], nothings: Set(), inbox: [], owes: false,
    half: newHalf(device.half.micAllowed),
    heard: { phase: Work, running: false },
  }

  pure def cardShows(device: Device): bool =
    device.shown.phase == Break and askedPomo(device.ledger) != 0

  /// Nothing is on its way to or from the device.
  pure def quiet(device: Device): bool =
    device.requests == [] and device.nothings == Set() and device.inbox == []

  /// A minute passes, for every clock the device holds.
  pure def deviceAged(device: Device): Device = {
    ...device,
    shown: if (device.page == Live) aged(device.shown) else device.shown,
    held: if (device.page == Live) rowAged(device.held) else device.held,
    inbox: device.inbox.foldl([], (rows, row) => rows.append(rowAged(row))),
    ledger: ledgerAged(device.ledger),
  }
}
