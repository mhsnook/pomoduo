/// What the room does around its clock: `handle` in `src/shared/session.ts`.
///
/// Every member is in the map from the start, and `listed` says whether they are
/// on the roster. One socket stands for all of a member's devices. A session
/// starts with a fresh clock row, where the app writes the first row at the
/// first command. A video's length is left out.
module session {
  import vote.* from "./vote"
  import clock.* from "./clock"

  /// The clock row, and the change that made it. `press` is the id of the
  /// command, or 0 when the room made the change itself.
  type Row = {
    revision: int,
    clock: Clock,
    command: Command,
    press: int,
    // how long ago a stopped clock changed; a running one never needs it
    ago: int,
  }

  type Member = {
    listed: bool,
    here: bool,
    intention: int,
    pick: Pick,
    onCall: bool,
    // how long since the room last heard from a member who is away
    quiet: int,
  }

  type Room = {
    row: Row,
    members: str -> Member,
    sockets: Set[str],
    // how long the session has been empty, or -1 while it is occupied
    emptyFor: int,
    // when the room next wakes on its own, or NEVER
    alarmIn: int,
    // For checking only. Which work phase the clock is in, or was in last; how
    // many there have been; and those that ran for a minute.
    work: int,
    works: int,
    ran: Set[int],
  }

  /// The room after an event, and the clock rows it wrote, in order.
  type Handled = { room: Room, rows: List[Row] }

  pure val NEVER = 1000
  /// How long a member who is away stays on the roster. Ten minutes in the app,
  /// which is under one work phase and one break, as this is.
  pure val GONE_AFTER = 2

  pure val stranger: Member =
    { listed: false, here: false, intention: 0, pick: NoPick, onCall: false, quiet: 0 }

  /// What a session holds before its first command.
  pure def firstRow(lengths: Lengths): Row =
    { revision: 0, clock: freshClock(lengths), command: simply(End), press: 0, ago: 0 }

  pure def newRoom(devices: Set[str], lengths: Lengths): Room = {
    row: firstRow(lengths),
    members: devices.mapBy(_ => stranger),
    sockets: Set(),
    emptyFor: -1,
    alarmIn: NEVER,
    work: 1,
    works: 1,
    ran: Set(),
  }

  pure def grace(clock: Clock): int = clock.lengths.work + clock.lengths.rest

  pure def votesIn(members: str -> Member): Votes = {
    pure val here = members.keys().filter(id => members.get(id).listed and members.get(id).here)
    {
      here: here.size(),
      dance: here.filter(id => members.get(id).pick == PickDance).size(),
      yap: here.filter(id => members.get(id).pick == PickYap).size(),
    }
  }

  pure def awayIds(room: Room): Set[str] =
    room.members.keys().filter(id => room.members.get(id).listed and not(room.members.get(id).here))

  /// When each job is due, counted from now.
  pure def jobs(room: Room): Set[int] =
    (if (room.row.clock.running) Set(room.row.clock.left) else Set())
      .union(awayIds(room).map(id => GONE_AFTER - room.members.get(id).quiet))
      .union(if (room.emptyFor >= 0) Set(grace(room.row.clock) - room.emptyFor) else Set())

  /// Every event ends by setting the one alarm for the first job.
  pure def alarmSet(room: Room): Room =
    { ...room, alarmIn: jobs(room).fold(NEVER, (first, due) => if (due < first) due else first) }

  pure def lastThatRan(room: Room): int =
    room.ran.fold(0, (last, id) => if (id > last) id else last)

  /// Which work phase the clock is in after a change, for checking only. A jump
  /// back into work goes on with the one before the break. A jump back out of
  /// work that never ran a minute leaves no trace of it.
  pure def workAfter(room: Room, after: Clock, command: Command): int = {
    pure val before = room.row.clock.phase
    if (command.does == End) room.works + 1
    else if (before == Break and after.phase == Work and not(jumpsBack(command))) room.works + 1
    else if (before == Work and after.phase == Break and jumpsBack(command)
      and not(room.ran.contains(room.work)) and room.ran != Set()) lastThatRan(room)
    else room.work
  }

  /// Writes one clock change, and what follows from it: everyone comes off a call
  /// that closes, and off the roster when the session ends.
  pure def changed(handled: Handled, command: Command, press: int): Handled = {
    pure val held = handled.room
    pure val before = held.row.clock
    pure val after = apply(before, command, votesIn(held.members))
    pure val row =
      { revision: held.row.revision + 1, clock: after, command: command, press: press, ago: 0 }
    pure val callCloses = before.callOpen and not(after.callOpen)
    pure val members = held.members.keys().mapBy(id => {
      pure val member = held.members.get(id)
      if (command.does == End) stranger
      else if (callCloses) { ...member, onCall: false }
      else member
    })
    pure val work = workAfter(held, after, command)
    {
      room: { ...held, row: row, members: members, work: work,
        works: if (work > held.works) work else held.works },
      rows: handled.rows.append(row),
    }
  }

  pure def withAlarm(handled: Handled): Handled = { ...handled, room: alarmSet(handled.room) }

  pure def roomHearsCommand(room: Room, command: Command, press: int): Handled =
    withAlarm(
      if (takes(room.row.clock, command)) changed({ room: room, rows: [] }, command, press)
      else { room: room, rows: [] })

  pure def writeMember(room: Room, id: str, member: Member): Room =
    alarmSet({ ...room, members: room.members.put(id,
      { ...member, listed: true, here: room.sockets.contains(id) }) })

  pure def roomHearsIntention(room: Room, id: str, line: int): Room = {
    pure val member = room.members.get(id)
    if (member.listed and member.intention == line) room
    else writeMember(room, id, { ...member, intention: line, quiet: 0 })
  }

  pure def roomHearsPick(room: Room, id: str, pick: Pick): Room =
    if (room.members.get(id).pick == pick) room
    else writeMember(room, id, { ...room.members.get(id), pick: pick })

  /// Written as sent, whether or not the call is open and the member is here.
  pure def roomHearsVoice(room: Room, id: str, onCall: bool): Room =
    if (room.members.get(id).listed and room.members.get(id).onCall == onCall) room
    else writeMember(room, id, { ...room.members.get(id), onCall: onCall, quiet: 0 })

  pure def presence(room: Room, id: str): Room = {
    pure val member = room.members.get(id)
    pure val here = room.sockets.contains(id)
    if (not(member.listed) or member.here == here) room
    else { ...room, members: room.members.put(id,
      { ...member, here: here, quiet: 0, onCall: if (here) member.onCall else false }) }
  }

  pure def roomOpens(room: Room, id: str): Room =
    alarmSet(presence({ ...room, sockets: room.sockets.union(Set(id)), emptyFor: -1 }, id))

  pure def roomCloses(room: Room, id: str): Room = {
    pure val left = presence({ ...room, sockets: room.sockets.exclude(Set(id)) }, id)
    alarmSet({ ...left, emptyFor: if (left.sockets == Set()) 0 else left.emptyFor })
  }

  /// The alarm does whatever is due: forget the long gone, roll over, end.
  pure def roomWakes(room: Room): Handled = {
    pure val gone = awayIds(room).filter(id => room.members.get(id).quiet >= GONE_AFTER)
    pure val forgotten = { ...room, members: room.members.keys().mapBy(id =>
      if (gone.contains(id)) stranger else room.members.get(id)) }
    pure val rolled =
      if (isDue(room.row.clock)) changed({ room: forgotten, rows: [] }, simply(Rollover), 0)
      else { room: forgotten, rows: [] }
    pure val over = rolled.room.sockets == Set() and rolled.room.emptyFor >= grace(rolled.room.row.clock)
    withAlarm(
      if (over) changed({ ...rolled, room: { ...rolled.room, emptyFor: -1 } }, simply(End), 0)
      else rolled)
  }

  /// A minute passes.
  pure def rowAged(row: Row): Row =
    { ...row, clock: aged(row.clock), ago: if (row.clock.running) 0 else row.ago + 1 }
  pure def roomAged(room: Room): Room = {
    ...room,
    row: rowAged(room.row),
    members: room.members.keys().mapBy(id => {
      pure val member = room.members.get(id)
      if (member.listed and not(member.here)) { ...member, quiet: member.quiet + 1 } else member
    }),
    emptyFor: if (room.emptyFor >= 0) room.emptyFor + 1 else room.emptyFor,
    alarmIn: if (room.alarmIn == NEVER) NEVER else room.alarmIn - 1,
    ran: if (room.row.clock.phase == Work and room.row.clock.running)
      room.ran.union(Set(room.work)) else room.ran,
  }
}
