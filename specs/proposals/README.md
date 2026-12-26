# Proposals

Simpler state machines for pomoduo, each as a model in its own folder. They are
proposals only: the app is what `specs/*.qnt` says it is.

Each folder holds:

- its Quint modules, importing the as-built ones from `../../` where they are
  unchanged;
- `check.sh`, which type-checks the proposal and runs its named tests in a few
  seconds. `pnpm spec` runs every one of them;
- `README.md`, with the strategy in a paragraph and its scorecard.

Each proposal replays the paths in `specs/scenarios.qnt` and says what each one
comes to. The recommendation drawn from them is in
[`docs/state-machines.md`](../../docs/state-machines.md#simpler-than-this).
