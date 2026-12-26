/// The product as built, with the device's picture and record kept apart. Steps and
/// properties have the names they have in `../../pomoduo.qnt`, and are the same
/// except where a comment says otherwise.
module picturePomoduo {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"
  import call.* from "../../call"
  import ledger.* from "../../ledger"
  import record.* from "./record"
  import pictureDevice.* from "./pictureDevice"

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
  /// its page was up, connected or not, the lines typed under "Next up" that no
  /// work has started on, those the clock has not even gone to work on, running or
  /// stopped, and the pomos ever filed.
  type Truth = { ran: int -> int, drafts: Set[int], breakDrafts: Set[int], filed: Set[int] }

  var room: Room
  /// How long ago the room wrote its row, which the app has as `stampedAt`.
  var stamped: int
  var devices: str -> Device
  var truths: str -> Truth
  /// What has happened so far. The next press, and the next line, take their
  /// number from here.
  var spent: Budget
  /// For checking only: the mistake this run has in it, which is none but in the
  /// tests of the checks.
  var mistake: Mistake

  // Steps

  /// The rows with the work phase each belongs to, for checking only.
  pure def numbered(before: Room, rows: List[Row]): List[Heard] =
    rows.foldl({ room: before, heard: [] }, (so, row) => {
      val work = workAfter(so.room, row.clock, row.command)
      {
        room: { ...so.room, row: row, work: work,
          works: if (work > so.room.works) work else so.room.works },
        heard: so.heard.append({ row: row, age: 0, work: work }),
      }
    }).heard

  /// The latest row, as a page that opens gets it.
  val latest: Heard = { row: room.row, age: stamped, work: room.work }

  /// Every step ends here. `rows` are the clock rows the room wrote, which go out
  /// to every page that has joined, and wait for one that has lost its socket.
  action moves(newRoom: Room, newDevices: str -> Device, rows: List[Row], newSpent: Budget): bool = {
    val now = DEVICES.mapBy(id => {
      val device = newDevices.get(id)
      if (device.page == Live) { ...device, inbox: device.inbox.concat(numbered(room, rows)) }
      else device
    })
    all {
      room' = newRoom,
      stamped' = if (rows != []) 0 else stamped,
      devices' = now,
      truths' = DEVICES.mapBy(id => {
        val truth = truths.get(id)
        val ledger = now.get(id).ledger
        // the room may be past it by the time this device hears that work began
        val working = isWorking(newRoom.row.clock) or isWorking(now.get(id).held.row.clock)
        val typed = if (ledger.nextIntention > spent.lines) Set(ledger.nextIntention) else Set()
        val drafts = truth.drafts.union(typed)
        val breakDrafts = truth.breakDrafts.union(typed)
        val inWork = newRoom.row.clock.phase == Work or now.get(id).held.row.clock.phase == Work
        {
          ran: truth.ran,
          drafts: if (working) drafts.exclude(Set(ledger.intention)) else drafts,
          breakDrafts:
            if (inWork) breakDrafts.exclude(Set(ledger.intention)) else breakDrafts,
          filed: truth.filed.union(ledger.pomos.keys().filter(k => isClosed(ledger, k))),
        }
      }),
      spent' = newSpent,
      mistake' = mistake,
    }
  }

  action deviceMoves(id: str, device: Device, newSpent: Budget): bool =
    moves(room, devices.put(id, device), [], newSpent)

  /// Everyone is here, with the page open and nothing pressed yet.
  action init = initWith(NoMistake)
  action initWith(made: Mistake): bool = {
    val everyone = DEVICES.union(OTHERS)
    val start = everyone.fold(newRoom(everyone, LENGTHS), (r, id) =>
      roomHearsIntention(roomOpens(r, id), id, 0))
    all {
      room' = start,
      stamped' = 0,
      devices' = DEVICES.mapBy(id => { ...joins(newDevice(LENGTHS, false),
        { row: start.row, age: 0, work: start.work }, votesIn(start.members)), owes: false }),
      truths' = DEVICES.mapBy(_ => { ran: Map(), drafts: Set(), breakDrafts: Set(), filed: Set() }),
      spent' = { minutes: 0, presses: 0, lines: 0, answers: 0, troubles: 0 },
      mistake' = made,
    }
  }

  val votes = votesIn(room.members)

  /// Nothing is due, on its way, or about to be said, so what shows is what stays.
  def isSettled(id: str): bool = {
    val device = devices.get(id)
    and {
      device.page == Live, device.online, quiet(device), device.pending == [],
      not(isDue(device.shown)),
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
      deviceMoves(id, presses(device, command, spent.presses + 1, votes, mistake),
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

  def pressesOf(device: Device): Set[int] =
    device.pending.foldl(Set(), (all_, p) => all_.union(Set(p.press)))

  /// A press never reaches the room.
  action requestFails(id: str): bool = {
    val device = devices.get(id)
    all {
      device.requests != [],
      canFail(device),
      deviceMoves(id, settles({ ...device, requests: device.requests.tail() },
        device.requests.head().press, votes), troubled(device)),
    }
  }

  /// The room did as asked, and its answer is lost. The device cannot tell this from
  /// `requestFails`, so the picture goes back until the row arrives.
  action answerFails(id: str): bool = {
    val device = devices.get(id)
    nondet press = pressesOf(device).oneOf()
    all {
      device.nothings.contains(press)
        or device.inbox.select(heard => heard.row.press == press) != [],
      canFail(device),
      deviceMoves(id, settles({ ...device, nothings: device.nothings.exclude(Set(press)) },
        press, votes), troubled(device)),
    }
  }

  /// A row arrives over the socket, in the order the room wrote them. An answer
  /// brings no row of its own.
  action rowArrives(id: str): bool = {
    val device = devices.get(id)
    all {
      device.online,
      device.inbox != [],
      deviceMoves(id, receives({ ...device, inbox: device.inbox.tail() },
        device.inbox.head(), votes, mistake), spent),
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
        press, votes), spent),
    }
  }

  /// An answer comes by a request of its own, so it can pass rows that the room
  /// wrote earlier and that are still on the socket. One that made a row says only
  /// that, and the press stays unanswered until the row itself arrives.
  action answerOvertakesFor(id: str, press: int): bool = {
    val device = devices.get(id)
    val made = device.inbox.select(heard => heard.row.press == press)
    all {
      device.online,
      device.inbox != [],
      or { made != [], device.nothings.contains(press) },
      deviceMoves(id,
        if (made != []) device
        else settles({ ...device, nothings: device.nothings.exclude(Set(press)) },
          press, votes), spent),
    }
  }

  action answerOvertakes(id: str): bool = {
    nondet press = pressesOf(devices.get(id)).oneOf()
    answerOvertakesFor(id, press)
  }

  /// The device's own timer reaches the end before the room says so. The ledger is
  /// not told.
  action pageRollsOver(id: str): bool = all {
    devices.get(id).page == Live,
    isDue(devices.get(id).shown),
    deviceMoves(id, redrawn(devices.get(id), votes), spent),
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
  def lineSent(device: Device): int =
    if (mistake == NextIntentionIsSent and device.ledger.nextIntention != 0)
      device.ledger.nextIntention
    else device.ledger.intention
  action tellsIntention(id: str): bool = {
    val device = devices.get(id)
    all {
      aboutToTell(device),
      device.online implies isSettled(id),
      device.requests == [],
      moves(
        if (device.online) roomHearsIntention(room, id, lineSent(device)) else room,
        devices.put(id, { ...device, owes: false }), [], spent),
    }
  }

  /// The intention box is on the page while the record is in work.
  action typesIntention(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page != Shut,
      intentionShows(device),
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
      deviceMoves(id, { ...device, ledger: { ...device.ledger, nextIntention: spent.lines + 1 },
          owes: device.owes or mistake == NextIntentionIsSent },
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
        // so every press is answered, or has failed, within the minute
        device.pending == [],
        device.requests == [],
        device.nothings == Set(),
        device.online implies device.inbox == [],
        not(aboutToTell(device)),
        not(aboutToSpeak(device)),
      }
    }),
    {
      def isUp(id) = devices.get(id).page == Live
      all {
        room' = roomAged(room),
        stamped' = stamped + 1,
        devices' = DEVICES.mapBy(id => {
          val held = devices.get(id).held
          val device = deviceAged(devices.get(id))
          // with no connection the record may be behind the room
          if (isUp(id) and isWorking(held.row.clock) and held.row.clock.left > 0)
            { ...device, ledger: marked(device.ledger, held.work) }
          else device
        }),
        truths' = DEVICES.mapBy(id => {
          val truth = truths.get(id)
          if (not(isWorking(room.row.clock) and isUp(id))) truth
          else { ...truth, ran: truth.ran.put(room.work,
            1 + (if (truth.ran.keys().contains(room.work)) truth.ran.get(room.work) else 0)) }
        }),
        spent' = { ...spent, minutes: spent.minutes + 1 },
        mistake' = mistake,
      }
    }
  }

  /// The page closes, or reloads. Anything it was waiting for has arrived, but for
  /// the rows it cannot get with no connection. As built this waits for those too.
  action closesPage(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page != Shut,
      device.pending == [],
      device.requests == [],
      device.nothings == Set(),
      device.online implies device.inbox == [],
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
        devices.put(id, if (device.online) joins(device, latest, votes) else waits(device)),
        [], spent),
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

  /// Promise 3: a work phase that ran a minute with the page up is in a pomo.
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

  /// The ledger was told of the phase and the running in the row the device holds. As
  /// built this is about the clock it shows.
  val pageHearsEveryChange = DEVICES.forall(id => {
    val device = devices.get(id)
    device.page == Live implies
      device.heard ==
        { phase: device.held.row.clock.phase, running: device.held.row.clock.running }
  })

  /// Every press is counted as answered once nothing is on its way.
  val pressesAreAnswered = DEVICES.forall(id =>
    (devices.get(id).page == Live and devices.get(id).online and quiet(devices.get(id)))
      implies devices.get(id).pending == [])

  /// Once everything has arrived, a device shows the room's clock.
  val devicesAgree = DEVICES.forall(id =>
    isSettled(id) implies devices.get(id).shown == room.row.clock)

  /// Promise 1: the room never has a next intention that no work has started on.
  /// Answers have no way there at all: no request in this model carries one.
  val friendSeesIntentionOnly = DEVICES.forall(id =>
    not(truths.get(id).drafts.contains(room.members.get(id).intention)))

  /// The part of promise 1 that is left: nor one typed in a break that the room has not
  /// turned to work, running or stopped.
  val friendSeesNothingFromABreak = DEVICES.forall(id =>
    not(truths.get(id).breakDrafts.contains(room.members.get(id).intention)))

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

  /// Promise 6: a break is on the clock, and the card for the work before it has not
  /// come, because the row that ends the work has not.
  def cardIsLate(id: str): bool = {
    val device = devices.get(id)
    and {
      device.page == Live, device.shown.phase == Break, not(cardShows(device)),
      hasOpen(device.ledger),
      workedOf(device.ledger.pomos.get(openId(device.ledger))) >= MIN_POMO,
    }
  }

  /// Promise 6: a page that cannot reach the room still shows a card it has.
  val cardNeedsNoRoom = DEVICES.forall(id =>
    (devices.get(id).page == Connecting and askedPomo(devices.get(id).ledger) != 0)
      implies cardShows(devices.get(id)))

  /// The intention does not move while the clock stays in a break.
  def inBreak(id: str): bool =
    devices.get(id).page == Live and devices.get(id).held.row.clock.phase == Break
  def intentionOf(id: str): int = devices.get(id).ledger.intention
  temporal intentionHoldsInBreak = DEVICES.forall(id =>
    always(((inBreak(id) and next(inBreak(id)))
      implies next(intentionOf(id)) == intentionOf(id)).orKeep(devices)))
}
