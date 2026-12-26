/// The ideas as switches, so that each one's effect can be told apart, and the
/// sets of them that are checked.
module rules {
  /// What a page says when its socket opens or comes back.
  type Greeting =
    // as built: nothing of the call or the pick, and no details on coming back
    | SaysNothing
    // idea 2: name, intention and pick, and its place on the call if it is on it
    | SaysWhereItIs
    // the same with a mistake: a page that is not on the call says so too
    | SaysOffToo

  type Rules = {
    greeting: Greeting,
    // idea 3: the room refuses a place that cannot be
    refuses: bool,
    // a page on the call says so again when the room's call opens
    againWhenOpen: bool,
    // a page waits for one word to be answered before it sends the next
    oneAtATime: bool,
    // whether a word or a press can reach the room after a later change
    crossing: bool,
  }

  pure val AS_BUILT: Rules = {
    greeting: SaysNothing, refuses: false, againWhenOpen: false, oneAtATime: false,
    crossing: true,
  }
  pure val IDEA_TWO: Rules = { ...AS_BUILT, greeting: SaysWhereItIs }
  pure val IDEA_THREE: Rules = { ...AS_BUILT, refuses: true }
  pure val BOTH_IDEAS: Rules = { ...IDEA_TWO, refuses: true }
  pure val PROPOSAL: Rules = {
    greeting: SaysWhereItIs, refuses: true, againWhenOpen: true, oneAtATime: true,
    crossing: true,
  }

  // The proposal with one mistake in it
  pure val OFF_TOO: Rules = { ...PROPOSAL, greeting: SaysOffToo }
  pure val NEVER_REFUSES: Rules = { ...PROPOSAL, refuses: false }
}
