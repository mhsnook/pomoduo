/// The proposal at the sizes `check-fully.sh` takes random runs through.
module pictureOfTwo {
  import picturePomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 6, presses: 4, lines: 3, answers: 2, troubles: 2 }
  ).* from "./picturePomoduo"
}

module pictureAlone {
  import picturePomoduo(
    DEVICES = Set("you"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 6, presses: 4, lines: 3, answers: 2, troubles: 2 }
  ).* from "./picturePomoduo"
}

/// One device, with a friend whose presses reach the room at once, small enough to try
/// every run.
module pictureSmall {
  import picturePomoduo(
    DEVICES = Set("you"), OTHERS = Set("friend"), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 4, presses: 2, lines: 0, answers: 0, troubles: 1 }
  ).* from "./picturePomoduo"
}

/// The same with a mistake put in, to see that trying every run finds it.
module pictureSpoiled {
  import pictureDevice.* from "./pictureDevice"
  import picturePomoduo(
    DEVICES = Set("you"), OTHERS = Set("friend"), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 4, presses: 2, lines: 0, answers: 0, troubles: 1 }
  ).* from "./picturePomoduo"

  action initSpoiled = initWith(PressIsRecorded)
}
