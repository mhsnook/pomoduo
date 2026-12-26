/// The whole of pomoduo's shared state: one room, and the devices in it, each
/// with its own page, connection and ledger. docs/state-machines.md is the prose.
///
/// The promises are in docs/architecture.md. Here is where each is checked:
///
///   1  `friendSeesIntentionOnly`
///   3  `noWorkLost`, `noWorkTwice`, `noWorkMerged`, `onePomoOpen`, `everyMinuteCounted`,
///      and `pageHearsEveryChange`, which most of them rest on
///   4  `ignoringChangesNothing`, `filedStaysFiled`
///   5  `noAnswerGuessed`
///   6  `cardNeedsNoRoom`, and `theCardNeedsNoConnectionTest` in pomoduoTest.qnt
///   10 every one of these, with one device
///
/// Promises 2, 7, 8 and 9 are about the page: where the card sits, what an
/// average says, hovers, and the size of the video. They have no state here and
/// are not modelled.
///
/// Messages take less than a minute, and a lost connection takes longer. So a
/// minute passes only once everything on its way to a device with a connection
/// has arrived, the room has done what is due, and every page has rolled over.
/// Within a minute, anything that can happen may happen in any order.
module pomoduo {
  import vote.* from "./vote"
  import clock.* from "./clock"
  import session.* from "./session"
  import call.* from "./call"
  import ledger.* from "./ledger"
  import device.* from "./device"
  import faults.* from "./faults"

  /// How much may happen in one run. It keeps the number of states finite.
  type Budget = { minutes: int, presses: int, lines: int, answers: int, troubles: int }

  /// The devices this follows, page and ledger and all.
  const DEVICES: Set[str]
  /// Members who are here all along and whose presses reach the room at once. All
  /// a device ever knows of a friend is what the room says, so one of these does
  /// for a friend wherever only one ledger is being checked.
  const OTHERS: Set[str]
  const LENGTHS: Lengths
  /// Whether everyone waits to press until what came before has arrived. No press
  /// then crosses another change, or a phase that is ending.
  const TAKING_TURNS: bool
  const WAY_IN: WayIn
  const FAULT: Fault
  const BUDGET: Budget

  /// For checking only, about one device: the minutes each work phase ran while
  /// its page was joined and connected, the lines typed under "Next up" that no
  /// work has started on, and the pomos ever filed.
  type Truth = { ran: int -> int, drafts: Set[int], filed: Set[int] }

  var room: Room
  var devices: str -> Device
  var truths: str -> Truth
  /// What has happened so far. The next press, and the next line, take their
  /// number from here.
  var spent: Budget

  // Steps

  /// Every step ends here. `rows` are the clock rows the room wrote, which go out
  /// to every page that has joined, and wait for one that has lost its socket.
  action moves(newRoom: Room, newDevices: str -> Device, rows: List[Row], newSpent: Budget): bool = {
    val now = DEVICES.mapBy(id => {
      val device = spoiled(devices.get(id), newDevices.get(id), FAULT)
      if (device.page == Live) { ...device, inbox: device.inbox.concat(rows) } else device
    })
    val working = newRoom.row.clock.phase == Work and newRoom.row.clock.running
    all {
      room' = newRoom,
      devices' = now,
      truths' = DEVICES.mapBy(id => {
        val truth = truths.get(id)
        val ledger = now.get(id).ledger
        val typed = if (ledger.nextIntention > spent.lines) Set(ledger.nextIntention) else Set()
        val drafts = truth.drafts.union(typed)
        {
          ran: truth.ran,
          drafts: if (working) drafts.exclude(Set(ledger.intention)) else drafts,
          filed: truth.filed.union(ledger.pomos.keys().filter(k => isClosed(ledger, k))),
        }
      }),
      spent' = newSpent,
    }
  }

  action deviceMoves(id: str, device: Device, newSpent: Budget): bool =
    moves(room, devices.put(id, device), [], newSpent)

  /// Everyone is here, with the page open and nothing pressed yet.
  action init = {
    val everyone = DEVICES.union(OTHERS)
    val start = everyone.fold(newRoom(everyone, LENGTHS), (r, id) =>
      roomHearsIntention(roomOpens(r, id), id, 0))
    all {
      room' = start,
      devices' = DEVICES.mapBy(id =>
        { ...joins(newDevice(LENGTHS, false), start.row), owes: false }),
      truths' = DEVICES.mapBy(_ => { ran: Map(), drafts: Set(), filed: Set() }),
      spent' = { minutes: 0, presses: 0, lines: 0, answers: 0, troubles: 0 },
    }
  }

  val votes = votesIn(room.members)

  /// Nothing is due, on its way, or about to be said, so what shows is what stays.
  def isSettled(id: str): bool = {
    val device = devices.get(id)
    and {
      device.page == Live, device.online, quiet(device), not(isDue(device.shown)),
      room.alarmIn > 0,
    }
  }
  def mayPress: bool = not(TAKING_TURNS) or (room.alarmIn > 0 and DEVICES.forall(id =>
    isSettled(id) or devices.get(id).page != Live or not(devices.get(id).online)))

  action press(id: str, command: Command): bool = {
    val device = devices.get(id)
    all {
      mayPress,
      device.page == Live,
      takes(device.shown, command),
      spent.presses < BUDGET.presses,
      deviceMoves(id, presses(device, command, spent.presses + 1, votes),
        { ...spent, presses: spent.presses + 1 }),
    }
  }

  pure val commands: Set[Command] =
    Set(Start, Pause, Skip, Reset).map(does => simply(does))
      .union(Set(-1, 1).map(by => nudge(by)))
      .union(Set(-1, 1).map(by => stretch(by)))

  action pressesAny(id: str): bool = {
    nondet command = commands.oneOf()
    press(id, command)
  }

  action othersPress = {
    nondet id = OTHERS.oneOf()
    nondet command = commands.oneOf()
    val handled = roomHearsCommand(room, command, spent.presses + 1)
    all {
      mayPress,
      takes(room.row.clock, command),
      spent.presses < BUDGET.presses,
      moves(handled.room, devices, handled.rows, { ...spent, presses: spent.presses + 1 }),
    }
  }

  /// The room takes a press. The row it makes goes out to everyone.
  action roomAnswers(id: str): bool = {
    val device = devices.get(id)
    all {
      device.online,
      device.requests != [],
      {
        val request = device.requests.head()
        val handled = roomHearsCommand(room, request.command, request.press)
        moves(handled.room, devices.put(id, {
          ...device,
          requests: device.requests.tail(),
          nothings: if (handled.rows == []) device.nothings.union(Set(request.press))
            else device.nothings,
        }), handled.rows, spent)
      }
    }
  }

  /// Something goes wrong. With no connection it always does, so it costs nothing.
  def troubled(device: Device): Budget =
    if (device.online) { ...spent, troubles: spent.troubles + 1 } else spent
  def canFail(device: Device): bool =
    not(device.online) or spent.troubles < BUDGET.troubles

  /// A press never reaches the room.
  action requestFails(id: str): bool = {
    val device = devices.get(id)
    all {
      device.requests != [],
      canFail(device),
      deviceMoves(id, settles({ ...device, requests: device.requests.tail() },
        device.requests.head().press, false, WAY_IN), troubled(device)),
    }
  }

  /// The room did as asked, and its answer is lost. The row is still on its way
  /// over the socket.
  action answerFails(id: str): bool = {
    val device = devices.get(id)
    nondet press = device.pending.oneOf()
    all {
      device.nothings.contains(press)
        or device.inbox.select(row => row.press == press) != [],
      canFail(device),
      deviceMoves(id, settles({ ...device, nothings: device.nothings.exclude(Set(press)) },
        press, false, WAY_IN), troubled(device)),
    }
  }

  /// A row arrives, over the socket or as an answer, in the order the room wrote
  /// them.
  action rowArrives(id: str): bool = {
    val device = devices.get(id)
    all {
      device.online,
      device.inbox != [],
      deviceMoves(id, receives({ ...device, inbox: device.inbox.tail() },
        device.inbox.head(), WAY_IN), spent),
    }
  }

  /// The answer to a press the room did nothing with, behind the rows before it.
  action nothingArrives(id: str): bool = {
    val device = devices.get(id)
    nondet press = device.nothings.oneOf()
    all {
      device.online,
      device.inbox == [],
      deviceMoves(id, settles({ ...device, nothings: device.nothings.exclude(Set(press)) },
        press, false, WAY_IN), spent),
    }
  }

  /// An answer comes by a request of its own, so it can pass rows that the room
  /// wrote earlier and that are still on the socket.
  action answerOvertakesFor(id: str, press: int): bool = {
    val device = devices.get(id)
    val made = device.inbox.select(row => row.press == press)
    all {
      device.online,
      device.inbox != [],
      or { made != [], device.nothings.contains(press) },
      deviceMoves(id,
        if (made != []) receives(device, made.head(), WAY_IN)
        else settles({ ...device, nothings: device.nothings.exclude(Set(press)) },
          press, false, WAY_IN), spent),
    }
  }

  action answerOvertakes(id: str): bool = {
    nondet press = devices.get(id).pending.oneOf()
    answerOvertakesFor(id, press)
  }

  action pageRollsOver(id: str): bool = all {
    devices.get(id).page == Live,
    isDue(devices.get(id).shown),
    deviceMoves(id, rollsOver(devices.get(id), votes), spent),
  }

  action roomWakesUp = all {
    room.alarmIn <= 0,
    {
      val handled = roomWakes(room)
      moves(handled.room, devices, handled.rows, spent)
    }
  }

  /// The intention goes out 400 ms after it changes, once, whether or not it gets
  /// there. The model takes whatever was on its way to have arrived by then.
  def aboutToTell(device: Device): bool = device.page == Live and device.owes
  action tellsIntention(id: str): bool = {
    val device = devices.get(id)
    all {
      aboutToTell(device),
      device.online implies isSettled(id),
      device.requests == [],
      moves(
        if (device.online) roomHearsIntention(room, id, lineSent(device, FAULT)) else room,
        devices.put(id, { ...device, owes: false }), [], spent),
    }
  }

  /// The intention box is on the page in work, and while it is connecting.
  action typesIntention(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page != Shut,
      device.shown.phase == Work,
      spent.lines < BUDGET.lines,
      deviceMoves(id, withLedger(device, typedIntention(device.ledger, spent.lines + 1)),
        { ...spent, lines: spent.lines + 1 }),
    }
  }

  action typesNextIntention(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page != Shut,
      cardShows(device),
      spent.lines < BUDGET.lines,
      deviceMoves(id, { ...device, ledger: { ...device.ledger, nextIntention: spent.lines + 1 } },
        { ...spent, lines: spent.lines + 1 }),
    }
  }

  /// "Did you finish?" from the card, or later from the ledger.
  action answers(id: str, pomo: int, answer: Finished): bool = all {
    devices.get(id).page != Shut,
    isClosed(devices.get(id).ledger, pomo),
    spent.answers < BUDGET.answers,
    deviceMoves(id, withLedger(devices.get(id), answered(devices.get(id).ledger, pomo, answer)),
      { ...spent, answers: spent.answers + 1 }),
  }

  action answersAny(id: str): bool = {
    nondet pomo = devices.get(id).ledger.pomos.keys().oneOf()
    nondet answer = Set(SaidFinished, SaidStillGoing).oneOf()
    answers(id, pomo, answer)
  }

  /// Whether the call's half has something to tell the room.
  def aboutToSpeak(device: Device): bool =
    device.page == Live and isOn(device.half, device.shown) != device.half.said

  action minutePasses = all {
    spent.minutes < BUDGET.minutes,
    room.alarmIn > 0,
    DEVICES.forall(id => {
      val device = devices.get(id)
      and {
        device.page == Live implies not(isDue(device.shown)),
        device.requests == [],
        device.nothings == Set(),
        device.online implies device.inbox == [],
        not(aboutToTell(device)),
        not(aboutToSpeak(device)),
      }
    }),
    {
      val working = room.row.clock.phase == Work and room.row.clock.running
      def isUp(id) = devices.get(id).page == Live
      def isThere(id) = isUp(id) and devices.get(id).online
      all {
        room' = roomAged(room),
        devices' = DEVICES.mapBy(id => {
          val device = deviceAged(devices.get(id))
          val ledger = device.ledger
          if (not(working and isUp(id))) device
          else { ...device, ledger: { ...ledger, pomos: ledger.pomos.keys().mapBy(k => {
            val pomo = ledger.pomos.get(k)
            if (pomo.open and pomo.going) { ...pomo, phases: pomo.phases.union(Set(room.work)) }
            else pomo
          }) } }
        }),
        truths' = DEVICES.mapBy(id => {
          val truth = truths.get(id)
          if (not(working and isThere(id))) truth
          else { ...truth, ran: truth.ran.put(room.work,
            1 + (if (truth.ran.keys().contains(room.work)) truth.ran.get(room.work) else 0)) }
        }),
        spent' = { ...spent, minutes: spent.minutes + 1 },
      }
    }
  }

  /// The page closes, or reloads. Anything it was waiting for has arrived.
  action closesPage(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page != Shut,
      quiet(device),
      spent.troubles < BUDGET.troubles,
      moves(if (device.online and device.page == Live) roomCloses(room, id) else room,
        devices.put(id, shuts(device)), [], { ...spent, troubles: spent.troubles + 1 }),
    }
  }

  action opensPage(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page == Shut,
      moves(if (device.online) roomOpens(room, id) else room,
        devices.put(id, if (device.online) joins(device, room.row) else waits(device)), [], spent),
    }
  }

  /// The connection drops for a minute or more, with the page still up and its
  /// timers running. The room is taken to notice at once.
  action losesConnection(id: str): bool = {
    val device = devices.get(id)
    all {
      device.online,
      spent.troubles < BUDGET.troubles,
      moves(if (device.page == Live) roomCloses(room, id) else room,
        devices.put(id, { ...device, online: false }), [],
        { ...spent, troubles: spent.troubles + 1 }),
    }
  }

  /// It comes back. A page that never joined does not try again until a reload.
  action regainsConnection(id: str): bool = {
    val device = devices.get(id)
    all {
      not(device.online),
      moves(if (device.page == Live) roomOpens(room, id) else room,
        devices.put(id, { ...device, online: true }), [], spent),
    }
  }

  action picks(id: str): bool = {
    nondet pick = Set(NoPick, PickDance, PickYap).oneOf()
    all {
      devices.get(id).page == Live,
      devices.get(id).online,
      room.members.get(id).pick != pick,
      moves(roomHearsPick(room, id, pick), devices, [], spent),
    }
  }

  action usesCall(id: str): bool = {
    val device = devices.get(id)
    nondet half = Set(pickUp(device.half), hangUp(device.half),
      { ...device.half, micAllowed: true }).oneOf()
    all {
      device.page == Live,
      device.shown.callOpen or half.micAllowed != device.half.micAllowed,
      half != device.half,
      deviceMoves(id, { ...device, half: half }, spent),
    }
  }

  /// The device tells the room its place on the call when it changes, once.
  action tellsPlace(id: str): bool = {
    val device = devices.get(id)
    val on = isOn(device.half, device.shown)
    all {
      aboutToSpeak(device),
      moves(if (device.online) roomHearsVoice(room, id, on) else room,
        devices.put(id, { ...device, half: { ...device.half, said: on } }), [], spent),
    }
  }

  // What can happen, in sizes. Each of the smaller ones leaves out a kind of
  // trouble, so that a property can be said to hold as long as it stays away.

  /// Everyone stays connected, every request gets through, and what the room
  /// writes arrives in order.
  action connected = {
    nondet id = DEVICES.oneOf()
    any {
      minutePasses,
      roomWakesUp,
      pressesAny(id),
      othersPress,
      roomAnswers(id),
      rowArrives(id),
      nothingArrives(id),
      pageRollsOver(id),
      tellsIntention(id),
      typesIntention(id),
      typesNextIntention(id),
      answersAny(id),
    }
  }

  /// An answer can also pass the rows ahead of it.
  action withOvertaking = {
    nondet id = DEVICES.oneOf()
    any { connected, answerOvertakes(id) }
  }

  /// A press, or its answer, can also be lost.
  action withFailures = {
    nondet id = DEVICES.oneOf()
    any { connected, requestFails(id), answerFails(id) }
  }

  /// Pages can also close, and open again later.
  action withReloads = {
    nondet id = DEVICES.oneOf()
    any { connected, closesPage(id), opensPage(id) }
  }

  /// A page that stays up can also lose its connection.
  action withDropouts = {
    nondet id = DEVICES.oneOf()
    any { withFailures, losesConnection(id), regainsConnection(id) }
  }

  /// Everything, the vote and the call included.
  action step = {
    nondet id = DEVICES.oneOf()
    any {
      withDropouts, withReloads, answerOvertakes(id),
      picks(id), usesCall(id), tellsPlace(id),
    }
  }

  // Properties

  def workedIn(id: str): Set[int] = truths.get(id).ran.keys()
  def pomosOf(id: str, work: int): Set[int] = {
    val pomos = devices.get(id).ledger.pomos
    pomos.keys().filter(k => pomos.get(k).phases.contains(work))
  }

  /// Promise 3: a work phase that ran a minute with the device there is in a pomo.
  val noWorkLost = DEVICES.forall(id =>
    isSettled(id) implies workedIn(id).forall(work => pomosOf(id, work) != Set()))

  /// Promise 3: and in one pomo only.
  val noWorkTwice = DEVICES.forall(id =>
    workedIn(id).forall(work => pomosOf(id, work).size() <= 1))

  /// Promise 3: and that pomo is of no other work phase.
  val noWorkMerged = DEVICES.forall(id => {
    val pomos = devices.get(id).ledger.pomos
    pomos.keys().forall(k => pomos.get(k).phases.size() <= 1)
  })

  val onePomoOpen = DEVICES.forall(id => openIds(devices.get(id).ledger).size() <= 1)

  /// Stronger than promise 3: every minute the room's clock ran in a work phase
  /// is counted, once.
  val everyMinuteCounted = DEVICES.forall(id => {
    val pomos = devices.get(id).ledger.pomos
    isSettled(id) implies workedIn(id).forall(work =>
      pomosOf(id, work).fold(0, (sum, k) => sum + workedOf(pomos.get(k)))
        == truths.get(id).ran.get(work))
  })

  /// The page was told of the phase and the running that the clock shows.
  val pageHearsEveryChange = DEVICES.forall(id => {
    val device = devices.get(id)
    device.page == Live implies
      device.heard == { phase: device.shown.phase, running: device.shown.running }
  })

  /// Every press is counted as answered once nothing is on its way.
  val pressesAreAnswered = DEVICES.forall(id =>
    isSettled(id) implies devices.get(id).pending == Set())

  /// Once everything has arrived, a device shows the room's clock.
  val devicesAgree = DEVICES.forall(id =>
    isSettled(id) implies devices.get(id).shown == room.row.clock)

  /// Promise 1: the room never has a next intention that no work has started on.
  /// Answers have no way there at all: no request in this model carries one.
  val friendSeesIntentionOnly = DEVICES.forall(id =>
    not(truths.get(id).drafts.contains(room.members.get(id).intention)))

  /// Promise 4: a closed pomo stays as it was filed.
  val ignoringChangesNothing = DEVICES.forall(id => {
    val pomos = devices.get(id).ledger.pomos
    pomos.keys().filter(k => not(pomos.get(k).open)).forall(k =>
      pomos.get(k).filed == { worked: pomos.get(k).banked, intention: pomos.get(k).intention })
  })

  /// Promise 4: a pomo once filed is never dropped. Nobody deletes one here.
  val filedStaysFiled = DEVICES.forall(id =>
    truths.get(id).filed.subseteq(devices.get(id).ledger.pomos.keys()))

  /// Promise 5: an answer is there only because the person gave it.
  val noAnswerGuessed = DEVICES.forall(id => {
    val pomos = devices.get(id).ledger.pomos
    pomos.keys().forall(k => pomos.get(k).finished == pomos.get(k).pressed)
  })

  /// Promise 6: a page that cannot reach the room still shows a card it has.
  val cardNeedsNoRoom = DEVICES.forall(id =>
    (devices.get(id).page == Connecting and askedPomo(devices.get(id).ledger) != 0)
      implies cardShows(devices.get(id)))

  /// The intention does not move while the clock stays in a break.
  def inBreak(id: str): bool =
    devices.get(id).page == Live and devices.get(id).shown.phase == Break
  def intentionOf(id: str): int = devices.get(id).ledger.intention
  temporal intentionHoldsInBreak = DEVICES.forall(id =>
    always(((inBreak(id) and next(inBreak(id)))
      implies next(intentionOf(id)) == intentionOf(id)).orKeep(devices)))
}
