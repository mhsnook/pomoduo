#!/bin/sh
# The mistakes put in on purpose, which the checks have to notice, and random runs
# of the proposal with fixed seeds. `pnpm spec` does not run this. It takes
# a few minutes, and the last part needs Java, as `specs/check-fully.sh` does.
set -eu
cd "$(dirname "$0")"
trap 'rm -rf _apalache-out' EXIT

# instance, what can happen, then the properties that must hold
runs() {
  main=$1 step=$2
  shift 2
  echo "$main, $step: $*"
  quint run instances.qnt --main "$main" --step "$step" --invariants "$@" \
    --max-steps 50 --max-samples 2000 --seed 1 --verbosity 1
}

always="onePomoOpen filedStaysFiled ignoringChangesNothing noAnswerGuessed \
  ledgerFitsClock friendSeesNothingAhead"
pomos="noWorkLost noWorkTwice noWorkMerged"
in_step="pressesAreAnswered devicesAgree"

quint test variantsTest.qnt --main variantsTest --seed 1
quint test mistakesTest.qnt --main mistakesTest --seed 1

# With every page open, every minute is counted.
runs proposed withDropouts $always $pomos $in_step everyMinuteCounted
# With pages closing too, the time away can be counted as worked.
runs proposed inOrder $always $pomos $in_step
runs proposedAlone inOrder $always $pomos $in_step
# When an answer can pass the rows ahead of it, what goes wrong needs a press that
# is never answered.
runs proposed withOvertaking $always answeredMeansKept

# Every run of a small model, with presses crossing and one lost.
echo "smallProposed, withFailures, every run"
quint verify instances.qnt --main smallProposed --step withFailures --backend tlc \
  --invariants onePomoOpen filedStaysFiled ignoringChangesNothing ledgerFitsClock \
  $pomos $in_step everyMinuteCounted --verbosity 1
