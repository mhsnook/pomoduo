/// The whole of the proposal: one room that numbers its work phases, and the
/// devices in it. The steps, their names and the promises are those of
/// `specs/pomoduo.qnt`, which says where each promise is checked. Work phases are
/// counted by the room's number.
module pomoduo {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"
  import call.* from "../../call"
  import work.* from "./work"
  import ledger.* from "./ledger"
  import device.* from "./device"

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
  /// work has started on, and the pomos ever filed. `waiting` has those lines too,
  /// each with the number of the break it was typed in, until the room has been in
  /// a later work phase, whether or not the page has heard of it.
  /// `lasted` is the minutes the room's clock ran in each work phase, and `alone` those
  /// that this page's own clock did with no connection.
  type Truth = {
    ran: int -> int, lasted: int -> int, alone: int -> int,
    drafts: Set[int], waiting: int -> int, filed: Set[int],
  }

  /// The mistake put in at the start of a run, for the tests. None is the proposal.
  var mistake: Fault
  var room: Room
  /// The number on the room's clock row, and how long each work phase has run.
  var number: int
  var minutes: int -> int
  var devices: str -> Device
  var truths: str -> Truth
  /// What has happened so far. The next press, and the next line, take their
  /// number from here.
  var spent: Budget

  // Steps

  /// Every step ends here. `rows` are the clock rows the room wrote, which go out
  /// to every page that has joined, and wait for one that has lost its socket.
  action moves(newRoom: Room, newDevices: str -> Device, rows: List[Row], newSpent: Budget): bool = {
    val sent = numbered({ clock: room.row.clock, work: number }, minutes, rows, numberingOf(mistake))
    val now = DEVICES.mapBy(id => {
      val device = spoiled(devices.get(id), newDevices.get(id), mistake)
      if (device.page == Live) { ...device, inbox: device.inbox.concat(sent) } else device
    })
    val working = newRoom.row.clock.phase == Work and newRoom.row.clock.running
    all {
      mistake' = mistake,
      room' = newRoom,
      number' = if (sent == []) number else sent[sent.length() - 1].work,
      minutes' = if (sent == []) minutes else sent[sent.length() - 1].ran,
      devices' = now,
      truths' = DEVICES.mapBy(id => {
        val truth = truths.get(id)
        val ledger = now.get(id).ledger
        val typed = if (ledger.nextIntention > spent.lines) Set(ledger.nextIntention) else Set()
        val drafts = truth.drafts.union(typed)
        val waiting = typed.fold(truth.waiting, (lines, line) => lines.put(line, now.get(id).work))
        val reached = if (sent == []) number else sent[sent.length() - 1].work
        {
          ran: truth.ran,
          lasted: truth.lasted,
          alone: truth.alone,
          waiting: waiting.keys().filter(line => not(working and waiting.get(line) < reached))
            .mapBy(line => waiting.get(line)),
          drafts: if (working) drafts.exclude(Set(ledger.intention)) else drafts,
          filed: if (now.get(id).inbox != []) truth.filed
            else truth.filed.union(ledger.pomos.keys().filter(k => isClosed(ledger, k))),
        }
      }),
      spent' = newSpent,
    }
  }

  action deviceMoves(id: str, device: Device, newSpent: Budget): bool =
    moves(room, devices.put(id, device), [], newSpent)

  /// Everyone is here, with the page open and nothing pressed yet.
  action initWith(made: Fault): bool = {
    val everyone = DEVICES.union(OTHERS)
    val start = everyone.fold(newRoom(everyone, LENGTHS), (r, id) =>
      roomHearsIntention(roomOpens(r, id), id, 0))
    all {
      mistake' = made,
      room' = start,
      number' = 1,
      minutes' = Map(1 -> 0),
      devices' = DEVICES.mapBy(id =>
        { ...joins(newDevice(LENGTHS, false), { row: start.row, work: 1, ran: Map(1 -> 0) }),
          owes: false }),
      truths' = DEVICES.mapBy(_ => { ran: Map(), lasted: Map(), alone: Map(),
        drafts: Set(), waiting: Map(), filed: Set() }),
      spent' = { minutes: 0, presses: 0, lines: 0, answers: 0, troubles: 0 },
    }
  }

  action init = initWith(NoFault)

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
        device.requests.head().press, mistake), troubled(device)),
    }
  }

  /// The room did as asked, and its answer is lost. The row is still on its way
  /// over the socket.
  action answerFails(id: str): bool = {
    val device = devices.get(id)
    nondet press = device.pending.oneOf()
    all {
      device.nothings.contains(press)
        or device.inbox.select(held => held.row.press == press) != [],
      canFail(device),
      deviceMoves(id, settles({ ...device, nothings: device.nothings.exclude(Set(press)) },
        press, mistake), troubled(device)),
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
        device.inbox.head(), mistake), spent),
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
        press, mistake), spent),
    }
  }

  /// An answer comes by a request of its own, so it can pass rows that the room
  /// wrote earlier and that are still on the socket.
  action answerOvertakesFor(id: str, press: int): bool = {
    val device = devices.get(id)
    val made = device.inbox.select(held => held.row.press == press)
    all {
      device.online,
      device.inbox != [],
      or { made != [], device.nothings.contains(press) },
      deviceMoves(id,
        if (made != []) receives(device, made.head(), mistake)
        else settles({ ...device, nothings: device.nothings.exclude(Set(press)) },
          press, mistake), spent),
    }
  }

  action answerOvertakes(id: str): bool = {
    nondet press = devices.get(id).pending.oneOf()
    answerOvertakesFor(id, press)
  }

  action pageRollsOver(id: str): bool = all {
    devices.get(id).page != Shut,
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

  /// The device tells the room its intention when what it `sends` is not what it sent
  /// last, and on joining. The named paths take it at any moment, with presses
  /// unanswered and rows on their way.
  def aboutToTell(device: Device): bool =
    device.page == Live and device.online
      and (device.owes or sends(device, mistake) != device.told)
  action tellsIntention(id: str): bool = {
    val device = devices.get(id)
    val line = sends(device, mistake)
    all {
      aboutToTell(device),
      moves(roomHearsIntention(room, id, line),
        devices.put(id, { ...device, told: line, owes: false }), [], spent),
    }
  }

  /// In the app it goes out 400 ms after it changes. The random runs take whatever was
  /// on its way to have arrived by then, as the as-built model does.
  action tellsLater(id: str): bool = all { isSettled(id), tellsIntention(id) }

  /// The intention box is on the page in work, and while it is connecting.
  action typesIntention(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page != Shut,
      device.shown.phase == Work,
      spent.lines < BUDGET.lines,
      deviceMoves(id, { ...device, ledger: typedIntention(device.ledger, spent.lines + 1) },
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
    deviceMoves(id, { ...devices.get(id),
        ledger: answered(devices.get(id).ledger, pomo, answer) },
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
        device.page != Shut implies not(isDue(device.shown)),
        device.requests == [],
        device.nothings == Set(),
        device.online implies device.inbox == [],
        not(isSettled(id) and aboutToTell(device)),
        not(aboutToSpeak(device)),
      }
    }),
    {
      val working = room.row.clock.phase == Work and room.row.clock.running
      def isUp(id) = devices.get(id).page != Shut
      def isThere(id) = devices.get(id).page == Live and devices.get(id).online
      all {
        mistake' = mistake,
        room' = roomAged(room),
        number' = number,
        minutes' = minutesAged(room.row.clock, number, minutes),
        devices' = DEVICES.mapBy(id => {
          val device = deviceAged(devices.get(id))
          val ledger = device.ledger
          // with no connection, the work phase is the one by the page's own clock
          val runs = if (isThere(id)) number else device.work
          if (not(isUp(id) and device.shown.running)) device
          else { ...device, ledger: { ...ledger, pomos: ledger.pomos.keys().mapBy(k => {
            val pomo = ledger.pomos.get(k)
            if (pomo.open) { ...pomo, phases: pomo.phases.union(Set(runs)) } else pomo
          }) } }
        }),
        truths' = DEVICES.mapBy(id => {
          val truth = truths.get(id)
          val device = devices.get(id)
          {
            ...truth,
            lasted: minutesAged(room.row.clock, number, truth.lasted),
            ran: if (isThere(id)) minutesAged(room.row.clock, number, truth.ran)
              else truth.ran,
            alone: if (isUp(id) and not(isThere(id)))
              minutesAged(device.shown, device.work, truth.alone) else truth.alone,
          }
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
        devices.put(id, if (device.online) joins(device, { row: room.row, work: number, ran: minutes })
          else waits(device, votes, mistake)), [], spent),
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
      tellsLater(id),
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

  /// Everything but an answer that passes the rows ahead of it.
  action inOrder = {
    nondet id = DEVICES.oneOf()
    any { withDropouts, withReloads, picks(id), usesCall(id), tellsPlace(id) }
  }

  /// Everything, the vote and the call included.
  action step = {
    nondet id = DEVICES.oneOf()
    any {
      withDropouts, withReloads, answerOvertakes(id),
      picks(id), usesCall(id), tellsPlace(id),
    }
  }

  /// Everything in order too, with fewer steps that lead nowhere: time passes only
  /// while the room's clock runs, and the presses are the ones that change the phase.
  /// Random runs of this get further, and find mistakes that those of `inOrder` miss.
  action lively = {
    nondet id = DEVICES.oneOf()
    nondet command = Set(simply(Start), simply(Skip), nudge(-1)).oneOf()
    any {
      all { room.row.clock.running, minutePasses },
      roomWakesUp, pageRollsOver(id),
      press(id, command), roomAnswers(id), requestFails(id),
      rowArrives(id), nothingArrives(id),
      typesNextIntention(id), tellsLater(id), answersAny(id),
      closesPage(id), opensPage(id), losesConnection(id), regainsConnection(id),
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

  /// The same with time away, when a page can be closed or behind: a pomo has every
  /// minute this device was there for, and no more than the work phase ran, with what
  /// the page ran alone.
  val timeIsRight = DEVICES.forall(id => {
    val pomos = devices.get(id).ledger.pomos
    val truth = truths.get(id)
    isSettled(id) implies and {
      truth.ran.keys().forall(work =>
        has(devices.get(id).ledger, work) and workedOf(pomos.get(work)) >= truth.ran.get(work)),
      pomos.keys().forall(work => workedOf(pomos.get(work))
        <= minutesIn(truth.lasted, work) + minutesIn(truth.alone, work)),
    }
  })

  /// In place of `pageHearsEveryChange`: the ledger is right for the clock the page
  /// shows, however it came to show it. Reconciling it again changes nothing.
  val ledgerFitsClock = DEVICES.forall(id => {
    val device = devices.get(id)
    device.page != Shut implies and {
      device.ledger == ledgerFor(device, placeShown(device)),
      device.shown.phase == Break implies openIds(device.ledger) == Set(),
      (device.shown.phase == Work and device.shown.running) implies
        openIds(device.ledger) == Set(device.work),
    }
  })

  /// Every press is counted as answered once nothing is on its way.
  val pressesAreAnswered = DEVICES.forall(id =>
    isSettled(id) implies devices.get(id).pending == Set())

  /// Promise 3, for as long as no press is left unanswered for good. One that is
  /// stays pending until a reload, so this is asked only while none is.
  val answeredMeansKept = DEVICES.forall(id => devices.get(id).pending == Set()) implies and {
    noWorkLost, noWorkTwice, noWorkMerged, everyMinuteCounted, devicesAgree,
  }

  /// Once everything has arrived, a device shows the room's clock.
  val devicesAgree = DEVICES.forall(id =>
    isSettled(id) implies
      (devices.get(id).shown == room.row.clock and devices.get(id).work == number))

  /// Promise 1: the room never has a next intention that no work has started on.
  /// Answers have no way there at all: no request in this model carries one.
  val friendSeesIntentionOnly = DEVICES.forall(id =>
    not(truths.get(id).drafts.contains(room.members.get(id).intention)))

  /// The same, but a line may be seen once the room has been in the work phase it was
  /// for, even if that ended before the page heard of it.
  val friendSeesNothingAhead = DEVICES.forall(id =>
    friendSeesIntentionOnly
      or not(truths.get(id).waiting.keys().contains(room.members.get(id).intention)))

  /// Promise 4: a closed pomo keeps the intention it was filed with. Its time is the
  /// work phase's, which `timeIsRight` checks.
  val ignoringChangesNothing = DEVICES.forall(id => {
    val pomos = devices.get(id).ledger.pomos
    pomos.keys().filter(k => not(pomos.get(k).open)).forall(k =>
      pomos.get(k).filed == pomos.get(k).intention)
  })

  /// Promise 4: a pomo once filed is never dropped. Nobody deletes one here. While
  /// missed rows are still arriving a pomo can show that the next row takes away, and
  /// those are not counted as filed.
  val filedStaysFiled = DEVICES.forall(id =>
    truths.get(id).filed.subseteq(devices.get(id).ledger.pomos.keys()))

  /// Promise 5: an answer is there only because the person gave it.
  val noAnswerGuessed = DEVICES.forall(id => {
    val ledger = devices.get(id).ledger
    ledger.pomos.keys().forall(k => ledger.pomos.get(k).finished
      .in(Set(NotAnswered, pressedOn(ledger, k))))
  })

  /// Promise 4: and one that was given is there until the person takes it back.
  val noAnswerTaken = DEVICES.forall(id => {
    val ledger = devices.get(id).ledger
    ledger.pressed.keys().forall(k => pressedOn(ledger, k)
      == (if (has(ledger, k)) ledger.pomos.get(k).finished else NotAnswered))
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
