/// The one value beside the eight flags: each place where they part.
module flagsTest {
  import clock.* from "../../clock"
  import place.* from "./place"
  import flags.* from "./flags"

  pure val wentOut = firstBoth.does(PicksUp).turns(working)

  /// The mic is asked for on one call, and the answer comes on the next. As built
  /// that puts you on it.
  run anAnswerFromTheLastCallPutsYouOnThisOneTest = {
    pure val late = wentOut.turns(yapBreak).does(MicAnswers(false))
    assert(flagsOn(late.flags, late.clock) and not(isOn(late.half)))
  }

  /// An ask ahead is refused, and then the mic is let through in the browser's
  /// settings. As built you join by yourself with nothing going out.
  run anOldRefusalLeavesYouListeningTest = {
    pure val allowed = firstBoth.turns(working).turns(yapBreak)
      .does(AsksForMic).does(MicAnswers(false)).does(BrowserAllows)
    assert(and {
      flagsOn(allowed.flags, allowed.clock), allowed.flags.of.listening, allowed.flags.granted,
      isOn(allowed.half), not(isListening(allowed.half)),
    })
  }

  /// A listener hangs up and picks up again. As built they are on the call while the
  /// browser is still being asked.
  run aListenerIsBackOnBeforeTheAnswerTest = {
    pure val again = firstBoth.does(PicksUp).does(MicAnswers(false)).does(HangsUp).does(PicksUp)
    assert(and {
      flagsOn(again.flags, again.clock), again.flags.of.asking,
      again.half.place == Asking,
    })
  }

  /// A connection slow to come up drops later. As built the message about ten
  /// seconds is there at once.
  run anOldDelayIsStillToldTest = {
    pure val dropped = firstBoth.does(BrowserAllows).does(PicksUp).does(TenSecondsPass)
      .does(Connects).does(Disconnects)
    assert(flagsLate(dropped.flags, dropped.clock) and not(isLate(dropped.half)))
  }
}

/// Every run of the two machines together. `search.sh` runs this.
module flagsEveryRunTest {
  import clock.* from "../../clock"
  import place.* from "./place"
  import flags.* from "./flags"

  pure val everything = reached(_ => true)
  /// Runs with none of the first three above in them.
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
      pure val turned = after(both.half, ClockMoves(both.clock.phase), clock)
      (clock == opening and isOn(turned)) implies (both.clock == opening and isOn(both.half))
    }) and (both.clock == opening implies pageEvents.exclude(Set(PicksUp)).forall(event =>
      isOn(after(both.half, event, opening)) implies
        (isOn(both.half) or both.half.place == Asking)))))
}

/// Mute on the room's copy of a place.
module mutedTest {
  import room.* from "./room"

  pure val muted: Columns = { onCall: true, listening: false, muted: true, mic: true }

  /// As built the row depends on which came last: the room taking you off, or your
  /// device saying so.
  run asBuiltTheTwoWaysOffDifferTest =
    assert(takenOffAsBuilt(muted) != saysOff(muted))
  run theTwoWaysOffAreOneTest = assert(takenOff(muted) == saysOff(muted))
}
