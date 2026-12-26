#!/bin/sh
# Random runs of the proposal with a fixed seed. `pnpm spec` does not run this:
# `pnpm exec sh specs/proposals/room-boundaries/check-random.sh`
set -eu
cd "$(dirname "$0")"

# instance, what can happen, then the properties that must hold
runs() {
  main=$1 step=$2
  shift 2
  echo "$main, $step: $*"
  timeout 100 quint run instances.qnt --main "$main" --step "$step" --invariants "$@" \
    --max-steps 60 --max-samples "${SAMPLES:-2000}" --seed "${SEED:-1}" --verbosity "${LOUD:-1}"
}

runs alone step $PROPS
