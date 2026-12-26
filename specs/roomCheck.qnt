/// Who is in the session and on the call, on their own: the roster, the sockets,
/// the alarm, and both halves of each member's place on the call. Runs have no
/// limit on their length. The clock's own bookkeeping is wiped after every step,
/// so that the states stay finite: the bank, the revision, and how long a clock
/// has been stopped.
module roomCheck {
  import vote.* from "./vote"
  import clock.* from "./clock"
  import session.* from "./session"
  import call.* from "./call"

  /// Whether what a device says about its place on the call can arrive after a
  /// later change, or always comes first.
  const CROSSING: bool

  /// One device's page. It hears the room's clock at once, or when it is back.
  type Page = { open: bool, online: bool, half: Half }

  var room: Room
  var pages: str -> Page
  var voices: Set[{ id: str, on: bool }]

  pure val MEMBERS = Set("you", "friend")
  pure val LENGTHS = { work: 2, rest: 1 }

  pure def wiped(room: Room): Room = {
    ...room,
    row: { ...room.row, revision: 0, command: simply(End), press: 0, ago: 0,
      clock: { ...room.row.clock, tally: freshTally } },
    work: 1, works: 1, ran: Set(),
  }

  action moves(after: Room, now: str -> Page, said: Set[{ id: str, on: bool }]): bool = all {
    room' = wiped(after),
    pages' = MEMBERS.mapBy(id => {
      val page = now.get(id)
      { ...page, half: followed(page.half, room.row.clock, after.row.clock) }
    }),
    voices' = said,
  }

  action init = all {
    room' = newRoom(MEMBERS, LENGTHS),
    pages' = MEMBERS.mapBy(_ => { open: false, online: true, half: newHalf(false) }),
    voices' = Set(),
  }

  action opensPage(id: str): bool = {
    val page = pages.get(id)
    all {
      not(page.open),
      page.online,
      moves(roomHearsIntention(roomOpens(room, id), id, 0),
        pages.put(id, { ...page, open: true }), voices),
    }
  }

  action closesPage(id: str): bool = {
    val page = pages.get(id)
    all {
      page.open,
      moves(if (page.online) roomCloses(room, id) else room,
        pages.put(id, { ...page, open: false, half: newHalf(page.half.micAllowed) }), voices),
    }
  }

  action losesConnection(id: str): bool = {
    val page = pages.get(id)
    all {
      page.open, page.online,
      moves(roomCloses(room, id), pages.put(id, { ...page, online: false }), voices),
    }
  }

  action regainsConnection(id: str): bool = {
    val page = pages.get(id)
    all {
      not(page.online),
      moves(if (page.open) roomOpens(room, id) else room,
        pages.put(id, { ...page, online: true }), voices),
    }
  }

  def onIt(id: str): bool = pages.get(id).open and isOn(pages.get(id).half, room.row.clock)

  /// A page says its place in the same moment that it changes, so the clock does
  /// not move again before it has.
  def allSaid: bool = MEMBERS.forall(id =>
    pages.get(id).open implies onIt(id) == pages.get(id).half.said)

  action presses(id: str, command: Command): bool = {
    val handled = roomHearsCommand(room, command, 1)
    all {
      allSaid,
      room.sockets.contains(id),
      takes(room.row.clock, command),
      handled.room.row.clock.left <= 3,
      moves(handled.room, pages, voices),
    }
  }

  action wakes = all {
    allSaid,
    room.alarmIn <= 0,
    moves(roomWakes(room).room, pages, voices),
  }

  action picks(id: str, pick: Pick): bool = {
    all {
      room.sockets.contains(id),
      moves(roomHearsPick(room, id, pick), pages, voices),
    }
  }

  action usesCall(id: str, half: Half): bool = {
    val page = pages.get(id)
    all {
      page.open,
      room.row.clock.callOpen or half.micAllowed != page.half.micAllowed,
      moves(room, pages.put(id, { ...page, half: half }), voices),
    }
  }

  /// The device says its place when it changes, once, and never says it again.
  action says(id: str): bool = {
    val page = pages.get(id)
    val now = pages.put(id, { ...page, half: { ...page.half, said: onIt(id) } })
    all {
      page.open,
      onIt(id) != page.half.said,
      if (not(page.online)) moves(room, now, voices)
      else if (CROSSING) moves(room, now, voices.union(Set({ id: id, on: onIt(id) })))
      else moves(roomHearsVoice(room, id, onIt(id)), now, voices),
    }
  }

  action hears = {
    nondet voice = voices.oneOf()
    moves(roomHearsVoice(room, voice.id, voice.on), pages, voices.exclude(Set(voice)))
  }

  action minutePasses = all {
    room.alarmIn > 0,
    voices == Set(),
    allSaid,
    moves(roomAged(room), pages, voices),
  }

  /// Nobody loses their connection while their page is up.
  action connected = {
    nondet id = MEMBERS.oneOf()
    nondet command = Set(simply(Start), simply(Pause), simply(Skip), nudge(-1), stretch(1)).oneOf()
    nondet pick = Set(NoPick, PickDance, PickYap).oneOf()
    val half = pages.get(id).half
    nondet used = Set(pickUp(half), hangUp(half), { ...half, micAllowed: true }).oneOf()
    any {
      opensPage(id), closesPage(id), presses(id, command), wakes, picks(id, pick),
      usesCall(id, used), says(id), hears, minutePasses,
    }
  }

  action step = {
    nondet id = MEMBERS.oneOf()
    any { connected, losesConnection(id), regainsConnection(id) }
  }

  def isListed(id: str): bool = room.members.get(id).listed

  /// A member on the roster is here exactly when a socket carries their id.
  val hereMeansSocket = MEMBERS.forall(id =>
    isListed(id) implies room.members.get(id).here == room.sockets.contains(id))

  /// A device whose page is up and connected is on the roster.
  val connectedMeansListed = room.sockets.forall(id => isListed(id))

  /// The alarm is never later than the first thing due.
  val alarmCoversAll = jobs(room).forall(due => room.alarmIn <= due)

  /// With the call closed, nobody is on it.
  val closedMeansNobodyOn = not(room.row.clock.callOpen) implies
    MEMBERS.forall(id => not(room.members.get(id).onCall))

  /// Nobody away is on the call.
  val awayMeansOffCall = MEMBERS.forall(id =>
    (isListed(id) and not(room.members.get(id).here)) implies not(room.members.get(id).onCall))

  /// Once everything is said and heard, the room has each member where their own
  /// page has them.
  val halvesAgree = (voices == Set() and allSaid) implies room.sockets.forall(id =>
    pages.get(id).open implies room.members.get(id).onCall == onIt(id))

  /// The call a session opens with never joins on its own.
  val noMicBeforeBreak = MEMBERS.forall(id =>
    (onIt(id) and room.row.clock.phase == Work) implies pages.get(id).half.pickedUp)

  /// A session is empty for no longer than one work phase and one break.
  val emptySessionEnds = room.emptyFor <= grace(room.row.clock)
}

module roomInOrder { import roomCheck(CROSSING = false).* }

module roomCheckTest {
  import vote.* from "./vote"
  import clock.* from "./clock"
  import session.* from "./session"
  import call.* from "./call"
  import roomCheck(CROSSING = false) as inOrder
  import roomCheck(CROSSING = true) as crossing

  /// You on the call that a session opens with, before any work.
  run onTheCall = inOrder::init.then(inOrder::opensPage("you"))
    .then(inOrder::usesCall("you", pickUp(newHalf(false)))).then(inOrder::says("you"))

  run aLostSocketLeavesTheHalvesApartTest = onTheCall
    .then(inOrder::losesConnection("you")).then(inOrder::regainsConnection("you"))
    .expect(not(inOrder::halvesAgree))

  run aLongLostSocketLeavesYouOffTheRosterTest = inOrder::init
    .then(inOrder::opensPage("you")).then(inOrder::losesConnection("you"))
    .then(GONE_AFTER.reps(_ => inOrder::minutePasses)).then(inOrder::wakes)
    .then(inOrder::regainsConnection("you"))
    .expect(not(inOrder::connectedMeansListed))

  run aLateWordPutsYouOnAClosedCallTest = crossing::init.then(crossing::opensPage("you"))
    .then(crossing::usesCall("you", pickUp(newHalf(false)))).then(crossing::says("you"))
    .then(crossing::presses("you", simply(Start))).then(crossing::hears)
    .expect(not(crossing::closedMeansNobodyOn))

  run aLateWordPutsYouOnTheCallWhileAwayTest = crossing::init
    .then(crossing::opensPage("you"))
    .then(crossing::usesCall("you", pickUp(newHalf(false)))).then(crossing::says("you"))
    .then(crossing::closesPage("you")).then(crossing::hears)
    .expect(not(crossing::awayMeansOffCall))
}
