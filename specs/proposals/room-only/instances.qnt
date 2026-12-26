/// The sizes the proposal is checked at, as in `../../instances.qnt`.

module roomOnlyDuo {
  import clock.* from "../../clock"
  import roomOnlyPomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 6, presses: 4, lines: 3, answers: 2, troubles: 2 }
  ).* from "./pomoduo"
}

module roomOnlyAlone {
  import clock.* from "../../clock"
  import roomOnlyPomoduo(
    DEVICES = Set("you"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 6, presses: 4, lines: 3, answers: 2, troubles: 2 }
  ).* from "./pomoduo"
}

/// Small enough for every run.
module smallRoomOnly {
  import clock.* from "../../clock"
  import roomOnlyPomoduo(
    DEVICES = Set("you"), OTHERS = Set("friend"), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false,
    BUDGET = { minutes: 5, presses: 3, lines: 0, answers: 0, troubles: 1 }
  ).* from "./pomoduo"
}
