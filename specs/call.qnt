/// A device's half of the call: `src/client/session/call.tsx`, at the level of on
/// or off. The mic, mute, and how the connection comes up are left out.
module call {
  import clock.* from "./clock"

  type Half = {
    pickedUp: bool,
    hungUp: bool,
    // whether the browser already allows the mic, so a break joins by itself
    micAllowed: bool,
    // whether this device last told the room it was on
    said: bool,
  }

  pure def newHalf(micAllowed: bool): Half =
    { pickedUp: false, hungUp: false, micAllowed: micAllowed, said: false }

  pure def isOn(half: Half, clock: Clock): bool =
    clock.callOpen and not(half.hungUp)
      and (half.pickedUp or (half.micAllowed and clock.phase == Break))

  /// The call opening or closing forgets who picked up and who hung up.
  pure def followed(half: Half, before: Clock, after: Clock): Half =
    if (before.callOpen == after.callOpen) half
    else { ...half, pickedUp: false, hungUp: false }

  pure def pickUp(half: Half): Half = { ...half, pickedUp: true, hungUp: false }
  pure def hangUp(half: Half): Half = { ...half, hungUp: true }
}
