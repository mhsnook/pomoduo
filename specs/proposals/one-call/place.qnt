/// A device's half of the call as one value, and one step function over named
/// events. It would take the place of the eight flags in
/// `src/client/session/call.tsx`, which `flags.qnt` has as built.
///
/// What the browser says about the mic stands beside it, because it outlives any
/// one call. Mute does too: only its button moves it, so it is left out here.
module place {
  import clock.* from "../../clock"

  /// Where the mic stands. `Failed` is a mic the browser allows that stopped.
  type Mic = NotAsked | BeingAsked | Allowed | Refused | Failed

  /// On the call: coming up, with a mic or to listen, or there.
  type Voice = ComingUp({ listening: bool, slow: bool }) | Talking | Listening

  type Place = Closed | NotOn | Asking | On(Voice) | HungUp

  type Half = { place: Place, mic: Mic }

  type Event =
    // from the phase the device showed before
    | ClockMoves(Phase)
    | PicksUp
    | HangsUp
    | AsksForMic
    // the browser's answer to an ask, yes or no
    | MicAnswers(bool)
    // the mic is let through in the browser's own settings, with no ask out
    | BrowserAllows
    | Connects
    | Disconnects
    | MicStops
    | TenSecondsPass

  pure val newHalf: Half = { place: Closed, mic: NotAsked }

  pure def comingUp(listening: bool): Place = On(ComingUp({ listening: listening, slow: false }))

  pure def isOn(half: Half): bool = match half.place { | On(_) => true | _ => false }
  pure def isListening(half: Half): bool = match half.place {
    | On(voice) => match voice { | ComingUp(up) => up.listening | Talking => false | Listening => true }
    | _ => false
  }
  pure def isUp(half: Half): bool = half.place == On(Talking) or half.place == On(Listening)
  pure def isLate(half: Half): bool = match half.place {
    | On(voice) => match voice { | ComingUp(up) => up.slow | _ => false }
    | _ => false
  }

  /// Whether the browser lets a mic through with no question.
  pure def micIsReady(half: Half): bool = half.mic == Allowed or half.mic == Failed

  /// What the clock asks of a place: a closed call has nobody on it, and a break's
  /// call takes everyone whose mic is ready and who has not hung up.
  pure def fitted(half: Half, clock: Clock): Half = {
    pure val open = if (half.place == Closed) { ...half, place: NotOn } else half
    if (not(clock.callOpen)) { ...half, place: Closed }
    else if (open.place == NotOn and clock.phase == Break and micIsReady(half))
      { place: comingUp(false), mic: Allowed }
    else open
  }

  pure def pickedUp(half: Half): Half =
    if (half.place != NotOn and half.place != HungUp) half
    else if (micIsReady(half)) { place: comingUp(false), mic: Allowed }
    else { place: Asking, mic: BeingAsked }

  /// Only someone still asking goes on, and they go on whatever the answer is.
  pure def micAnswered(half: Half, yes: bool): Half =
    if (half.mic != BeingAsked) half
    else {
      place:
        if (half.place == Asking) comingUp(not(yes))
        else if (yes and isListening(half)) comingUp(false)
        else half.place,
      mic: if (yes) Allowed else Refused,
    }

  /// One event, with the clock the device shows after it.
  pure def halfAfter(half: Half, event: Event, clock: Clock): Half = fitted(match event {
    // Work after a break is a new session with a new call, if the call is open.
    | ClockMoves(from) =>
        if (from == Break and clock.phase == Work) { ...half, place: Closed } else half
    | PicksUp => pickedUp(half)
    | HangsUp => if (isOn(half)) { ...half, place: HungUp } else half
    | AsksForMic => { ...half, mic: BeingAsked }
    | MicAnswers(yes) => micAnswered(half, yes)
    | BrowserAllows => if (half.mic == BeingAsked) half else { ...half, mic: Allowed }
    | Connects =>
        if (not(isOn(half))) half
        else { ...half, place: On(if (isListening(half)) Listening else Talking) }
    | Disconnects => if (isUp(half)) { ...half, place: comingUp(isListening(half)) } else half
    | MicStops =>
        if (not(isOn(half)) or isListening(half)) half
        else { place: if (isUp(half)) On(Listening) else comingUp(true), mic: Failed }
    | TenSecondsPass =>
        if (not(isOn(half)) or isUp(half)) half
        else { ...half, place: On(ComingUp({ listening: isListening(half), slow: true })) }
  }, clock)
}
