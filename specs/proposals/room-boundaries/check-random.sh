#!/bin/sh
# Random runs of the proposal, with every kind of trouble in them and a fixed seed.
# `pnpm spec` does not run this. Each of the two stops at two minutes, and a run
# stopped early exits with 124:
#   pnpm exec sh specs/proposals/room-boundaries/check-random.sh
set -eu
cd "$(dirname "$0")"

# instance, samples
runs() {
  echo "$1: $2 runs of up to 50 steps"
  # Without --max-samples, a seed means one run only.
  timeout 120 quint run instances.qnt --main "$1" --step step --invariants \
    noWorkLost noWorkTwice noWorkMerged everyMinuteCounted recordsAgree \
    friendSeesIntentionOnly ignoringChangesNothing filedStaysFiled noAnswerGuessed \
    cardNeedsNoRoom \
    --max-steps 50 --max-samples "$2" --seed 5 --verbosity 1
}

status=0
runs alone 3000 || status=$?
runs together 2000 || status=$?
exit $status
