/// Mistakes put into the clock on purpose, to show that each check can fail.
module clockFaults {
  type ClockFault =
    | NoClockFault
    // A room of one holds a vote like any other.
    | SoloSpendsBank
    // A dance break leaves the call as it was.
    | DanceLeavesCallOpen
    // A jump back into a break takes the vote again.
    | JumpBackVotes
    // A rollover starts the next phase when it runs, not when the last one ended.
    | LateRolloverIsLate
}

/// The clock and the break vote on their own, with any command at any time and
/// any vote. Runs have no limit on their length: the one bound is on how much a
/// kind can bank, and how far a phase can be stretched.
module clockCheck {
  import vote.* from "./vote"
  import clock.* from "./clock"
  import clockFaults.*

  const CLOCK_FAULT: ClockFault

  var clock: Clock
  /// The change that made this clock.
  var last: { before: Clock, command: Command, votes: Votes }
  /// Whether work has started since the session began.
  var begun: bool

  pure def applied(before: Clock, command: Command, votes: Votes): Clock = {
    pure val after = apply(before, command, votes)
    pure val enteredBreak = before.phase == Work and after.phase == Break
    if (CLOCK_FAULT == SoloSpendsBank and enteredBreak and votes.here == 1)
      { ...after, tally: decide({ ...votes, here: 2 }, before.tally).tally }
    else if (CLOCK_FAULT == DanceLeavesCallOpen and enteredBreak)
      { ...after, callOpen: before.callOpen or after.callOpen }
    else if (CLOCK_FAULT == JumpBackVotes and enteredBreak and jumpsBack(command))
      enterPhase(after, votes, true)
    else if (CLOCK_FAULT == LateRolloverIsLate and command.does == Rollover)
      { ...after, left: lengthOf(after, after.phase) }
    else after
  }

  pure val someVotes: Set[Votes] =
    tuples(0.to(2), 0.to(2), 0.to(2)).filter(v => v._2 + v._3 <= v._1)
      .map(v => { here: v._1, dance: v._2, yap: v._3 })
  pure val someLengths: Set[Lengths] = Set({ work: 3, rest: 2 }, { work: 2, rest: 2 })
  pure val someCommands: Set[Command] =
    Set(Start, Pause, Skip, Reset, Rollover, End).map(does => simply(does))
      .union(Set(-3, -1, 1, 3).map(by => nudge(by)))
      .union(Set(-1, 1).map(by => stretch(by)))
      .union(someLengths.map(lengths => { does: SetLengths, by: 0, lengths: lengths }))

  action init = {
    val start = freshClock({ work: 3, rest: 2 })
    all {
      clock' = start,
      last' = { before: start, command: simply(End), votes: { here: 0, dance: 0, yap: 0 } },
      begun' = false,
    }
  }

  action does(command: Command, votes: Votes): bool = {
    val after = applied(clock, command, votes)
    all {
      takes(clock, command),
      after.left <= 5,
      after.tally.dance <= 2,
      after.tally.yap <= 2,
      clock' = after,
      last' = { before: clock, command: command, votes: votes },
      begun' = (command.does != End and (begun or after.running)),
    }
  }

  /// Nobody has to run a rollover on time.
  action minutePasses = all {
    clock.running,
    clock.left > -2,
    clock' = aged(clock),
    last' = { ...last, before: aged(clock), command: simply(SetLengths) },
    begun' = begun,
  }

  action step = {
    nondet command = someCommands.oneOf()
    nondet votes = someVotes.oneOf()
    any { does(command, votes), minutePasses }
  }

  /// A yap break has the call open. An open call is a yap break, or a session that
  /// has not started work.
  val callFollowsPhase = and {
    isYapBreak(clock) implies clock.callOpen,
    clock.callOpen implies
      (isYapBreak(clock) or (clock.phase == Work and not(clock.running) and not(begun))),
  }

  /// The kind of break changes only when work ends going forward, or at `end`.
  val kindSetOnEntry = last.before.kind != clock.kind implies
    or {
      last.command.does == End,
      last.before.phase == Work and clock.phase == Break and not(jumpsBack(last.command)),
    }

  /// However late a rollover runs, the phase after it ends at the same time.
  val sameNextEnd = isDue(clock) implies {
    val nobody = { here: 0, dance: 0, yap: 0 }
    applied(aged(clock), simply(Rollover), nobody) == aged(applied(clock, simply(Rollover), nobody))
  }

  /// A stopped clock is never past its end.
  val stoppedIsNotPast = clock.running or clock.left >= 0

  def jumpedInside: bool = last.command.does == Nudge and last.before.phase == clock.phase
  /// A jump inside a phase moves the end by exactly the jump.
  val jumpIsExact = jumpedInside implies clock.left == remaining(last.before) - last.command.by
  val jumpIsExactUnlessStretched =
    (jumpedInside and remaining(last.before) <= lengthOf(last.before, last.before.phase))
      implies clock.left == remaining(last.before) - last.command.by

  /// At most one kind has anything banked.
  val oneBank = clock.tally.dance == 0 or clock.tally.yap == 0

  /// Promise 10: a vote with fewer than two here changes no tally.
  val soloKeepsTally =
    (last.votes.here < 2 and last.command.does != End) implies clock.tally == last.before.tally

  /// Nobody banks a vote they did not cast.
  val silenceBanksNothing = and {
    clock.tally.dance <= last.before.tally.dance + last.votes.dance,
    clock.tally.yap <= last.before.tally.yap + last.votes.yap,
  }
}

module clockAsBuilt {
  import clockFaults.*
  import clockCheck(CLOCK_FAULT = NoClockFault).*
}

module clockCheckTest {
  import vote.* from "./vote"
  import clock.* from "./clock"
  import clockFaults.*
  import clockCheck(CLOCK_FAULT = NoClockFault) as asBuilt
  import clockCheck(CLOCK_FAULT = SoloSpendsBank) as soloSpendsBank
  import clockCheck(CLOCK_FAULT = DanceLeavesCallOpen) as danceLeavesCallOpen
  import clockCheck(CLOCK_FAULT = JumpBackVotes) as jumpBackVotes
  import clockCheck(CLOCK_FAULT = LateRolloverIsLate) as lateRollover

  pure val split: Votes = { here: 2, dance: 1, yap: 1 }
  pure val alone: Votes = { here: 1, dance: 0, yap: 1 }
  pure val quiet: Votes = { here: 2, dance: 0, yap: 0 }
  pure val back = nudge(-1)
  pure val skip = simply(Skip)

  /// With more left than the phase's length, a minute forward is two.
  run aJumpInAStretchedPhaseIsNotExactTest = asBuilt::init
    .then(asBuilt::does(stretch(1), quiet)).then(asBuilt::does(nudge(1), quiet))
    .expect(not(asBuilt::jumpIsExact))

  /// The bank is kept through a break alone, and spent once there is company.
  run theBankWaitsForCompanyTest = asBuilt::init
    .then(asBuilt::does(skip, split)).then(asBuilt::does(skip, split))
    .then(asBuilt::does(skip, alone)).then(asBuilt::does(skip, alone))
    .expect(asBuilt::clock.tally.yap == 1 and asBuilt::clock.kind == Dance)
    .then(asBuilt::does(skip, split))
    .expect(asBuilt::clock.kind == Yap and asBuilt::clock.tally.dance == 1)

  // Each of these has one mistake in it, and the check has to notice.

  run soloSpendsBankTest = soloSpendsBank::init
    .then(soloSpendsBank::does(skip, alone)).expect(not(soloSpendsBank::soloKeepsTally))
  run danceLeavesCallOpenTest = danceLeavesCallOpen::init
    .then(danceLeavesCallOpen::does(skip, split))
    .expect(not(danceLeavesCallOpen::callFollowsPhase))
  run jumpBackVotesTest = jumpBackVotes::init
    .then(jumpBackVotes::does(skip, split)).then(jumpBackVotes::does(skip, split))
    .then(jumpBackVotes::does(back, quiet)).expect(not(jumpBackVotes::kindSetOnEntry))
  run lateRolloverTest = lateRollover::init
    .then(lateRollover::does(simply(Start), quiet))
    .then(3.reps(_ => lateRollover::minutePasses)).expect(not(lateRollover::sameNextEnd))
}
