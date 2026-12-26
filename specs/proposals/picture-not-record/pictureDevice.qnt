/// One device, with the clock it shows kept apart from the row it records from.
module pictureDevice {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"
  import call.* from "../../call"
  import ledger.* from "../../ledger"
  import record.* from "./record"

  type Page = Shut | Connecting | Live

  type Press = { press: int, command: Command }

  /// Mistakes put in on purpose, one at a time, to show that the checks can fail.
  type Mistake =
    | NoMistake
    // A press moves the ledger at once and its row does not, as it is as built.
    | PressIsRecorded
    // The row of this device's own press moves the picture only.
    | OwnRowIsNotRecorded
    // A row is recorded at the time the page hears of it, as it is as built.
    | RowTimeIsIgnored
    // The room is sent the next intention as soon as it is typed.
    | NextIntentionIsSent

  type Device = {
    page: Page,
    // whether its network works, which is also whether its socket is open
    online: bool,

    // the picture: worked out by `picture`, and held only so that the device's own
    // timer is a step
    shown: Clock,
    // presses the room has not answered, oldest first
    pending: List[Press],

    // the record, saved
    held: Heard,
    ledger: Ledger,

    // on their way
    requests: List[Press],
    nothings: Set[int],
    inbox: List[Heard],
    // the intention is not sent yet
    owes: bool,
    half: Half,
    // For checking only: the phase and running the ledger was last told of.
    heard: { phase: Phase, running: bool },
  }

  pure def newDevice(lengths: Lengths, micAllowed: bool): Device = {
    page: Shut, online: true, shown: freshClock(lengths), pending: [],
    held: noRow(lengths), ledger: emptyLedger,
    requests: [], nothings: Set(), inbox: [], owes: false, half: newHalf(micAllowed),
    heard: { phase: Work, running: false },
  }

  // The picture

  pure def applied(clock: Clock, command: Command, votes: Votes): Clock =
    if (takes(clock, command)) apply(clock, command, votes) else clock

  /// The clock with every phase that has run out rolled over.
  pure def rolledOver(clock: Clock, votes: Votes): Clock =
    range(0, 12).foldl(clock, (c, _) => applied(c, simply(Rollover), votes))

  /// The room's latest row, rolled over by the device's own timer, with its own
  /// unanswered presses on top.
  pure def picture(held: Heard, pending: List[Press], votes: Votes): Clock =
    pending.foldl(rolledOver(held.row.clock, votes), (clock, p) =>
      applied(clock, p.command, votes))

  /// Draws the picture again. It is worked out from the record and never the other
  /// way about.
  pure def redrawn(device: Device, votes: Votes): Device = {
    pure val clock = picture(device.held, device.pending, votes)
    { ...device, shown: clock, half: followed(device.half, device.shown, clock) }
  }

  pure def presses(
    device: Device, command: Command, press: int, votes: Votes, mistake: Mistake
  ): Device = {
    pure val made = { press: press, command: command }
    pure val sent = redrawn({ ...device, pending: device.pending.append(made),
      requests: device.requests.append(made) }, votes)
    if (mistake != PressIsRecorded) sent
    else withLedger(sent, afterClockChange(device.ledger, device.shown, sent.shown, command))
  }

  /// A press came to nothing, or nobody knows what it came to.
  pure def settles(device: Device, press: int, votes: Votes): Device =
    redrawn({ ...device, pending: device.pending.select(p => p.press != press) }, votes)

  // The record

  /// The ledger moves, and a new intention is one to tell the room.
  pure def withLedger(device: Device, ledger: Ledger): Device =
    { ...device, ledger: ledger,
      owes: device.owes or ledger.intention != device.ledger.intention }

  pure def ledgerTold(device: Device, clock: Clock): Device =
    { ...device, heard: { phase: clock.phase, running: clock.running } }

  /// A row arrives, whoever caused it. This is the one way the ledger hears of the
  /// clock while the page is up.
  pure def receives(device: Device, newer: Heard, votes: Votes, mistake: Mistake): Device = {
    pure val skipsOwn = mistake == PressIsRecorded or mistake == OwnRowIsNotRecorded
    pure val isOwn = device.pending.select(p => p.press == newer.row.press) != []
    pure val ago = if (mistake == RowTimeIsIgnored) 0 else newer.age
    pure val recorded =
      if (skipsOwn and isOwn) device
      else ledgerTold(
        withLedger(device, recordedAt(device.ledger, device.held, newer, ago)), newer.row.clock)
    settles({ ...recorded, held: newer }, newer.row.press, votes)
  }

  /// The page opens and reaches the room. Its details go out straight away.
  pure def joins(device: Device, newer: Heard, votes: Votes): Device = {
    pure val joined = {
      ...device,
      page: Live, held: newer, pending: [], owes: true,
      ledger: recordedOnJoining(device.ledger, device.held, newer),
      half: newHalf(device.half.micAllowed),
    }
    ledgerTold({ ...joined, shown: picture(newer, [], votes) }, newer.row.clock)
  }

  /// The page opens with no way to reach the room. It shows a clock at the top of
  /// work until it joins, as it does as built. The card goes by the record.
  pure def waits(device: Device): Device = { ...device, page: Connecting }

  /// The page closes. The record is saved. Rows that were waiting for a connection
  /// are not.
  pure def shuts(device: Device): Device = {
    ...device,
    page: Shut, shown: freshClock(device.shown.lengths), pending: [],
    requests: [], nothings: Set(), inbox: [], owes: false,
    half: newHalf(device.half.micAllowed),
  }

  /// The card and the intention box follow the record, not the picture.
  pure def cardShows(device: Device): bool =
    device.held.row.clock.phase == Break and askedPomo(device.ledger) != 0
  pure def intentionShows(device: Device): bool = device.held.row.clock.phase == Work

  pure def quiet(device: Device): bool =
    device.requests == [] and device.nothings == Set() and device.inbox == []

  /// A minute passes, for every clock the device holds.
  pure def deviceAged(device: Device): Device = {
    ...device,
    shown: if (device.page == Live) aged(device.shown) else device.shown,
    held: heardAged(device.held),
    inbox: device.inbox.foldl([], (rows, heard) => rows.append(heardAged(heard))),
    ledger: ledgerAged(device.ledger),
  }
}
