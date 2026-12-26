/// A session: the room, the devices, and what is on its way between them. Each
/// thing that can happen is one pure function from a world to the next.
///
/// `optimistic` is read by `picture` alone, and by the mistakes in `Fault`.
module world {
  import clock.* from "../../clock"
  import record.* from "./record"
  import notes.* from "./notes"

  /// Mistakes put in on purpose, to show that the checks can fail.
  type Fault =
    | NoFault
    // A jump back into work clears the answer, as the app does today.
    | JumpBackClearsAnswer
    // The intention sent is the one for the work phase the picture shows.
    | SendsFromPicture
    // The room deletes its work rows when the session ends, as it does today with
    // everything it holds.
    | RoomForgets
    // "Finished" pressed in the ledger moves the next line, as on the card.
    | LateAnswerMovesLine

  type Press = { press: int, command: Command }
  /// What a device can say to the room. There is no way to say anything else.
  type Request = Pressed(Press) | Told(int)
  type Message = { rows: Rows, ago: int }

  type Device = {
    open: bool,
    online: bool,
    // saved on the device: the last rows from the room, and the person's notes
    held: Message,
    notes: Notes,
    // presses with no answer yet. Only the picture reads them.
    pending: List[Press],
    // on their way there and back
    requests: List[Request],
    inbox: List[Message],
  }

  // `emptyFor` is how long nobody has been connected, or -1
  type World = { rows: Rows, emptyFor: int, devices: str -> Device }

  pure def newWorld(ids: Set[str], lengths: Lengths): World = {
    pure val rows = newRows(ids, lengths)
    { rows: rows, emptyFor: -1, devices: ids.mapBy(_ => {
      open: true, online: true, held: { rows: rows, ago: 0 }, notes: Map(),
      pending: [], requests: [], inbox: [],
    }) }
  }

  // The picture

  /// What a device shows: the rows it holds, at the time it is, with its own
  /// unanswered presses on top if it is optimistic.
  pure def picture(device: Device, optimistic: bool): Rows = {
    pure val said = readAfter(device.held.rows, device.held.ago)
    if (not(optimistic)) said
    else rolledOver(device.pending.foldl(said, (rows, made) => changed(rows, made.command)))
  }

  pure def isQuiet(device: Device): bool = and {
    device.open, device.online,
    device.inbox == [], device.requests == [], device.pending == [],
  }

  // The room

  /// The room writes, and what it wrote goes out to every open page. It waits for
  /// one that has lost its connection.
  pure def wrote(world: World, rows: Rows): World =
    if (rows == world.rows) world
    else {
      pure val now = { ...rows, revision: rows.revision + 1 }
      { ...world, rows: now, devices: world.devices.keys().mapBy(id => {
        pure val device = world.devices.get(id)
        if (not(device.open)) device
        else { ...device, inbox: device.inbox.append({ rows: now, ago: 0 }) }
      }) }
    }

  /// Who is connected changes. Someone who comes while work runs is noted in it.
  pure def nowHere(world: World, here: Set[str]): World =
    { ...wrote(world, noted({ ...world.rows, here: here })),
      emptyFor: if (here != Set()) -1 else if (world.emptyFor < 0) 0 else world.emptyFor }

  pure def grace(rows: Rows): int = rows.clock.lengths.work + rows.clock.lengths.rest
  pure def isOver(world: World): bool = world.emptyFor >= grace(world.rows)
  pure def roomIsDue(world: World): bool = isDue(world.rows.clock) or isOver(world)

  /// The alarm: the phase is over, or the session is.
  pure def roomWakes(world: World, fault: Fault): World = {
    pure val rows = rolledOver(world.rows)
    if (not(isOver(world))) wrote(world, rows)
    else {
      pure val end = ended(rows)
      { ...wrote(world, if (fault == RoomForgets) { ...end, works: Map() } else end),
        emptyFor: -1 }
    }
  }

  pure def withDevice(world: World, id: str, device: Device): World =
    { ...world, devices: world.devices.put(id, device) }

  /// The room takes the next thing a device said.
  pure def roomHears(world: World, id: str): World = {
    pure val device = world.devices.get(id)
    pure val from = withDevice(world, id, { ...device, requests: device.requests.tail() })
    match device.requests.head() {
      | Pressed(made) => wrote(from, changed(
          { ...world.rows, heard: world.rows.heard.put(id, made.press) }, made.command))
      | Told(line) => wrote(from, { ...world.rows, lines: world.rows.lines.put(id, line) })
    }
  }

  // The devices

  pure def presses(world: World, id: str, made: Press): World = {
    pure val device = world.devices.get(id)
    withDevice(world, id, { ...device,
      pending: device.pending.append(made), requests: device.requests.append(Pressed(made)) })
  }

  /// Rows arrive. Older ones than it holds are dropped.
  pure def receives(device: Device, id: str, message: Message, fault: Fault): Device = {
    pure val had = device.held.rows
    pure val rows = message.rows
    if (rows.revision <= had.revision) device
    else {
      ...device,
      held: message,
      pending: device.pending.select(made => made.press > rows.heard.get(id)),
      notes: if (fault == JumpBackClearsAnswer and had.clock.phase == Break
          and rows.clock.phase == Work and rows.work == had.work
          and device.notes.keys().contains(rows.work))
        device.notes.setBy(rows.work, note => { ...note, finished: NotAnswered })
        else device.notes,
    }
  }

  pure def nextArrives(world: World, id: str, fault: Fault): World = {
    pure val device = world.devices.get(id)
    withDevice(world, id, receives(
      { ...device, inbox: device.inbox.tail() }, id, device.inbox.head(), fault))
  }

  /// The newest rows arrive ahead of the rest.
  pure def newestArrives(world: World, id: str, fault: Fault): World = {
    pure val device = world.devices.get(id)
    pure val last = length(device.inbox) - 1
    withDevice(world, id, receives(
      { ...device, inbox: device.inbox.slice(0, last) }, id, device.inbox[last], fault))
  }

  /// A request never reaches the room, and the device is told so.
  pure def requestFails(world: World, id: str): World = {
    pure val device = world.devices.get(id)
    withDevice(world, id, {
      ...device,
      requests: device.requests.tail(),
      pending: match device.requests.head() {
        | Pressed(made) => device.pending.select(p => p.press != made.press)
        | Told(_) => device.pending
      },
    })
  }

  /// The first unanswered press, if the room has already taken it.
  pure def isTaken(world: World, id: str): bool = {
    pure val pending = world.devices.get(id).pending
    pending != [] and pending.head().press <= world.rows.heard.get(id)
  }
  /// The room did as asked, and the device is told that the press failed. The rows
  /// are still on their way.
  pure def answerFails(world: World, id: str): World = {
    pure val device = world.devices.get(id)
    withDevice(world, id, { ...device, pending: device.pending.tail() })
  }

  /// The intention for the work phase that runs, by the room's own row.
  pure def lineToTell(device: Device, optimistic: bool, fault: Fault): int = {
    pure val rows = if (fault == SendsFromPicture) picture(device, optimistic) else device.held.rows
    if (workRuns(rows)) lineFor(device.notes, rows.work) else UNTYPED
  }
  pure def hasToTell(
    device: Device, id: str, optimistic: bool, fault: Fault
  ): bool = {
    pure val line = lineToTell(device, optimistic, fault)
    and {
      device.open, device.online, line != UNTYPED, line != device.held.rows.lines.get(id),
      device.requests.select(r => r == Told(line)) == [],
    }
  }
  pure def tells(world: World, id: str, optimistic: bool, fault: Fault): World = {
    pure val device = world.devices.get(id)
    if (not(hasToTell(device, id, optimistic, fault))) world
    else withDevice(world, id, { ...device, requests:
      device.requests.append(Told(lineToTell(device, optimistic, fault))) })
  }

  pure def types(world: World, id: str, work: int, line: int): World = {
    pure val device = world.devices.get(id)
    withDevice(world, id, { ...device, notes: typed(device.notes, work, line) })
  }

  pure def answers(
    world: World, id: str, work: int, answer: Finished, onCard: bool, fault: Fault
  ): World = {
    pure val device = world.devices.get(id)
    withDevice(world, id, { ...device, notes:
      answered(device.notes, work, answer, onCard or fault == LateAnswerMovesLine) })
  }

  // Coming and going

  /// The page closes. What was on its way is lost, and the two saved things stay.
  pure def closes(world: World, id: str): World = {
    pure val device = world.devices.get(id)
    nowHere(withDevice(world, id,
      { ...device, open: false, pending: [], requests: [], inbox: [] }),
      world.rows.here.exclude(Set(id)))
  }

  pure def opens(world: World, id: str): World = {
    pure val device = world.devices.get(id)
    if (not(device.online)) withDevice(world, id, { ...device, open: true })
    else {
      pure val now = nowHere(world, world.rows.here.union(Set(id)))
      withDevice(now, id, { ...device, open: true, held: { rows: now.rows, ago: 0 } })
    }
  }

  pure def losesConnection(world: World, id: str): World =
    nowHere(withDevice(world, id, { ...world.devices.get(id), online: false }),
      world.rows.here.exclude(Set(id)))

  pure def regainsConnection(world: World, id: str): World = {
    pure val device = { ...world.devices.get(id), online: true }
    if (not(device.open)) withDevice(world, id, device)
    else nowHere(withDevice(world, id, device), world.rows.here.union(Set(id)))
  }

  // Time

  /// Messages take less than a minute, and so does hearing that one was lost.
  pure def canAMinutePass(world: World): bool =
    not(roomIsDue(world)) and world.devices.keys().forall(id => {
      pure val device = world.devices.get(id)
      device.requests == [] and (device.online implies device.inbox == [])
    })

  pure def older(message: Message): Message = { ...message, ago: message.ago + 1 }
  pure def aMinutePasses(world: World): World = {
    rows: aMinuteOn(world.rows),
    emptyFor: if (world.emptyFor < 0) -1 else world.emptyFor + 1,
    devices: world.devices.keys().mapBy(id => {
      pure val device = world.devices.get(id)
      { ...device, held: older(device.held),
        inbox: device.inbox.foldl([], (kept, message) => kept.append(older(message))) }
    }),
  }

  // Coming to rest

  pure def times(count: int, world: World, step: (World) => World): World =
    range(0, count).foldl(world, (so, _) => step(so))

  /// Everything on its way gets there: what the devices said, then the room's rows.
  pure def delivered(world: World, fault: Fault): World = {
    pure val ids = world.devices.keys()
    pure val heard = ids.fold(world, (so, id) =>
      times(length(so.devices.get(id).requests), so, w => roomHears(w, id)))
    ids.fold(heard, (so, id) =>
      times(length(so.devices.get(id).inbox), so, w => nextArrives(w, id, fault)))
  }

  /// Every page is open with its connection back, nobody presses anything, and what
  /// is due happens: the room's alarm, a delivery, each device's intention, and
  /// another delivery.
  pure def atRest(world: World, optimistic: bool, fault: Fault): World = {
    pure val ids = world.devices.keys()
    pure val back = ids.fold(world, (so, id) => {
      pure val connected = if (so.devices.get(id).online) so else regainsConnection(so, id)
      if (connected.devices.get(id).open) connected else opens(connected, id)
    })
    pure val woken = if (roomIsDue(back)) roomWakes(back, fault) else back
    pure val first = delivered(woken, fault)
    delivered(ids.fold(first, (so, id) => tells(so, id, optimistic, fault)), fault)
  }
}
