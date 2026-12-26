/// The product, set up in the ways it is checked.
///
/// The first group follows two devices, and is for the simulator, which takes
/// random runs through it (`check.sh`). The second follows one device, with the
/// friend's presses reaching the room directly, and is small enough to check in
/// full (`check-fully.sh`).
///
/// "Turns" means that everyone waits to press until what came before has
/// arrived, so no two changes cross.

// For random runs

module asBuilt {
  import clock.* from "./clock"
  import device.* from "./device"
  import faults.* from "./faults"
  import pomoduo(
    DEVICES = Set("you", "friend"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = NoFault,
    BUDGET = { minutes: 6, presses: 4, lines: 3, answers: 2, troubles: 2 }
  ).* from "./pomoduo"
}

module asBuiltAlone {
  import clock.* from "./clock"
  import device.* from "./device"
  import faults.* from "./faults"
  import pomoduo(
    DEVICES = Set("you"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = NoFault,
    BUDGET = { minutes: 6, presses: 4, lines: 3, answers: 2, troubles: 2 }
  ).* from "./pomoduo"
}

module smallAsBuilt {
  import clock.* from "./clock"
  import device.* from "./device"
  import faults.* from "./faults"
  import pomoduo(
    DEVICES = Set("you"), OTHERS = Set("friend"), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = NoFault,
    BUDGET = { minutes: 5, presses: 3, lines: 0, answers: 0, troubles: 1 }
  ).* from "./pomoduo"
}

module smallTurnsAsBuilt {
  import clock.* from "./clock"
  import device.* from "./device"
  import faults.* from "./faults"
  import pomoduo(
    DEVICES = Set("you"), OTHERS = Set("friend"), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = true, FAULT = NoFault,
    BUDGET = { minutes: 5, presses: 3, lines: 0, answers: 0, troubles: 1 }
  ).* from "./pomoduo"
}

/// With lines typed and the card answered.
module smallAloneLines {
  import clock.* from "./clock"
  import device.* from "./device"
  import faults.* from "./faults"
  import pomoduo(
    DEVICES = Set("you"), OTHERS = Set(), LENGTHS = { work: 2, rest: 1 },
    TAKING_TURNS = false, FAULT = NoFault,
    BUDGET = { minutes: 3, presses: 3, lines: 2, answers: 1, troubles: 1 }
  ).* from "./pomoduo"
}
