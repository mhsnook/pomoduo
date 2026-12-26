#!/bin/sh
# Typechecks the specs, runs their tests, and takes random runs through the
# models with fixed seeds, so the answer is the same every time. `pnpm spec`.
# What the app breaks today is a named test that passes; the random runs are for
# what holds.
set -eu
cd "$(dirname "$0")"

tests() {
  quint test "$1" --main "$2" --seed 1
}

# file, instance, what can happen, samples, then the properties that must hold
runs() {
  file=$1 main=$2 step=$3 samples=$4
  shift 4
  echo "$main, $step: $*"
  # Without --max-samples, a seed means one run only.
  quint run "$file" --main "$main" --step "$step" --invariants "$@" \
    --max-steps 50 --max-samples "$samples" --seed 1 --verbosity 1
}

quint typecheck instances.qnt
quint typecheck pomoduoTest.qnt
quint typecheck clockCheck.qnt
quint typecheck roomCheck.qnt

tests clockCheck.qnt clockCheckTest
tests roomCheck.qnt roomCheckTest
tests pomoduoTest.qnt asBuiltTest
tests pomoduoTest.qnt withFixTest
tests pomoduoTest.qnt withFixUndoneTest
tests pomoduoTest.qnt mistakesTest

runs clockCheck.qnt clockAsBuilt step 2000 \
  callFollowsPhase kindSetOnEntry sameNextEnd stoppedIsNotPast jumpIsExactUnlessStretched \
  oneBank soloKeepsTally silenceBanksNothing
runs roomCheck.qnt roomInOrder connected 1000 connectedMeansListed halvesAgree
runs roomCheck.qnt roomInOrder step 1000 \
  hereMeansSocket alarmCoversAll closedMeansNobodyOn awayMeansOffCall noMicBeforeBreak \
  emptySessionEnds
runs instances.qnt asBuilt step 500 \
  onePomoOpen filedStaysFiled ignoringChangesNothing noAnswerGuessed
runs instances.qnt asBuilt withDropouts 500 pressesAreAnswered devicesAgree
runs instances.qnt asBuiltAlone step 500 \
  onePomoOpen filedStaysFiled ignoringChangesNothing noAnswerGuessed
runs instances.qnt withFix withFailures 500 noWorkLost pageHearsEveryChange
runs instances.qnt turnsWithFix withFailures 500 \
  noWorkLost noWorkMerged everyMinuteCounted pageHearsEveryChange
runs instances.qnt turnsWithFixUndone withFailures 500 \
  noWorkLost noWorkMerged everyMinuteCounted pageHearsEveryChange
