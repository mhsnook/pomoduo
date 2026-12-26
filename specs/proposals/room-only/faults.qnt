/// Mistakes put into the model on purpose, one at a time, to show that each
/// check can fail. All but the last two are the as-built ones, in `../../faults.qnt`.
module roomOnlyFaults {
  import clock.* from "../../clock"
  import ledger.* from "../../ledger"
  import roomOnlyDevice.* from "./device"

  type Fault =
    | NoFault
    // A jump back into work opens a pomo beside the one it should reopen.
    | JumpBackOpensAnother
    // A pomo is dropped if it ran under two minutes, not one.
    | ShortPomoIsLost
    // A card left alone until work starts answers itself "Still going".
    | CardAnswersItself
    // A card left alone until work starts takes its pomo with it.
    | IgnoredPomoIsLost
    // A new intention is written on pomos already filed.
    | IntentionReachesFiledPomos
    // The room is sent the next intention as soon as it is typed.
    | NextIntentionIsSent
    // A rollover shows and the page is not told: a second way in.
    | RolloverIsNotTold
    // The answer to a press carries its row, and can pass the rows before it.
    | AnswerCarriesItsRow

  /// The device after a step, with the mistake made.
  pure def spoiled(before: Device, after: Device, fault: Fault): Device = {
    pure val ledger = after.ledger
    pure val was = before.ledger
    pure val both = was.pomos.keys().intersect(ledger.pomos.keys())
    pure val reopened = both.filter(id => not(was.pomos.get(id).open) and ledger.pomos.get(id).open)
    pure val short = both.filter(id => was.pomos.get(id).open and isClosed(ledger, id)
      and ledger.pomos.get(id).banked < 2)
    pure val ignored = Set(was.asking).filter(id => ledger.asking == 0 and isClosed(ledger, id)
      and ledger.pomos.get(id).finished == NotAnswered)
    if (fault == JumpBackOpensAnother)
      reopened.fold(after, (device, id) => { ...device, ledger:
        opened(withPomo(ledger, id, was.pomos.get(id))) })
    else if (fault == ShortPomoIsLost)
      short.fold(after, (device, id) => { ...device, ledger: { ...without(ledger, id), asking: 0 } })
    else if (fault == CardAnswersItself)
      ignored.fold(after, (device, id) => { ...device, ledger:
        withPomo(ledger, id, { ...ledger.pomos.get(id), finished: SaidStillGoing }) })
    else if (fault == IgnoredPomoIsLost)
      ignored.fold(after, (device, id) => { ...device, ledger: without(ledger, id) })
    else if (fault == IntentionReachesFiledPomos and ledger.intention != was.intention)
      { ...after, ledger: { ...ledger, pomos: ledger.pomos.keys().mapBy(id =>
        { ...ledger.pomos.get(id), intention: ledger.intention }) } }
    else if (fault == NextIntentionIsSent and ledger.nextIntention != was.nextIntention)
      { ...after, owes: true }
    else if (fault == RolloverIsNotTold and before.page == Live and after.page == Live
      and after.row.command.does == Rollover and after.row.revision != before.row.revision)
      { ...after, ledger: was, owes: before.owes, heard: before.heard }
    else after
  }

  /// The line a `member` request carries.
  pure def lineSent(device: Device, fault: Fault): int =
    if (fault == NextIntentionIsSent and device.ledger.nextIntention != 0)
      device.ledger.nextIntention
    else device.ledger.intention
}
