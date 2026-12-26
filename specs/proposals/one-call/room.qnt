/// The room's half: what it does with a word about a place on the call, and what
/// it keeps of it. The rest of the room is `session.qnt` as built.
module room {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import session.* from "../../session"

  /// Idea 3: a word is taken only while the call is open and its member is here.
  pure def roomTakesVoice(room: Room, id: str, onCall: bool): Room =
    if (room.row.clock.callOpen and room.sockets.contains(id)) roomHearsVoice(room, id, onCall)
    else room

  /// The four columns of a member's row that are about the call. `mic` is whether
  /// there is one to pull.
  type Columns = { onCall: bool, listening: bool, muted: bool, mic: bool }
  pure val offTheCall: Columns = { onCall: false, listening: false, muted: false, mic: false }

  /// As built, the room taking someone off, and a device saying that it is off.
  pure def takenOffAsBuilt(was: Columns): Columns =
    { ...was, onCall: false, listening: false, mic: false }
  pure def saysOff(was: Columns): Columns = offTheCall

  /// The rule picked: a member who is off the call has nothing in any of the four.
  pure def takenOff(was: Columns): Columns = offTheCall
}
