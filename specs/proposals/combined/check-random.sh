#!/bin/sh
# Random runs of the proposal with fixed seeds. `pnpm spec` does not run this. It
# stops after five minutes, done or not, and says how far it got.
set -eu
cd "$(dirname "$0")"
[ "${1:-}" = inside ] || exec timeout 300 sh check-random.sh inside

# instance, what can happen, then the properties that must hold
runs() {
  main=$1 step=$2
  shift 2
  echo "$main, $step: $*"
  quint run instances.qnt --main "$main" --step "$step" --invariants "$@" \
    --max-steps 50 --max-samples 2000 --seed 1 --verbosity 1
}

always="onePomoOpen filedStaysFiled ignoringChangesNothing noAnswerGuessed noAnswerTaken \
  ledgerFitsClock cardNeedsNoRoom friendSeesNothingAhead"
pomos="noWorkLost noWorkTwice noWorkMerged"
in_step="pressesAreAnswered devicesAgree"

# With every page open, every minute is counted.
runs proposed withDropouts $always $pomos $in_step everyMinuteCounted
# With pages closing too, a page can count time it was closed for.
runs proposed inOrder $always $pomos $in_step
runs proposedAlone inOrder $always $pomos $in_step
# When an answer can pass the rows ahead of it, what goes wrong needs a press that
# is never answered.
runs proposed withOvertaking $always answeredMeansKept
echo "all done"
