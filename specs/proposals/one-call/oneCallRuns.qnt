/// The ways into `oneCall.qnt` for `search.sh`, which looks for runs that nobody
/// named. The checker of every run needs each to be a module of its own.

/// Everything that can happen, for random runs.
module searchProposal {
  import rules.* from "./rules"
  import oneCall.* from "./oneCall"

  action init = begins(PROPOSAL)
  /// Everything but a reload, which is the one hole known to be left.
  action withNoReload = withDropouts
  action withReloads = step

  val listed = connectedMeansListed
  val closed = closedMeansNobodyOn
  val away = awayMeansOffCall
  val agree = halvesAgree
  val pickStands = picksAgree
  val here = hereMeansSocket
}

/// Ideas 2 and 3 as they were put, where nothing crosses.
module searchInOrder {
  import rules.* from "./rules"
  import oneCall.* from "./oneCall"

  action init = begins({ ...BOTH_IDEAS, crossing: false })
  action withReloads = step

  val listed = connectedMeansListed
  val closed = closedMeansNobodyOn
  val away = awayMeansOffCall
  val agree = halvesAgree
  val pickStands = picksAgree
  val here = hereMeansSocket
}

/// One page and its words, small enough for every run. Your mic is allowed. Your
/// friend is here throughout, never on the call, and presses straight into the room.
/// You miss three changes at most while your connection is lost.
module small {
  import clock.* from "../../clock"
  import session.* from "../../session"
  import place.* from "./place"
  import rules.* from "./rules"
  import oneCall.* from "./oneCall"

  const WITH: Rules

  action init = all {
    rules' = WITH,
    room' = MEMBERS.fold(newRoom(MEMBERS, LENGTHS), (held, id) =>
      roomHearsIntention(roomOpens(held, id), id, 0)),
    pages' = PAGES.mapBy(id =>
      if (id == "you") shows({ ...shutPage, open: true, half: { ...newHalf, mic: Allowed } },
        freshClock(LENGTHS))
      else shutPage),
    words' = Set(),
  }

  action friendPresses(command: Command): bool = {
    val handled = roomHearsCommand(room, command, 1)
    all { allSaid, takes(room.row.clock, command), moves(handled.room, pages, handled.rows, words) }
  }

  action onePage = {
    nondet command = Set(simply(Start), simply(Pause), simply(Skip)).oneOf()
    nondet event = Set(PicksUp, HangsUp).oneOf()
    all {
      pages.get("you").missed.length() < 3 or pages.get("you").online,
      any {
        presses("you", command), roomAnswers("you"), rollsOver("you"), friendPresses(command),
        wakes, usesCall("you", event), says("you"), hearsAny, minutePasses,
        losesConnection("you"), regainsConnection("you"),
      }
    }
  }

  val keeps = and {
    connectedMeansListed, closedMeansNobodyOn, awayMeansOffCall, halvesAgree, hereMeansSocket,
  }
}

module smallProposal {
  import rules.* from "./rules"
  import small(WITH = PROPOSAL).*
}
