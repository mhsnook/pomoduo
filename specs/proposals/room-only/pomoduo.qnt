/// The product under `room-only`: `../../pomoduo.qnt` with the prediction taken
/// out. A press shows nothing until the room's row arrives, and the device does
/// not roll the clock over itself.
///
/// The properties are the as-built ones under the same names, so that a result
/// here means what it means there. `pressesAreAnswered` is gone with `pending`,
/// and `rowsComeInOrder` is new.
///
/// Gone with the prediction are the steps `pageRollsOver`, `nothingArrives`,
/// `answerFails` and `answerOvertakes`. The answer to a press carries no row and
/// moves nothing, so it is not modelled. A row comes by the socket alone.
///
/// Messages take less than a minute, and a lost connection takes longer. So a
/// minute passes only once everything on its way to a device with a connection
/// has arrived and the room has done what is due.
module roomOnlyPomoduo {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"
  import call.* from "../../call"
  import ledger.* from "../../ledger"
  import roomOnlyDevice.* from "./device"
  import roomOnlyFaults.* from "./faults"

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
  /// The mistake this run has in it. It never changes.
  var fault: Fault

  // Steps

  /// Every step ends here. `rows` are the clock rows the room wrote, which go out
  /// to every page that has joined, and wait for one that has lost its socket.
  action moves(newRoom: Room, newDevices: str -> Device, rows: List[Row], newSpent: Budget): bool = {
    val now = DEVICES.mapBy(id => {
      val device = newDevices.get(id)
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
      fault' = fault,
    }
  }

  action deviceMoves(id: str, device: Device, newSpent: Budget): bool =
    moves(room, devices.put(id, device), [], newSpent)

  /// Everyone is here, with the page open and nothing pressed yet.
  action init = initWith(NoFault)
  action initWith(mistake: Fault): bool = {
    val everyone = DEVICES.union(OTHERS)
    val start = everyone.fold(newRoom(everyone, LENGTHS), (r, id) =>
      roomHearsIntention(roomOpens(r, id), id, 0))
    all {
      room' = start,
      devices' = DEVICES.mapBy(id =>
        { ...joins(newDevice(LENGTHS, false), start.row), owes: false }),
      truths' = DEVICES.mapBy(_ => { ran: Map(), drafts: Set(), filed: Set() }),
      spent' = { minutes: 0, presses: 0, lines: 0, answers: 0, troubles: 0 },
      fault' = mistake,
    }
  }

  /// Nothing is due, on its way, or about to be said, so what shows is what stays.
  def isSettled(id: str): bool = {
    val device = devices.get(id)
    and {
      device.page == Live, device.online, quiet(device), not(waitsAtTheEnd(device)),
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
      takes(shownBy(device), command),
      spent.presses < BUDGET.presses,
      deviceMoves(id, presses(device, command, spent.presses + 1),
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
        moves(handled.room, devices.put(id, { ...device, requests: device.requests.tail() }),
          handled.rows, spent)
      }
    }
  }

  /// Something goes wrong. With no connection it always does, so it costs nothing.
  def troubled(device: Device): Budget =
    if (device.online) { ...spent, troubles: spent.troubles + 1 } else spent
  def canFail(device: Device): bool =
    not(device.online) or spent.troubles < BUDGET.troubles

  /// A press never reaches the room. Nothing showed, so nothing is undone.
  action requestFails(id: str): bool = {
    val device = devices.get(id)
    all {
      device.requests != [],
      canFail(device),
      deviceMoves(id, { ...device, requests: device.requests.tail() }, troubled(device)),
    }
  }

  /// A row arrives over the socket, in the order the room wrote them.
  action rowArrives(id: str): bool = {
    val device = devices.get(id)
    all {
      device.online,
      device.inbox != [],
      {
        val row = device.inbox.head()
        val rest = { ...device, inbox: device.inbox.tail() }
        val after =
          if (fault == AnswerBringsItsRow and row.revision <= device.row.revision) rest
          else if (fault == RolloverIsNotTold and row.command.does == Rollover)
            { ...rest, row: row }
          else receives(rest, row)
        deviceMoves(id, after, spent)
      }
    }
  }

  /// Only for the mistake it is named after: the answer brings the row of this
  /// press, past the rows the room wrote before it.
  action answerOvertakesFor(id: str, press: int): bool = {
    val device = devices.get(id)
    val made = device.inbox.select(row => row.press == press)
    all {
      fault == AnswerBringsItsRow,
      device.online,
      made != [],
      deviceMoves(id, receives(device, made.head()), spent),
    }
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
        if (device.online) roomHearsIntention(room, id, device.ledger.intention) else room,
        devices.put(id, { ...device, owes: false }), [], spent),
    }
  }

  /// The intention box is on the page in work, and while it is connecting.
  action typesIntention(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page != Shut,
      shownBy(device).phase == Work,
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
    device.page == Live and isOn(device.half, shownBy(device)) != device.half.said

  action minutePasses = all {
    spent.minutes < BUDGET.minutes,
    room.alarmIn > 0,
    DEVICES.forall(id => {
      val device = devices.get(id)
      and {
        device.requests == [],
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
        fault' = fault,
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
      shownBy(device).callOpen or half.micAllowed != device.half.micAllowed,
      half != device.half,
      deviceMoves(id, { ...device, half: half }, spent),
    }
  }

  /// The device tells the room its place on the call when it changes, once.
  action tellsPlace(id: str): bool = {
    val device = devices.get(id)
    val on = isOn(device.half, shownBy(device))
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
      tellsIntention(id),
      typesIntention(id),
      typesNextIntention(id),
      answersAny(id),
    }
  }

  /// A press can also be lost.
  action withFailures = {
    nondet id = DEVICES.oneOf()
    any { connected, requestFails(id) }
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
      withDropouts, withReloads,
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
      device.heard == { phase: shownBy(device).phase, running: shownBy(device).running }
  })

  /// What is on its way follows on from what is held, so no change is skipped.
  val rowsComeInOrder = DEVICES.forall(id => {
    val device = devices.get(id)
    device.page == Live implies device.inbox.indices().forall(i =>
      device.inbox[i].revision == device.row.revision + 1 + i)
  })

  /// Once everything has arrived, a device shows the room's clock.
  val devicesAgree = DEVICES.forall(id =>
    isSettled(id) implies shownBy(devices.get(id)) == room.row.clock)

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
    devices.get(id).page == Live and shownBy(devices.get(id)).phase == Break
  def intentionOf(id: str): int = devices.get(id).ledger.intention
  temporal intentionHoldsInBreak = DEVICES.forall(id =>
    always(((inBreak(id) and next(inBreak(id)))
      implies next(intentionOf(id)) == intentionOf(id)).orKeep(devices)))
}
