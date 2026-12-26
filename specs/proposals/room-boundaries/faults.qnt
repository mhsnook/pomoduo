/// Mistakes put into the proposal on purpose, one at a time, to show that each
/// check can fail.
module faults {
  import vote.* from "../../vote"
  import clock.* from "../../clock"
  import record.* from "./record"
  import pomos.* from "./pomos"
  import device.* from "./device"

  type Fault =
    | NoFault
    // The room gives a phase gone back into a number of its own.
    | JumpBackTakesANumber
    // The room gives the next work phase the number of the last.
    | NumberStays
    // A device saves its own guess at the record when a press is made.
    | PredictionIsKept
    // A device drops what the room has forgotten.
    | ForgetsWithTheRoom
    // The room is sent what the intention box says, or the next intention if one
    // is typed, whether or not work has started.
    | NextIntentionIsSent
    // A pomo not answered by the next work phase is saved as "Still going".
    | CardAnswersItself

  /// The command as the room numbers it.
  pure def numberedAs(before: Clock, after: Clock, command: Command, fault: Fault): Command =
    if (before.phase != Break or after.phase != Work) command
    else if (fault == JumpBackTakesANumber) simply(Skip)
    else if (fault == NumberStays) nudge(-1)
    else command

  /// The line a `member` request carries.
  pure def lineSent(device: Device, fault: Fault, now: int): int = {
    pure val number = device.held.record.work
    if (fault != NextIntentionIsSent) lineToTell(device)
    else if (device.rows.keys().contains(number) and device.rows.get(number).next != 0)
      device.rows.get(number).next
    else intentionFor(device.rows, device.held.record, number, now)
  }

  /// The device after a step, with the mistake made.
  pure def spoiled(before: Device, after: Device, fault: Fault, now: int): Device = {
    pure val held = after.held
    pure val left = Set(before.held.record.work).filter(n =>
      held.record.work > n and after.rows.keys().contains(n)
        and finishedIn(after.rows, held.record, n) == NotAnswered)
    if (fault == PredictionIsKept and after.requests.length() > before.requests.length())
      { ...after, held: { ...held, record: after.shown.record } }
    else if (fault == ForgetsWithTheRoom and held.row.command.does == End)
      { ...after, held: { ...held, record: { ...held.record,
        works: Set(held.record.work).mapBy(n => held.record.works.get(n)) } } }
    else if (fault == NextIntentionIsSent)
      { ...after, owes: after.owes
        or lineSent(after, fault, now) != lineSent(before, fault, now) }
    else if (fault == CardAnswersItself)
      left.fold(after, (device, n) =>
        { ...device, rows: answered(device.rows, held.record, n, SaidStillGoing) })
    else after
  }
}
