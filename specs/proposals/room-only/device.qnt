/// One device under `room-only`. It holds the last row it was sent, shows that
/// row's clock, and tells its page of every row by the one path, `receives`.
module roomOnlyDevice {
  import clock.* from "../../clock"
  import session.* from "../../session"
  import call.* from "../../call"
  import ledger.* from "../../ledger"

  type Page = Shut | Connecting | Live

  type Device = {
    page: Page,
    online: bool,
    // the last row that arrived; its clock is what shows
    row: Row,
    // on their way: presses to the room, and rows
    requests: List[{ press: int, command: Command }],
    inbox: List[Row],
    // the intention is not sent yet
    owes: bool,
    ledger: Ledger,
    half: Half,
    // For checking only: the phase and running the page was last told of.
    heard: { phase: Phase, running: bool },
  }

  pure def newDevice(lengths: Lengths, micAllowed: bool): Device = {
    page: Shut, online: true, row: firstRow(lengths), requests: [], inbox: [], owes: false,
    ledger: emptyLedger, half: newHalf(micAllowed),
    heard: { phase: Work, running: false },
  }

  pure def shownBy(device: Device): Clock = device.row.clock

  /// The device's own timer has reached the end, and the room's row has not come.
  /// The page shows 0:00 in the same phase, and the page and the ledger are told
  /// nothing.
  pure def waitsAtTheEnd(device: Device): bool = isDue(shownBy(device))

  /// The ledger moves, and a new intention is one to tell the room.
  pure def withLedger(device: Device, ledger: Ledger): Device =
    { ...device, ledger: ledger,
      owes: device.owes or ledger.intention != device.ledger.intention }

  /// A row arrives, whoever pressed.
  pure def receives(device: Device, row: Row): Device = {
    pure val before = shownBy(device)
    pure val ledger = afterClockChange(device.ledger, before, row.clock, row.command)
    { ...withLedger(device, ledger),
      row: row,
      half: followed(device.half, before, row.clock),
      heard: { phase: row.clock.phase, running: row.clock.running } }
  }

  /// A press goes to the room, and nothing here changes.
  pure def presses(device: Device, command: Command, press: int): Device =
    { ...device, requests: device.requests.append({ press: press, command: command }) }

  /// The page opens and reaches the room. Its details go out straight away.
  pure def joins(device: Device, row: Row): Device = {
    ...device,
    page: Live, row: row, owes: true,
    ledger: afterJoin(device.ledger, row.clock, row.ago),
    half: newHalf(device.half.micAllowed),
    heard: { phase: row.clock.phase, running: row.clock.running },
  }

  /// The page opens with no way to reach the room, and shows a clock at the top of
  /// work until it joins.
  pure def waits(device: Device): Device = { ...device, page: Connecting }

  /// The page closes. What is saved stays, and the pomo goes on running.
  pure def shuts(device: Device): Device = {
    ...newDevice(shownBy(device).lengths, device.half.micAllowed),
    online: device.online, ledger: device.ledger,
  }

  pure def cardShows(device: Device): bool =
    shownBy(device).phase == Break and askedPomo(device.ledger) != 0

  /// Nothing is on its way to or from the device.
  pure def quiet(device: Device): bool = device.requests == [] and device.inbox == []

  /// A minute passes, for every clock the device holds.
  pure def deviceAged(device: Device): Device = {
    ...device,
    row: if (device.page == Live) rowAged(device.row) else device.row,
    inbox: device.inbox.foldl([], (rows, row) => rows.append(rowAged(row))),
    ledger: ledgerAged(device.ledger),
  }
}
