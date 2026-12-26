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
