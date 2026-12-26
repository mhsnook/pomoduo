/// The proposal, set up for random runs (`check-random.sh`), as `specs/instances.qnt`
/// sets up the as-built model.
module together {
  import clock.* from "../../clock"
  import device.* from "./device"
  import faults.* from "./faults"
  import pomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = NoFault,
    BUDGET = { minutes: 9, presses: 6, lines: 3, answers: 2, troubles: 3 }
  ).* from "./pomoduo"
}

module alone {
  import clock.* from "../../clock"
  import device.* from "./device"
  import faults.* from "./faults"
  import pomoduo(
    DEVICES = Set("you"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = NoFault,
    BUDGET = { minutes: 9, presses: 6, lines: 3, answers: 2, troubles: 3 }
  ).* from "./pomoduo"
}
