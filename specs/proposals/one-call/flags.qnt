/// The device's half of the call as built: the flags in
/// `src/client/session/call.tsx`, moved by the same events as `place.qnt`.
///
/// The eight are `answered`, `hungUp`, `asking`, `live`, `listening`, `slow`,
/// `notice` (whether there is one) and `wasOpen`. `granted` is the browser's
/// answer. `joining` is not state in the app: it is what an ask that is still out
/// will do when it is answered.
module flags {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import place.* from "./place"

  type Eight = {
    answered: bool, hungUp: bool, asking: bool, live: bool,
    listening: bool, slow: bool, notice: bool, wasOpen: bool,
  }
  type Flags = { of: Eight, granted: bool, joining: bool }

  pure val newFlags: Flags = {
    of: { answered: false, hungUp: false, asking: false, live: false,
      listening: false, slow: false, notice: false, wasOpen: false },
    granted: false, joining: false,
  }

  /// Worked out on each render.
  pure def flagsOn(flags: Flags, clock: Clock): bool =
    clock.callOpen and not(flags.of.hungUp)
      and (flags.of.answered or (flags.granted and clock.phase == Break))
  pure def flagsWaiting(flags: Flags, clock: Clock): bool =
    flagsOn(flags, clock) and not(flags.of.live)
  /// The page says that the mic has not reached the other side.
  pure def flagsLate(flags: Flags, clock: Clock): bool =
    flagsWaiting(flags, clock) and flags.of.slow and not(flags.of.notice)

  /// The call opening or closing resets all but `asking`.
  pure def flagsFollow(flags: Flags, clock: Clock): Flags =
    if (flags.of.wasOpen == clock.callOpen) flags
    else { ...flags, of: { ...newFlags.of, asking: flags.of.asking, wasOpen: clock.callOpen } }

  /// Whether the page offers it, or the browser can do it, right now.
  pure def flagsTake(flags: Flags, event: Event, clock: Clock): bool = {
    pure val on = flagsOn(flags, clock)
    pure val eight = flags.of
    match event {
      | ClockMoves(from) => true
      | PicksUp => clock.callOpen and not(on) and not(eight.asking)
      | HangsUp => on
      | AsksForMic => not(flags.granted) and not(eight.asking)
      | MicAnswers(yes) => eight.asking
      | BrowserAllows => not(flags.granted) and not(eight.asking)
      | Connects => on and not(eight.live)
      | Disconnects => on and eight.live
      | MicStops => on and not(eight.listening)
      | TenSecondsPass => on and not(eight.live) and not(eight.slow)
    }
  }

  pure def flagsMoved(flags: Flags, event: Event): Flags = {
    pure val eight = flags.of
    match event {
      | ClockMoves(from) => flags
      | PicksUp => {
          pure val cleared = { ...eight, slow: false, live: false, hungUp: false, notice: false }
          if (flags.granted) { ...flags, of: { ...cleared, listening: false, answered: true } }
          else { ...flags, of: { ...cleared, asking: true }, joining: true }
        }
      | HangsUp => { ...flags, of: { ...eight, hungUp: true } }
      | AsksForMic => { ...flags, of: { ...eight, notice: false, asking: true }, joining: false }
      | MicAnswers(yes) => {
          of: {
            ...eight, asking: false, listening: not(yes), notice: not(yes),
            answered: eight.answered or flags.joining,
            // a mic to send has not reached the other side yet
            live: eight.live and not(eight.listening and yes),
          },
          granted: yes, joining: false,
        }
      | BrowserAllows => { ...flags, granted: true }
      | Connects => { ...flags, of: { ...eight, live: true } }
      | Disconnects => { ...flags, of: { ...eight, live: false } }
      | MicStops => { ...flags, of: { ...eight, listening: true, notice: true } }
      | TenSecondsPass => { ...flags, of: { ...eight, slow: true } }
    }
  }

  /// One event, with the clock the device shows after it. Going on the call brings
  /// up a new connection, which is not live.
  pure def flagsAfter(flags: Flags, event: Event, clock: Clock): Flags = {
    pure val now = flagsFollow(flagsMoved(flags, event), clock)
    if (flagsOn(now, clock) and not(flagsOn(flags, clock)))
      { ...now, of: { ...now.of, live: false } }
    else now
  }

  // Both machines, moved together

  type Both = { flags: Flags, half: Half, clock: Clock }

  /// The call a session opens with, work with the call closed, and a yap break. For
  /// a call, a dance is the same as work.
  pure val opening: Clock = freshClock({ work: 2, rest: 1 })
  pure val working: Clock = { ...opening, running: true, callOpen: false }
  pure val yapBreak: Clock = { ...working, phase: Break, kind: Yap, callOpen: true }

  pure val firstBoth: Both = {
    flags: { ...newFlags, of: { ...newFlags.of, wasOpen: true } },
    half: halfAfter(newHalf, ClockMoves(Work), opening), clock: opening,
  }

  pure def does(both: Both, event: Event): Both = {
    ...both,
    flags: flagsAfter(both.flags, event, both.clock),
    half: halfAfter(both.half, event, both.clock),
  }
  pure def turns(both: Both, clock: Clock): Both = {
    flags: flagsAfter(both.flags, ClockMoves(both.clock.phase), clock),
    half: halfAfter(both.half, ClockMoves(both.clock.phase), clock),
    clock: clock,
  }

  /// On or off, listening or not, up or not, and whether an ask is out. The message
  /// after ten seconds is not compared.
  pure def sameToEveryone(both: Both): bool = {
    pure val on = flagsOn(both.flags, both.clock)
    and {
      on == isOn(both.half),
      both.flags.of.asking == (both.half.mic == BeingAsked),
      on implies both.flags.of.listening == isListening(both.half),
      on implies both.flags.of.live == isUp(both.half),
    }
  }

  // Every run there is

  pure val pageEvents: Set[Event] = Set(PicksUp, HangsUp, AsksForMic, MicAnswers(true),
    MicAnswers(false), BrowserAllows, Connects, Disconnects, MicStops, TenSecondsPass)

  pure def movesOf(both: Both): Set[Both] =
    pageEvents.filter(event => flagsTake(both.flags, event, both.clock))
      .map(event => both.does(event))

  /// The clock goes anywhere but from a break to the opening call, which is the
  /// session ending.
  pure def turnsOf(both: Both): Set[Both] =
    Set(opening, working, yapBreak)
      .filter(clock => not(both.clock == yapBreak and clock == opening))
      .map(clock => both.turns(clock))

  pure def nextOf(found: Set[Both]): Set[Both] =
    found.map(both => movesOf(both).union(turnsOf(both))).flatten()

  /// Everything reached by runs that stay inside `keep`. `STEPS` is enough to find
  /// it all, which `flagsEveryRunTest` checks.
  pure val STEPS = 20
  pure def reached(keep: Both => bool): Set[Both] =
    range(0, STEPS).foldl({ seen: Set(firstBoth), edge: Set(firstBoth) }, (found, _) => {
      pure val new = nextOf(found.edge).filter(both => keep(both)).exclude(found.seen)
      { seen: found.seen.union(new), edge: new }
    }).seen
}
