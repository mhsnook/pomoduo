#!/bin/sh
# What `check.sh` leaves out, because it takes minutes: the new paths on the app as
# built, then random runs with fixed seeds, then every run of a small model. The
# last needs Java 17 or later. `pnpm spec` does not run this.
# Run it as `pnpm exec specs/proposals/room-only/check-fully.sh`.
set -eu
cd "$(dirname "$0")"
trap 'rm -rf _apalache-out' EXIT

# instance, what can happen, then the properties that must hold
runs() {
  main=$1 step=$2
  shift 2
  echo "$main, $step: $*"
  quint run instances.qnt --main "$main" --step "$step" --invariants "$@" \
    --max-steps 50 --max-samples 1000 --seed 1 --verbosity 1
}

promise3="noWorkLost noWorkTwice noWorkMerged everyMinuteCounted"
always="pageHearsEveryChange rowsComeInOrder onePomoOpen filedStaysFiled ignoringChangesNothing noAnswerGuessed"

quint test asBuiltCosts.qnt --main asBuiltCostsTest --seed 1

for main in roomOnlyDuo roomOnlyAlone; do
  # Presses cross and are lost, and nobody is away.
  runs "$main" withFailures $promise3 $always devicesAgree
  # Anything at all.
  runs "$main" step $always devicesAgree
done

# Stops after five minutes, where there is a `timeout` to stop it.
box=""
if command -v timeout > /dev/null; then box="timeout 300"; fi
$box quint verify instances.qnt --main smallRoomOnly --step withFailures \
  --invariants $promise3 $always devicesAgree --backend tlc --verbosity 1
