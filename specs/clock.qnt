/// The shared clock: `src/shared/clock.ts`, through `apply`.
///
/// Time is in ticks, and a tick stands for a minute: the size of a jump, and
/// the length under which a pomo is dropped. The clock holds what is left
/// rather than the time it ends at, so two clocks end together exactly when they
/// have the same left. A running clock can have less than none left, for as long
/// as nobody has rolled it over. The playlists' places are left out.
module clock {
  import vote.* from "./vote"

  type Phase = Work | Break
  type Lengths = { work: int, rest: int }

  type Clock = {
    phase: Phase,
    running: bool,
    left: int,
    lengths: Lengths,
    kind: Kind,
    tally: Tally,
    callOpen: bool,
  }

  type CommandType = Start | Pause | Nudge | Stretch | Skip | Reset | SetLengths | Rollover | End

  /// `by` is the ticks of a nudge or a stretch, and `lengths` is read by
  /// SetLengths alone.
  type Command = { does: CommandType, by: int, lengths: Lengths }

  pure val noLengths: Lengths = { work: 0, rest: 0 }
  pure def simply(does: CommandType): Command = { does: does, by: 0, lengths: noLengths }
  pure def nudge(by: int): Command = { does: Nudge, by: by, lengths: noLengths }
  pure def stretch(by: int): Command = { does: Stretch, by: by, lengths: noLengths }

  pure def jumpsBack(command: Command): bool = command.does == Nudge and command.by < 0

  pure def freshClock(lengths: Lengths): Clock = {
    phase: Work,
    running: false,
    left: lengths.work,
    lengths: lengths,
    kind: Dance,
    tally: freshTally,
    callOpen: true,
  }

  pure def other(phase: Phase): Phase = if (phase == Work) Break else Work
  pure def lengthOf(clock: Clock, phase: Phase): int =
    if (phase == Work) clock.lengths.work else clock.lengths.rest

  pure def remaining(clock: Clock): int = if (clock.left > 0) clock.left else 0
  pure def elapsed(clock: Clock): int = {
    pure val gone = lengthOf(clock, clock.phase) - remaining(clock)
    if (gone > 0) gone else 0
  }
  pure def isFresh(clock: Clock): bool =
    not(clock.running) and clock.left == lengthOf(clock, clock.phase)
  pure def isYapBreak(clock: Clock): bool = clock.phase == Break and clock.kind == Yap
  pure def isDue(clock: Clock): bool = clock.running and clock.left <= 0

  /// Settles a phase just moved into. `voted` is false for a jump back, which
  /// returns to a break and keeps its kind.
  pure def enterPhase(clock: Clock, votes: Votes, voted: bool): Clock = {
    pure val settled =
      if (clock.phase == Break and voted) {
        pure val decided = decide(votes, clock.tally)
        { ...clock, kind: decided.kind, tally: decided.tally }
      } else clock
    { ...settled, callOpen: isYapBreak(settled) }
  }

  pure def nextPhase(clock: Clock, running: bool, votes: Votes): Clock = {
    pure val upcoming = other(clock.phase)
    enterPhase(
      { ...clock, phase: upcoming, left: lengthOf(clock, upcoming), running: running }, votes, true)
  }

  pure def nudged(clock: Clock, by: int, votes: Votes): Clock = {
    pure val full = lengthOf(clock, clock.phase)
    pure val target = elapsed(clock) + by
    if (target >= full) nextPhase(clock, clock.running, votes)
    else if (target >= 0) { ...clock, left: full - target }
    else {
      pure val previous = other(clock.phase)
      pure val most = lengthOf(clock, previous)
      pure val under = if (-target < most) -target else most
      enterPhase({ ...clock, phase: previous, left: under }, votes, false)
    }
  }

  /// Whether a command does anything, which is `apply` not answering null.
  pure def takes(clock: Clock, command: Command): bool = {
    if (command.does == Start) not(clock.running)
    else if (command.does == Pause) clock.running
    else if (command.does == Rollover) isDue(clock)
    else true
  }

  /// One command applied now. Only for a command the clock `takes`.
  pure def apply(clock: Clock, command: Command, votes: Votes): Clock = {
    if (command.does == Start)
      { ...clock, running: true, callOpen: if (clock.phase == Work) false else clock.callOpen }
    else if (command.does == Pause)
      { ...clock, running: false, left: remaining(clock) }
    else if (command.does == Nudge)
      nudged(clock, command.by, votes)
    else if (command.does == Stretch)
      if (remaining(clock) + command.by <= 0) nextPhase(clock, clock.running, votes)
      else { ...clock, left: remaining(clock) + command.by }
    else if (command.does == Skip)
      nextPhase(clock, true, votes)
    else if (command.does == Reset)
      { ...clock, running: false, left: lengthOf(clock, clock.phase) }
    else if (command.does == SetLengths) {
      pure val upcoming = { ...clock, lengths: command.lengths }
      if (isFresh(clock)) { ...upcoming, left: lengthOf(upcoming, clock.phase) } else upcoming
    } else if (command.does == End)
      freshClock(clock.lengths)
    else {
      // a rollover chains from the exact end, so a late one lands in the same place
      pure val upcoming = other(clock.phase)
      enterPhase(
        { ...clock, phase: upcoming, left: clock.left + lengthOf(clock, upcoming) }, votes, true)
    }
  }

  /// A minute passes.
  pure def aged(clock: Clock): Clock =
    if (clock.running) { ...clock, left: clock.left - 1 } else clock
}
