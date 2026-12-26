/// The proposal at the sizes `check-fully.sh` checks it.

// For random runs

module together {
  import clock.* from "../../clock"
  import world.* from "./world"
  import pomoduo(
    DEVICES = Set("you", "friend"), LENGTHS = { work: 2, rest: 1 },
    BUDGET = { minutes: 8, presses: 5, lines: 3, answers: 3, troubles: 3 }
  ).* from "./pomoduo"
}

module alone {
  import clock.* from "../../clock"
  import world.* from "./world"
  import pomoduo(
    DEVICES = Set("you"), LENGTHS = { work: 2, rest: 1 },
    BUDGET = { minutes: 8, presses: 5, lines: 3, answers: 3, troubles: 3 }
  ).* from "./pomoduo"
}

// For every run

module smallTogether {
  import clock.* from "../../clock"
  import world.* from "./world"
  import pomoduo(
    DEVICES = Set("you", "friend"), LENGTHS = { work: 1, rest: 1 },
    BUDGET = { minutes: 2, presses: 2, lines: 0, answers: 0, troubles: 1 }
  ).* from "./pomoduo"
}

module smallAlone {
  import clock.* from "../../clock"
  import world.* from "./world"
  import pomoduo(
    DEVICES = Set("you"), LENGTHS = { work: 1, rest: 1 },
    BUDGET = { minutes: 3, presses: 2, lines: 1, answers: 1, troubles: 1 }
  ).* from "./pomoduo"
}
