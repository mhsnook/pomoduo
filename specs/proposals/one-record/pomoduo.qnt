/// The product twice over, side by side: once with presses that wait for the room
/// and once with presses that show at once. The same things happen to both, in the
/// same order, so whatever `optimistic` changes is there to see.
///
/// The promises are in docs/architecture.md. Here is where each is checked:
///
///   1  `friendSeesIntentionOnly`
///   3  `noWorkLost`, `everyMinuteCounted`
///   4  `filedStaysFiled`, `answersArePressed`
///   5  `answersArePressed`
///   6  the picture and the ledger are read from what is saved on the device, and
///      `reloadShowsTheSame`
///   10 every one of these, with one device
module pomoduo {
  import clock.* from "../../clock"
  import record.* from "./record"
  import notes.* from "./notes"
  import world.* from "./world"

  type Budget = { minutes: int, presses: int, lines: int, answers: int, troubles: int }

  const DEVICES: Set[str]
  const LENGTHS: Lengths
  const BUDGET: Budget

  /// By `optimistic`.
  var worlds: bool -> World
  var spent: Budget
  /// A mistake put in on purpose, or none.
  var fault: Fault

  /// For checking only. The minutes each work phase ran, and those each person was
  /// connected for; what they last pressed on each pomo; the lines that no work has
  /// begun with yet; and the pomos that a quiet device has shown as over.
  type Truth = {
    ran: int -> int,
    connected: str -> (int -> int),
    pressed: str -> (int -> Finished),
    drafts: Set[int],
    filed: str -> Set[int],
  }
  var truth: Truth

  pure val SETTINGS = Set(false, true)
  pure def countOf(counts: int -> int, work: int): int =
    if (counts.keys().contains(work)) counts.get(work) else 0

  def deviceOf(id: str, optimistic: bool): Device = worlds.get(optimistic).devices.get(id)
  def pictureOf(id: str, optimistic: bool): Rows = picture(deviceOf(id, optimistic), optimistic)
  def ledgerShown(id: str, optimistic: bool): int -> Pomo =
    ledgerOf(pictureOf(id, optimistic), deviceOf(id, optimistic).notes, id)
  def cardShows(id: str, optimistic: bool): bool =
    cardOn(pictureOf(id, optimistic), deviceOf(id, optimistic).notes, id)

  // Steps

  action moves(now: bool -> World, cost: Budget, seen: Truth): bool = all {
    worlds' = now,
    spent' = cost,
    fault' = fault,
    truth' = {
      ...seen,
      drafts: DEVICES.fold(seen.drafts, (drafts, id) => {
        val world = now.get(false)
        drafts.exclude(world.rows.works.keys().map(n => lineFor(world.devices.get(id).notes, n)))
      }),
      filed: DEVICES.mapBy(id => {
        val device = now.get(false).devices.get(id)
        val ledger = ledgerOf(picture(device, false), device.notes, id)
        if (not(isQuiet(device))) seen.filed.get(id)
        else seen.filed.get(id).union(ledger.keys().filter(n =>
          not(ledger.get(n).open) and ledger.get(n).minutes >= MIN_POMO))
      }),
    },
  }
  action happens(after: (World, bool) => World, cost: Budget): bool =
    moves(SETTINGS.mapBy(o => after(worlds.get(o), o)), cost, truth)

  action startsWith(mistake: Fault): bool = {
    val start = newWorld(DEVICES, LENGTHS)
    all {
      worlds' = SETTINGS.mapBy(_ => start),
      fault' = mistake,
      spent' = { minutes: 0, presses: 0, lines: 0, answers: 0, troubles: 0 },
      truth' = {
        ran: Map(), connected: DEVICES.mapBy(_ => Map()), pressed: DEVICES.mapBy(_ => Map()),
        drafts: Set(), filed: DEVICES.mapBy(_ => Set()),
      },
    }
  }

  action init = startsWith(NoFault)
  /// The mistake is there from now on.
  action withMistake(mistake: Fault): bool = all {
    worlds' = worlds, spent' = spent, truth' = truth, fault' = mistake,
  }

  /// Whether a thing can happen, in either setting.
  def inEither(can: (World, bool) => bool): bool =
    SETTINGS.exists(o => can(worlds.get(o), o))
  def isOpenPage(id: str): bool = worlds.get(false).devices.get(id).open
  def isOnline(id: str): bool = worlds.get(false).devices.get(id).online
  val oneMoreTrouble = { ...spent, troubles: spent.troubles + 1 }
  /// With no connection a request always fails, so it costs nothing.
  def troubleFor(id: str): Budget = if (isOnline(id)) oneMoreTrouble else spent
  def mayFail(id: str): bool = not(isOnline(id)) or spent.troubles < BUDGET.troubles

  // Each takes the same press, line or answer to both settings, so none of these
  // asks what a picture shows. `step` presses only what is there to press.

  action press(id: str, command: Command): bool = all {
    isOpenPage(id), spent.presses < BUDGET.presses,
    happens((w, _) => presses(w, id, { press: spent.presses + 1, command: command }),
      { ...spent, presses: spent.presses + 1 }),
  }
  action roomAnswers(id: str): bool = all {
    isOnline(id), inEither((w, _) => w.devices.get(id).requests != []),
    happens((w, _) => if (w.devices.get(id).requests == []) w else roomHears(w, id), spent),
  }
  action rowArrives(id: str): bool = all {
    isOnline(id), inEither((w, _) => w.devices.get(id).inbox != []),
    happens((w, _) => if (w.devices.get(id).inbox == []) w else nextArrives(w, id, fault), spent),
  }
  action answerOvertakes(id: str): bool = all {
    isOnline(id), inEither((w, _) => length(w.devices.get(id).inbox) > 1),
    happens((w, _) => if (w.devices.get(id).inbox == []) w else newestArrives(w, id, fault), spent),
  }
  action requestIsLost(id: str): bool = all {
    mayFail(id), inEither((w, _) => w.devices.get(id).requests != []),
    happens((w, _) => if (w.devices.get(id).requests == []) w else requestFails(w, id),
      troubleFor(id)),
  }
  action answerIsLost(id: str): bool = all {
    mayFail(id), inEither((w, _) => isTaken(w, id)),
    happens((w, _) => if (isTaken(w, id)) answerFails(w, id) else w, troubleFor(id)),
  }
  action tellsIntention(id: str): bool = all {
    inEither((w, o) => hasToTell(w.devices.get(id), id, o, fault)),
    happens((w, o) => tells(w, id, o, fault), spent),
  }
  action roomWakesUp = all {
    inEither((w, _) => roomIsDue(w)),
    happens((w, _) => if (roomIsDue(w)) roomWakes(w, fault) else w, spent),
  }

  action typesFor(id: str, work: int): bool = all {
    isOpenPage(id), spent.lines < BUDGET.lines,
    {
      val line = spent.lines + 1
      moves(SETTINGS.mapBy(o => types(worlds.get(o), id, work, line)),
        { ...spent, lines: line }, { ...truth, drafts: truth.drafts.union(Set(line)) })
    },
  }
  action answersFor(id: str, work: int, answer: Finished, onCard: bool): bool = all {
    isOpenPage(id), spent.answers < BUDGET.answers,
    {
      val pressed = truth.pressed.get(id)
      val had = if (pressed.keys().contains(work)) pressed.get(work) else NotAnswered
      moves(SETTINGS.mapBy(o => answers(worlds.get(o), id, work, answer, onCard, fault)),
        { ...spent, answers: spent.answers + 1 },
        { ...truth, pressed: truth.pressed.put(id,
          pressed.put(work, if (had == answer) NotAnswered else answer)) })
    },
  }

  action minutePasses = all {
    spent.minutes < BUDGET.minutes,
    SETTINGS.forall(o => canAMinutePass(worlds.get(o))),
    {
      val rows = worlds.get(false).rows
      val work = rows.work
      moves(SETTINGS.mapBy(o => aMinutePasses(worlds.get(o))),
        { ...spent, minutes: spent.minutes + 1 },
        if (not(workRuns(rows))) truth
        else {
          ...truth,
          ran: truth.ran.put(work, countOf(truth.ran, work) + 1),
          connected: DEVICES.mapBy(id => {
            val counts = truth.connected.get(id)
            if (isOpenPage(id) and isOnline(id)) counts.put(work, countOf(counts, work) + 1)
            else counts
          }),
        })
    },
  }

  action closesPage(id: str): bool = all {
    isOpenPage(id), spent.troubles < BUDGET.troubles,
    happens((w, _) => closes(w, id), oneMoreTrouble),
  }
  action opensPage(id: str): bool = all {
    not(isOpenPage(id)), happens((w, _) => opens(w, id), spent),
  }
  action connectionGoes(id: str): bool = all {
    isOnline(id), spent.troubles < BUDGET.troubles,
    happens((w, _) => losesConnection(w, id), oneMoreTrouble),
  }
  action connectionComesBack(id: str): bool = all {
    not(isOnline(id)), happens((w, _) => regainsConnection(w, id), spent),
  }

  // What there is to press, in either picture

  pure val commands: Set[Command] =
    Set(Start, Pause, Skip, Reset).map(does => simply(does))
      .union(Set(-1, 1).map(by => nudge(by)))
      .union(Set(-1, 1).map(by => stretch(by)))

  /// The intention box in work, and "Next up" in a break.
  def boxOf(rows: Rows): int = if (rows.clock.phase == Work) rows.work else rows.work + 1
  action typesAny(id: str): bool = {
    nondet optimistic = SETTINGS.oneOf()
    typesFor(id, boxOf(pictureOf(id, optimistic)))
  }
  action pressesAny(id: str): bool = {
    nondet command = commands.oneOf()
    all {
      SETTINGS.exists(o => takes(pictureOf(id, o).clock, command)),
      press(id, command),
    }
  }
  action answersCard(id: str): bool = {
    nondet optimistic = SETTINGS.oneOf()
    nondet answer = Set(SaidFinished, SaidStillGoing).oneOf()
    all {
      cardShows(id, optimistic),
      answersFor(id, pictureOf(id, optimistic).work, answer, true),
    }
  }
  action answersInLedger(id: str): bool = {
    nondet optimistic = SETTINGS.oneOf()
    val ledger = ledgerShown(id, optimistic)
    nondet work = ledger.keys().filter(n => not(ledger.get(n).open)).oneOf()
    nondet answer = Set(SaidFinished, SaidStillGoing).oneOf()
    answersFor(id, work, answer, false)
  }

  action step = {
    nondet id = DEVICES.oneOf()
    any {
      minutePasses, roomWakesUp,
      pressesAny(id), roomAnswers(id), rowArrives(id), answerOvertakes(id),
      requestIsLost(id), answerIsLost(id),
      typesAny(id), answersCard(id), answersInLedger(id), tellsIntention(id),
      closesPage(id), opensPage(id), connectionGoes(id), connectionComesBack(id),
    }
  }

  // Properties, of which docs/architecture.md has the promises

  def inBoth(holds: (World, bool) => bool): bool =
    SETTINGS.forall(o => holds(worlds.get(o), o))
  def isQuietIn(id: str, optimistic: bool): bool = isQuiet(deviceOf(id, optimistic))

  /// A device with nothing on its way shows the room's clock, and a ledger of the
  /// room's work rows and its own notes. So any two of them show the same.
  val quietMeansSame = inBoth((w, o) => DEVICES.filter(id => isQuietIn(id, o)).forall(id => and {
    pictureOf(id, o) == rolledOver(w.rows),
    ledgerShown(id, o) == ledgerOf(rolledOver(w.rows), w.devices.get(id).notes, id),
  }))

  /// From here, with no more presses or trouble, one alarm and two rounds of
  /// deliveries leave every device quiet and nothing more to say.
  val quietComes = inBoth((w, o) => {
    val rest = atRest(w, o, fault)
    not(roomIsDue(rest)) and DEVICES.forall(id => and {
      isQuiet(rest.devices.get(id)), not(hasToTell(rest.devices.get(id), id, o, fault)),
    })
  })

  temporal fair(happening: bool): bool = weakFair(happening, worlds)
  /// The same without the order of deliveries: however they fall, if each kind
  /// goes on happening while it can, every device is quiet in the end.
  temporal comesToRest = and {
    fair(roomWakesUp), DEVICES.forall(id => and {
      fair(roomAnswers(id)), fair(rowArrives(id)),
      fair(connectionComesBack(id)), fair(opensPage(id)),
    }),
  } implies eventually(always(DEVICES.forall(id => isQuietIn(id, false))))

  /// The room, the notes and the messages are the same whether or not a press shows
  /// at once.
  val picturesDoNotRipple = worlds.get(false) == worlds.get(true)

  /// Promise 1: the room never has a line that no work has begun with.
  val friendSeesIntentionOnly = inBoth((w, _) =>
    DEVICES.forall(id => not(truth.drafts.contains(w.rows.lines.get(id)))))

  /// Promise 3: a work phase that ran a minute with the person there is a pomo.
  val noWorkLost = inBoth((_, o) => DEVICES.filter(id => isQuietIn(id, o)).forall(id =>
    truth.connected.get(id).keys().subseteq(ledgerShown(id, o).keys())))

  /// Promise 3: with every minute they were there, and none the phase did not run.
  val everyMinuteCounted = inBoth((_, o) => DEVICES.filter(id => isQuietIn(id, o)).forall(id => {
    val ledger = ledgerShown(id, o)
    ledger.keys().forall(n => and {
      ledger.get(n).minutes >= countOf(truth.connected.get(id), n),
      ledger.get(n).minutes <= countOf(truth.ran, n),
    })
  }))

  /// Promise 4: a pomo is never dropped.
  val filedStaysFiled = inBoth((_, o) => DEVICES.filter(id => isQuietIn(id, o)).forall(id =>
    truth.filed.get(id).subseteq(ledgerShown(id, o).keys())))

  /// Promises 4 and 5: an answer is what the person last pressed, and stays so.
  val answersArePressed = inBoth((w, _) => DEVICES.forall(id => {
    val pressed = truth.pressed.get(id)
    val notes = w.devices.get(id).notes
    pressed.keys().union(notes.keys()).forall(n => noteOn(notes, n).finished
      == (if (pressed.keys().contains(n)) pressed.get(n) else NotAnswered))
  }))

  /// Promise 6: a reload with no connection shows what the page showed, less any
  /// press the room had not answered.
  val reloadShowsTheSame = inBoth((w, o) => DEVICES.forall(id => {
    val away = opens(closes(losesConnection(w, id), id), id)
    picture(away.devices.get(id), o) == picture(w.devices.get(id), false)
  }))

  // What random runs should reach, to say something

  val aPictureIsAhead = DEVICES.exists(id => pictureOf(id, true) != pictureOf(id, false))
  val twoPomosRan = DEVICES.exists(id => ledgerShown(id, false).keys().filter(n =>
    ledgerShown(id, false).get(n).minutes >= MIN_POMO).size() > 1)
  val theFriendSeesALine = DEVICES.exists(id => worlds.get(false).rows.lines.get(id) > 0)
  val cardWithNoRoom = DEVICES.exists(id => cardShows(id, false) and not(isOnline(id)))
  val aSessionEnded = worlds.get(false).rows.work > 100
  val workWasReopened = DEVICES.exists(id =>
    truth.filed.get(id).exists(n => isOpen(worlds.get(false).rows, n)))
}
