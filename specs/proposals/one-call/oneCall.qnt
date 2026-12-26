/// Who is in the session and on the call, as `roomCheck.qnt` has it, with each of
/// the three ideas behind a switch of its own. With every switch off this is the
/// app as built.
///
/// Two things are here that `roomCheck.qnt` leaves out, because the ideas turn on
/// them. A page can show a clock that the room has not reached yet, by its own
/// press or its own timer. And a member can have a second page, in another tab.
module oneCall {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"
  import place.* from "./place"
  import room.* from "./room"
  import rules.* from "./rules"

  /// What a page last told the room of its place. `Unsaid` is one to say again.
  type Told = ToldOn | ToldOff | Unsaid

  type Page = {
    open: bool,
    online: bool,
    shown: Clock,
    // the clocks the room wrote while the connection was lost
    missed: List[Clock],
    // a press the room has not answered, at most one
    sent: List[Command],
    half: Half,
    pick: Pick,
    told: Told,
    // whether a word of this page's is on its way
    waiting: bool,
  }

  type Word = { page: str, on: bool }

  /// Which ideas this run has. It is set at the start and never changes.
  var rules: Rules
  var room: Room
  var pages: str -> Page
  var words: Set[Word]

  pure val PAGES = Set("you", "friend", "yourOtherTab")
  pure val MEMBERS = Set("you", "friend")
  pure def ownerOf(id: str): str = if (id == "yourOtherTab") "you" else id
  pure val LENGTHS = { work: 2, rest: 1 }

  pure val shutPage: Page = {
    open: false, online: true, shown: freshClock(LENGTHS), missed: [], sent: [],
    half: newHalf, pick: NoPick, told: ToldOff, waiting: false,
  }

  /// As in `roomCheck.qnt`, so that the states stay finite.
  pure def wiped(after: Room): Room = {
    ...after,
    row: { ...after.row, revision: 0, command: simply(End), press: 0, ago: 0,
      clock: { ...after.row.clock, tally: freshTally } },
    work: 1, works: 1, ran: Set(),
  }

  // A page

  pure def onIt(page: Page): bool = page.open and isOn(page.half)

  pure def does(page: Page, event: Event): Page =
    { ...page, half: halfAfter(page.half, event, page.shown) }

  pure def shows(page: Page, clock: Clock): Page =
    does({ ...page, shown: clock }, ClockMoves(page.shown.phase))

  /// The room has this page's member off the call now, whatever it was told before. So
  /// a page that is on says so, and one with a word still on its way says where it is
  /// once that is answered.
  pure def startsAfresh(page: Page): Page =
    { ...page, told: if (onIt(page) or page.waiting) Unsaid else ToldOff }

  /// A clock row reaches a page.
  def hearsRow(page: Page, wasOpen: bool, clock: Clock): Page =
    if (not(page.open)) page
    else if (not(page.online)) { ...page, missed: page.missed.append(clock) }
    else {
      pure val now = shows(page, clock)
      if (rules.againWhenOpen and not(wasOpen) and clock.callOpen) startsAfresh(now) else now
    }

  /// A page's socket opens, once it has heard every row it missed.
  def greets(page: Page): Page = {
    pure val caughtUp = page.missed.foldl({ ...page, missed: [] }, (now, clock) => shows(now, clock))
    if (rules.greeting == SaysOffToo) { ...caughtUp, told: Unsaid }
    else if (rules.greeting == SaysWhereItIs) startsAfresh(caughtUp)
    else caughtUp
  }

  pure def needsSaying(page: Page): bool = page.open and match page.told {
    | ToldOn => not(onIt(page))
    | ToldOff => onIt(page)
    | Unsaid => true
  }

  // The room

  def hearsVoice(held: Room, id: str, on: bool): Room =
    if (rules.refuses) roomTakesVoice(held, id, on) else roomHearsVoice(held, id, on)

  /// The details a new socket brings with it. As built a page sends them when it
  /// first opens, and when a connection comes back it sends nothing.
  def hearsGreeting(held: Room, id: str, page: Page, first: bool): Room = {
    val listed = if (first or rules.greeting != SaysNothing) roomHearsIntention(held, id, 0) else held
    if (rules.greeting == SaysNothing or page.pick == NoPick) listed
    else roomHearsPick(listed, id, page.pick)
  }

  // Steps

  /// Every step ends here. `rows` are the clock rows the room wrote.
  action moves(newRoom: Room, newPages: str -> Page, rows: List[Row], newWords: Set[Word]): bool = all {
    rules' = rules,
    room' = wiped(newRoom),
    pages' = PAGES.mapBy(id =>
      rows.foldl({ page: newPages.get(id), wasOpen: room.row.clock.callOpen }, (heard, row) => {
        pure val clock = { ...row.clock, tally: freshTally }
        { page: hearsRow(heard.page, heard.wasOpen, clock), wasOpen: clock.callOpen }
      }).page),
    words' = newWords,
  }

  action begins(having: Rules): bool = all {
    rules' = having,
    room' = newRoom(MEMBERS, LENGTHS),
    pages' = PAGES.mapBy(_ => shutPage),
    words' = Set(),
  }

  def othersHere(id: str): bool = PAGES.exclude(Set(id)).exists(other =>
    ownerOf(other) == ownerOf(id) and pages.get(other).open and pages.get(other).online)
  def withoutSocket(id: str): Room =
    if (othersHere(id)) room else roomCloses(room, ownerOf(id))

  action opensPage(id: str): bool = {
    // its pick is the one on its row, if it is still on the roster
    val page = greets({ ...shutPage, open: true, pick: room.members.get(ownerOf(id)).pick,
      half: { ...newHalf, mic: pages.get(id).half.mic } }.shows(room.row.clock))
    all {
      not(pages.get(id).open),
      pages.get(id).online,
      moves(hearsGreeting(roomOpens(room, ownerOf(id)), ownerOf(id), page, true),
        pages.put(id, page), [], words),
    }
  }

  action closesPage(id: str): bool = {
    val page = pages.get(id)
    all {
      page.open,
      moves(if (page.online) withoutSocket(id) else room,
        pages.put(id, { ...shutPage, online: page.online, half: { ...newHalf, mic: page.half.mic } }),
        [], words),
    }
  }

  action losesConnection(id: str): bool = {
    val page = pages.get(id)
    all {
      page.open, page.online,
      moves(withoutSocket(id), pages.put(id, { ...page, online: false }), [], words),
    }
  }

  action regainsConnection(id: str): bool = {
    val page = pages.get(id)
    val back = { ...page, online: true }
    all {
      not(page.online),
      if (not(page.open)) moves(room, pages.put(id, back), [], words)
      else moves(hearsGreeting(roomOpens(room, ownerOf(id)), ownerOf(id), page, false),
        pages.put(id, greets(back)), [], words),
    }
  }

  /// Everyone who can say their place has said it. A page waiting for an answer
  /// cannot yet.
  def allSaid: bool = PAGES.forall(id => needsSaying(pages.get(id)) implies pages.get(id).waiting)

  /// A press shows on its own page at once. Where nothing crosses it is in the
  /// room at once as well.
  action presses(id: str, command: Command): bool = {
    val page = pages.get(id)
    val handled = roomHearsCommand(room, command, 1)
    all {
      allSaid,
      page.open, page.online, page.sent == [],
      takes(page.shown, command),
      if (rules.crossing) moves(room, pages.put(id, { ...page, sent: [command] }
        .shows(apply(page.shown, command, votesIn(room.members)))), [], words)
      else all {
        handled.room.row.clock.left <= 3,
        moves(handled.room, pages, handled.rows, words),
      }
    }
  }

  action roomAnswers(id: str): bool = {
    val page = pages.get(id)
    all {
      page.sent != [],
      {
        val handled = roomHearsCommand(room, page.sent.head(), 1)
        all {
          handled.room.row.clock.left <= 3,
          moves(handled.room, pages.put(id, { ...page, sent: [] }), handled.rows, words),
        }
      }
    }
  }

  /// A page's own timer reaches the end before it hears from the room.
  action rollsOver(id: str): bool = {
    val page = pages.get(id)
    all {
      page.open,
      rules.crossing or not(page.online),
      isDue(page.shown),
      moves(room, pages.put(id,
        page.shows(apply(page.shown, simply(Rollover), votesIn(room.members)))), [], words),
    }
  }

  action wakes = {
    val handled = roomWakes(room)
    all { allSaid, room.alarmIn <= 0, moves(handled.room, pages, handled.rows, words) }
  }

  action picks(id: str, pick: Pick): bool = {
    val page = pages.get(id)
    all {
      page.open, page.online, page.pick != pick,
      moves(roomHearsPick(room, ownerOf(id), pick),
        pages.put(id, { ...page, pick: pick }), [], words),
    }
  }

  action usesCall(id: str, event: Event): bool = all {
    pages.get(id).open,
    moves(room, pages.put(id, does(pages.get(id), event)), [], words),
  }

  /// A page says its place. With no connection the word is lost.
  action says(id: str): bool = {
    val page = pages.get(id)
    val on = onIt(page)
    val told = { ...page, told: if (on) ToldOn else ToldOff }
    all {
      needsSaying(page),
      not(page.waiting),
      if (not(page.online)) moves(room, pages.put(id, told), [], words)
      else if (rules.crossing) moves(room, pages.put(id, { ...told, waiting: rules.oneAtATime }), [],
        words.union(Set({ page: id, on: on })))
      else moves(hearsVoice(room, ownerOf(id), on), pages.put(id, told), [], words),
    }
  }

  action hears(word: Word): bool = all {
    words.contains(word),
    moves(hearsVoice(room, ownerOf(word.page), word.on),
      pages.put(word.page, { ...pages.get(word.page), waiting: false }), [],
      words.exclude(Set(word))),
  }

  action hearsAny = {
    nondet word = words.oneOf()
    hears(word)
  }

  action minutePasses = all {
    room.alarmIn > 0,
    words == Set(),
    allSaid,
    PAGES.forall(id => pages.get(id).sent == [] and
      (pages.get(id).open implies not(isDue(pages.get(id).shown)))),
    moves(roomAged(room), PAGES.mapBy(id =>
      { ...pages.get(id), shown: aged(pages.get(id).shown) }), [], words),
  }

  // What can happen, in sizes

  pure val events: Set[Event] = Set(PicksUp, HangsUp, AsksForMic, MicAnswers(true),
    MicAnswers(false), Connects, Disconnects, MicStops)

  /// Nobody loses their connection, reloads, or has a second tab.
  action connected = {
    nondet id = MEMBERS.oneOf()
    nondet command = Set(simply(Start), simply(Pause), simply(Skip), nudge(-1), stretch(1)).oneOf()
    nondet pick = Set(NoPick, PickDance, PickYap).oneOf()
    nondet event = events.oneOf()
    any {
      opensPage(id), presses(id, command), roomAnswers(id), rollsOver(id), wakes,
      picks(id, pick), usesCall(id, event), says(id), hearsAny, minutePasses,
    }
  }

  action withDropouts = {
    nondet id = MEMBERS.oneOf()
    any { connected, losesConnection(id), regainsConnection(id) }
  }

  action step = {
    nondet id = MEMBERS.oneOf()
    any { withDropouts, closesPage(id) }
  }

  // Properties, as `roomCheck.qnt` has them

  def rowOf(id: str): Member = room.members.get(id)
  def pagesOf(id: str): Set[Page] = PAGES.filter(page => ownerOf(page) == id)
    .map(page => pages.get(page)).filter(page => page.open)

  val hereMeansSocket = MEMBERS.forall(id =>
    rowOf(id).listed implies rowOf(id).here == room.sockets.contains(id))
  val connectedMeansListed = room.sockets.forall(id => rowOf(id).listed)
  val closedMeansNobodyOn = not(room.row.clock.callOpen) implies
    MEMBERS.forall(id => not(rowOf(id).onCall))
  val awayMeansOffCall = MEMBERS.forall(id =>
    (rowOf(id).listed and not(rowOf(id).here)) implies not(rowOf(id).onCall))

  /// Everything is said, heard and answered, and nobody's timer is ahead.
  val atRest = and {
    words == Set(), allSaid, room.alarmIn > 0,
    PAGES.forall(id => pages.get(id).sent == []
      and (pages.get(id).open implies not(isDue(pages.get(id).shown)))),
  }

  /// The room has each member on the call exactly when a page of theirs is.
  val halvesAgree = atRest implies room.sockets.forall(id =>
    rowOf(id).onCall == pagesOf(id).exists(page => page.online and onIt(page)))

  /// The room still has the pick that was made on a member's page. For members with
  /// one page.
  val picksAgree = room.sockets.forall(id =>
    pagesOf(id).forall(page => rowOf(id).pick == page.pick))}
