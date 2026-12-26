/// One device. `held` is the last the room said, with every work phase the device
/// has ever been told of, and is saved. `shown` is `held`, with this device's
/// unanswered presses on top, and is never saved. The ledger reads `held`; the clock
/// and the card read `shown`.
module device {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"
  import call.* from "../../call"
  import record.* from "./record"
  import pomos.* from "./pomos"

  /// A page that opens with no way to reach the room stays connecting.
  type Page = Shut | Connecting | Live

  type View = { clock: Clock, record: Record }
  /// What the room sends: a clock row, with the current number and the work rows that
  /// the same change wrote. A page that joins is sent every work row the room has.
  type Told = { row: Row, record: Record }

  type Device = {
    page: Page,
    online: bool,
    // when the page joined the room
    visit: int,
    shown: View,
    held: Told,
    pending: Set[int],
    own: Set[int],
    requests: List[{ press: int, command: Command }],
    nothings: Set[int],
    inbox: List[Told],
    // the intention is not sent yet
    owes: bool,
    rows: Rows,
    half: Half,
  }

  pure def newDevice(lengths: Lengths, micAllowed: bool): Device = {
    page: Shut, online: true, visit: 0,
    shown: { clock: freshClock(lengths), record: firstRecord },
    held: { row: firstRow(lengths), record: firstRecord },
    pending: Set(), own: Set(), requests: [], nothings: Set(), inbox: [], owes: false,
    rows: Map(), half: newHalf(micAllowed),
  }

  /// The intention the room may hear: that of the last phase the person has a row
  /// for, up to the one the room is in. A phase has a row once it has run, or once a
  /// line is typed in its intention box.
  pure def lineToTell(device: Device): int = {
    pure val number = lastRow(device.rows, device.held.record.work)
    if (number == 0) 0 else device.rows.get(number).intention
  }

  /// The device after a change, with a new intention one to tell the room.
  pure def owing(before: Device, after: Device): Device =
    { ...after, owes: before.owes or lineToTell(after) != lineToTell(before) }

  pure def withRows(device: Device, rows: Rows): Device =
    owing(device, { ...device, rows: rows })

  pure def shows(device: Device, view: View): Device =
    { ...device, shown: view, half: followed(device.half, device.shown.clock, view.clock) }
  pure def showsHeld(device: Device): Device =
    shows(device, { clock: device.held.row.clock, record: device.held.record })

  /// Holds what the room says, and keeps phases the room has forgotten.
  pure def holds(device: Device, told: Told, now: int): Device = {
    pure val works =
      merged(device.held.record.works, told.record.works, told.record.work, now)
    pure val record = { work: told.record.work, works: works }
    owing(device, {
      ...device,
      held: { row: told.row, record: record },
      rows: caughtUp(device.rows, record, device.visit, now),
    })
  }

  /// A press is answered. With none left, what the room says shows.
  pure def settles(device: Device, press: int): Device = {
    pure val rest = { ...device, pending: device.pending.exclude(Set(press)) }
    if (rest.pending != Set()) rest else showsHeld(rest)
  }

  /// The work rows that came with a clock row older than the one held.
  pure def holdsLate(device: Device, told: Told, now: int): Device =
    holds(device, { row: device.held.row,
      record: { work: device.held.record.work, works: told.record.works } }, now)

  /// A row, from the socket or as the answer to this device's press.
  pure def receives(device: Device, told: Told, now: int): Device =
    if (told.row.revision <= device.held.row.revision) holdsLate(device, told, now)
    else if (device.own.contains(told.row.press))
      settles(holds(device, told, now), told.row.press)
    else showsHeld(holds(device, told, now))

  /// The clock and the record, a command later.
  pure def predicts(view: View, command: Command, votes: Votes, now: int): View = {
    pure val clock = apply(view.clock, command, votes)
    { clock: clock, record: recorded(view.record, view.clock, clock, command, now) }
  }

  pure def presses(device: Device, command: Command, press: int, votes: Votes, now: int): Device = {
    pure val sent = {
      ...device,
      own: device.own.union(Set(press)),
      pending: device.pending.union(Set(press)),
      requests: device.requests.append({ press: press, command: command }),
    }
    if (takes(device.shown.clock, command))
      shows(sent, predicts(device.shown, command, votes, now))
    else sent
  }

  /// The device's own timer reaches the end before the room says so.
  pure def rollsOver(device: Device, votes: Votes, now: int): Device =
    shows(device, predicts(device.shown, simply(Rollover), votes, now))

  /// The page opens and reaches the room, which sends all it has.
  pure def joins(device: Device, told: Told, now: int): Device = {
    pure val here = { ...device, page: Live, visit: now, half: newHalf(device.half.micAllowed) }
    { ...showsHeld(holds(here, told, now)), owes: true, half: here.half }
  }

  /// The page opens with no way to reach the room. It shows what it last held.
  pure def waits(device: Device): Device = { ...showsHeld(device), page: Connecting }

  /// The page closes. What the room last said and the person's rows are saved.
  pure def shuts(device: Device): Device = {
    ...showsHeld(device),
    page: Shut, pending: Set(), own: Set(), requests: [], nothings: Set(), inbox: [],
    owes: false, half: newHalf(device.half.micAllowed),
  }

  /// The pomo the card asks about, or 0: the phase before this break, if it is one of
  /// theirs. A page that has not joined goes by when the phase was due to end.
  pure def askedPomo(device: Device, now: int): int = {
    pure val view = device.shown
    pure val over = view.clock.phase == Break or (device.page == Connecting and isDue(view.clock))
    if (over and worked(device.rows, view.record, view.record.work, now) >= MIN_POMO)
      view.record.work
    else 0
  }

  /// Nothing is on its way to or from the device.
  pure def quiet(device: Device): bool =
    device.requests == [] and device.nothings == Set() and device.inbox == []

  /// A minute passes, for every clock the device holds. The record has no need of it.
  pure def deviceAged(device: Device): Device = {
    ...device,
    shown: { ...device.shown, clock: aged(device.shown.clock) },
    held: { ...device.held, row: rowAged(device.held.row) },
    inbox: device.inbox.foldl([], (rest, told) => rest.append({ ...told, row: rowAged(told.row) })),
  }
}
