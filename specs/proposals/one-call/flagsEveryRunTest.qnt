/// Every run of the two machines together. `search.sh` runs this.
module flagsEveryRunTest {
  import clock.* from "../../clock"
  import place.* from "./place"
  import flags.* from "./flags"

  pure val everything = reached(_ => true)
  /// Runs with none of the first three paths of `flagsTest.qnt` in them.
  pure def isPlain(both: Both): bool = and {
    not(both.flags.joining and not(both.clock.callOpen)),
    not(both.half.place == NotOn and both.flags.of.listening),
    not(both.flags.of.hungUp and both.flags.of.answered and not(both.flags.granted)),
  }
  pure val plain = reached(both => isPlain(both))

  run nothingMoreIsReachedTest = assert(and {
    nextOf(everything).subseteq(everything),
    nextOf(plain).filter(both => isPlain(both)).subseteq(plain),
  })

  run otherwiseTheTwoAreTheSameTest = assert(plain.forall(both => sameToEveryone(both)))

  run theFlagsReachFortyNineSettingsTest =
    assert(everything.map(both => both.flags.of).size() == 49)
  run thePlaceReachesTenTest = assert(everything.map(both => both.half.place).size() == 10)

  pure def someFlags(holds: Both => bool): bool = everything.exists(both => holds(both))

  /// Settings that mean nothing in the diagram and that a run reaches.
  run settingsThatMeanNothingAreReachedTest = assert(and {
    // the call is closed, and you have picked it up
    someFlags(both => not(both.clock.callOpen) and both.flags.of.answered),
    // the call is closed, and you are listening
    someFlags(both => not(both.clock.callOpen) and both.flags.of.listening),
    // you are up, and not on the call
    someFlags(both => both.flags.of.live and not(flagsOn(both.flags, both.clock))),
    // you are up, and slow to come up
    someFlags(both => both.flags.of.live and both.flags.of.slow),
    // you have picked up, and hung up
    someFlags(both => both.flags.of.answered and both.flags.of.hungUp),
  })

  run settingsNoRunReachesTest = assert(not(someFlags(both => not(both.clock.callOpen)
    and (both.flags.of.hungUp or both.flags.of.live or both.flags.of.slow))))

  /// `noMicBeforeBreak`: the call a session opens with waits for a press, and for the
  /// browser's answer to it. Here the clock goes anywhere, a session's end included.
  run theOpeningCallWaitsForAPressTest = assert(everything.forall(both =>
    Set(opening, working, yapBreak).forall(clock => {
      pure val turned = halfAfter(both.half, ClockMoves(both.clock.phase), clock)
      (clock == opening and isOn(turned)) implies (both.clock == opening and isOn(both.half))
    }) and (both.clock == opening implies pageEvents.exclude(Set(PicksUp)).forall(event =>
      isOn(halfAfter(both.half, event, opening)) implies
        (isOn(both.half) or both.half.place == Asking)))))
}
