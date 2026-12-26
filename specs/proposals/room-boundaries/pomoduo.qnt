/// The whole of the proposal: one room, and the devices in it. It is
/// `specs/pomoduo.qnt` with the room's record of its work phases beside the room,
/// and devices that read their pomos off it. The steps have the same names and
/// happen under the same conditions. The README says what differs.
///
/// Where each promise is checked:
///
///   1  `friendSeesIntentionOnly`
///   3  `noWorkLost`, `noWorkTwice`, `noWorkMerged`, `everyMinuteCounted`, `recordsAgree`
///   4  `ignoringChangesNothing`, `filedStaysFiled`
///   5  `noAnswerGuessed`
///   6  `cardNeedsNoRoom`
///   10 every one of these, with one device
///
/// `onePomoOpen` has no property here. The open pomo is the one for the work phase
/// the clock is in, so there cannot be two.
module pomoduo {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"
  import call.* from "../../call"
  import record.* from "./record"
  import pomos.* from "./pomos"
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
  const FAULT: Fault
  const BUDGET: Budget

  /// For checking only, about one device.
  type Truth = {
    // the minutes each work phase ran while its page was joined and connected
    ran: int -> int,
    // the minutes each ran from the first that its page was joined, there or not
    most: int -> int,
    // the lines typed under "Next up" that no work has started on
    drafts: Set[int],
    // the pomos ever filed, and what each held when it last was
    everFiled: Set[int],
    filedAs: int -> { worked: int, intention: int },
    // the answers given since each pomo was last open
    said: int -> Finished,
    // the pomo the card was asking about when the page closed, or 0
    card: int,
  }

  var room: Room
  /// The room's record, which goes with its clock row.
  var record: Record
  var devices: str -> Device
  var truths: str -> Truth
  /// For checking only: a number for each phase in the record that ever ran, and the
  /// work phases, as `session.qnt` counts them, that it ran a minute in.
  var ranIn: int -> Set[int]
  /// What has happened so far. The next press, and the next line, take their
  /// number from here.
  var spent: Budget

  // Steps

  /// The time, by the room. Every device is taken to know it.
  val now = spent.minutes

  /// The clock rows the room wrote, each with the record as it was then, and what
  /// goes out for it.
  def told(rows: List[Row]): { record: Record, sent: List[Told] } = {
    val done = rows.foldl({ clock: room.row.clock, record: record, sent: [] }, (sofar, row) => {
      val command = numberedAs(sofar.clock, row.clock, row.command, FAULT)
      val after = recorded(sofar.record, sofar.clock, row.clock, command, now)
      val changes = written(sofar.record, after, row.revision)
      {
        clock: row.clock,
        record: { ...after, works: after.works.keys().mapBy(n =>
          if (changes.keys().contains(n)) changes.get(n) else after.works.get(n)) },
        sent: sofar.sent.append({ row: row, record: { work: after.work, works: changes } }),
      }
    })
    { record: done.record, sent: done.sent }
  }

  /// No row that an answer has passed is still on its way. Until it comes, a phase
  /// it ended can read as running until it was due to end.
  def missesNothing(device: Device): bool =
    device.inbox.select(sent => sent.row.revision < device.held.row.revision) == []

  /// The pomos the room says are over.
  def filedOn(device: Device): Set[int] =
    pomosIn(device.rows, device.held.record, now).filter(n =>
      device.held.row.clock.phase == Break or n != device.held.record.work)

  /// Every step ends here. `rows` are the clock rows the room wrote, which go out
  /// to every page that has joined, and wait for one that has lost its socket.
  action moves(newRoom: Room, newDevices: str -> Device, rows: List[Row], newSpent: Budget): bool = {
    val sent = told(rows).sent
    val newRecord = told(rows).record
    val here = DEVICES.mapBy(id => {
      val device = spoiled(devices.get(id), newDevices.get(id), FAULT, now)
      if (device.page == Live) { ...device, inbox: device.inbox.concat(sent) } else device
    })
    val working = newRoom.row.clock.phase == Work and newRoom.row.clock.running
    // one alarm can start a phase and end the session
    val nowRan = sent.foldl(ranIn, (ran, one) =>
      if (one.row.clock.phase == Work and one.row.clock.running
        and not(ran.keys().contains(one.record.work))) ran.put(one.record.work, Set())
      else ran)
    val reopened = newRecord.works.keys().filter(n =>
      workIn(newRecord, n).reopened > workIn(record, n).reopened)
    all {
      room' = newRoom,
      record' = newRecord,
      devices' = here,
      truths' = DEVICES.mapBy(id => {
        val truth = truths.get(id)
        val device = here.get(id)
        val lines = device.rows.keys().map(n => device.rows.get(n).next)
        val drafts = truth.drafts.union(lines.filter(line => line > spent.lines))
        val started = device.rows.keys().intersect(nowRan.keys())
          .map(n => device.rows.get(n).intention)
        val filed = filedOn(device)
        val whole = missesNothing(device)
        {
          ...truth,
          most: if (working and device.page == Live
            and not(truth.most.keys().contains(newRoom.work))) truth.most.put(newRoom.work, 0)
            else truth.most,
          drafts: drafts.exclude(started),
          everFiled: if (whole) truth.everFiled.union(filed) else truth.everFiled,
          filedAs: if (not(whole)) truth.filedAs else filed.mapBy(n =>
            if (truth.filedAs.keys().contains(n)
              and device.rows.get(n).intention <= spent.lines) truth.filedAs.get(n)
            else { worked: worked(device.rows, device.held.record, n, now),
              intention: device.rows.get(n).intention }),
          said: truth.said.keys().exclude(reopened).mapBy(n => truth.said.get(n)),
          card: if (device.page == Live) 0 else truth.card,
        }
      }),
      ranIn' = nowRan,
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
      record' = firstRecord,
      devices' = DEVICES.mapBy(id => { ...joins(newDevice(LENGTHS, false),
        { row: start.row, record: firstRecord }, 0), owes: false }),
      truths' = DEVICES.mapBy(_ => { ran: Map(), most: Map(), drafts: Set(),
        everFiled: Set(), filedAs: Map(), said: Map(), card: 0 }),
      ranIn' = Map(),
      spent' = { minutes: 0, presses: 0, lines: 0, answers: 0, troubles: 0 },
    }
  }

  val votes = votesIn(room.members)

  /// Nothing is due, on its way, or about to be said, so what shows is what stays.
  def isSettled(id: str): bool = {
    val device = devices.get(id)
    and {
      device.page == Live, device.online, quiet(device), not(isDue(device.shown.clock)),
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
      takes(device.shown.clock, command),
      spent.presses < BUDGET.presses,
      deviceMoves(id, presses(device, command, spent.presses + 1, votes, now),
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
        device.requests.head().press), troubled(device)),
    }
  }

  /// The room did as asked, and its answer is lost. The row is still on its way
  /// over the socket.
  action answerFails(id: str): bool = {
    val device = devices.get(id)
    nondet press = device.pending.oneOf()
    all {
      device.nothings.contains(press)
        or device.inbox.select(sent => sent.row.press == press) != [],
      canFail(device),
      deviceMoves(id, settles({ ...device, nothings: device.nothings.exclude(Set(press)) },
        press), troubled(device)),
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
        device.inbox.head(), now), spent),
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
        press), spent),
    }
  }

  /// An answer comes by a request of its own, so it can pass rows that the room
  /// wrote earlier and that are still on the socket.
  action answerOvertakesFor(id: str, press: int): bool = {
    val device = devices.get(id)
    val made = device.inbox.select(sent => sent.row.press == press)
    all {
      device.online,
      device.inbox != [],
      or { made != [], device.nothings.contains(press) },
      deviceMoves(id,
        if (made != []) receives(device, made.head(), now)
        else settles({ ...device, nothings: device.nothings.exclude(Set(press)) },
          press), spent),
    }
  }

  action answerOvertakes(id: str): bool = {
    nondet press = devices.get(id).pending.oneOf()
    answerOvertakesFor(id, press)
  }

  action pageRollsOver(id: str): bool = all {
    devices.get(id).page == Live,
    isDue(devices.get(id).shown.clock),
    deviceMoves(id, rollsOver(devices.get(id), votes, now), spent),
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
        if (device.online) roomHearsIntention(room, id, lineSent(device, FAULT, now)) else room,
        devices.put(id, { ...device, owes: false }), [], spent),
    }
  }

  /// The intention box is on the page in work, and while it is connecting.
  action typesIntention(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page != Shut,
      device.shown.clock.phase == Work,
      spent.lines < BUDGET.lines,
      deviceMoves(id, withRows(device,
        typedIntention(device.rows, device.shown.record.work, spent.lines + 1)),
        { ...spent, lines: spent.lines + 1 }),
    }
  }

  action typesNextIntention(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page != Shut,
      askedPomo(device, now) != 0,
      spent.lines < BUDGET.lines,
      deviceMoves(id, withRows(device,
        typedNext(device.rows, askedPomo(device, now), spent.lines + 1)),
        { ...spent, lines: spent.lines + 1 }),
    }
  }

  /// "Did you finish?" from the card, or later from the ledger.
  action answers(id: str, pomo: int, answer: Finished): bool = {
    val device = devices.get(id)
    val rows = answered(device.rows, device.held.record, pomo, answer)
    all {
      device.page != Shut,
      Set(askedPomo(device, now)).union(filedOn(device)).exclude(Set(0)).contains(pomo),
      spent.answers < BUDGET.answers,
      room' = room, record' = record, ranIn' = ranIn,
      devices' = devices.put(id, withRows(device, rows)),
      truths' = truths.put(id, { ...truths.get(id),
        said: truths.get(id).said.put(pomo, rows.get(pomo).finished) }),
      spent' = { ...spent, answers: spent.answers + 1 },
    }
  }

  action answersAny(id: str): bool = {
    nondet pomo = devices.get(id).rows.keys().oneOf()
    nondet answer = Set(SaidFinished, SaidStillGoing).oneOf()
    answers(id, pomo, answer)
  }

  /// Whether the call's half has something to tell the room.
  def aboutToSpeak(device: Device): bool =
    device.page == Live and isOn(device.half, device.shown.clock) != device.half.said

  action minutePasses = all {
    spent.minutes < BUDGET.minutes,
    room.alarmIn > 0,
    DEVICES.forall(id => {
      val device = devices.get(id)
      and {
        device.page == Live implies not(isDue(device.shown.clock)),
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
      def plusOne(counts) = counts.put(room.work,
        1 + (if (counts.keys().contains(room.work)) counts.get(room.work) else 0))
      all {
        room' = roomAged(room),
        record' = record,
        devices' = DEVICES.mapBy(id => deviceAged(devices.get(id))),
        truths' = DEVICES.mapBy(id => {
          val truth = truths.get(id)
          {
            ...truth,
            ran: if (working and isThere(id)) plusOne(truth.ran) else truth.ran,
            most: if (working and truth.most.keys().contains(room.work))
              plusOne(truth.most) else truth.most,
          }
        }),
        ranIn' = if (not(working)) ranIn
          else ranIn.setBy(record.work, works => works.union(Set(room.work))),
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
      room' = if (device.online and device.page == Live) roomCloses(room, id) else room,
      record' = record, ranIn' = ranIn,
      devices' = devices.put(id, shuts(device)),
      truths' = truths.put(id, { ...truths.get(id), card: askedPomo(device, now) }),
      spent' = { ...spent, troubles: spent.troubles + 1 },
    }
  }

  action opensPage(id: str): bool = {
    val device = devices.get(id)
    all {
      device.page == Shut,
      moves(if (device.online) roomOpens(room, id) else room,
        devices.put(id, if (device.online) joins(device, { row: room.row, record: record }, now) else waits(device)), [], spent),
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
      device.shown.clock.callOpen or half.micAllowed != device.half.micAllowed,
      half != device.half,
      deviceMoves(id, { ...device, half: half }, spent),
    }
  }

  /// The device tells the room its place on the call when it changes, once.
  action tellsPlace(id: str): bool = {
    val device = devices.get(id)
    val on = isOn(device.half, device.shown.clock)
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

  // Each reads what a device holds, not what it shows, so a press that is on its
  // way is no excuse.

  def workedIn(id: str): Set[int] = truths.get(id).ran.keys()
  def ledgerOf(id: str): Set[int] =
    pomosIn(devices.get(id).rows, devices.get(id).held.record, now)
  def workedOn(id: str, pomo: int): int =
    worked(devices.get(id).rows, devices.get(id).held.record, pomo, now)
  def phasesOf(pomo: int): Set[int] =
    if (ranIn.keys().contains(pomo)) ranIn.get(pomo) else Set()
  def pomosOf(id: str, work: int): Set[int] =
    ledgerOf(id).filter(n => phasesOf(n).contains(work))

  /// Promise 3: a work phase that ran a minute with the device there is in a pomo.
  val noWorkLost = DEVICES.forall(id =>
    isSettled(id) implies workedIn(id).forall(work => pomosOf(id, work) != Set()))

  /// Promise 3: and in one pomo only.
  val noWorkTwice = DEVICES.forall(id =>
    workedIn(id).forall(work => pomosOf(id, work).size() <= 1))

  /// Promise 3: and that pomo is of no other work phase.
  val noWorkMerged = DEVICES.forall(id => ledgerOf(id).forall(n => phasesOf(n).size() <= 1))

  /// Stronger than promise 3: every minute the device was there for is counted, and
  /// no more than the phase ran from when it first was. `specs/pomoduo.qnt` asks for
  /// the first number exactly, which leaves no room for time spent away.
  val everyMinuteCounted = DEVICES.forall(id =>
    isSettled(id) implies workedIn(id).forall(work => {
      val minutes = pomosOf(id, work).fold(0, (sum, n) => sum + workedOn(id, n))
      truths.get(id).ran.get(work) <= minutes and minutes <= truths.get(id).most.get(work)
    }))

  /// Once everything has arrived, a device holds the room's record.
  val recordsAgree = DEVICES.forall(id => isSettled(id) implies {
    val device = devices.get(id)
    and {
      device.held.record.work == record.work,
      record.works.keys().forall(n => workIn(device.held.record, n) == record.works.get(n)),
    }
  })

  /// Every press is counted as answered once nothing is on its way.
  val pressesAreAnswered = DEVICES.forall(id =>
    isSettled(id) implies devices.get(id).pending == Set())

  /// Once everything has arrived, a device shows the room's clock.
  val devicesAgree = DEVICES.forall(id =>
    isSettled(id) implies devices.get(id).shown.clock == room.row.clock)

  /// Promise 1: the room never has a next intention that no work has started on.
  /// Answers have no way there at all: no request in this model carries one.
  val friendSeesIntentionOnly = DEVICES.forall(id =>
    not(truths.get(id).drafts.contains(room.members.get(id).intention)))

  /// Promise 4: a pomo stays as it was filed, until someone goes back into it. The
  /// person can still type its intention, for as long as their page shows a jump back
  /// that the room has not taken.
  val ignoringChangesNothing = DEVICES.forall(id => {
    val filedAs = truths.get(id).filedAs
    missesNothing(devices.get(id)) implies filedAs.keys().forall(n => filedAs.get(n)
      == { worked: workedOn(id, n), intention: devices.get(id).rows.get(n).intention })
  })

  /// Promise 4: a pomo once filed is never dropped. Nobody deletes one here.
  val filedStaysFiled = DEVICES.forall(id =>
    missesNothing(devices.get(id)) implies truths.get(id).everFiled.subseteq(ledgerOf(id)))

  def answerOn(id: str, pomo: int): Finished =
    finishedIn(devices.get(id).rows, devices.get(id).held.record, pomo)

  /// Promise 5: an answer is there only because the person gave it.
  val noAnswerGuessed = DEVICES.forall(id => ledgerOf(id).forall(n =>
    isSettled(id) and answerOn(id, n) != NotAnswered implies
      truths.get(id).said.keys().contains(n) and truths.get(id).said.get(n) == answerOn(id, n)))

  /// Promise 6: a page that closed with the card up shows it when it opens again,
  /// before it has reached the room.
  val cardNeedsNoRoom = DEVICES.forall(id =>
    devices.get(id).page == Connecting and truths.get(id).card != 0
      implies askedPomo(devices.get(id), now) == truths.get(id).card)
}
