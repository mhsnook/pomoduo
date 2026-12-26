/// The proposal at the sizes `specs/instances.qnt` uses for random runs, for
/// `check-random.sh`.
module proposed {
  import clock.* from "../../clock"
  import work.* from "./work"
  import device.* from "./device"
  import pomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 6, presses: 4, lines: 3, answers: 2, troubles: 2 }
  ).* from "./pomoduo"
}

/// More of everything, for `lively`.
module proposedLively {
  import clock.* from "../../clock"
  import work.* from "./work"
  import device.* from "./device"
  import pomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 12, presses: 10, lines: 3, answers: 2, troubles: 5 }
  ).* from "./pomoduo"
}

module proposedAlone {
  import clock.* from "../../clock"
  import work.* from "./work"
  import device.* from "./device"
  import pomoduo(
    DEVICES = Set("you"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 12, presses: 10, lines: 3, answers: 2, troubles: 5 }
  ).* from "./pomoduo"
}

/// One device followed, for every run rather than random ones.
module smallProposed {
  import clock.* from "../../clock"
  import work.* from "./work"
  import device.* from "./device"
  import pomoduo(
    DEVICES = Set("you"), OTHERS = Set("friend"), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 4, presses: 2, lines: 1, answers: 1, troubles: 1 }
  ).* from "./pomoduo"
}
