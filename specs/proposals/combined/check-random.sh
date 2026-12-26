#!/bin/sh
# Random runs of the proposal with fixed seeds, and every run of a small model, which
# needs Java. `pnpm spec` does not run this. It stops after five minutes, done or not,
# and prints "all done" only if it got to the end.
set -eu
cd "$(dirname "$0")"
[ "${1:-}" = inside ] || exec timeout 300 sh check-random.sh inside

# instance, what can happen, how many runs, then the properties that must hold
runs() {
  main=$1 step=$2 samples=$3
  shift 3
  echo "$main, $step: $*"
  quint run instances.qnt --main "$main" --step "$step" --invariants "$@" \
    --max-steps 80 --max-samples "$samples" --seed 1 --verbosity 1
}

always="onePomoOpen filedStaysFiled ignoringChangesNothing noAnswerGuessed noAnswerTaken \
  ledgerFitsClock cardNeedsNoRoom friendSeesNothingAhead"
pomos="noWorkLost noWorkTwice noWorkMerged timeIsRight"
in_step="pressesAreAnswered devicesAgree"

echo "smallProposed, withFailures, every run"
quint verify instances.qnt --main smallProposed --step withFailures --backend tlc \
  --invariants onePomoOpen filedStaysFiled ignoringChangesNothing ledgerFitsClock \
  $pomos $in_step everyMinuteCounted --verbosity 1

runs proposedLively lively 3000 $always $pomos $in_step
runs proposedAlone lively 3000 $always $pomos $in_step
runs proposed inOrder 2000 $always $pomos $in_step
# When an answer can pass the rows ahead of it, what goes wrong needs a press that
# is never answered.
runs proposed withOvertaking 2000 $always answeredMeansKept
echo "all done"
